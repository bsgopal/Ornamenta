using BuildingBlocks.Data;
using BuildingBlocks.Errors;
using BuildingBlocks.Realtime;
using BuildingBlocks.Security;
using Catalog.Data;
using Catalog.Data.Entities;
using Microsoft.EntityFrameworkCore;
using Ordering.Contracts;
using Ordering.Data;
using Ordering.Data.Entities;

namespace Ordering.Orders;

/// <summary>Customer order history + cancellation (design §7.3): own orders only, stock released like CheckoutService reserves it.</summary>
public sealed class OrderService(
    OrderingDbContext ordering,
    CatalogDbContext catalog,
    ICurrentUser current,
    IUnitOfWork unitOfWork,
    IRealtimeEventPublisher realtime,
    TimeProvider clock)
{
    public async Task<IReadOnlyList<OrderSummaryDto>> ListAsync(string? status, int limit, CancellationToken ct)
    {
        EnsureCustomer();
        if (limit is < 1 or > 100)
            throw DomainException.Validation("limit", "Limit must be between 1 and 100.");

        var query = ordering.Orders.AsNoTracking()
            .Where(o => o.CustomerId == current.UserId);
        if (!string.IsNullOrWhiteSpace(status))
        {
            var parsedStatus = ParseStatus(status);
            query = query.Where(o => o.Status == parsedStatus);
        }

        var orders = await query
            .OrderByDescending(o => o.PlacedAt)
            .ThenByDescending(o => o.Id)
            .Include(o => o.Items)
            .Take(limit)
            .ToListAsync(ct);
        return orders.Select(ToSummary).ToList();
    }

    public async Task<OrderDetailDto?> GetAsync(Guid id, CancellationToken ct)
    {
        EnsureCustomer();
        var order = await ordering.Orders.AsNoTracking()
            .Include(o => o.Items)
            .FirstOrDefaultAsync(o => o.Id == id && o.CustomerId == current.UserId, ct);
        return order is null ? null : ToDetail(order);
    }

    /// <summary>Cancels the whole order (lineIds null/empty) or the given lines; idempotent.</summary>
    public async Task<OrderDetailDto> CancelAsync(
        Guid id,
        IReadOnlyList<Guid>? lineIds,
        string? reason,
        CancellationToken ct)
    {
        EnsureCustomer();
        OrderDetailDto? result = null;
        Order? changedOrder = null;
        var sellerIdForEvent = Guid.Empty;
        var releasedProductIds = new HashSet<Guid>();
        await unitOfWork.ExecuteAsync(async token =>
        {
            await LockBuyerAsync(token);
            var order = await ordering.Orders
                .Include(o => o.Checkout)
                .Include(o => o.Items)
                .FirstOrDefaultAsync(o => o.Id == id && o.CustomerId == current.UserId, token)
                ?? throw DomainException.NotFound("Order", id);

            // Idempotent: cancelling an already-cancelled order returns the same shape.
            if (order.Status == OrderStatus.Cancelled)
            {
                result = ToDetail(order);
                return;
            }

            var active = order.Items.Where(i => !i.Cancelled).ToList();
            List<OrderItem> targets;
            if (lineIds is null || lineIds.Count == 0)
            {
                targets = active;
                if (targets.Count == 0)
                {
                    result = ToDetail(order);
                    return;
                }
            }
            else
            {
                var byId = order.Items.ToDictionary(i => i.Id);
                var notBelonging = lineIds.Where(lineId => !byId.ContainsKey(lineId)).Distinct().ToList();
                if (notBelonging.Count > 0)
                    throw DomainException.Validation("lineIds", "One or more lineIds do not belong to this order.");
                targets = lineIds.Distinct().Select(lineId => byId[lineId]).Where(i => !i.Cancelled).ToList();
                if (targets.Count == 0)
                {
                    result = ToDetail(order);
                    return;
                }
            }

            if (order.Status is not (OrderStatus.Placed or OrderStatus.Confirmed))
                throw DomainException.Conflict("This order can no longer be cancelled.", "not_cancellable");

            var now = clock.GetUtcNow().UtcDateTime;
            sellerIdForEvent = order.SellerId;
            foreach (var line in targets) releasedProductIds.Add(line.ProductId);
            foreach (var line in targets) line.Cancelled = true;

            await ReleaseStockAsync(order.Id, targets, now, token);

            var wholeOrder = lineIds is null || lineIds.Count == 0 ||
                             order.Items.All(i => i.Cancelled);
            if (wholeOrder)
            {
                var from = order.Status;
                order.Status = OrderStatus.Cancelled;
                var cancellationReason = string.IsNullOrWhiteSpace(reason)
                    ? "Cancelled by customer"
                    : reason.Trim();
                order.CancelledReason = cancellationReason;
                order.History.Add(new OrderStatusHistory
                {
                    Id = Guid.CreateVersion7(), FromStatus = from, ToStatus = OrderStatus.Cancelled,
                    ChangedBy = current.UserId, ActorRole = "customer", ChangedAt = now,
                    Note = cancellationReason
                });
            }
            else
            {
                RecomputeTotals(order);
            }
            order.UpdatedAt = now;

            await ordering.SaveChangesAsync(token);
            await catalog.SaveChangesAsync(token);
            result = ToDetail(order);
            changedOrder = order;
        }, ct);
        foreach (var productId in releasedProductIds)
        {
            var stock = await catalog.StockLevels.AsNoTracking()
                .Where(stock => stock.ProductId == productId)
                .Select(stock => new { stock.OnHand, stock.Reserved })
                .SingleAsync(ct);
            await realtime.PublishAsync(current.TenantId, RealtimeEventNames.StockChanged, new
            {
                productId,
                availableStock = stock.OnHand - stock.Reserved,
                stock.OnHand,
                stock.Reserved
            }, ct: CancellationToken.None);
        }
        if (sellerIdForEvent != Guid.Empty && changedOrder is not null)
        {
            var audience = new RealtimeAudience(
                UserId: current.UserId,
                SellerId: sellerIdForEvent);
            await realtime.PublishAsync(current.TenantId, RealtimeEventNames.OrderUpdated, new
            {
                orderId = id,
                status = result!.Status,
                paymentStatus = result.PaymentStatus,
                order = ToOwnerDto(changedOrder)
            }, audience, CancellationToken.None);
        }
        return result!;
    }

    /// <summary>Releases the reserved units the cancelled lines held (mirror of CheckoutService's reservation).</summary>
    private async Task ReleaseStockAsync(Guid orderId, IReadOnlyList<OrderItem> lines, DateTime now, CancellationToken ct)
    {
        foreach (var group in lines.GroupBy(l => l.ProductId).OrderBy(g => g.Key))
        {
            var quantity = group.Sum(l => l.Quantity);
            await catalog.StockLevels
                .Where(s => s.ProductId == group.Key)
                .ExecuteUpdateAsync(s => s
                    .SetProperty(x => x.Reserved, x => x.Reserved >= quantity ? x.Reserved - quantity : 0)
                    .SetProperty(x => x.UpdatedAt, now), ct);
            catalog.StockMovements.Add(new StockMovement
            {
                Id = Guid.CreateVersion7(), ProductId = group.Key, OnHandDelta = 0,
                ReservedDelta = -quantity, Reason = "release", OrderId = orderId,
                ActorId = current.UserId, CreatedAt = now
            });
        }
    }

    /// <summary>Keeps ck_orders_* check constraints satisfied after a partial cancellation.</summary>
    private static void RecomputeTotals(Order order)
    {
        var subtotal = order.Items.Where(i => !i.Cancelled).Sum(i => i.LineNetMinor);
        var tax = order.Items.Where(i => !i.Cancelled).Sum(i => i.TaxMinor);
        var taxable = subtotal - order.CouponDiscountMinor;
        var half = tax / 2;
        order.SubtotalMinor = subtotal;
        order.TaxableMinor = taxable;
        order.CgstMinor = order.IgstMinor > 0 ? 0 : half;
        order.SgstMinor = order.IgstMinor > 0 ? 0 : tax - half;
        order.IgstMinor = order.IgstMinor > 0 ? tax : 0;
        order.TaxMinor = tax;
        order.TotalMinor = taxable + tax + order.ShippingMinor + order.RoundOffMinor;
    }

    private async Task LockBuyerAsync(CancellationToken ct)
    {
        var buyerId = current.UserId.ToString("D");
        await ordering.Database.ExecuteSqlInterpolatedAsync(
            $"select pg_advisory_xact_lock(hashtext({buyerId}))", ct);
    }

    private static readonly Guid PlatformSellerId = Guid.Parse("22222222-2222-4222-8222-222222222222");

    public async Task<IReadOnlyList<OwnerOrderDto>> ListForOwnerAsync(string? status, int limit, CancellationToken ct)
    {
        var sellerId = EnsureSellerOwner();
        if (limit is < 1 or > 100)
            throw DomainException.Validation("limit", "Limit must be between 1 and 100.");

        var query = ordering.Orders.AsNoTracking()
            .Where(o => o.SellerId == sellerId || o.SellerId == PlatformSellerId);
        if (!string.IsNullOrWhiteSpace(status))
        {
            var parsedStatus = ParseStatus(status);
            query = query.Where(o => o.Status == parsedStatus);
        }

        var orders = await query
            .OrderByDescending(o => o.PlacedAt)
            .ThenByDescending(o => o.Id)
            .Include(o => o.Checkout)
            .Include(o => o.Items)
            .Take(limit)
            .ToListAsync(ct);
        return orders.Select(ToOwnerDto).ToList();
    }

    public async Task<OwnerOrderDto> UpdateStatusForOwnerAsync(Guid id, string? requestedStatus, CancellationToken ct)
    {
        var sellerId = EnsureSellerOwner();
        OwnerOrderDto? result = null;
        await unitOfWork.ExecuteAsync(async token =>
        {
            var order = await ordering.Orders
                .Include(o => o.Checkout)
                .Include(o => o.Items)
                .FirstOrDefaultAsync(o => o.Id == id && (o.SellerId == sellerId || o.SellerId == PlatformSellerId), token)
                ?? throw DomainException.NotFound("Order", id);

            var next = string.IsNullOrWhiteSpace(requestedStatus)
                ? NextStatus(order.Status) ?? throw DomainException.Conflict("Order has no further stage.", "order_closed")
                : ParseStatus(requestedStatus);

            if (next != order.Status)
            {
                var from = order.Status;
                var now = clock.GetUtcNow().UtcDateTime;
                order.Status = next;
                order.UpdatedAt = now;
                order.History.Add(new OrderStatusHistory
                {
                    Id = Guid.CreateVersion7(),
                    FromStatus = from,
                    ToStatus = next,
                    ChangedBy = current.UserId,
                    ActorRole = "seller_owner",
                    ChangedAt = now,
                    Note = $"Order advanced to {StatusName(next)}"
                });
                await ordering.SaveChangesAsync(token);
            }

            result = ToOwnerDto(order);
        }, ct);
        if (result is not null)
        {
            await realtime.PublishAsync(current.TenantId, RealtimeEventNames.OrderUpdated, new
            {
                orderId = result.Id,
                status = result.Status,
                paymentStatus = result.PaymentStatus,
                order = result
            }, new RealtimeAudience(UserId: result.CustomerId, SellerId: sellerId),
            CancellationToken.None);
        }
        return result!;
    }

    private Guid EnsureSellerOwner()
    {
        if (!current.IsAuthenticated ||
            !(current.IsInRole(Roles.SellerOwner) || current.IsInRole(Roles.Admin) || current.IsInRole(Roles.SellerStaff)) ||
            current.SellerId is not { } sellerId)
            throw DomainException.Forbidden("Sign in with an owner account to manage store orders.");
        return sellerId;
    }

    private static OrderStatus? NextStatus(OrderStatus status) => status switch
    {
        OrderStatus.Placed => OrderStatus.Confirmed,
        OrderStatus.Confirmed => OrderStatus.Packed,
        OrderStatus.Packed => OrderStatus.Shipped,
        OrderStatus.Shipped => OrderStatus.OutForDelivery,
        OrderStatus.OutForDelivery => OrderStatus.Delivered,
        _ => null
    };

    private static OwnerOrderDto ToOwnerDto(Order order)
    {
        var address = "";
        if (!string.IsNullOrWhiteSpace(order.Checkout?.ShippingAddress))
        {
            try
            {
                using var doc = System.Text.Json.JsonDocument.Parse(order.Checkout.ShippingAddress);
                if (doc.RootElement.TryGetProperty("address", out var addrProp))
                    address = addrProp.GetString() ?? "";
            }
            catch { }
        }
        return new OwnerOrderDto(
            order.Id,
            order.OrderNumber,
            order.CustomerId,
            order.CustomerName,
            order.SellerId,
            order.SellerName,
            address,
            StatusName(order.Status),
            order.PaymentStatus,
            order.PaymentMethod,
            order.SubtotalMinor,
            order.TaxMinor,
            order.TotalMinor,
            order.Items.Where(i => !i.Cancelled).Sum(i => i.Quantity),
            order.PlacedAt,
            order.UpdatedAt,
            order.Items.OrderBy(i => i.Name).ThenBy(i => i.Sku).Select(ToItem).ToList());
    }

    private void EnsureCustomer()
    {
        if (!current.IsAuthenticated || !current.IsInRole(Roles.Customer) || current.UserId == Guid.Empty)
            throw DomainException.Forbidden("Sign in with a buyer account to view orders.");
    }

    private static OrderStatus ParseStatus(string status)
    {
        var normalized = status.Replace("_", "", StringComparison.Ordinal);
        if (Enum.TryParse(normalized, ignoreCase: true, out OrderStatus parsed) &&
            Enum.IsDefined(parsed))
            return parsed;
        throw DomainException.Validation("status",
            "Status must be placed, confirmed, packed, shipped, out_for_delivery, delivered, cancelled or returned.");
    }

    private static OrderSummaryDto ToSummary(Order order) => new(
        order.Id, order.OrderNumber, StatusName(order.Status), order.PaymentStatus,
        order.PaymentMethod, order.TotalMinor, order.Items.Count, order.PlacedAt,
        order.Items.OrderBy(i => i.Name).ThenBy(i => i.Sku).Select(ToItem).ToList());

    private static OrderDetailDto ToDetail(Order order) => new(
        order.Id, order.OrderNumber, StatusName(order.Status), order.PaymentStatus,
        order.PaymentMethod, order.DeliveryOption, order.Currency, order.SubtotalMinor,
        order.TaxMinor, order.TotalMinor, order.Items.Count, order.SellerName,
        order.Status is OrderStatus.Placed or OrderStatus.Confirmed,
        order.PlacedAt, order.UpdatedAt,
        order.Items.OrderBy(i => i.Name).ThenBy(i => i.Sku).Select(ToItem).ToList());

    private static OrderItemDto ToItem(OrderItem item) => new(
        item.Id, item.ProductId, item.Name, item.Sku, item.Quantity,
        item.UnitPriceMinor, item.LineNetMinor, item.Cancelled);

    private static string StatusName(OrderStatus status) => status switch
    {
        OrderStatus.Placed => "placed",
        OrderStatus.Confirmed => "confirmed",
        OrderStatus.Packed => "packed",
        OrderStatus.Shipped => "shipped",
        OrderStatus.OutForDelivery => "out_for_delivery",
        OrderStatus.Delivered => "delivered",
        OrderStatus.Cancelled => "cancelled",
        OrderStatus.Returned => "returned",
        _ => status.ToString().ToLowerInvariant()
    };
}
