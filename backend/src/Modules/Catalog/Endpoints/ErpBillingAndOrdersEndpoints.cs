using System.Data;
using System.Data.Common;
using System.Text.Json;
using BuildingBlocks.Audit;
using BuildingBlocks.Caching;
using BuildingBlocks.Errors;
using BuildingBlocks.Realtime;
using BuildingBlocks.Security;
using Catalog.Data;
using Catalog.Data.Entities;
using Catalog.Pricing;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;

namespace Catalog.Endpoints;

public sealed record ErpCustomerDto(
    Guid Id,
    Guid? UserId,
    string Name,
    string FirmName,
    string Phone,
    string Email,
    string Gstin,
    string CustomerType,
    string Address,
    string State,
    string Pincode,
    double CreditLimit,
    int LoyaltyPoints,
    DateTime CreatedAt);

public sealed record UpsertErpCustomerRequest(
    Guid? Id,
    string Name,
    string? FirmName,
    string? Phone,
    string? Email,
    string? Gstin,
    string? CustomerType,
    string? Address,
    string? State,
    string? Pincode,
    double? CreditLimit);

public sealed record CustomerPaymentLogDto(
    Guid Id,
    Guid? OrderId,
    string OrderNumber,
    string InvoiceNumber,
    Guid? CustomerId,
    string CustomerName,
    double Amount,
    double RemainingDue,
    string PaymentType,
    string PaymentMode,
    string ReferenceNo,
    string ReceiptNo,
    string CollectedByName,
    DateTime PaidAt,
    string Notes);

public sealed record ErpOrderItemDto(
    Guid Id,
    Guid ProductId,
    string Sku,
    string Name,
    string Brand,
    string HsnCode,
    int Quantity,
    double UnitPrice,
    double LineNet,
    double Tax,
    bool Cancelled,
    string StockStatus,
    string? Metal,
    string? Purity,
    double NetWeightGrams,
    double GrossWeightGrams,
    double WastagePercent,
    string? MakingChargeKind,
    double MakingChargeValue,
    double StoneValue,
    int DeliveredQuantity = 0);

public sealed record ErpCustomerOrderDto(
    Guid Id,
    string OrderNumber,
    Guid CustomerId,
    string CustomerName,
    string CustomerPhone,
    string OrderKind,
    string RateMode,
    double LockedRatePerGram,
    DateTime? RateLockedAt,
    double BilledRatePerGram,
    string Status,
    string PaymentStatus,
    double Subtotal,
    double Tax,
    double Total,
    double PaidAmount,
    double BalanceDue,
    double OldGoldDeduction,
    DateTime? DueSinceDate,
    int DueDays,
    DateTime? DueDate,
    DateTime? HoldExpiresAt,
    DateTime? BilledAt,
    string InvoiceNumber,
    bool AllItemsReceived,
    DateTime PlacedAt,
    JsonElement CustomSpec,
    IReadOnlyList<ErpOrderItemDto> Items,
    IReadOnlyList<CustomerPaymentLogDto> Payments,
    DateTime? ExpectedDeliveryDate = null,
    DateTime? RevisedDeliveryDate = null,
    string DeliveryStatus = "pending",
    int DeliveredQuantity = 0,
    int TotalQuantity = 0,
    string LinkedWorkshopOrderNumbers = "",
    string ErpOrderNumber = "");

public sealed record UpdateErpCustomerOrderRequest(
    string? RateMode,
    double? LockedRatePerGram,
    double? EstimatedTotal,
    DateTime? DueDate,
    DateTime? ExpectedDeliveryDate,
    DateTime? RevisedDeliveryDate,
    DateTime? HoldExpiresAt,
    bool ClearDueDate = false,
    bool ClearExpectedDeliveryDate = false,
    bool ClearRevisedDeliveryDate = false,
    string? Notes = null,
    JsonElement? CustomSpec = null,
    List<Guid>? AddProductIds = null,
    List<Guid>? RemoveProductIds = null);

public sealed record CreateCustomerOrderRequest(
    Guid? CustomerId,
    string? WalkInName,
    string? WalkInPhone,
    string? CustomerType,
    string? OrderKind,
    string? RateMode,
    double? LockedRatePerGram,
    List<Guid>? ReservedProductIds,
    JsonElement? CustomSpec,
    double? EstimatedTotal,
    double? TaxAmount,
    double? AdvanceAmount,
    string? PaymentMode,
    string? ReferenceNo,
    DateTime? DueDate,
    DateTime? ExpectedDeliveryDate,
    DateTime? RevisedDeliveryDate,
    DateTime? HoldExpiresAt,
    string? Notes);

public sealed record UpdateErpDeliveryItemRequest(Guid ItemId, int DeliveredQuantity);

public sealed record UpdateErpCustomerOrderDeliveryRequest(
    DateTime? ExpectedDeliveryDate,
    DateTime? RevisedDeliveryDate,
    List<UpdateErpDeliveryItemRequest>? Items);
public sealed record UpdateErpCustomerOrderStatusRequest(
    string? Status,
    DateTime? ExpectedDeliveryDate,
    DateTime? RevisedDeliveryDate);

public sealed record RecordCustomerPaymentRequest(
    double Amount,
    string? PaymentType,
    string? PaymentMode,
    string? ReferenceNo,
    string? Notes);

public sealed record SplitPaymentInput(
    string Mode,
    double Amount,
    string? ReferenceNo,
    string? Notes);

public sealed record BillingLineInput(
    Guid ProductId,
    double? OverrideRatePerGram,
    double? DiscountAmount);

public sealed record CompleteBillingRequest(
    string BillingMode,
    Guid? CustomerOrderId,
    Guid? CustomerId,
    string? CustomerName,
    string? CustomerPhone,
    string? CustomerGstin,
    List<BillingLineInput>? Items,
    List<SplitPaymentInput>? SplitPayments,
    double OldGoldDeduction,
    string? OldGoldNotes,
    double DiscountAmount,
    double TaxPercent,
    string? Notes);

public sealed record DetachOrderItemRequest(
    Guid OrderId,
    Guid ProductId,
    string? Reason);

public sealed record SalesReturnDto(
    Guid Id,
    string ReturnNumber,
    string InvoiceNumber,
    Guid? OrderId,
    Guid? ProductId,
    string Sku,
    string ItemName,
    Guid? CustomerId,
    string CustomerName,
    string Disposition,
    string RefundMode,
    double RefundAmount,
    string Reason,
    string ReturnedByName,
    DateTime ReturnedAt);

public sealed record CreateSalesReturnRequest(
    string? InvoiceNumber,
    Guid? OrderId,
    Guid? ProductId,
    string? Sku,
    string ItemName,
    Guid? CustomerId,
    string? CustomerName,
    string Disposition,
    string? RefundMode,
    double RefundAmount,
    string? Reason,
    string? RedesignKaarigarId);

public sealed record CustomInvoiceDto(
    Guid Id,
    string InvoiceNumber,
    string DocType,
    string SourceId,
    string CustomerOrPartyName,
    string PartyPhone,
    string PartyGstin,
    string PartyAddress,
    JsonElement Payload,
    double Total,
    double Paid,
    double Due,
    string CreatedByName,
    DateTime CreatedAt);

public sealed record CreateCustomInvoiceRequest(
    string? InvoiceNumber,
    string DocType,
    string? SourceId,
    string CustomerOrPartyName,
    string? PartyPhone,
    string? PartyGstin,
    string? PartyAddress,
    JsonElement? Payload,
    double Total,
    double Paid);

public sealed record ExcelImportRequest(
    List<JsonElement> Rows);

/// <summary>
/// Customer Orders/Reservations, ERP Customers, Billing POS & Split Settlement,
/// Immediate Item Restock on Line Detach, Sales Returns, Universal Invoices, 9 Reports & Excel Bulk Import.
/// </summary>
public static class ErpBillingAndOrdersEndpoints
{
    public static IEndpointRouteBuilder MapErpBillingAndOrdersEndpoints(this IEndpointRouteBuilder endpoints)
    {
        var owner = endpoints.MapGroup("/api/v1/owner").RequireAuthorization();

        // ─── Customers / B2B Retailers ───
        owner.MapGet("/erp-customers", async (
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "customers", "view", ct);
            return Results.Ok(await ReadErpCustomersAsync(db, tenant.TenantId, ct));
        });

        owner.MapPost("/erp-customers", UpsertErpCustomerAsync);

        owner.MapDelete("/erp-customers/{id:guid}", async (
            Guid id, CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            IRealtimeEventPublisher realtime, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "customers", "delete", ct);
            await ErpSchemaBootstrap.EnsureAsync(db, ct);
            var conn = db.Database.GetDbConnection();
            var close = conn.State != ConnectionState.Open;
            if (close) await conn.OpenAsync(ct);
            try
            {
                await using var cmd = conn.CreateCommand();
                cmd.CommandText = "DELETE FROM ordering.erp_customers WHERE id = @id AND tenant_id = @t";
                ErpSql.AddParam(cmd, "id", id);
                ErpSql.AddParam(cmd, "t", tenant.TenantId);
                var n = await cmd.ExecuteNonQueryAsync(ct);
                if (n == 0) return Results.NotFound();
                await realtime.PublishToSellerAsync(
                    tenant, current, RealtimeEventNames.ErpCustomerDeleted, new { id });
                return Results.NoContent();
            }
            finally
            {
                if (close) await conn.CloseAsync();
            }
        });

        // ─── Customer Orders & Reservations ───
        owner.MapGet("/customer-orders", async (
            string? kind, Guid? customerId,
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "orders", "view", ct);
            return Results.Ok(await ReadCustomerOrdersAsync(db, tenant.TenantId, kind, customerId, ct));
        });

        owner.MapPost("/customer-orders", CreateCustomerOrderAsync);
        owner.MapPatch(
            "/customer-orders/{id:guid}",
            UpdateErpCustomerOrderAsync);
        owner.MapPatch(
            "/customer-orders/{id:guid}/status",
            UpdateErpCustomerOrderStatusAsync);
        owner.MapPatch(
            "/customer-orders/{id:guid}/delivery",
            UpdateErpCustomerOrderDeliveryAsync);

        owner.MapGet("/customer-orders/{id:guid}/payments", async (
            Guid id, CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "orders", "view", ct);
            return Results.Ok(await ReadPaymentLogsAsync(db, tenant.TenantId, id, ct));
        });

        owner.MapPost("/customer-orders/{id:guid}/payments", RecordCustomerOrderPaymentAsync);

        var customer = endpoints.MapGroup("/api/v1/customer").RequireAuthorization(AuthPolicies.Customer);

        customer.MapGet("/my-erp-orders", async (
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            CancellationToken ct) =>
        {
            if (!current.IsAuthenticated)
                return Results.Unauthorized();
            await ErpSchemaBootstrap.EnsureAsync(db, ct);
            var customerIds = await ResolveCustomerEntityIdsAsync(db, tenant.TenantId, current.UserId, ct);
            var orders = await ReadCustomerOrdersAsync(db, tenant.TenantId, null, null, ct);
            var filtered = orders
                .Where(o => o.CustomerId == current.UserId || customerIds.Contains(o.CustomerId))
                .Select(ScrubForCustomer)
                .ToList();
            return Results.Ok(filtered);
        });

        customer.MapGet("/my-erp-orders/{id:guid}/payments", async (
            Guid id, CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            CancellationToken ct) =>
        {
            if (!current.IsAuthenticated)
                return Results.Unauthorized();
            await ErpSchemaBootstrap.EnsureAsync(db, ct);
            var customerIds = await ResolveCustomerEntityIdsAsync(db, tenant.TenantId, current.UserId, ct);
            var orders = await ReadCustomerOrdersAsync(db, tenant.TenantId, null, null, ct);
            var owned = orders.FirstOrDefault(
                o => o.Id == id && (o.CustomerId == current.UserId || customerIds.Contains(o.CustomerId)));
            if (owned is null) return Results.NotFound();
            return Results.Ok(await ReadPaymentLogsAsync(db, tenant.TenantId, id, ct));
        });

        customer.MapGet("/my-payments", async (
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            CancellationToken ct) =>
        {
            if (!current.IsAuthenticated)
                return Results.Unauthorized();
            await ErpSchemaBootstrap.EnsureAsync(db, ct);
            var customerIds = await ResolveCustomerEntityIdsAsync(db, tenant.TenantId, current.UserId, ct);
            var orders = await ReadCustomerOrdersAsync(db, tenant.TenantId, null, null, ct);
            var ownedOrderIds = orders
                .Where(o => o.CustomerId == current.UserId || customerIds.Contains(o.CustomerId))
                .Select(o => o.Id)
                .ToHashSet();
            var logs = await ReadPaymentLogsAsync(db, tenant.TenantId, null, ct);
            var mine = logs
                .Where(l =>
                    (l.OrderId.HasValue && ownedOrderIds.Contains(l.OrderId.Value)) ||
                    (l.CustomerId.HasValue && (l.CustomerId.Value == current.UserId || customerIds.Contains(l.CustomerId.Value))))
                .ToList();
            return Results.Ok(mine);
        });

        // ─── Customer Custom Orders ───
        customer.MapPost("/custom-orders", CreateCustomOrderAsync);
        customer.MapGet("/my-custom-orders", async (
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            CancellationToken ct) =>
        {
            if (!current.IsAuthenticated)
                return Results.Unauthorized();
            return Results.Ok(await ReadMyCustomOrdersAsync(db, tenant.TenantId, current.UserId, ct));
        });

        owner.MapGet("/custom-orders", async (
            string? status, Guid? customerId,
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "custom_orders", "view", ct);
            return Results.Ok(await ReadCustomOrdersAsync(db, tenant.TenantId, status, customerId, ct));
        });

        owner.MapPatch(
            "/custom-orders/{id:guid}/status",
            UpdateCustomOrderStatusAsync);

        // ─── Near-Due & Overdue Delivery Alerts (Kaarigar + Customer) ───
        owner.MapGet("/erp/delivery-alerts", async (
            int? lookaheadDays,
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "orders", "view", ct);
            var alerts = await ReadDeliveryDueAlertsAsync(db, tenant.TenantId, lookaheadDays ?? 2, ct);
            return Results.Ok(alerts);
        });

        owner.MapPost("/erp/delivery-alerts/check", async (
            int? lookaheadDays,
            bool? broadcast,
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            IRealtimeEventPublisher realtime, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "orders", "view", ct);
            var alerts = await ReadDeliveryDueAlertsAsync(db, tenant.TenantId, lookaheadDays ?? 2, ct);
            if ((broadcast ?? true) && alerts.Count > 0)
            {
                await realtime.PublishToTenantOwnersAsync(
                    tenant,
                    RealtimeEventNames.ErpDeliveryDueAlert,
                    new { alerts, count = alerts.Count });
            }
            return Results.Ok(alerts);
        });

        // ─── Main Billing Management ───
        owner.MapGet("/billing/eligible-orders", async (
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "billing", "view", ct);
            var orders = await ReadCustomerOrdersAsync(db, tenant.TenantId, null, null, ct);
            var eligible = orders
                .Where(o => o.AllItemsReceived &&
                            o.Status != "cancelled" &&
                            o.Status != "returned" &&
                            o.BilledAt is null)
                .ToList();
            return Results.Ok(eligible);
        });

        owner.MapPost("/billing/detach-item", DetachReservedItemAsync);
        owner.MapPost("/billing/complete", CompleteBillingAsync);

        owner.MapGet("/billing/history", async (
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "billing", "view", ct);
            return Results.Ok(await ReadCustomInvoicesAsync(db, tenant.TenantId, "billing", ct));
        });

        // ─── Sales Returns & Credit Notes ───
        owner.MapGet("/billing/returns", async (
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "returns", "view", ct);
            return Results.Ok(await ReadSalesReturnsAsync(db, tenant.TenantId, ct));
        });

        owner.MapPost("/billing/returns", CreateSalesReturnAsync);

        // ─── Universal Invoices ───
        owner.MapGet("/invoices", async (
            string? docType, CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "invoices", "view", ct);
            return Results.Ok(await ReadCustomInvoicesAsync(db, tenant.TenantId, docType, ct));
        });

        owner.MapPost("/invoices", CreateCustomInvoiceAsync);

        // ─── Extended Owner Stock Inventory List ───
        owner.MapGet("/stock", async (
            string? statusFilter, string? batchNumber,
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "products", "view", ct);
            await ErpSchemaBootstrap.EnsureAsync(db, ct);
            var list = new List<object>();
            var conn = db.Database.GetDbConnection();
            var close = conn.State != ConnectionState.Open;
            if (close) await conn.OpenAsync(ct);
            try
            {
                await using var cmd = conn.CreateCommand();
                cmd.CommandText = """
                    SELECT p.id, p.sku, p.name, p.metal, p.purity,
                           COALESCE(p.item_name,''), COALESCE(p.design_name,''), COALESCE(b.name,''),
                           COALESCE(c.name,''), COALESCE(p.floor_name,''),
                           COALESCE(p.stock_status,'available'), p.reserved_for_customer_id,
                           COALESCE(ec.name,''), COALESCE(p.batch_number,''), COALESCE(p.created_by_name,''),
                           COALESCE(p.gross_weight_mg,0)/1000.0, COALESCE(p.tare_weight1_mg,0)/1000.0,
                           COALESCE(p.tare_weight2_mg,0)/1000.0, COALESCE(p.stone_count,0),
                           COALESCE(p.stone_weight_mg,0)/1000.0, COALESCE(p.stone_value_minor,0)/100.0,
                           COALESCE(p.net_weight_mg,0)/1000.0, COALESCE(p.wastage_percent,0),
                           COALESCE(p.making_charge_kind,''), COALESCE(p.making_charge_value,0)/100.0,
                           p.price_minor/100.0, p.mrp_minor/100.0, p.hsn_code,
                           COALESCE(p.huid,''), COALESCE(p.source_order_kind,'normal'),
                           COALESCE(p.kaarigar_name,''), COALESCE(sl.on_hand,0), p.created_at,
                           p.status, p.xmin::text::bigint,
                           img.media_id
                    FROM catalog.products p
                    LEFT JOIN catalog.brands b ON b.id = p.brand_id
                    LEFT JOIN catalog.categories c ON c.id = p.category_id
                    LEFT JOIN catalog.stock_levels sl ON sl.product_id = p.id
                    LEFT JOIN ordering.erp_customers ec ON ec.id = p.reserved_for_customer_id
                    LEFT JOIN (
                        SELECT DISTINCT ON (product_id) product_id, media_id
                        FROM catalog.product_images
                        ORDER BY product_id, position
                    ) img ON img.product_id = p.id
                    WHERE p.tenant_id = @t AND p.deleted_at IS NULL
                      AND (@sf = '' OR lower(COALESCE(p.stock_status,'available')) = lower(@sf))
                      AND (@bn = '' OR lower(COALESCE(p.batch_number,'')) = lower(@bn))
                    ORDER BY p.created_at DESC
                    """;
                ErpSql.AddParam(cmd, "t", tenant.TenantId);
                ErpSql.AddParam(cmd, "sf", (statusFilter ?? "").Trim());
                ErpSql.AddParam(cmd, "bn", (batchNumber ?? "").Trim());
                await using var r = await cmd.ExecuteReaderAsync(ct);
                while (await r.ReadAsync(ct))
                {
                    list.Add(new
                    {
                        id = ErpSql.G(r, 0),
                        sku = ErpSql.S(r, 1),
                        name = ErpSql.S(r, 2),
                        metal = ErpSql.S(r, 3),
                        purity = ErpSql.S(r, 4),
                        itemName = ErpSql.S(r, 5),
                        designName = ErpSql.S(r, 6),
                        brandName = ErpSql.S(r, 7),
                        categoryName = ErpSql.S(r, 8),
                        floorName = ErpSql.S(r, 9),
                        stockStatus = ErpSql.S(r, 10),
                        reservedForCustomerId = ErpSql.GN(r, 11),
                        reservedForCustomerName = ErpSql.S(r, 12),
                        batchNumber = ErpSql.S(r, 13),
                        createdByName = ErpSql.S(r, 14),
                        grossWeightGrams = ErpSql.D(r, 15),
                        tare1Grams = ErpSql.D(r, 16),
                        tare2Grams = ErpSql.D(r, 17),
                        stoneCount = ErpSql.I(r, 18),
                        stoneWeightGrams = ErpSql.D(r, 19),
                        stoneValue = ErpSql.D(r, 20),
                        netWeightGrams = ErpSql.D(r, 21),
                        wastagePercent = ErpSql.D(r, 22),
                        makingChargeKind = ErpSql.S(r, 23),
                        makingChargeValue = ErpSql.D(r, 24),
                        price = ErpSql.D(r, 25),
                        mrp = ErpSql.D(r, 26),
                        hsnCode = ErpSql.S(r, 27),
                        huid = ErpSql.S(r, 28),
                        sourceOrderKind = ErpSql.S(r, 29),
                        kaarigarName = ErpSql.S(r, 30),
                        onHand = ErpSql.I(r, 31),
                        createdAt = ErpSql.DT(r, 32),
                        isPublished = string.Equals(
                            ErpSql.S(r, 33), "active", StringComparison.OrdinalIgnoreCase),
                        version = Convert.ToInt64(r.GetValue(34)),
                        imageMediaId = ErpSql.GN(r, 35)
                    });
                }
            }
            finally
            {
                if (close) await conn.CloseAsync();
            }
            return Results.Ok(list);
        });

        // ─── 9 ERP Reports ───
        owner.MapGet("/reports/{key}", GetErpReportAsync);

        // ─── Universal Excel Bulk Import ───
        owner.MapPost("/import/{entity}", ImportExcelRowsAsync);

        return endpoints;
    }

    private static async Task<IResult> UpsertErpCustomerAsync(
        UpsertErpCustomerRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "customers", "create", ct);
        if (string.IsNullOrWhiteSpace(req.Name))
            throw DomainException.Validation("name", "Customer / Retailer name is required.");

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var phone = (req.Phone ?? "").Trim();
            var custType = string.IsNullOrWhiteSpace(req.CustomerType) ? "Retail Customer" : req.CustomerType.Trim();
            Guid? userId = string.IsNullOrWhiteSpace(phone)
                ? null
                : await ErpSql.EnsureIdentityUserAsync(conn, tenant.TenantId, req.Name, phone, req.Email, Roles.Customer, ct);

            var id = req.Id is { } eid && eid != Guid.Empty ? eid : Guid.CreateVersion7();
            var clMinor = (long)Math.Round(Math.Max(0, req.CreditLimit ?? 0) * 100.0);

            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                INSERT INTO ordering.erp_customers (
                    id, tenant_id, user_id, name, firm_name, phone, email, gstin,
                    customer_type, address, state, pincode, credit_limit_minor, created_at
                ) VALUES (
                    @id, @t, @u, @n, @fn, @ph, @em, @gst, @ct, @ad, @st, @pin, @cl, now()
                )
                ON CONFLICT (id) DO UPDATE SET
                    user_id = EXCLUDED.user_id,
                    name = EXCLUDED.name,
                    firm_name = EXCLUDED.firm_name,
                    phone = EXCLUDED.phone,
                    email = EXCLUDED.email,
                    gstin = EXCLUDED.gstin,
                    customer_type = EXCLUDED.customer_type,
                    address = EXCLUDED.address,
                    state = EXCLUDED.state,
                    pincode = EXCLUDED.pincode,
                    credit_limit_minor = EXCLUDED.credit_limit_minor
                RETURNING loyalty_points, created_at;
                """;
            ErpSql.AddParam(cmd, "id", id);
            ErpSql.AddParam(cmd, "t", tenant.TenantId);
            ErpSql.AddParam(cmd, "u", userId);
            ErpSql.AddParam(cmd, "n", req.Name.Trim());
            ErpSql.AddParam(cmd, "fn", (req.FirmName ?? "").Trim());
            ErpSql.AddParam(cmd, "ph", phone);
            ErpSql.AddParam(cmd, "em", (req.Email ?? "").Trim());
            ErpSql.AddParam(cmd, "gst", (req.Gstin ?? "").Trim().ToUpperInvariant());
            ErpSql.AddParam(cmd, "ct", custType);
            ErpSql.AddParam(cmd, "ad", (req.Address ?? "").Trim());
            ErpSql.AddParam(cmd, "st", (req.State ?? "").Trim());
            ErpSql.AddParam(cmd, "pin", (req.Pincode ?? "").Trim());
            ErpSql.AddParam(cmd, "cl", clMinor);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            await r.ReadAsync(ct);
            var customer = new ErpCustomerDto(
                id, userId, req.Name.Trim(), (req.FirmName ?? "").Trim(), phone,
                (req.Email ?? "").Trim(), (req.Gstin ?? "").Trim().ToUpperInvariant(),
                custType, (req.Address ?? "").Trim(),
                (req.State ?? "").Trim(), (req.Pincode ?? "").Trim(),
                clMinor / 100.0, ErpSql.I(r, 0), ErpSql.DT(r, 1));
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.ErpCustomerUpserted,
                new { customer });
            return Results.Ok(customer);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> CreateCustomerOrderAsync(
        CreateCustomerOrderRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IRealtimeEventPublisher realtime,
        ITaggedCache cache,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "orders", "create", ct);
        var hasCustomerId = req.CustomerId is { } providedCid && providedCid != Guid.Empty;
        if (!hasCustomerId && string.IsNullOrWhiteSpace(req.WalkInName))
            throw DomainException.Validation("customerId", "Select a saved customer or enter a Walk-In customer name.");

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var staffName = await ErpSql.ResolveUserNameAsync(db, current.UserId, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var sellerId = await ResolveDefaultSellerIdAsync(conn, tenant.TenantId, ct);
            Guid resolvedCustomerId = req.CustomerId ?? Guid.Empty;
            string custName = "", custGstin = "";
            Guid? custUserId = null;

            if (hasCustomerId)
            {
                await using var cCmd = conn.CreateCommand();
                cCmd.CommandText = "SELECT name, COALESCE(gstin,''), user_id FROM ordering.erp_customers WHERE id = @id LIMIT 1";
                ErpSql.AddParam(cCmd, "id", resolvedCustomerId);
                await using var cr = await cCmd.ExecuteReaderAsync(ct);
                if (!await cr.ReadAsync(ct))
                    throw DomainException.Validation("customerId", "Customer record not found.");
                custName = ErpSql.S(cr, 0);
                custGstin = ErpSql.S(cr, 1);
                custUserId = cr.IsDBNull(2) ? null : ErpSql.G(cr, 2);
            }
            else
            {
                custName = req.WalkInName!.Trim();
                var walkPhone = (req.WalkInPhone ?? "").Trim();
                var custType = string.IsNullOrWhiteSpace(req.CustomerType) ? "Retail Customer" : req.CustomerType.Trim();

                if (!string.IsNullOrWhiteSpace(walkPhone))
                {
                    var walkDigits = new string(walkPhone.Where(char.IsDigit).ToArray());
                    var walkLast10 = walkDigits.Length > 10 ? walkDigits[^10..] : walkDigits;
                    await using var findCmd = conn.CreateCommand();
                    findCmd.CommandText = """
                        SELECT id, name, COALESCE(gstin,''), user_id
                        FROM ordering.erp_customers
                        WHERE tenant_id = @t
                          AND (phone = @ph OR (length(@l10) >= 8 AND RIGHT(regexp_replace(COALESCE(phone, ''), '[^0-9]', '', 'g'), 10) = @l10))
                        LIMIT 1
                        """;
                    ErpSql.AddParam(findCmd, "t", tenant.TenantId);
                    ErpSql.AddParam(findCmd, "ph", walkPhone);
                    ErpSql.AddParam(findCmd, "l10", walkLast10);
                    await using var fr = await findCmd.ExecuteReaderAsync(ct);
                    if (await fr.ReadAsync(ct))
                    {
                        resolvedCustomerId = ErpSql.G(fr, 0);
                        custName = ErpSql.S(fr, 1);
                        custGstin = ErpSql.S(fr, 2);
                        custUserId = fr.IsDBNull(3) ? null : ErpSql.G(fr, 3);
                    }
                }

                if (resolvedCustomerId == Guid.Empty)
                {
                    resolvedCustomerId = Guid.CreateVersion7();
                    Guid? uId = string.IsNullOrWhiteSpace(walkPhone)
                        ? null
                        : await ErpSql.EnsureIdentityUserAsync(conn, tenant.TenantId, custName, walkPhone, null, Roles.Customer, ct);
                    custUserId = uId;

                    await using var insCust = conn.CreateCommand();
                    insCust.CommandText = """
                        INSERT INTO ordering.erp_customers (
                            id, tenant_id, user_id, name, firm_name, phone, email, gstin,
                            customer_type, address, state, pincode, credit_limit_minor, created_at
                        ) VALUES (
                            @id, @t, @u, @n, '', @ph, '', '', @ct, '', '', '', 0, now()
                        );
                        """;
                    ErpSql.AddParam(insCust, "id", resolvedCustomerId);
                    ErpSql.AddParam(insCust, "t", tenant.TenantId);
                    ErpSql.AddParam(insCust, "u", uId);
                    ErpSql.AddParam(insCust, "n", custName);
                    ErpSql.AddParam(insCust, "ph", walkPhone);
                    ErpSql.AddParam(insCust, "ct", custType);
                    await insCust.ExecuteNonQueryAsync(ct);
                }
            }
            var orderKind = (req.OrderKind ?? "reservation").Trim().ToLowerInvariant() == "custom_order"
                ? "custom_order"
                : "reservation";
            var rateMode = (req.RateMode ?? "fixed_rate").Trim().ToLowerInvariant() == "custom_rate"
                ? "custom_rate"
                : "fixed_rate";

            var reservedIds = (req.ReservedProductIds ?? new List<Guid>()).Where(g => g != Guid.Empty).Distinct().ToList();
            long subtotalMinor = 0;
            var productRows = new List<(Guid id, string sku, string name, string brand, string hsn, long priceMinor)>();

            foreach (var pid in reservedIds)
            {
                await using var pCmd = conn.CreateCommand();
                pCmd.CommandText = """
                    SELECT p.id, p.sku, p.name, COALESCE(b.name, ''), p.hsn_code, p.price_minor
                    FROM catalog.products p
                    LEFT JOIN catalog.brands b ON b.id = p.brand_id
                    WHERE p.id = @pid AND p.deleted_at IS NULL
                    """;
                ErpSql.AddParam(pCmd, "pid", pid);
                await using var pr = await pCmd.ExecuteReaderAsync(ct);
                if (await pr.ReadAsync(ct))
                {
                    var prMinor = ErpSql.L(pr, 5);
                    subtotalMinor += prMinor;
                    productRows.Add((ErpSql.G(pr, 0), ErpSql.S(pr, 1), ErpSql.S(pr, 2), ErpSql.S(pr, 3), ErpSql.S(pr, 4), prMinor));
                }
            }

            if (subtotalMinor == 0 && (req.EstimatedTotal ?? 0) > 0)
            {
                subtotalMinor = (long)Math.Round(req.EstimatedTotal!.Value * 100.0);
            }

            var taxMinor = (long)Math.Round(Math.Max(0, req.TaxAmount ?? (subtotalMinor / 100.0 * 0.03)) * 100.0);
            var cgstMinor = taxMinor / 2;
            var sgstMinor = taxMinor - cgstMinor;
            var totalMinor = subtotalMinor + taxMinor;

            var advMinor = (long)Math.Round(Math.Max(0, req.AdvanceAmount ?? 0) * 100.0);
            if (advMinor > totalMinor && totalMinor > 0) advMinor = totalMinor;
            var dueMinor = Math.Max(0, totalMinor - advMinor);

            var payStatus = dueMinor == 0 && totalMinor > 0 ? "paid" : (advMinor > 0 ? "on_credit" : "pending");
            var lockedRateMinor = rateMode == "fixed_rate"
                ? (long)Math.Round(Math.Max(0, req.LockedRatePerGram ?? 0) * 100.0)
                : 0L;

            var checkoutId = Guid.CreateVersion7();
            var orderId = Guid.CreateVersion7();
            var now = DateTime.UtcNow;
            var numCfg = await OrderNumberGenerator.ReadConfigAsync(db, tenant.TenantId, ct);
            var orderNumber = await OrderNumberGenerator.NextCustomerOrderNumberAsync(db, tenant.TenantId, now, numCfg, ct);
            var erpOrderNumber = await OrderNumberGenerator.NextErpOrderNumberAsync(db, tenant.TenantId, now, numCfg, ct);

            await using (var chk = conn.CreateCommand())
            {
                chk.CommandText = """
                    INSERT INTO ordering.checkouts (
                        id, tenant_id, customer_id, currency, shipping_address, billing_address,
                        buyer_gstin, coupon_discount_minor, grand_total_minor, delivery_option,
                        gift_wrap, payment_method, payment_status, placed_at
                    ) VALUES (
                        @id, @t, @cu, 'INR', '{}'::jsonb, '{}'::jsonb,
                        NULLIF(@gst,''), 0, @gt, 'standard',
                        false, @pm, @ps, @now
                    );
                    """;
                ErpSql.AddParam(chk, "id", checkoutId);
                ErpSql.AddParam(chk, "t", tenant.TenantId);
                ErpSql.AddParam(chk, "cu", custUserId);
                ErpSql.AddParam(chk, "gst", custGstin);
                ErpSql.AddParam(chk, "gt", totalMinor);
                ErpSql.AddParam(chk, "pm", (req.PaymentMode ?? "UPI").ToUpperInvariant());
                ErpSql.AddParam(chk, "ps", payStatus);
                ErpSql.AddParam(chk, "now", now);
                await chk.ExecuteNonQueryAsync(ct);
            }

            var specJson = req.CustomSpec is { ValueKind: JsonValueKind.Object } cs ? cs.GetRawText() : "{}";
            var isCustomPendingWorkshop = orderKind == "custom_order" && productRows.Count == 0;

            await using (var ord = conn.CreateCommand())
            {
                ord.CommandText = """
                    INSERT INTO ordering.orders (
                        id, order_number, tenant_id, checkout_id, customer_id, seller_id,
                        customer_name, seller_name, status, payment_status, payment_method,
                        delivery_option, currency, subtotal_minor, coupon_discount_minor,
                        taxable_minor, cgst_minor, sgst_minor, igst_minor, tax_minor,
                        shipping_minor, round_off_minor, total_minor, placed_at, updated_at,
                        order_kind, rate_mode, locked_rate_per_gram_minor, rate_locked_at,
                        paid_amount_minor, balance_due_minor, due_since_date, hold_expires_at,
                        due_date, expected_delivery_date, revised_delivery_date,
                        custom_spec, all_items_received, erp_order_number
                    ) VALUES (
                        @id, @on, @t, @chk, @cu, @sel,
                        @cn, 'Storefront Jewels', 0, @ps, @pm,
                        'standard', 'INR', @sub, 0,
                        @sub, @cg, @sg, 0, @tax,
                        0, 0, @tot, @now, @now,
                        @okind, @rmode, @lrate, @rlat,
                        @paid, @due, @dsd, @hexp,
                        @ddate, @expectedDelivery, @revisedDelivery,
                        CAST(@spec AS jsonb), @allrec, @erp
                    );
                    """;
                ErpSql.AddParam(ord, "id", orderId);
                ErpSql.AddParam(ord, "on", orderNumber);
                ErpSql.AddParam(ord, "t", tenant.TenantId);
                ErpSql.AddParam(ord, "chk", checkoutId);
                ErpSql.AddParam(ord, "cu", resolvedCustomerId);
                ErpSql.AddParam(ord, "sel", sellerId);
                ErpSql.AddParam(ord, "cn", custName);
                ErpSql.AddParam(ord, "ps", payStatus);
                ErpSql.AddParam(ord, "pm", (req.PaymentMode ?? "UPI").ToUpperInvariant());
                ErpSql.AddParam(ord, "sub", subtotalMinor);
                ErpSql.AddParam(ord, "cg", cgstMinor);
                ErpSql.AddParam(ord, "sg", sgstMinor);
                ErpSql.AddParam(ord, "tax", taxMinor);
                ErpSql.AddParam(ord, "tot", totalMinor);
                ErpSql.AddParam(ord, "now", now);
                ErpSql.AddParam(ord, "okind", orderKind);
                ErpSql.AddParam(ord, "rmode", rateMode);
                ErpSql.AddParam(ord, "lrate", lockedRateMinor);
                ErpSql.AddParam(ord, "rlat", rateMode == "fixed_rate" ? now : (DateTime?)null);
                ErpSql.AddParam(ord, "paid", advMinor);
                ErpSql.AddParam(ord, "due", dueMinor);
                ErpSql.AddParam(ord, "dsd", dueMinor > 0 ? now : (DateTime?)null);
                ErpSql.AddParam(ord, "hexp", req.HoldExpiresAt);
                ErpSql.AddParam(ord, "ddate", req.DueDate);
                ErpSql.AddParam(ord, "expectedDelivery", req.ExpectedDeliveryDate);
                ErpSql.AddParam(ord, "revisedDelivery", req.RevisedDeliveryDate);
                ErpSql.AddParam(ord, "spec", specJson);
                ErpSql.AddParam(ord, "allrec", !isCustomPendingWorkshop);
                ErpSql.AddParam(ord, "erp", erpOrderNumber);
                await ord.ExecuteNonQueryAsync(ct);
            }

            foreach (var p in productRows)
            {
                await using var oi = conn.CreateCommand();
                oi.CommandText = """
                    INSERT INTO ordering.order_items (
                        id, order_id, product_id, sku, name, brand, hsn_code,
                        quantity, unit_price_minor, line_net_minor, discount_minor,
                        tax_rate_bps, tax_minor, cancelled
                    ) VALUES (
                        @id, @oid, @pid, @sku, @n, @b, @hsn, 1, @up, @up, 0, 300, @tx, false
                    );
                    """;
                ErpSql.AddParam(oi, "id", Guid.CreateVersion7());
                ErpSql.AddParam(oi, "oid", orderId);
                ErpSql.AddParam(oi, "pid", p.id);
                ErpSql.AddParam(oi, "sku", p.sku);
                ErpSql.AddParam(oi, "n", p.name);
                ErpSql.AddParam(oi, "b", p.brand);
                ErpSql.AddParam(oi, "hsn", string.IsNullOrWhiteSpace(p.hsn) ? "7113" : p.hsn);
                ErpSql.AddParam(oi, "up", p.priceMinor);
                ErpSql.AddParam(oi, "tx", (long)Math.Round(p.priceMinor * 0.03));
                await oi.ExecuteNonQueryAsync(ct);

                // Reserve stock item cleanly (hidden from public storefront!)
                await using var resCmd = conn.CreateCommand();
                resCmd.CommandText = """
                    UPDATE catalog.products
                    SET stock_status = 'reserved',
                        reserved_for_customer_id = @cid,
                        reserved_order_id = @oid
                    WHERE id = @pid;
                    """;
                ErpSql.AddParam(resCmd, "cid", resolvedCustomerId);
                ErpSql.AddParam(resCmd, "oid", orderId);
                ErpSql.AddParam(resCmd, "pid", p.id);
                await resCmd.ExecuteNonQueryAsync(ct);
            }
            HiddenProductStatusCache.Invalidate(tenant.TenantId);
            await cache.InvalidateTagsAsync(CatalogCacheTags.ForTenant(tenant.TenantId));

            if (advMinor > 0)
            {
                await InsertPaymentLogAsync(
                    conn, tenant.TenantId, orderId, orderNumber, "", resolvedCustomerId, custName,
                    advMinor, dueMinor, "booking_advance", req.PaymentMode ?? "upi",
                    req.ReferenceNo ?? "", current.UserId, staffName, req.Notes ?? "Order booking advance", ct);
            }

            var created = (await ReadCustomerOrdersAsync(db, tenant.TenantId, null, null, ct)).First(o => o.Id == orderId);
            await realtime.PublishToTenantOwnersAsync(
                tenant, RealtimeEventNames.ErpCustomerOrderCreated,
                new { order = created });
            await ErpSql.PublishToCustomerUsersAsync(
                realtime,
                conn,
                tenant.TenantId,
                resolvedCustomerId,
                RealtimeEventNames.ErpCustomerOrderCreated,
                new { order = ScrubForCustomer(created) },
                req.WalkInPhone,
                ct);
            foreach (var productId in productRows.Select(product => product.id))
            {
                await realtime.PublishAsync(
                    tenant.TenantId,
                    RealtimeEventNames.StockChanged,
                    new { productId, availableStock = 0, stockStatus = "reserved" },
                    ct: CancellationToken.None);
            }
            return Results.Ok(created);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> UpdateErpCustomerOrderAsync(
        Guid id,
        UpdateErpCustomerOrderRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IRealtimeEventPublisher realtime,
        ITaggedCache cache,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "orders", "edit", ct);
        await ErpSchemaBootstrap.EnsureAsync(db, ct);

        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            Guid customerId = Guid.Empty;
            string currentRateMode = "fixed_rate";
            long currentLockedRateMinor = 0;
            long currentPaidMinor = 0;
            long currentOldGoldMinor = 0;
            DateTime? currentDueDate = null;
            DateTime? currentExpected = null;
            DateTime? currentRevised = null;
            DateTime? currentHold = null;
            DateTime? billedAt = null;
            string currentSpecJson = "{}";

            await using (var snap = conn.CreateCommand())
            {
                snap.CommandText = """
                    SELECT customer_id, COALESCE(rate_mode, 'fixed_rate'), COALESCE(locked_rate_per_gram_minor, 0),
                           COALESCE(paid_amount_minor, 0), COALESCE(old_gold_deduction_minor, 0),
                           due_date, expected_delivery_date, revised_delivery_date, hold_expires_at,
                           billed_at, COALESCE(custom_spec::text, '{}')
                    FROM ordering.orders
                    WHERE id = @id AND tenant_id = @t
                    LIMIT 1
                    """;
                ErpSql.AddParam(snap, "id", id);
                ErpSql.AddParam(snap, "t", tenant.TenantId);
                await using var r = await snap.ExecuteReaderAsync(ct);
                if (!await r.ReadAsync(ct)) return Results.NotFound();
                customerId = ErpSql.G(r, 0);
                currentRateMode = ErpSql.S(r, 1);
                currentLockedRateMinor = ErpSql.L(r, 2);
                currentPaidMinor = ErpSql.L(r, 3);
                currentOldGoldMinor = ErpSql.L(r, 4);
                currentDueDate = ErpSql.DTN(r, 5);
                currentExpected = ErpSql.DTN(r, 6);
                currentRevised = ErpSql.DTN(r, 7);
                currentHold = ErpSql.DTN(r, 8);
                billedAt = ErpSql.DTN(r, 9);
                currentSpecJson = ErpSql.S(r, 10);
            }

            if (billedAt.HasValue)
                throw DomainException.Conflict("This order is already billed and cannot be modified.", "order_already_billed");

            var nextRateMode = string.IsNullOrWhiteSpace(req.RateMode)
                ? currentRateMode
                : req.RateMode.Trim().ToLowerInvariant();
            if (nextRateMode is not ("fixed_rate" or "custom_rate"))
                nextRateMode = currentRateMode;

            var nextLockedRateMinor = req.LockedRatePerGram.HasValue
                ? (nextRateMode == "fixed_rate" ? (long)Math.Round(Math.Max(0, req.LockedRatePerGram.Value) * 100.0) : 0L)
                : currentLockedRateMinor;
            var nextDue = req.ClearDueDate ? null : (req.DueDate?.ToUniversalTime() ?? currentDueDate);
            var nextExpected = req.ClearExpectedDeliveryDate ? null : (req.ExpectedDeliveryDate?.ToUniversalTime() ?? currentExpected);
            var nextRevised = req.ClearRevisedDeliveryDate ? null : (req.RevisedDeliveryDate?.ToUniversalTime() ?? currentRevised);
            var nextHold = req.HoldExpiresAt?.ToUniversalTime() ?? currentHold;

            var nextSpecJson = currentSpecJson;
            if (req.CustomSpec is { ValueKind: JsonValueKind.Object } specEl)
            {
                nextSpecJson = specEl.GetRawText();
            }
            else if (req.Notes is not null)
            {
                using var doc = JsonDocument.Parse(string.IsNullOrWhiteSpace(currentSpecJson) ? "{}" : currentSpecJson);
                var dict = new Dictionary<string, object?>();
                foreach (var prop in doc.RootElement.EnumerateObject())
                    dict[prop.Name] = JsonSerializer.Deserialize<object?>(prop.Value.GetRawText());
                dict["notes"] = req.Notes.Trim();
                nextSpecJson = JsonSerializer.Serialize(dict);
            }

            var stockEvents = new List<(Guid productId, int availableStock, string stockStatus)>();
            await using var tx = await conn.BeginTransactionAsync(ct);

            foreach (var removePid in (req.RemoveProductIds ?? []).Distinct())
            {
                await using var cancelLine = conn.CreateCommand();
                cancelLine.Transaction = tx;
                cancelLine.CommandText = """
                    UPDATE ordering.order_items
                    SET cancelled = true
                    WHERE order_id = @oid AND product_id = @pid AND NOT cancelled
                    """;
                ErpSql.AddParam(cancelLine, "oid", id);
                ErpSql.AddParam(cancelLine, "pid", removePid);
                var changed = await cancelLine.ExecuteNonQueryAsync(ct);
                if (changed > 0)
                {
                    await using var restock = conn.CreateCommand();
                    restock.Transaction = tx;
                    restock.CommandText = """
                        UPDATE catalog.products
                        SET stock_status = 'available',
                            reserved_for_customer_id = NULL,
                            reserved_order_id = NULL,
                            updated_at = now()
                        WHERE id = @pid AND tenant_id = @t AND reserved_order_id = @oid
                        """;
                    ErpSql.AddParam(restock, "pid", removePid);
                    ErpSql.AddParam(restock, "t", tenant.TenantId);
                    ErpSql.AddParam(restock, "oid", id);
                    await restock.ExecuteNonQueryAsync(ct);
                    stockEvents.Add((removePid, 1, "available"));
                }
            }

            foreach (var addPid in (req.AddProductIds ?? []).Distinct())
            {
                string sku = "", name = "", brand = "", hsn = "";
                long priceMinor = 0;
                await using (var pCmd = conn.CreateCommand())
                {
                    pCmd.Transaction = tx;
                    pCmd.CommandText = """
                        SELECT sku, name, COALESCE(brand,''), COALESCE(hsn_code,''), COALESCE(price_minor,0),
                               COALESCE(stock_status,'available')
                        FROM catalog.products
                        WHERE id = @pid AND tenant_id = @t
                        LIMIT 1
                        """;
                    ErpSql.AddParam(pCmd, "pid", addPid);
                    ErpSql.AddParam(pCmd, "t", tenant.TenantId);
                    await using var pr = await pCmd.ExecuteReaderAsync(ct);
                    if (!await pr.ReadAsync(ct)) continue;
                    sku = ErpSql.S(pr, 0);
                    name = ErpSql.S(pr, 1);
                    brand = ErpSql.S(pr, 2);
                    hsn = ErpSql.S(pr, 3);
                    priceMinor = ErpSql.L(pr, 4);
                    var ss = ErpSql.S(pr, 5);
                    if (!string.Equals(ss, "available", StringComparison.OrdinalIgnoreCase)) continue;
                }

                await using (var resCmd = conn.CreateCommand())
                {
                    resCmd.Transaction = tx;
                    resCmd.CommandText = """
                        UPDATE catalog.products
                        SET stock_status = 'reserved',
                            reserved_for_customer_id = @cid,
                            reserved_order_id = @oid,
                            updated_at = now()
                        WHERE id = @pid AND tenant_id = @t
                        """;
                    ErpSql.AddParam(resCmd, "cid", customerId);
                    ErpSql.AddParam(resCmd, "oid", id);
                    ErpSql.AddParam(resCmd, "pid", addPid);
                    ErpSql.AddParam(resCmd, "t", tenant.TenantId);
                    await resCmd.ExecuteNonQueryAsync(ct);
                }

                await using var oiCmd = conn.CreateCommand();
                oiCmd.Transaction = tx;
                oiCmd.CommandText = """
                    INSERT INTO ordering.order_items (
                        id, order_id, product_id, sku, name, brand, hsn_code,
                        quantity, unit_price_minor, line_net_minor, discount_minor,
                        tax_rate_bps, tax_minor, cancelled
                    ) VALUES (
                        @id, @oid, @pid, @sku, @nm, @br, @hsn,
                        1, @up, @up, 0, 300, @tx, false
                    );
                    """;
                ErpSql.AddParam(oiCmd, "id", Guid.CreateVersion7());
                ErpSql.AddParam(oiCmd, "oid", id);
                ErpSql.AddParam(oiCmd, "pid", addPid);
                ErpSql.AddParam(oiCmd, "sku", sku);
                ErpSql.AddParam(oiCmd, "nm", name);
                ErpSql.AddParam(oiCmd, "br", brand);
                ErpSql.AddParam(oiCmd, "hsn", hsn);
                ErpSql.AddParam(oiCmd, "up", priceMinor);
                ErpSql.AddParam(oiCmd, "tx", (long)Math.Round(priceMinor * 0.03));
                await oiCmd.ExecuteNonQueryAsync(ct);
                stockEvents.Add((addPid, 0, "reserved"));
            }

            long subtotalMinor = 0;
            await using (var sumCmd = conn.CreateCommand())
            {
                sumCmd.Transaction = tx;
                sumCmd.CommandText = """
                    SELECT COALESCE(SUM(line_net_minor), 0)::bigint
                    FROM ordering.order_items
                    WHERE order_id = @oid AND NOT cancelled
                    """;
                ErpSql.AddParam(sumCmd, "oid", id);
                var sObj = await sumCmd.ExecuteScalarAsync(ct);
                if (sObj is not null and not DBNull) subtotalMinor = Convert.ToInt64(sObj);
            }
            if (subtotalMinor == 0 && req.EstimatedTotal.HasValue && req.EstimatedTotal.Value > 0)
            {
                subtotalMinor = (long)Math.Round(req.EstimatedTotal.Value * 100.0);
            }
            else if (subtotalMinor == 0 && !req.EstimatedTotal.HasValue)
            {
                await using var oldSub = conn.CreateCommand();
                oldSub.Transaction = tx;
                oldSub.CommandText = "SELECT COALESCE(subtotal_minor, 0) FROM ordering.orders WHERE id = @oid";
                ErpSql.AddParam(oldSub, "oid", id);
                var os = await oldSub.ExecuteScalarAsync(ct);
                if (os is not null and not DBNull) subtotalMinor = Convert.ToInt64(os);
            }

            var taxMinor = (long)Math.Round(subtotalMinor * 0.03);
            var cgstMinor = taxMinor / 2;
            var sgstMinor = taxMinor - cgstMinor;
            var totalMinor = subtotalMinor + taxMinor;
            var dueMinor = Math.Max(0, totalMinor - currentPaidMinor - currentOldGoldMinor);
            var payStatus = dueMinor == 0 && totalMinor > 0 ? "paid" : (currentPaidMinor > 0 ? "on_credit" : "pending");

            await using (var upd = conn.CreateCommand())
            {
                upd.Transaction = tx;
                upd.CommandText = """
                    UPDATE ordering.orders
                    SET rate_mode = @rm,
                        locked_rate_per_gram_minor = @lrm,
                        subtotal_minor = @sub,
                        taxable_minor = @sub,
                        cgst_minor = @cg,
                        sgst_minor = @sg,
                        tax_minor = @tax,
                        total_minor = @tot,
                        balance_due_minor = @due,
                        payment_status = @ps,
                        due_date = @dd,
                        expected_delivery_date = @edd,
                        revised_delivery_date = @rdd,
                        hold_expires_at = @hexp,
                        custom_spec = CAST(@spec AS jsonb),
                        updated_at = now()
                    WHERE id = @id AND tenant_id = @t
                    """;
                ErpSql.AddParam(upd, "rm", nextRateMode);
                ErpSql.AddParam(upd, "lrm", nextLockedRateMinor);
                ErpSql.AddParam(upd, "sub", subtotalMinor);
                ErpSql.AddParam(upd, "cg", cgstMinor);
                ErpSql.AddParam(upd, "sg", sgstMinor);
                ErpSql.AddParam(upd, "tax", taxMinor);
                ErpSql.AddParam(upd, "tot", totalMinor);
                ErpSql.AddParam(upd, "due", dueMinor);
                ErpSql.AddParam(upd, "ps", payStatus);
                ErpSql.AddParam(upd, "dd", nextDue);
                ErpSql.AddParam(upd, "edd", nextExpected);
                ErpSql.AddParam(upd, "rdd", nextRevised);
                ErpSql.AddParam(upd, "hexp", nextHold);
                ErpSql.AddParam(upd, "spec", nextSpecJson);
                ErpSql.AddParam(upd, "id", id);
                ErpSql.AddParam(upd, "t", tenant.TenantId);
                await upd.ExecuteNonQueryAsync(ct);
            }

            await tx.CommitAsync(ct);
            if (stockEvents.Count > 0)
            {
                HiddenProductStatusCache.Invalidate(tenant.TenantId);
                await cache.InvalidateTagsAsync(CatalogCacheTags.ForTenant(tenant.TenantId));
            }

            var updated = (await ReadCustomerOrdersAsync(db, tenant.TenantId, null, null, ct)).FirstOrDefault(o => o.Id == id);
            if (updated is not null)
            {
                await realtime.PublishToSellerAsync(tenant, current, RealtimeEventNames.ErpCustomerOrderUpdated, new { order = updated });
                await ErpSql.PublishToCustomerUsersAsync(
                    realtime,
                    conn,
                    tenant.TenantId,
                    updated.CustomerId,
                    RealtimeEventNames.ErpCustomerOrderUpdated,
                    new { order = ScrubForCustomer(updated) },
                    updated.CustomerPhone,
                    ct);
            }
            foreach (var se in stockEvents)
            {
                await realtime.PublishAsync(
                    tenant.TenantId,
                    RealtimeEventNames.StockChanged,
                    new { productId = se.productId, availableStock = se.availableStock, stockStatus = se.stockStatus },
                    ct: CancellationToken.None);
            }
            return Results.Ok(updated);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> UpdateErpCustomerOrderStatusAsync(
        Guid id,
        UpdateErpCustomerOrderStatusRequest request,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "orders", "edit", ct);
        await ErpSchemaBootstrap.EnsureAsync(db, ct);

        var target = request.Status?.Trim().ToLowerInvariant();
        if (target is not ("confirmed" or "rejected" or "packed" or "shipped" or
            "out_for_delivery" or "delivered" or "cancelled"))
        {
            throw DomainException.Validation(
                "status",
                "Choose a valid order status.");
        }

        Guid? customerUserId;
        await using (var transaction = await db.Database.BeginTransactionAsync(ct))
        {
            var dbTransaction = transaction.GetDbTransaction();
            await using var findOrder = db.Database.GetDbConnection().CreateCommand();
            findOrder.Transaction = dbTransaction;
            findOrder.CommandText = """
                SELECT o.status, ec.user_id
                FROM ordering.orders o
                LEFT JOIN ordering.erp_customers ec
                    ON ec.id = o.customer_id AND ec.tenant_id = o.tenant_id
                WHERE o.id = @id AND o.tenant_id = @t
                FOR UPDATE OF o
                """;
            ErpSql.AddParam(findOrder, "id", id);
            ErpSql.AddParam(findOrder, "t", tenant.TenantId);
            await using var reader = await findOrder.ExecuteReaderAsync(ct);
            if (!await reader.ReadAsync(ct)) return Results.NotFound();
            var currentStatus = ErpSql.S(reader, 0).Trim().ToLowerInvariant();
            customerUserId = ErpSql.GN(reader, 1);
            await reader.DisposeAsync();

            var canTransition = currentStatus == target ||
                ((currentStatus == "placed" || currentStatus == "pending_review") &&
                 (target == "confirmed" || target == "rejected" || target == "cancelled")) ||
                (currentStatus == "confirmed" &&
                 (target == "packed" || target == "cancelled")) ||
                (currentStatus == "packed" &&
                 (target == "shipped" || target == "cancelled")) ||
                (currentStatus == "shipped" &&
                 target == "out_for_delivery") ||
                (currentStatus == "out_for_delivery" &&
                 target == "delivered");
            if (!canTransition)
            {
                throw DomainException.Conflict(
                    $"Order status cannot move from {currentStatus} to {target}.",
                    "invalid_order_status_transition");
            }

            await using var updateOrder = db.Database.GetDbConnection().CreateCommand();
            updateOrder.Transaction = dbTransaction;
            updateOrder.CommandText = """
                UPDATE ordering.orders
                SET status = @status,
                    expected_delivery_date = COALESCE(@expected, expected_delivery_date),
                    revised_delivery_date = COALESCE(@revised, revised_delivery_date),
                    updated_at = now()
                WHERE id = @id AND tenant_id = @t
                """;
            ErpSql.AddParam(updateOrder, "status", target);
            ErpSql.AddParam(updateOrder, "expected", request.ExpectedDeliveryDate);
            ErpSql.AddParam(updateOrder, "revised", request.RevisedDeliveryDate);
            ErpSql.AddParam(updateOrder, "id", id);
            ErpSql.AddParam(updateOrder, "t", tenant.TenantId);
            if (await updateOrder.ExecuteNonQueryAsync(ct) == 0)
                return Results.NotFound();
            await transaction.CommitAsync(ct);
        }

        var order = (await ReadCustomerOrdersAsync(db, tenant.TenantId, null, null, ct))
            .FirstOrDefault(item => item.Id == id);
        if (order is null) return Results.NotFound();
        await realtime.PublishToTenantOwnersAsync(
            tenant, RealtimeEventNames.ErpCustomerOrderUpdated,
            new { order });
        await ErpSql.PublishToCustomerUsersAsync(
            realtime,
            db,
            tenant.TenantId,
            order.CustomerId,
            RealtimeEventNames.ErpCustomerOrderUpdated,
            new { order = ScrubForCustomer(order) },
            order.CustomerPhone,
            ct);
        return Results.Ok(order);
    }

    private static async Task<IResult> UpdateErpCustomerOrderDeliveryAsync(
        Guid id,
        UpdateErpCustomerOrderDeliveryRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "orders", "edit", ct);
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var updates = req.Items ?? new List<UpdateErpDeliveryItemRequest>();
        if (updates.Select(item => item.ItemId).Distinct().Count() != updates.Count)
            throw DomainException.Validation("items", "A delivery item can only appear once.");

        Guid? customerUserId;
        await using (var transaction = await db.Database.BeginTransactionAsync(ct))
        {
            var dbTransaction = transaction.GetDbTransaction();
            await using var findOrder = db.Database.GetDbConnection().CreateCommand();
            findOrder.Transaction = dbTransaction;
            findOrder.CommandText = """
                SELECT ec.user_id
                FROM ordering.orders o
                LEFT JOIN ordering.erp_customers ec
                    ON ec.id = o.customer_id AND ec.tenant_id = o.tenant_id
                WHERE o.id = @id AND o.tenant_id = @t
                """;
            ErpSql.AddParam(findOrder, "id", id);
            ErpSql.AddParam(findOrder, "t", tenant.TenantId);
            var userValue = await findOrder.ExecuteScalarAsync(ct);
            if (userValue is null) return Results.NotFound();
            customerUserId = userValue is Guid userId ? userId : null;

            foreach (var item in updates)
            {
                if (item.DeliveredQuantity < 0)
                    throw DomainException.Validation(
                        "deliveredQuantity", "Delivered quantity cannot be negative.");

                await using var readItem = db.Database.GetDbConnection().CreateCommand();
                readItem.Transaction = dbTransaction;
                readItem.CommandText = """
                    SELECT quantity, delivered_quantity, cancelled
                    FROM ordering.order_items
                    WHERE id = @item AND order_id = @order
                    FOR UPDATE
                    """;
                ErpSql.AddParam(readItem, "item", item.ItemId);
                ErpSql.AddParam(readItem, "order", id);
                await using var reader = await readItem.ExecuteReaderAsync(ct);
                if (!await reader.ReadAsync(ct))
                    throw DomainException.Validation("items", "A delivery item does not belong to this order.");
                var quantity = ErpSql.I(reader, 0);
                var previous = ErpSql.I(reader, 1);
                var cancelled = ErpSql.B(reader, 2);
                await reader.DisposeAsync();
                if (cancelled || item.DeliveredQuantity > quantity)
                    throw DomainException.Validation(
                        "deliveredQuantity", "Delivered quantity must not exceed the active order quantity.");
                if (item.DeliveredQuantity < previous)
                    throw DomainException.Conflict(
                        "Delivered quantity cannot be reduced after it is recorded.",
                        "delivery_quantity_regression");

                if (item.DeliveredQuantity == previous) continue;
                await using var updateItem = db.Database.GetDbConnection().CreateCommand();
                updateItem.Transaction = dbTransaction;
                updateItem.CommandText = """
                    UPDATE ordering.order_items
                    SET delivered_quantity = @delivered
                    WHERE id = @item AND order_id = @order
                    """;
                ErpSql.AddParam(updateItem, "delivered", item.DeliveredQuantity);
                ErpSql.AddParam(updateItem, "item", item.ItemId);
                ErpSql.AddParam(updateItem, "order", id);
                await updateItem.ExecuteNonQueryAsync(ct);

                await using var history = db.Database.GetDbConnection().CreateCommand();
                history.Transaction = dbTransaction;
                history.CommandText = """
                    INSERT INTO ordering.order_delivery_updates (
                        id, order_id, order_item_id, previous_quantity,
                        delivered_quantity, changed_by_user_id, changed_at
                    ) VALUES (@id, @order, @item, @previous, @delivered, @actor, now())
                    """;
                ErpSql.AddParam(history, "id", Guid.CreateVersion7());
                ErpSql.AddParam(history, "order", id);
                ErpSql.AddParam(history, "item", item.ItemId);
                ErpSql.AddParam(history, "previous", previous);
                ErpSql.AddParam(history, "delivered", item.DeliveredQuantity);
                ErpSql.AddParam(history, "actor", current.UserId);
                await history.ExecuteNonQueryAsync(ct);
            }

            await using var updateOrder = db.Database.GetDbConnection().CreateCommand();
            updateOrder.Transaction = dbTransaction;
            updateOrder.CommandText = """
                UPDATE ordering.orders o
                SET expected_delivery_date = @expected,
                    revised_delivery_date = @revised,
                    delivery_status = CASE
                        WHEN totals.total_quantity = 0 THEN 'pending'
                        WHEN totals.delivered_quantity >= totals.total_quantity THEN 'delivered'
                        WHEN totals.delivered_quantity > 0 THEN 'partially_delivered'
                        ELSE 'pending'
                    END,
                    updated_at = now()
                FROM (
                    SELECT COALESCE(SUM(quantity) FILTER (WHERE NOT cancelled), 0)::int AS total_quantity,
                           COALESCE(SUM(delivered_quantity) FILTER (WHERE NOT cancelled), 0)::int AS delivered_quantity
                    FROM ordering.order_items WHERE order_id = @id
                ) totals
                WHERE o.id = @id AND o.tenant_id = @t
                """;
            ErpSql.AddParam(updateOrder, "expected", req.ExpectedDeliveryDate);
            ErpSql.AddParam(updateOrder, "revised", req.RevisedDeliveryDate);
            ErpSql.AddParam(updateOrder, "id", id);
            ErpSql.AddParam(updateOrder, "t", tenant.TenantId);
            if (await updateOrder.ExecuteNonQueryAsync(ct) == 0)
                return Results.NotFound();
            await transaction.CommitAsync(ct);
        }

        var order = (await ReadCustomerOrdersAsync(db, tenant.TenantId, null, null, ct))
            .FirstOrDefault(item => item.Id == id);
        if (order is null) return Results.NotFound();
        await realtime.PublishToSellerAsync(
            tenant, current, RealtimeEventNames.ErpCustomerOrderDeliveryUpdated,
            new { order });
        await ErpSql.PublishToCustomerUsersAsync(
            realtime,
            db,
            tenant.TenantId,
            order.CustomerId,
            RealtimeEventNames.ErpCustomerOrderDeliveryUpdated,
            new { order = ScrubForCustomer(order) },
            order.CustomerPhone,
            ct);
        return Results.Ok(order);
    }

    private static async Task<IResult> RecordCustomerOrderPaymentAsync(
        Guid id,
        RecordCustomerPaymentRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "orders", "edit", ct);
        if (req.Amount <= 0)
            throw DomainException.Validation("amount", "Payment amount must be greater than 0.");

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var staffName = await ErpSql.ResolveUserNameAsync(db, current.UserId, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            string orderNumber = "", custName = "";
            Guid custId = Guid.Empty;
            long totalMinor = 0, paidMinor = 0;

            await using (var find = conn.CreateCommand())
            {
                find.CommandText = """
                    SELECT order_number, customer_id, customer_name, total_minor, paid_amount_minor
                    FROM ordering.orders WHERE id = @id AND tenant_id = @t
                    """;
                ErpSql.AddParam(find, "id", id);
                ErpSql.AddParam(find, "t", tenant.TenantId);
                await using var r = await find.ExecuteReaderAsync(ct);
                if (!await r.ReadAsync(ct)) return Results.NotFound();
                orderNumber = ErpSql.S(r, 0);
                custId = ErpSql.G(r, 1);
                custName = ErpSql.S(r, 2);
                totalMinor = ErpSql.L(r, 3);
                paidMinor = ErpSql.L(r, 4);
            }

            var addMinor = (long)Math.Round(req.Amount * 100.0);
            var newPaid = paidMinor + addMinor;
            var newDue = Math.Max(0, totalMinor - newPaid);
            var newStatus = newDue == 0 ? "paid" : "on_credit";

            await using (var upd = conn.CreateCommand())
            {
                upd.CommandText = """
                    UPDATE ordering.orders
                    SET paid_amount_minor = @p,
                        balance_due_minor = @d,
                        payment_status = @ps,
                        due_since_date = CASE WHEN @d > 0 THEN COALESCE(due_since_date, now()) ELSE NULL END,
                        updated_at = now()
                    WHERE id = @id
                    """;
                ErpSql.AddParam(upd, "p", newPaid);
                ErpSql.AddParam(upd, "d", newDue);
                ErpSql.AddParam(upd, "ps", newStatus);
                ErpSql.AddParam(upd, "id", id);
                await upd.ExecuteNonQueryAsync(ct);
            }

            await InsertPaymentLogAsync(
                conn, tenant.TenantId, id, orderNumber, "", custId, custName,
                addMinor, newDue,
                string.IsNullOrWhiteSpace(req.PaymentType) ? (newDue == 0 ? "final_settlement" : "partial_installment") : req.PaymentType!,
                req.PaymentMode ?? "upi", req.ReferenceNo ?? "", current.UserId, staffName, req.Notes ?? "", ct);

            var updated = (await ReadCustomerOrdersAsync(db, tenant.TenantId, null, null, ct)).First(o => o.Id == id);
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.ErpCustomerPaymentRecorded,
                new { order = updated });
            await ErpSql.PublishToCustomerUsersAsync(
                realtime,
                conn,
                tenant.TenantId,
                custId,
                RealtimeEventNames.ErpCustomerPaymentRecorded,
                new { order = ScrubForCustomer(updated) },
                updated.CustomerPhone,
                ct);
            return Results.Ok(updated);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> DetachReservedItemAsync(
        DetachOrderItemRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IRealtimeEventPublisher realtime,
        ITaggedCache cache,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "billing", "edit", ct);
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            // 1. Mark order line cancelled
            await using (var cancelLine = conn.CreateCommand())
            {
                cancelLine.CommandText = """
                    UPDATE ordering.order_items
                    SET cancelled = true
                    WHERE order_id = @oid AND product_id = @pid
                    """;
                ErpSql.AddParam(cancelLine, "oid", req.OrderId);
                ErpSql.AddParam(cancelLine, "pid", req.ProductId);
                await cancelLine.ExecuteNonQueryAsync(ct);
            }

            // 2. IMMEDIATELY return stock to public inventory and remove customer link
            await using (var restock = conn.CreateCommand())
            {
                restock.CommandText = """
                    UPDATE catalog.products
                    SET stock_status = 'available',
                        reserved_for_customer_id = NULL,
                        reserved_order_id = NULL
                    WHERE id = @pid;
                    """;
                ErpSql.AddParam(restock, "pid", req.ProductId);
                await restock.ExecuteNonQueryAsync(ct);
                HiddenProductStatusCache.Invalidate(tenant.TenantId);
                await cache.InvalidateTagsAsync(CatalogCacheTags.ForTenant(tenant.TenantId));
            }

            // 3. Recompute order totals safely obeying check constraints
            await using (var recalc = conn.CreateCommand())
            {
                recalc.CommandText = """
                    UPDATE ordering.orders o
                    SET subtotal_minor = COALESCE((SELECT SUM(line_net_minor) FROM ordering.order_items oi WHERE oi.order_id = o.id AND oi.cancelled = false), 0),
                        taxable_minor = GREATEST(0, COALESCE((SELECT SUM(line_net_minor) FROM ordering.order_items oi WHERE oi.order_id = o.id AND oi.cancelled = false), 0) - o.coupon_discount_minor),
                        cgst_minor = COALESCE((SELECT SUM(tax_minor) / 2 FROM ordering.order_items oi WHERE oi.order_id = o.id AND oi.cancelled = false), 0),
                        sgst_minor = COALESCE((SELECT SUM(tax_minor) - (SUM(tax_minor) / 2) FROM ordering.order_items oi WHERE oi.order_id = o.id AND oi.cancelled = false), 0),
                        tax_minor = COALESCE((SELECT SUM(tax_minor) FROM ordering.order_items oi WHERE oi.order_id = o.id AND oi.cancelled = false), 0),
                        total_minor = GREATEST(0, COALESCE((SELECT SUM(line_net_minor) FROM ordering.order_items oi WHERE oi.order_id = o.id AND oi.cancelled = false), 0) - o.coupon_discount_minor)
                                    + COALESCE((SELECT SUM(tax_minor) FROM ordering.order_items oi WHERE oi.order_id = o.id AND oi.cancelled = false), 0)
                                    + o.shipping_minor + o.round_off_minor,
                        balance_due_minor = GREATEST(0, (GREATEST(0, COALESCE((SELECT SUM(line_net_minor) FROM ordering.order_items oi WHERE oi.order_id = o.id AND oi.cancelled = false), 0) - o.coupon_discount_minor)
                                    + COALESCE((SELECT SUM(tax_minor) FROM ordering.order_items oi WHERE oi.order_id = o.id AND oi.cancelled = false), 0)) - o.paid_amount_minor),
                        updated_at = now()
                    WHERE o.id = @oid AND o.tenant_id = @t;
                    """;
                ErpSql.AddParam(recalc, "oid", req.OrderId);
                ErpSql.AddParam(recalc, "t", tenant.TenantId);
                await recalc.ExecuteNonQueryAsync(ct);
            }

            var updated = (await ReadCustomerOrdersAsync(db, tenant.TenantId, null, null, ct)).FirstOrDefault(o => o.Id == req.OrderId);
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.ErpBillingItemDetached,
                new { detached = true, productId = req.ProductId, stockStatus = "available", order = updated });
            await realtime.PublishAsync(
                tenant.TenantId,
                RealtimeEventNames.StockChanged,
                new { productId = req.ProductId, availableStock = 1, stockStatus = "available" },
                ct: CancellationToken.None);
            return Results.Ok(new { detached = true, productId = req.ProductId, stockStatus = "available", order = updated });
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> CompleteBillingAsync(
        CompleteBillingRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IRealtimeEventPublisher realtime,
        ITaggedCache cache,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "billing", "create", ct);
        if (req.DiscountAmount > 0 || (req.Items?.Any(i => (i.OverrideRatePerGram ?? 0) > 0 || (i.DiscountAmount ?? 0) > 0) ?? false))
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "billing", "edit", ct);
        }
        await ErpSchemaBootstrap.EnsureAsync(db, ct);

        var staffName = await ErpSql.ResolveUserNameAsync(db, current.UserId, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var isOrderBilling = (req.BillingMode ?? "single_stock").Trim().ToLowerInvariant() == "customer_order";
            Guid orderId = req.CustomerOrderId ?? Guid.Empty;
            string orderNumber = "";
            Guid customerId = req.CustomerId ?? Guid.Empty;
            string customerName = (req.CustomerName ?? "").Trim();
            string customerPhone = (req.CustomerPhone ?? "").Trim();
            string customerGstin = (req.CustomerGstin ?? "").Trim();
            long alreadyPaidMinor = 0;

            if (isOrderBilling)
            {
                if (orderId == Guid.Empty)
                    throw DomainException.Validation("customerOrderId", "Select a Customer Order to bill.");

                await using var chkCmd = conn.CreateCommand();
                chkCmd.CommandText = """
                    SELECT order_number, customer_id, customer_name, all_items_received, paid_amount_minor
                    FROM ordering.orders WHERE id = @id AND tenant_id = @t
                    """;
                ErpSql.AddParam(chkCmd, "id", orderId);
                ErpSql.AddParam(chkCmd, "t", tenant.TenantId);
                await using var r = await chkCmd.ExecuteReaderAsync(ct);
                if (!await r.ReadAsync(ct)) return Results.NotFound();
                orderNumber = ErpSql.S(r, 0);
                customerId = ErpSql.G(r, 1);
                if (string.IsNullOrWhiteSpace(customerName)) customerName = ErpSql.S(r, 2);
                var allReceived = ErpSql.B(r, 3);
                alreadyPaidMinor = ErpSql.L(r, 4);
                if (!allReceived)
                    throw DomainException.Conflict("All workshop stocks for this customer order must be received before billing.", "order_items_pending");
            }

            var lineInputs = req.Items ?? new List<BillingLineInput>();
            if (lineInputs.Count == 0)
                throw DomainException.Validation("items", "Add at least one SKU stock item to complete billing.");

            long subtotalMinor = 0;
            var billedLines = new List<object>();
            var soldProductIds = new List<Guid>();
            var posOrderItems = new List<(Guid ProductId, string Sku, string Name, string Brand, string Hsn, long UnitMinor, long DiscMinor, long NetMinor, long TaxMinor)>();

            foreach (var li in lineInputs)
            {
                await using var pCmd = conn.CreateCommand();
                pCmd.CommandText = """
                    SELECT p.id, p.sku, p.name, COALESCE(b.name,''), p.hsn_code, p.price_minor,
                           p.metal, p.purity, COALESCE(p.net_weight_mg,0), COALESCE(p.gross_weight_mg,0),
                           COALESCE(p.wastage_percent,0), p.making_charge_kind, COALESCE(p.making_charge_value,0),
                           COALESCE(p.stone_value_minor,0)
                    FROM catalog.products p
                    LEFT JOIN catalog.brands b ON b.id = p.brand_id
                    WHERE p.id = @pid AND p.deleted_at IS NULL
                    """;
                ErpSql.AddParam(pCmd, "pid", li.ProductId);
                await using var pr = await pCmd.ExecuteReaderAsync(ct);
                if (!await pr.ReadAsync(ct))
                    throw DomainException.Validation("items", $"SKU product {li.ProductId} not found.");

                var sku = ErpSql.S(pr, 1);
                var name = ErpSql.S(pr, 2);
                var brandName = ErpSql.S(pr, 3);
                var hsn = ErpSql.S(pr, 4);
                var unitMinor = ErpSql.L(pr, 5);
                var netG = ErpSql.I(pr, 8) / 1000.0;
                var grossG = ErpSql.I(pr, 9) / 1000.0;
                var waPct = ErpSql.D(pr, 10);
                var mcKind = ErpSql.S(pr, 11);
                var mcMinor = ErpSql.L(pr, 12);
                var stoneMinor = ErpSql.L(pr, 13);

                if (li.OverrideRatePerGram is > 0 && netG > 0)
                {
                    var metalVal = netG * li.OverrideRatePerGram.Value * (1.0 + waPct / 100.0);
                    double mcVal = mcKind == "flat" ? mcMinor / 100.0 : (mcKind == "percent" ? metalVal * (mcMinor / 10000.0) : netG * (mcMinor / 100.0));
                    unitMinor = (long)Math.Round((metalVal + mcVal + stoneMinor / 100.0) * 100.0);
                }

                var discMinor = (long)Math.Round(Math.Max(0, li.DiscountAmount ?? 0) * 100.0);
                var netLineMinor = Math.Max(0, unitMinor - discMinor);
                var lineTaxMinor = (long)Math.Round(netLineMinor * ((req.TaxPercent <= 0 ? 3.0 : req.TaxPercent) / 100.0));
                subtotalMinor += netLineMinor;
                soldProductIds.Add(li.ProductId);
                posOrderItems.Add((li.ProductId, sku, name, brandName, hsn, unitMinor, discMinor, netLineMinor, lineTaxMinor));

                billedLines.Add(new
                {
                    productId = li.ProductId,
                    sku,
                    name,
                    hsnCode = hsn,
                    metal = ErpSql.S(pr, 6),
                    purity = ErpSql.S(pr, 7),
                    grossWeightGrams = grossG,
                    netWeightGrams = netG,
                    wastagePercent = waPct,
                    ratePerGram = li.OverrideRatePerGram ?? 0,
                    lineTotal = netLineMinor / 100.0
                });
            }

            var billDiscountMinor = (long)Math.Round(Math.Max(0, req.DiscountAmount) * 100.0);
            var taxableMinor = Math.Max(0, subtotalMinor - billDiscountMinor);
            var taxPct = req.TaxPercent <= 0 ? 3.0 : req.TaxPercent;
            var taxMinor = (long)Math.Round(taxableMinor * (taxPct / 100.0));
            var cgstMinor = taxMinor / 2;
            var sgstMinor = taxMinor - cgstMinor;
            var grandTotalMinor = taxableMinor + taxMinor;

            var oldGoldMinor = (long)Math.Round(Math.Max(0, req.OldGoldDeduction) * 100.0);
            var splitPaidMinor = (req.SplitPayments ?? new List<SplitPaymentInput>())
                .Where(s => s.Amount > 0 && !s.Mode.Equals("credit", StringComparison.OrdinalIgnoreCase))
                .Sum(s => (long)Math.Round(s.Amount * 100.0));

            var totalPaidMinor = alreadyPaidMinor + splitPaidMinor + oldGoldMinor;
            var dueMinor = Math.Max(0, grandTotalMinor - totalPaidMinor);
            var payStatus = dueMinor == 0 ? "paid" : "on_credit";

            var now = DateTime.UtcNow;
            var invoiceNo = $"INV-{now:yyyyMMdd}-{Random.Shared.Next(1000, 9999)}";
            var sellerId = await ResolveDefaultSellerIdAsync(conn, tenant.TenantId, ct);

            if (!isOrderBilling)
            {
                orderId = Guid.CreateVersion7();
                orderNumber = $"POS-{now:yyMMdd}-{Random.Shared.Next(1000, 9999)}";
                var checkoutId = Guid.CreateVersion7();

                await using (var chk = conn.CreateCommand())
                {
                    chk.CommandText = """
                        INSERT INTO ordering.checkouts (
                            id, tenant_id, customer_id, currency, shipping_address, billing_address,
                            buyer_gstin, coupon_discount_minor, grand_total_minor, delivery_option,
                            gift_wrap, payment_method, payment_status, placed_at
                        ) VALUES (
                            @id, @t, @cu, 'INR', '{}'::jsonb, '{}'::jsonb,
                            NULLIF(@gst,''), @disc, @gt, 'standard',
                            false, 'SPLIT', @ps, @now
                        );
                        """;
                    ErpSql.AddParam(chk, "id", checkoutId);
                    ErpSql.AddParam(chk, "t", tenant.TenantId);
                    ErpSql.AddParam(chk, "cu", customerId == Guid.Empty ? sellerId : customerId);
                    ErpSql.AddParam(chk, "gst", customerGstin);
                    ErpSql.AddParam(chk, "disc", billDiscountMinor);
                    ErpSql.AddParam(chk, "gt", grandTotalMinor);
                    ErpSql.AddParam(chk, "ps", payStatus);
                    ErpSql.AddParam(chk, "now", now);
                    await chk.ExecuteNonQueryAsync(ct);
                }

                await using (var ord = conn.CreateCommand())
                {
                    ord.CommandText = """
                        INSERT INTO ordering.orders (
                            id, order_number, tenant_id, checkout_id, customer_id, seller_id,
                            customer_name, seller_name, status, payment_status, payment_method,
                            delivery_option, currency, subtotal_minor, coupon_discount_minor,
                            taxable_minor, cgst_minor, sgst_minor, igst_minor, tax_minor,
                            shipping_minor, round_off_minor, total_minor, placed_at, updated_at,
                            order_kind, rate_mode, paid_amount_minor, balance_due_minor,
                            due_since_date, old_gold_deduction_minor, billed_at, invoice_number, all_items_received
                        ) VALUES (
                            @id, @on, @t, @chk, @cu, @sel,
                            @cn, 'Storefront Jewels', 5, @ps, 'SPLIT',
                            'standard', 'INR', @sub, @disc,
                            @taxable, @cg, @sg, 0, @tax,
                            0, 0, @gt, @now, @now,
                            'pos_sale', 'custom_rate', @paid, @due,
                            @dsd, @og, @now, @inv, true
                        );
                        """;
                    ErpSql.AddParam(ord, "id", orderId);
                    ErpSql.AddParam(ord, "on", orderNumber);
                    ErpSql.AddParam(ord, "t", tenant.TenantId);
                    ErpSql.AddParam(ord, "chk", checkoutId);
                    ErpSql.AddParam(ord, "cu", customerId == Guid.Empty ? sellerId : customerId);
                    ErpSql.AddParam(ord, "sel", sellerId);
                    ErpSql.AddParam(ord, "cn", string.IsNullOrWhiteSpace(customerName) ? "Walk-In Customer" : customerName);
                    ErpSql.AddParam(ord, "ps", payStatus);
                    ErpSql.AddParam(ord, "sub", subtotalMinor);
                    ErpSql.AddParam(ord, "disc", billDiscountMinor);
                    ErpSql.AddParam(ord, "taxable", taxableMinor);
                    ErpSql.AddParam(ord, "cg", cgstMinor);
                    ErpSql.AddParam(ord, "sg", sgstMinor);
                    ErpSql.AddParam(ord, "tax", taxMinor);
                    ErpSql.AddParam(ord, "gt", grandTotalMinor);
                    ErpSql.AddParam(ord, "now", now);
                    ErpSql.AddParam(ord, "paid", totalPaidMinor);
                    ErpSql.AddParam(ord, "due", dueMinor);
                    ErpSql.AddParam(ord, "dsd", dueMinor > 0 ? now : (DateTime?)null);
                    ErpSql.AddParam(ord, "og", oldGoldMinor);
                    ErpSql.AddParam(ord, "inv", invoiceNo);
                    await ord.ExecuteNonQueryAsync(ct);
                }

                foreach (var pi in posOrderItems)
                {
                    await using var oi = conn.CreateCommand();
                    oi.CommandText = """
                        INSERT INTO ordering.order_items (
                            id, order_id, product_id, sku, name, brand, hsn_code,
                            quantity, unit_price_minor, line_net_minor, discount_minor,
                            tax_rate_bps, tax_minor, cancelled
                        ) VALUES (
                            @id, @oid, @pid, @sku, @n, @b, @hsn, 1, @up, @net, @disc, @trbps, @tx, false
                        );
                        """;
                    ErpSql.AddParam(oi, "id", Guid.CreateVersion7());
                    ErpSql.AddParam(oi, "oid", orderId);
                    ErpSql.AddParam(oi, "pid", pi.ProductId);
                    ErpSql.AddParam(oi, "sku", pi.Sku);
                    ErpSql.AddParam(oi, "n", pi.Name);
                    ErpSql.AddParam(oi, "b", pi.Brand);
                    ErpSql.AddParam(oi, "hsn", pi.Hsn);
                    ErpSql.AddParam(oi, "up", pi.UnitMinor);
                    ErpSql.AddParam(oi, "net", pi.NetMinor);
                    ErpSql.AddParam(oi, "disc", pi.DiscMinor);
                    ErpSql.AddParam(oi, "trbps", (int)Math.Round(taxPct * 100));
                    ErpSql.AddParam(oi, "tx", pi.TaxMinor);
                    await oi.ExecuteNonQueryAsync(ct);
                }
            }
            else
            {
                await using var updOrd = conn.CreateCommand();
                updOrd.CommandText = """
                    UPDATE ordering.orders
                    SET status = 5,
                        subtotal_minor = @sub,
                        coupon_discount_minor = @disc,
                        taxable_minor = @taxable,
                        cgst_minor = @cg,
                        sgst_minor = @sg,
                        tax_minor = @tax,
                        total_minor = @gt,
                        paid_amount_minor = @paid,
                        balance_due_minor = @due,
                        payment_status = @ps,
                        old_gold_deduction_minor = @og,
                        due_since_date = CASE WHEN @due > 0 THEN COALESCE(due_since_date, @now) ELSE NULL END,
                        billed_at = @now,
                        invoice_number = @inv,
                        updated_at = @now
                    WHERE id = @id AND tenant_id = @t;
                    """;
                ErpSql.AddParam(updOrd, "sub", subtotalMinor);
                ErpSql.AddParam(updOrd, "disc", billDiscountMinor);
                ErpSql.AddParam(updOrd, "taxable", taxableMinor);
                ErpSql.AddParam(updOrd, "cg", cgstMinor);
                ErpSql.AddParam(updOrd, "sg", sgstMinor);
                ErpSql.AddParam(updOrd, "tax", taxMinor);
                ErpSql.AddParam(updOrd, "gt", grandTotalMinor);
                ErpSql.AddParam(updOrd, "paid", totalPaidMinor);
                ErpSql.AddParam(updOrd, "due", dueMinor);
                ErpSql.AddParam(updOrd, "ps", payStatus);
                ErpSql.AddParam(updOrd, "og", oldGoldMinor);
                ErpSql.AddParam(updOrd, "now", now);
                ErpSql.AddParam(updOrd, "inv", invoiceNo);
                ErpSql.AddParam(updOrd, "id", orderId);
                ErpSql.AddParam(updOrd, "t", tenant.TenantId);
                await updOrd.ExecuteNonQueryAsync(ct);
            }

            // Mark all billed products as SOLD
            foreach (var pid in soldProductIds)
            {
                await using var soldCmd = conn.CreateCommand();
                soldCmd.CommandText = """
                    UPDATE catalog.products
                    SET stock_status = 'sold'
                    WHERE id = @pid;
                    UPDATE catalog.stock_levels
                    SET on_hand = GREATEST(0, on_hand - 1)
                    WHERE product_id = @pid;
                    """;
                ErpSql.AddParam(soldCmd, "pid", pid);
                await soldCmd.ExecuteNonQueryAsync(ct);
            }
            HiddenProductStatusCache.Invalidate(tenant.TenantId);
            await cache.InvalidateTagsAsync(CatalogCacheTags.ForTenant(tenant.TenantId));

            // Log each split payment & old gold
            foreach (var sp in req.SplitPayments ?? new List<SplitPaymentInput>())
            {
                if (sp.Amount <= 0) continue;
                var spMinor = (long)Math.Round(sp.Amount * 100.0);
                await InsertPaymentLogAsync(
                    conn, tenant.TenantId, orderId, orderNumber, invoiceNo,
                    customerId == Guid.Empty ? null : customerId,
                    string.IsNullOrWhiteSpace(customerName) ? "Walk-In Customer" : customerName,
                    spMinor, dueMinor, "final_settlement", sp.Mode, sp.ReferenceNo ?? "",
                    current.UserId, staffName, sp.Notes ?? "", ct);
            }
            if (oldGoldMinor > 0)
            {
                await InsertPaymentLogAsync(
                    conn, tenant.TenantId, orderId, orderNumber, invoiceNo,
                    customerId == Guid.Empty ? null : customerId,
                    string.IsNullOrWhiteSpace(customerName) ? "Walk-In Customer" : customerName,
                    oldGoldMinor, dueMinor, "old_gold_exchange", "old_gold", "",
                    current.UserId, staffName, req.OldGoldNotes ?? "Old gold exchange deduction", ct);
            }

            var invPayload = JsonSerializer.Serialize(new
            {
                orderNumber,
                customerPhone,
                customerGstin,
                lines = billedLines,
                splitPayments = req.SplitPayments ?? new List<SplitPaymentInput>(),
                oldGoldDeduction = oldGoldMinor / 100.0,
                subtotal = subtotalMinor / 100.0,
                discount = billDiscountMinor / 100.0,
                taxPercent = taxPct,
                tax = taxMinor / 100.0,
                grandTotal = grandTotalMinor / 100.0,
                paid = totalPaidMinor / 100.0,
                due = dueMinor / 100.0,
                notes = req.Notes ?? ""
            });

            var invId = Guid.CreateVersion7();
            await using (var invCmd = conn.CreateCommand())
            {
                invCmd.CommandText = """
                    INSERT INTO ordering.custom_invoices (
                        id, tenant_id, invoice_number, doc_type, source_id,
                        customer_or_party_name, party_phone, party_gstin, party_address,
                        payload, total_minor, paid_minor, due_minor,
                        created_by_user_id, created_by_name, created_at
                    ) VALUES (
                        @id, @t, @in, 'billing', @src, @pn, @ph, @gst, '',
                        CAST(@pl AS jsonb), @tot, @paid, @due, @uid, @uname, @now
                    );
                    """;
                ErpSql.AddParam(invCmd, "id", invId);
                ErpSql.AddParam(invCmd, "t", tenant.TenantId);
                ErpSql.AddParam(invCmd, "in", invoiceNo);
                ErpSql.AddParam(invCmd, "src", orderId.ToString());
                ErpSql.AddParam(invCmd, "pn", string.IsNullOrWhiteSpace(customerName) ? "Walk-In Customer" : customerName);
                ErpSql.AddParam(invCmd, "ph", customerPhone);
                ErpSql.AddParam(invCmd, "gst", customerGstin);
                ErpSql.AddParam(invCmd, "pl", invPayload);
                ErpSql.AddParam(invCmd, "tot", grandTotalMinor);
                ErpSql.AddParam(invCmd, "paid", totalPaidMinor);
                ErpSql.AddParam(invCmd, "due", dueMinor);
                ErpSql.AddParam(invCmd, "uid", current.UserId);
                ErpSql.AddParam(invCmd, "uname", staffName);
                ErpSql.AddParam(invCmd, "now", now);
                await invCmd.ExecuteNonQueryAsync(ct);
            }

            var inv = (await ReadCustomInvoicesAsync(db, tenant.TenantId, null, ct)).First(x => x.Id == invId);
            var updatedOrder = (await ReadCustomerOrdersAsync(db, tenant.TenantId, null, null, ct))
                .First(x => x.Id == orderId);
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.ErpBillingCompleted,
                new { invoice = inv, order = updatedOrder, productIds = soldProductIds });
            await ErpSql.PublishToCustomerUsersAsync(
                realtime,
                conn,
                tenant.TenantId,
                customerId,
                RealtimeEventNames.ErpBillingCompleted,
                new { invoice = inv, order = ScrubForCustomer(updatedOrder), productIds = soldProductIds },
                updatedOrder.CustomerPhone,
                ct);
            foreach (var productId in soldProductIds)
            {
                await realtime.PublishAsync(
                    tenant.TenantId,
                    RealtimeEventNames.StockChanged,
                    new { productId, availableStock = 0, stockStatus = "sold" },
                    ct: CancellationToken.None);
            }
            return Results.Ok(inv);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> CreateSalesReturnAsync(
        CreateSalesReturnRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IRealtimeEventPublisher realtime,
        ITaggedCache cache,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "returns", "create", ct);
        if (string.IsNullOrWhiteSpace(req.ItemName))
            throw DomainException.Validation("itemName", "Item name is required for sales return.");

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var staffName = await ErpSql.ResolveUserNameAsync(db, current.UserId, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var id = Guid.CreateVersion7();
            var retNo = $"SR-{DateTime.UtcNow:yyyyMMdd}-{Random.Shared.Next(100, 999)}";
            var disp = (req.Disposition ?? "restock").Trim().ToLowerInvariant() == "workshop_redesign"
                ? "workshop_redesign"
                : "restock";
            var refundMinor = (long)Math.Round(Math.Max(0, req.RefundAmount) * 100.0);

            await using (var cmd = conn.CreateCommand())
            {
                cmd.CommandText = """
                    INSERT INTO ordering.sales_returns (
                        id, tenant_id, return_number, invoice_number, order_id, product_id,
                        sku, item_name, customer_id, customer_name, disposition,
                        refund_mode, refund_amount_minor, reason, returned_by_user_id, returned_by_name, returned_at
                    ) VALUES (
                        @id, @t, @rn, @inv, @oid, @pid,
                        @sku, @in, @cid, @cn, @disp,
                        @rmode, @ramt, @rsn, @uid, @uname, now()
                    );
                    """;
                ErpSql.AddParam(cmd, "id", id);
                ErpSql.AddParam(cmd, "t", tenant.TenantId);
                ErpSql.AddParam(cmd, "rn", retNo);
                ErpSql.AddParam(cmd, "inv", (req.InvoiceNumber ?? "").Trim());
                ErpSql.AddParam(cmd, "oid", req.OrderId);
                ErpSql.AddParam(cmd, "pid", req.ProductId);
                ErpSql.AddParam(cmd, "sku", (req.Sku ?? "").Trim());
                ErpSql.AddParam(cmd, "in", req.ItemName.Trim());
                ErpSql.AddParam(cmd, "cid", req.CustomerId);
                ErpSql.AddParam(cmd, "cn", (req.CustomerName ?? "").Trim());
                ErpSql.AddParam(cmd, "disp", disp);
                ErpSql.AddParam(cmd, "rmode", (req.RefundMode ?? "upi").Trim());
                ErpSql.AddParam(cmd, "ramt", refundMinor);
                ErpSql.AddParam(cmd, "rsn", (req.Reason ?? "").Trim());
                ErpSql.AddParam(cmd, "uid", current.UserId);
                ErpSql.AddParam(cmd, "uname", staffName);
                await cmd.ExecuteNonQueryAsync(ct);
            }

            if (req.ProductId is { } pid && pid != Guid.Empty)
            {
                await using var stockCmd = conn.CreateCommand();
                stockCmd.CommandText = disp == "restock"
                    ? """
                        UPDATE catalog.products
                        SET stock_status = 'available',
                            reserved_for_customer_id = NULL,
                            reserved_order_id = NULL
                        WHERE id = @pid;
                        UPDATE catalog.stock_levels SET on_hand = on_hand + 1 WHERE product_id = @pid;
                        """
                    : """
                        UPDATE catalog.products
                        SET stock_status = 'returned_redesign',
                            reserved_for_customer_id = NULL,
                            reserved_order_id = NULL
                        WHERE id = @pid;
                        """;
                ErpSql.AddParam(stockCmd, "pid", pid);
                await stockCmd.ExecuteNonQueryAsync(ct);
                HiddenProductStatusCache.Invalidate(tenant.TenantId);
                await cache.InvalidateTagsAsync(CatalogCacheTags.ForTenant(tenant.TenantId));
            }

            if (refundMinor > 0)
            {
                await InsertPaymentLogAsync(
                    conn, tenant.TenantId, req.OrderId, "", req.InvoiceNumber ?? "",
                    req.CustomerId, req.CustomerName ?? "",
                    refundMinor, 0, "refund", req.RefundMode ?? "upi", retNo,
                    current.UserId, staffName, req.Reason ?? "Sales Return Credit Note", ct);
            }

            // Credit Note snapshot
            await using (var cnCmd = conn.CreateCommand())
            {
                cnCmd.CommandText = """
                    INSERT INTO ordering.custom_invoices (
                        id, tenant_id, invoice_number, doc_type, source_id,
                        customer_or_party_name, party_phone, party_gstin, party_address,
                        payload, total_minor, paid_minor, due_minor,
                        created_by_user_id, created_by_name, created_at
                    ) VALUES (
                        @id, @t, @rn, 'credit_note', @src, @cn, '', '', '',
                        CAST(@pl AS jsonb), @tot, @tot, 0, @uid, @uname, now()
                    );
                    """;
                ErpSql.AddParam(cnCmd, "id", Guid.CreateVersion7());
                ErpSql.AddParam(cnCmd, "t", tenant.TenantId);
                ErpSql.AddParam(cnCmd, "rn", retNo);
                ErpSql.AddParam(cnCmd, "src", id.ToString());
                ErpSql.AddParam(cnCmd, "cn", (req.CustomerName ?? "Walk-In Customer").Trim());
                ErpSql.AddParam(cnCmd, "pl", JsonSerializer.Serialize(new
                {
                    originalInvoice = req.InvoiceNumber ?? "",
                    sku = req.Sku ?? "",
                    itemName = req.ItemName,
                    disposition = disp,
                    reason = req.Reason ?? "",
                    refundMode = req.RefundMode ?? "upi",
                    refundAmount = refundMinor / 100.0
                }));
                ErpSql.AddParam(cnCmd, "tot", refundMinor);
                ErpSql.AddParam(cnCmd, "uid", current.UserId);
                ErpSql.AddParam(cnCmd, "uname", staffName);
                await cnCmd.ExecuteNonQueryAsync(ct);
            }

            var created = (await ReadSalesReturnsAsync(db, tenant.TenantId, ct)).First(x => x.Id == id);
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.ErpSalesReturnCreated,
                new { salesReturn = created });
            var creditNote = (await ReadCustomInvoicesAsync(
                    db, tenant.TenantId, "credit_note", ct))
                .First(invoice => invoice.SourceId == id.ToString());
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.ErpInvoiceCreated,
                new { invoice = creditNote });
            if (disp == "restock" && req.ProductId is { } returnedProductId &&
                returnedProductId != Guid.Empty)
            {
                var onHand = await db.StockLevels
                    .Where(level => level.ProductId == returnedProductId)
                    .Select(level => (int?)level.OnHand)
                    .FirstOrDefaultAsync(ct) ?? 1;
                await realtime.PublishAsync(
                    tenant.TenantId,
                    RealtimeEventNames.StockChanged,
                    new { productId = returnedProductId, availableStock = onHand, stockStatus = "available" },
                    ct: CancellationToken.None);
            }
            return Results.Ok(created);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> CreateCustomInvoiceAsync(
        CreateCustomInvoiceRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "invoices", "create", ct);
        if (string.IsNullOrWhiteSpace(req.CustomerOrPartyName))
            throw DomainException.Validation("customerOrPartyName", "Customer or party name is required.");

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var staffName = await ErpSql.ResolveUserNameAsync(db, current.UserId, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var id = Guid.CreateVersion7();
            var invNo = string.IsNullOrWhiteSpace(req.InvoiceNumber)
                ? $"INV-{DateTime.UtcNow:yyyyMMdd}-{Random.Shared.Next(1000, 9999)}"
                : req.InvoiceNumber.Trim().ToUpperInvariant();
            var tot = (long)Math.Round(Math.Max(0, req.Total) * 100.0);
            var paid = (long)Math.Round(Math.Max(0, req.Paid) * 100.0);
            var due = Math.Max(0, tot - paid);
            var plJson = req.Payload is { ValueKind: JsonValueKind.Object } p ? p.GetRawText() : "{}";

            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                INSERT INTO ordering.custom_invoices (
                    id, tenant_id, invoice_number, doc_type, source_id,
                    customer_or_party_name, party_phone, party_gstin, party_address,
                    payload, total_minor, paid_minor, due_minor,
                    created_by_user_id, created_by_name, created_at
                ) VALUES (
                    @id, @t, @in, @dt, @src, @pn, @ph, @gst, @pad,
                    CAST(@pl AS jsonb), @tot, @paid, @due, @uid, @uname, now()
                );
                """;
            ErpSql.AddParam(cmd, "id", id);
            ErpSql.AddParam(cmd, "t", tenant.TenantId);
            ErpSql.AddParam(cmd, "in", invNo);
            ErpSql.AddParam(cmd, "dt", (req.DocType ?? "billing").Trim());
            ErpSql.AddParam(cmd, "src", (req.SourceId ?? "").Trim());
            ErpSql.AddParam(cmd, "pn", req.CustomerOrPartyName.Trim());
            ErpSql.AddParam(cmd, "ph", (req.PartyPhone ?? "").Trim());
            ErpSql.AddParam(cmd, "gst", (req.PartyGstin ?? "").Trim().ToUpperInvariant());
            ErpSql.AddParam(cmd, "pad", (req.PartyAddress ?? "").Trim());
            ErpSql.AddParam(cmd, "pl", plJson);
            ErpSql.AddParam(cmd, "tot", tot);
            ErpSql.AddParam(cmd, "paid", paid);
            ErpSql.AddParam(cmd, "due", due);
            ErpSql.AddParam(cmd, "uid", current.UserId);
            ErpSql.AddParam(cmd, "uname", staffName);
            await cmd.ExecuteNonQueryAsync(ct);

            var list = await ReadCustomInvoicesAsync(db, tenant.TenantId, null, ct);
            var invoice = list.First(x => x.Id == id);
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.ErpInvoiceCreated,
                new { invoice });
            return Results.Ok(invoice);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> GetErpReportAsync(
        string key,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "reports", "view", ct);
        await ErpSchemaBootstrap.EnsureAsync(db, ct);

        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var k = key.Trim().ToLowerInvariant();
            switch (k)
            {
                case "customer_order_due":
                {
                    var orders = await ReadCustomerOrdersAsync(db, tenant.TenantId, null, null, ct);
                    var rows = orders.Select(o => new
                    {
                        o.OrderNumber,
                        o.CustomerName,
                        o.CustomerPhone,
                        o.OrderKind,
                        o.RateMode,
                        o.LockedRatePerGram,
                        o.BilledRatePerGram,
                        o.Status,
                        o.Total,
                        o.PaidAmount,
                        o.BalanceDue,
                        DueSinceDate = o.DueSinceDate?.ToString("yyyy-MM-dd") ?? "",
                        o.DueDays,
                        o.InvoiceNumber,
                        o.AllItemsReceived,
                        PlacedAt = o.PlacedAt.ToString("yyyy-MM-dd HH:mm")
                    }).ToList();
                    return Results.Ok(rows);
                }

                case "stock_batch_audit":
                {
                    var list = new List<object>();
                    await using var cmd = conn.CreateCommand();
                    cmd.CommandText = """
                        SELECT b.batch_number, b.batch_label, b.source_mode, b.status,
                               b.floor_name, b.created_by_name, b.started_at, b.closed_at,
                               COUNT(p.id)::int AS piece_count,
                               COALESCE(SUM(p.gross_weight_mg), 0)::double precision / 1000.0 AS gross_g,
                               COALESCE(SUM(p.net_weight_mg), 0)::double precision / 1000.0 AS net_g,
                               COALESCE(STRING_AGG(p.sku, ', '), '') AS skus
                        FROM catalog.stock_entry_batches b
                        LEFT JOIN catalog.products p ON p.batch_id = b.id AND p.deleted_at IS NULL
                        WHERE b.tenant_id = @t
                        GROUP BY b.id
                        ORDER BY b.started_at DESC
                        """;
                    ErpSql.AddParam(cmd, "t", tenant.TenantId);
                    await using var r = await cmd.ExecuteReaderAsync(ct);
                    while (await r.ReadAsync(ct))
                    {
                        list.Add(new
                        {
                            BatchNumber = ErpSql.S(r, 0),
                            BatchLabel = ErpSql.S(r, 1),
                            SourceMode = ErpSql.S(r, 2),
                            Status = ErpSql.S(r, 3),
                            FloorName = ErpSql.S(r, 4),
                            CreatedBy = ErpSql.S(r, 5),
                            StartedAt = ErpSql.DT(r, 6).ToString("yyyy-MM-dd HH:mm"),
                            ClosedAt = ErpSql.DTN(r, 7)?.ToString("yyyy-MM-dd HH:mm") ?? "",
                            PieceCount = ErpSql.I(r, 8),
                            GrossGrams = ErpSql.D(r, 9),
                            NetGrams = ErpSql.D(r, 10),
                            Skus = ErpSql.S(r, 11)
                        });
                    }
                    return Results.Ok(list);
                }

                case "stock_inventory":
                {
                    var list = new List<object>();
                    await using var cmd = conn.CreateCommand();
                    cmd.CommandText = """
                        SELECT p.sku, p.name, p.metal, p.purity, COALESCE(p.item_name,''),
                               COALESCE(p.design_name,''), COALESCE(b.name,''), COALESCE(p.floor_name,''),
                               COALESCE(p.stock_status,'available'), COALESCE(p.batch_number,''),
                               COALESCE(p.created_by_name,''), COALESCE(p.gross_weight_mg,0)/1000.0,
                               COALESCE(p.net_weight_mg,0)/1000.0, p.price_minor/100.0, COALESCE(p.huid,'')
                        FROM catalog.products p
                        LEFT JOIN catalog.brands b ON b.id = p.brand_id
                        WHERE p.tenant_id = @t AND p.deleted_at IS NULL
                        ORDER BY p.created_at DESC
                        """;
                    ErpSql.AddParam(cmd, "t", tenant.TenantId);
                    await using var r = await cmd.ExecuteReaderAsync(ct);
                    while (await r.ReadAsync(ct))
                    {
                        list.Add(new
                        {
                            Sku = ErpSql.S(r, 0),
                            Name = ErpSql.S(r, 1),
                            Metal = ErpSql.S(r, 2),
                            Purity = ErpSql.S(r, 3),
                            Item = ErpSql.S(r, 4),
                            Design = ErpSql.S(r, 5),
                            Brand = ErpSql.S(r, 6),
                            Floor = ErpSql.S(r, 7),
                            StockStatus = ErpSql.S(r, 8),
                            BatchNumber = ErpSql.S(r, 9),
                            AddedBy = ErpSql.S(r, 10),
                            GrossGrams = ErpSql.D(r, 11),
                            NetGrams = ErpSql.D(r, 12),
                            Price = ErpSql.D(r, 13),
                            Huid = ErpSql.S(r, 14)
                        });
                    }
                    return Results.Ok(list);
                }

                case "workshop_kaarigar":
                {
                    var wo = await ReadWorkshopOrdersAsync(db, tenant.TenantId, null, null, ct);
                    return Results.Ok(wo.Select(w => new
                    {
                        w.OrderNumber,
                        w.CustomerName,
                        w.KaarigarName,
                        w.Status,
                        w.Metal,
                        w.Purity,
                        w.IssuedWeightGrams,
                        w.ConsumedWeightGrams,
                        w.ReturnedWeightGrams,
                        UnstockedItems = w.UnstockedCount,
                        IssuedAt = w.IssuedAt.ToString("yyyy-MM-dd HH:mm")
                    }));
                }

                case "sales_returns":
                    return Results.Ok(await ReadSalesReturnsAsync(db, tenant.TenantId, ct));

                case "hsn_gst_summary":
                {
                    var list = new List<object>();
                    await using var cmd = conn.CreateCommand();
                    cmd.CommandText = """
                        SELECT COALESCE(NULLIF(oi.hsn_code,''), 'UNSPECIFIED') AS hsn,
                               SUM(oi.quantity)::int AS qty,
                               SUM(oi.line_net_minor)/100.0 AS taxable,
                               SUM(oi.tax_minor)/100.0 AS gst
                        FROM ordering.order_items oi
                        JOIN ordering.orders o ON o.id = oi.order_id
                        WHERE o.tenant_id = @t AND oi.cancelled = false AND o.status <> 6
                        GROUP BY 1
                        ORDER BY 3 DESC
                        """;
                    ErpSql.AddParam(cmd, "t", tenant.TenantId);
                    await using var r = await cmd.ExecuteReaderAsync(ct);
                    while (await r.ReadAsync(ct))
                    {
                        list.Add(new
                        {
                            HsnCode = ErpSql.S(r, 0),
                            Quantity = ErpSql.I(r, 1),
                            TaxableAmount = ErpSql.D(r, 2),
                            GstAmount = ErpSql.D(r, 3)
                        });
                    }
                    return Results.Ok(list);
                }

                case "customer_ledger":
                    return Results.Ok(await ReadPaymentLogsAsync(db, tenant.TenantId, null, ct));

                case "gold_rate_valuation":
                {
                    var rates = await db.GoldRates.AsNoTracking()
                        .OrderByDescending(g => g.EffectiveAt).Take(100)
                        .Select(g => new
                        {
                            g.Metal,
                            g.Karat,
                            RatePerGram = g.RatePerGramMinor / 100.0,
                            RatePer10g = g.RatePerGramMinor / 10.0,
                            g.Source,
                            EffectiveAt = g.EffectiveAt.ToString("yyyy-MM-dd HH:mm")
                        }).ToListAsync(ct);
                    return Results.Ok(rates);
                }

                case "sales_gst":
                default:
                    return Results.Ok(await ReadCustomInvoicesAsync(db, tenant.TenantId, "billing", ct));
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> ImportExcelRowsAsync(
        string entity,
        ExcelImportRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IAuditLog audit,
        IRealtimeEventPublisher realtime,
        ITaggedCache cache,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, null, null, ct);
        await ErpSchemaBootstrap.EnsureAsync(db, ct);

        var e = entity.Trim().ToLowerInvariant();
        var rows = req.Rows ?? new List<JsonElement>();
        int imported = 0, failed = 0;
        var errors = new List<string>();
        var realtimeUpdates = new List<(string EventType, object Payload)>();
        var now = DateTime.UtcNow;
        var batchCreatedByName = "";
        var importedGrossGrams = 0.0;
        var importedNetGrams = 0.0;

        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            string batchIdStr = "";
            string batchNum = "";
            if (e == "products")
            {
                // Auto-create an import Batch ID tracking user + piece counts!
                var bId = Guid.CreateVersion7();
                batchIdStr = bId.ToString();
                batchNum = $"BAT-IMP-{now:yyMMddHHmm}";
                batchCreatedByName = await ErpSql.ResolveUserNameAsync(db, current.UserId, ct);
                await using var bCmd = conn.CreateCommand();
                bCmd.CommandText = """
                    INSERT INTO catalog.stock_entry_batches (
                        id, tenant_id, batch_number, batch_label, source_mode, status,
                        floor_name, created_by_user_id, created_by_name, started_at
                    ) VALUES (@id, @t, @bn, 'Excel Bulk Import', 'excel_import', 'open', '', @uid, @un, @now);
                    """;
                ErpSql.AddParam(bCmd, "id", bId);
                ErpSql.AddParam(bCmd, "t", tenant.TenantId);
                ErpSql.AddParam(bCmd, "bn", batchNum);
                ErpSql.AddParam(bCmd, "uid", current.UserId);
                ErpSql.AddParam(bCmd, "un", batchCreatedByName);
                ErpSql.AddParam(bCmd, "now", now);
                await bCmd.ExecuteNonQueryAsync(ct);
            }

            for (int i = 0; i < rows.Count; i++)
            {
                var row = rows[i];
                try
                {
                    if (e is "purity" or "location" or "hsn" or "metal" or "item" or "stone" or "shade" or "size")
                    {
                        var (id, code, name, payloadJson) = await BuildCanonicalMasterImportAsync(
                            conn, tenant.TenantId, e, row, ct);
                        var table = MasterDataEndpoints.TableForKind(e);
                        await MasterDataEndpoints.EnsureNoDuplicateMasterEntryAsync(
                            conn, tenant.TenantId, table, e, id, name, code, payloadJson, ct);
                        await using var cmd = conn.CreateCommand();
                        cmd.CommandText = $"""
                            INSERT INTO catalog.{table} (id, tenant_id, code, name, payload, is_active, created_at, updated_at)
                            VALUES (@id, @t, @c, @n, CAST(@pl AS jsonb), true, @now, @now)
                            ON CONFLICT (id) DO UPDATE SET code = EXCLUDED.code, name = EXCLUDED.name, payload = EXCLUDED.payload, updated_at = EXCLUDED.updated_at;
                            """;
                        ErpSql.AddParam(cmd, "id", id);
                        ErpSql.AddParam(cmd, "t", tenant.TenantId);
                        ErpSql.AddParam(cmd, "c", code);
                        ErpSql.AddParam(cmd, "n", name);
                        ErpSql.AddParam(cmd, "pl", payloadJson);
                        ErpSql.AddParam(cmd, "now", now);
                        await cmd.ExecuteNonQueryAsync(ct);
                        using var payloadDoc = JsonDocument.Parse(payloadJson);
                        var entry = new MasterEntryDto(
                            id, e, code, name, payloadDoc.RootElement.Clone(), true, now);
                        realtimeUpdates.Add((
                            RealtimeEventNames.MasterEntryUpserted,
                            new { kind = e, entry }));
                        imported++;
                    }
                    else if (e == "design")
                    {
                        var name = MasterDataEndpoints.NormalizeMasterTextValue(
                            Str(row, "Name", "name", "DesignName"));
                        if (string.IsNullOrWhiteSpace(name))
                            throw new Exception("Design Name is required.");
                        var shortCode = ErpSql.CleanCode(
                            Str(row, "ShortCode", "shortCode", "code", "Code"));
                        var itemName = MasterDataEndpoints.NormalizeMasterTextValue(
                            Str(row, "ItemName", "itemName", "Item"));
                        var metalName = MasterDataEndpoints.NormalizeMasterTextValue(
                            Str(row, "MetalName", "metalName", "Metal"));
                        var purityKarat = MasterDataEndpoints.NormalizeMasterTextValue(
                            Str(row, "PurityKarat", "purityKarat", "Purity"));
                        var hsnCode = MasterDataEndpoints.NormalizeMasterTextValue(
                            Str(row, "HsnCode", "hsnCode", "HSN"));
                        var itemId = "";
                        if (!string.IsNullOrWhiteSpace(itemName))
                        {
                            await using var itCmd = conn.CreateCommand();
                            itCmd.CommandText = """
                                SELECT id,
                                       COALESCE(payload->>'metalName', ''),
                                       COALESCE(payload->>'purityKarat', ''),
                                       COALESCE(payload->>'hsnCode', '')
                                FROM catalog.item_masters
                                WHERE tenant_id = @t AND lower(trim(name)) = lower(@n)
                                LIMIT 1
                                """;
                            ErpSql.AddParam(itCmd, "t", tenant.TenantId);
                            ErpSql.AddParam(itCmd, "n", itemName);
                            await using var ir = await itCmd.ExecuteReaderAsync(ct);
                            if (await ir.ReadAsync(ct))
                            {
                                itemId = ErpSql.S(ir, 0);
                                if (string.IsNullOrWhiteSpace(metalName)) metalName = ErpSql.S(ir, 1);
                                if (string.IsNullOrWhiteSpace(purityKarat)) purityKarat = ErpSql.S(ir, 2);
                                if (string.IsNullOrWhiteSpace(hsnCode)) hsnCode = ErpSql.S(ir, 3);
                            }
                        }

                        var slug = ErpSql.Slug(name);
                        if (string.IsNullOrWhiteSpace(slug))
                            throw new Exception("Design Name must include letters or numbers.");
                        var catId = Guid.CreateVersion7();
                        await using (var dupCmd = conn.CreateCommand())
                        {
                            dupCmd.CommandText = """
                                SELECT 1 FROM catalog.categories
                                WHERE tenant_id = @t
                                  AND (
                                    lower(regexp_replace(trim(name), '\s+', ' ', 'g')) = lower(@n)
                                    OR slug = @slug
                                    OR (@sc <> '' AND upper(trim(COALESCE(short_code, ''))) = @sc)
                                  )
                                LIMIT 1
                                """;
                            ErpSql.AddParam(dupCmd, "t", tenant.TenantId);
                            ErpSql.AddParam(dupCmd, "n", name);
                            ErpSql.AddParam(dupCmd, "slug", slug);
                            ErpSql.AddParam(dupCmd, "sc", shortCode.ToUpperInvariant());
                            if (await dupCmd.ExecuteScalarAsync(ct) is not null)
                                throw new Exception($"Design '{name}' or short code '{shortCode}' already exists.");
                        }

                        var nextOrder = await db.Categories.CountAsync(ct) + 1;
                        var catEntity = new Category
                        {
                            Id = catId,
                            TenantId = tenant.TenantId,
                            Name = name,
                            Slug = slug,
                            DisplayOrder = nextOrder,
                            IsVisible = true
                        };
                        db.Categories.Add(catEntity);
                        await db.SaveChangesAsync(ct);

                        await using (var uCmd = conn.CreateCommand())
                        {
                            uCmd.CommandText = """
                                UPDATE catalog.categories
                                SET short_code = @sc,
                                    item_id = @itemId,
                                    item_name = @itemName,
                                    metal_name = @metalName,
                                    purity_karat = @purity,
                                    hsn_code = @hsn
                                WHERE id = @id
                                """;
                            ErpSql.AddParam(uCmd, "sc", shortCode);
                            ErpSql.AddParam(uCmd, "itemId", itemId);
                            ErpSql.AddParam(uCmd, "itemName", itemName);
                            ErpSql.AddParam(uCmd, "metalName", metalName);
                            ErpSql.AddParam(uCmd, "purity", purityKarat);
                            ErpSql.AddParam(uCmd, "hsn", hsnCode);
                            ErpSql.AddParam(uCmd, "id", catEntity.Id);
                            await uCmd.ExecuteNonQueryAsync(ct);
                        }

                        var category = new CategoryMasterDto(
                            catEntity.Id, catEntity.Name, catEntity.Slug, catEntity.IconEmoji, catEntity.DisplayOrder, catEntity.IsVisible,
                            shortCode, itemId, itemName, metalName, purityKarat, hsnCode);
                        realtimeUpdates.Add((
                            RealtimeEventNames.CategoryUpserted,
                            new { category }));
                        imported++;
                    }
                    else if (e == "brand")
                    {
                        var name = Str(row, "name", "Name");
                        if (string.IsNullOrWhiteSpace(name)) throw new Exception("Brand Name is required");
                        var sc = ErpSql.CleanCode(Str(row, "shortCode", "code", "ShortCode"));
                        var slug = ErpSql.Slug(name);
                        var brand = await db.Brands.FirstOrDefaultAsync(b => b.Slug == slug, ct);
                        var brandId = brand?.Id ?? Guid.CreateVersion7();
                        if (!string.IsNullOrWhiteSpace(sc))
                        {
                            await using var dupCmd = conn.CreateCommand();
                            dupCmd.CommandText = """
                                SELECT 1 FROM catalog.brands
                                WHERE tenant_id = @t AND id <> @id AND upper(short_code) = @sc
                                LIMIT 1
                                """;
                            ErpSql.AddParam(dupCmd, "t", tenant.TenantId);
                            ErpSql.AddParam(dupCmd, "id", brandId);
                            ErpSql.AddParam(dupCmd, "sc", sc.ToUpperInvariant());
                            if (await dupCmd.ExecuteScalarAsync(ct) is not null)
                                throw new Exception($"Duplicate brand short code '{sc}'.");
                        }
                        if (brand is null)
                        {
                            brand = new Brand { Id = brandId, TenantId = tenant.TenantId, Name = name, Slug = slug };
                            db.Brands.Add(brand);
                            await db.SaveChangesAsync(ct);
                        }
                        await using var scCmd = conn.CreateCommand();
                        scCmd.CommandText = "UPDATE catalog.brands SET short_code = @sc WHERE id = @id";
                        ErpSql.AddParam(scCmd, "sc", sc);
                        ErpSql.AddParam(scCmd, "id", brand.Id);
                        await scCmd.ExecuteNonQueryAsync(ct);
                        realtimeUpdates.Add((
                            RealtimeEventNames.BrandUpserted,
                            new
                            {
                                brand = new BrandMasterDto(
                                    brand.Id, brand.Name, brand.Slug, sc)
                            }));
                        imported++;
                    }
                    else if (e == "gold_rates")
                    {
                        var metal = Str(row, "metal", "Metal");
                        var karat = Str(row, "karat", "purity", "Purity", "Karat");
                        var rate = Num(row, "ratePerGram", "RatePerGram", "rate");
                        if (string.IsNullOrWhiteSpace(metal) || string.IsNullOrWhiteSpace(karat) || rate <= 0)
                            throw new Exception("Metal, Purity, and RatePerGram > 0 are required.");
                        var normMetal = LiveRateBook.NormalizeMetal(metal);
                        if (normMetal is not ("gold" or "silver" or "platinum" or "diamond"))
                            throw new Exception($"Unsupported metal '{metal}'.");
                        var goldRate = new GoldRate
                        {
                            Id = Guid.CreateVersion7(),
                            TenantId = tenant.TenantId,
                            Metal = metal,
                            Karat = karat,
                            RatePerGramMinor = (long)Math.Round(rate * 100.0),
                            Source = "manual",
                            EffectiveAt = now,
                            SetBy = current.UserId
                        };
                        db.GoldRates.Add(goldRate);
                        await db.SaveChangesAsync(ct);
                        realtimeUpdates.Add((
                            RealtimeEventNames.GoldRateCreated,
                            new
                            {
                                rate = new
                                {
                                    goldRate.Id,
                                    goldRate.Metal,
                                    goldRate.Karat,
                                    goldRate.RatePerGramMinor,
                                    RatePerGram = goldRate.RatePerGramMinor / 100.0,
                                    RatePer10g = goldRate.RatePerGramMinor / 10.0,
                                    goldRate.Source,
                                    goldRate.EffectiveAt
                                }
                            }));
                        imported++;
                    }
                    else if (e == "erp_customers")
                    {
                        var name = Str(row, "name", "Name");
                        var phone = Str(row, "phone", "Phone", "mobile");
                        if (string.IsNullOrWhiteSpace(name) || string.IsNullOrWhiteSpace(phone))
                            throw new Exception("Name and Phone are required.");
                        var userId = await ErpSql.EnsureIdentityUserAsync(conn, tenant.TenantId, name, phone, Str(row, "email", "Email"), Roles.Customer, ct);
                        var customerId = Guid.CreateVersion7();
                        var email = Str(row, "email", "Email");
                        var firmName = Str(row, "firmName", "FirmName");
                        var gstin = Str(row, "gstin", "GSTIN").ToUpperInvariant();
                        var customerType = string.IsNullOrWhiteSpace(Str(row, "customerType"))
                            ? "B2B Retailer"
                            : Str(row, "customerType");
                        await using var cCmd = conn.CreateCommand();
                        cCmd.CommandText = """
                            INSERT INTO ordering.erp_customers (
                                id, tenant_id, user_id, name, firm_name, phone, email, gstin, customer_type, address, state, pincode
                            ) VALUES (
                                @id, @t, @u, @n, @fn, @ph, @em, @gst, @ct, @ad, @st, @pin
                            );
                            """;
                        ErpSql.AddParam(cCmd, "id", customerId);
                        ErpSql.AddParam(cCmd, "t", tenant.TenantId);
                        ErpSql.AddParam(cCmd, "u", userId);
                        ErpSql.AddParam(cCmd, "n", name);
                        ErpSql.AddParam(cCmd, "fn", firmName);
                        ErpSql.AddParam(cCmd, "ph", phone);
                        ErpSql.AddParam(cCmd, "em", email);
                        ErpSql.AddParam(cCmd, "gst", gstin);
                        ErpSql.AddParam(cCmd, "ct", customerType);
                        ErpSql.AddParam(cCmd, "ad", Str(row, "address", "Address"));
                        ErpSql.AddParam(cCmd, "st", Str(row, "state", "State"));
                        ErpSql.AddParam(cCmd, "pin", Str(row, "pincode", "Pincode"));
                        await cCmd.ExecuteNonQueryAsync(ct);
                        realtimeUpdates.Add((
                            RealtimeEventNames.ErpCustomerUpserted,
                            new
                            {
                                customer = new ErpCustomerDto(
                                    customerId, userId, name, firmName, phone, email, gstin,
                                    customerType, Str(row, "address", "Address"),
                                    Str(row, "state", "State"), Str(row, "pincode", "Pincode"),
                                    0, 0, now)
                            }));
                        imported++;
                    }
                    else if (e == "kaarigars")
                    {
                        var name = Str(row, "name", "Name");
                        var phone = Str(row, "phone", "Phone", "mobile");
                        if (string.IsNullOrWhiteSpace(name) || string.IsNullOrWhiteSpace(phone))
                            throw new Exception("Name and Phone are required.");
                        var userId = await ErpSql.EnsureIdentityUserAsync(conn, tenant.TenantId, name, phone, Str(row, "email", "Email"), Roles.Kaarigar, ct);
                        var kaarigarId = $"K-{Guid.CreateVersion7():N}"[..16];
                        var email = Str(row, "email", "Email");
                        var workshopName = Str(row, "workshopName", "Workshop");
                        var specialty = Str(row, "specialty", "Specialty");
                        var wastagePct = Num(row, "wastageAllowancePct", "wastage");
                        var rateMinor = (long)Math.Round(Num(row, "ratePerGram", "RatePerGram") * 100.0);
                        await using var kCmd = conn.CreateCommand();
                        kCmd.CommandText = """
                            INSERT INTO workshop.kaarigars (
                                id, tenant_id, user_id, name, phone, email, workshop_name, specialty, wastage_allowance_pct, rate_per_gram_minor
                            ) VALUES (@id, @t, @u, @n, @ph, @em, @wn, @sp, @wa, @rpg);
                            """;
                        ErpSql.AddParam(kCmd, "id", kaarigarId);
                        ErpSql.AddParam(kCmd, "t", tenant.TenantId);
                        ErpSql.AddParam(kCmd, "u", userId);
                        ErpSql.AddParam(kCmd, "n", name);
                        ErpSql.AddParam(kCmd, "ph", phone);
                        ErpSql.AddParam(kCmd, "em", email);
                        ErpSql.AddParam(kCmd, "wn", workshopName);
                        ErpSql.AddParam(kCmd, "sp", specialty);
                        ErpSql.AddParam(kCmd, "wa", wastagePct);
                        ErpSql.AddParam(kCmd, "rpg", rateMinor);
                        await kCmd.ExecuteNonQueryAsync(ct);
                        realtimeUpdates.Add((
                            RealtimeEventNames.WorkshopKaarigarUpserted,
                            new
                            {
                                kaarigar = new KaarigarDto(
                                    kaarigarId, userId, name, phone, email, workshopName,
                                    specialty, wastagePct, rateMinor, 0, true, now)
                            }));
                        imported++;
                    }
                    else if (e == "products")
                    {
                        var name = Str(row, "name", "Name", "itemName");
                        var metal = Str(row, "metal", "Metal");
                        var purity = Str(row, "purity", "Purity");
                        if (string.IsNullOrWhiteSpace(name) || string.IsNullOrWhiteSpace(metal) || string.IsNullOrWhiteSpace(purity))
                            throw new Exception("Name, Metal, and Purity are required.");

                        var sku = Str(row, "sku", "SKU");
                        if (string.IsNullOrWhiteSpace(sku))
                            sku = $"{ErpSql.CleanCode(metal)}-{ErpSql.CleanCode(name)}-{Random.Shared.Next(1000, 9999)}";

                        var brand = await db.Brands.FirstOrDefaultAsync(ct) ?? new Brand
                        {
                            Id = Guid.CreateVersion7(),
                            TenantId = tenant.TenantId,
                            Name = string.IsNullOrWhiteSpace(Str(row, "brand", "Brand")) ? "House" : Str(row, "brand", "Brand"),
                            Slug = "house"
                        };
                        if (db.Entry(brand).State == EntityState.Detached)
                        {
                            if (!await db.Brands.AnyAsync(b => b.Id == brand.Id, ct))
                            {
                                db.Brands.Add(brand);
                                await db.SaveChangesAsync(ct);
                            }
                        }

                        var cat = await db.Categories.FirstOrDefaultAsync(ct) ?? new Category
                        {
                            Id = Guid.CreateVersion7(),
                            TenantId = tenant.TenantId,
                            Name = string.IsNullOrWhiteSpace(Str(row, "design", "Design")) ? "Jewellery" : Str(row, "design", "Design"),
                            Slug = "jewellery",
                            DisplayOrder = 1,
                            IsVisible = true
                        };
                        if (db.Entry(cat).State == EntityState.Detached)
                        {
                            if (!await db.Categories.AnyAsync(c => c.Id == cat.Id, ct))
                            {
                                db.Categories.Add(cat);
                                await db.SaveChangesAsync(ct);
                            }
                        }

                        var sellerId = await ResolveDefaultSellerIdAsync(conn, tenant.TenantId, ct);
                        var pid = Guid.CreateVersion7();
                        var grossMg = (int)Math.Round(Num(row, "grossWeightGrams", "grossWeight") * 1000.0);
                        var tare1Mg = (int)Math.Round(Num(row, "tareWeight1Grams", "tare1") * 1000.0);
                        var tare2Mg = (int)Math.Round(Num(row, "tareWeight2Grams", "tare2") * 1000.0);
                        var stoneMg = (int)Math.Round(Num(row, "stoneWeightGrams", "stoneWeight") * 1000.0);
                        var netMg = Math.Max(0, grossMg - tare1Mg - tare2Mg - stoneMg);
                        var priceMinor = (long)Math.Round(Math.Max(0, Num(row, "unitPrice", "price", "UnitPrice")) * 100.0);

                        var pricingMode = netMg > 0 ? "weight_based" : "fixed";
                        var itemStr = Str(row, "itemName", "item");
                        var designStr = Str(row, "designName", "design");
                        await using var pCmd = conn.CreateCommand();
                        pCmd.CommandText = """
                            INSERT INTO catalog.products (
                                id, tenant_id, seller_id, brand_id, category_id, sku, slug, name, seo_title, description,
                                pricing_mode, price_minor, mrp_minor, price_usd_minor, hsn_code, status,
                                minimum_order_quantity, delivery_days, rating_sum, review_count,
                                family, style, audience, occasions, highlights, search_text,
                                metal, purity, gross_weight_mg, net_weight_mg,
                                making_charge_kind, making_charge_value, stone_value_minor,
                                item_name, design_name, floor_name, tare_weight1_mg, tare_weight2_mg,
                                stone_weight_mg, wastage_percent, stock_status,
                                batch_id, batch_number, created_by_user_id, created_by_name, huid, dynamic_live_pricing, created_at, updated_at
                            ) VALUES (
                                @id, @t, @sel, @bid, @cid, @sku, @slug, @name, @name, @desc,
                                @pmode, @up, @up, 0, @hsn, 'draft',
                                1, 7, 0, 0,
                                @fam, @sty, 'All', ARRAY[]::text[], ARRAY[]::text[], @stxt,
                                @met, @pur, @gmg, @nmg,
                                'per_gram', @mc, @sc,
                                @item, @des, @fl, @t1, @t2,
                                @sw, @wa, 'available',
                                @bid2, @bn, @uid, @un, @huid, @dlp, @now, @now
                            );
                            """;
                        ErpSql.AddParam(pCmd, "id", pid);
                        ErpSql.AddParam(pCmd, "t", tenant.TenantId);
                        ErpSql.AddParam(pCmd, "sel", sellerId);
                        ErpSql.AddParam(pCmd, "bid", brand.Id);
                        ErpSql.AddParam(pCmd, "cid", cat.Id);
                        ErpSql.AddParam(pCmd, "sku", sku);
                        ErpSql.AddParam(pCmd, "slug", ErpSql.Slug($"{name}-{sku}"));
                        ErpSql.AddParam(pCmd, "name", name);
                        ErpSql.AddParam(pCmd, "desc", Str(row, "description", "notes"));
                        ErpSql.AddParam(pCmd, "pmode", pricingMode);
                        ErpSql.AddParam(pCmd, "up", priceMinor);
                        ErpSql.AddParam(pCmd, "hsn", string.IsNullOrWhiteSpace(Str(row, "hsnCode", "hsn")) ? "7113" : Str(row, "hsnCode", "hsn"));
                        ErpSql.AddParam(pCmd, "fam", string.IsNullOrWhiteSpace(itemStr) ? "Jewellery" : itemStr);
                        ErpSql.AddParam(pCmd, "sty", string.IsNullOrWhiteSpace(designStr) ? "Classic" : designStr);
                        ErpSql.AddParam(pCmd, "stxt", $"{name} {sku} {metal} {purity} {itemStr} {designStr}");
                        ErpSql.AddParam(pCmd, "met", metal);
                        ErpSql.AddParam(pCmd, "pur", purity);
                        ErpSql.AddParam(pCmd, "gmg", grossMg > 0 ? grossMg : (int?)null);
                        ErpSql.AddParam(pCmd, "nmg", netMg > 0 ? netMg : (int?)null);
                        ErpSql.AddParam(pCmd, "mc", (long)Math.Round(Num(row, "makingCharge", "mc") * 100.0));
                        ErpSql.AddParam(pCmd, "sc", (long)Math.Round(Num(row, "stoneCharge", "stoneValue") * 100.0));
                        ErpSql.AddParam(pCmd, "item", itemStr);
                        ErpSql.AddParam(pCmd, "des", designStr);
                        ErpSql.AddParam(pCmd, "fl", Str(row, "floorName", "floor"));
                        ErpSql.AddParam(pCmd, "t1", tare1Mg);
                        ErpSql.AddParam(pCmd, "t2", tare2Mg);
                        ErpSql.AddParam(pCmd, "sw", stoneMg);
                        ErpSql.AddParam(pCmd, "wa", Num(row, "wastagePercent", "wa"));
                        ErpSql.AddParam(pCmd, "bid2", Guid.Parse(batchIdStr));
                        ErpSql.AddParam(pCmd, "bn", batchNum);
                        ErpSql.AddParam(pCmd, "uid", current.UserId);
                        ErpSql.AddParam(pCmd, "un", await ErpSql.ResolveUserNameAsync(db, current.UserId, ct));
                        ErpSql.AddParam(pCmd, "huid", Str(row, "huid", "HUID"));
                        ErpSql.AddParam(pCmd, "dlp", pricingMode == "weight_based");
                        ErpSql.AddParam(pCmd, "now", now);
                        await pCmd.ExecuteNonQueryAsync(ct);

                        await using var slCmd = conn.CreateCommand();
                        slCmd.CommandText = "INSERT INTO catalog.stock_levels (product_id, track_inventory, on_hand, reserved, low_stock_threshold, updated_at) VALUES (@pid, true, 1, 0, 0, @now) ON CONFLICT (product_id) DO NOTHING;";
                        ErpSql.AddParam(slCmd, "pid", pid);
                        ErpSql.AddParam(slCmd, "now", now);
                        await slCmd.ExecuteNonQueryAsync(ct);

                        var imageUrl = Str(row, "imageUrl", "ImageUrl", "image_url", "image");
                        Guid? importedMediaId = null;
                        var importedImages = Array.Empty<string>();
                        if (!string.IsNullOrWhiteSpace(imageUrl))
                        {
                            importedMediaId = await TryImportImageFromUrlAsync(conn, tenant.TenantId, pid, name, imageUrl, now, ct);
                            if (importedMediaId.HasValue)
                                importedImages = new[] { $"/api/images/{importedMediaId.Value}" };
                        }
                        var productSnapshot = new
                        {
                            id = pid,
                            sku,
                            name,
                            brand = brand.Name,
                            category = cat.Name,
                            metal,
                            purity,
                            price = priceMinor / 100.0,
                            mrp = priceMinor / 100.0,
                            stock = 1,
                            onHand = 1,
                            inStock = true,
                            ownerId = sellerId.ToString(),
                            slug = ErpSql.Slug($"{name}-{sku}"),
                            description = Str(row, "description", "notes"),
                            images = importedImages,
                            imageMediaId = importedMediaId?.ToString(),
                            family = string.IsNullOrWhiteSpace(itemStr) ? "Jewellery" : itemStr,
                            style = string.IsNullOrWhiteSpace(designStr) ? "Classic" : designStr,
                            audience = "All",
                            isPublished = false,
                            createdAt = now
                        };
                        realtimeUpdates.Add((
                            RealtimeEventNames.OwnerProductCreated,
                            new { product = productSnapshot }));
                        importedGrossGrams += grossMg / 1000.0;
                        importedNetGrams += netMg / 1000.0;
                        imported++;
                    }
                    else if (e == "workshop_orders")
                    {
                        var kaarigarHint = Str(row, "kaarigarId", "KaarigarId", "kaarigarName", "KaarigarName", "kaarigar");
                        if (string.IsNullOrWhiteSpace(kaarigarHint))
                            throw new Exception("KaarigarName or KaarigarId is required.");

                        string kid = "", kname = "";
                        await using (var kCmd = conn.CreateCommand())
                        {
                            kCmd.CommandText = """
                                SELECT id, name FROM workshop.kaarigars
                                WHERE tenant_id = @t AND is_active = true
                                  AND (id = @q OR lower(name) = lower(@q) OR phone = @q)
                                LIMIT 1
                                """;
                            ErpSql.AddParam(kCmd, "t", tenant.TenantId);
                            ErpSql.AddParam(kCmd, "q", kaarigarHint);
                            await using var kr = await kCmd.ExecuteReaderAsync(ct);
                            if (!await kr.ReadAsync(ct))
                                throw new Exception($"Active kaarigar '{kaarigarHint}' not found.");
                            kid = ErpSql.S(kr, 0);
                            kname = ErpSql.S(kr, 1);
                        }

                        var woId = Guid.CreateVersion7();
                        var rawOrderNum = Str(row, "orderNumber", "OrderNumber");
                        var woNum = string.IsNullOrWhiteSpace(rawOrderNum)
                            ? $"WO-{now:yyyyMMdd}-{Random.Shared.Next(100, 999)}"
                            : rawOrderNum.ToUpperInvariant();
                        var rawStatus = Str(row, "status", "Status").ToLowerInvariant();
                        var status = rawStatus is "issued" or "in_progress" or "draft" or "partially_delivered" or "consumed" or "settled" or "closed" or "redesigning" or "cancelled"
                            ? rawStatus
                            : "issued";
                        var issuedG = Math.Max(0, Num(row, "issuedWtG", "IssuedWtG", "issuedWeightGrams"));
                        var issuedMg = (int)Math.Round(issuedG * 1000.0);
                        var custName = Str(row, "customerName", "CustomerName");
                        var metal = Str(row, "metal", "Metal");
                        var purity = Str(row, "purity", "Purity");
                        var notes = Str(row, "notes", "Notes");

                        await using var woCmd = conn.CreateCommand();
                        woCmd.CommandText = """
                            INSERT INTO workshop.orders (
                                id, tenant_id, order_number, customer_name, kaarigar_id, kaarigar_name,
                                status, metal, purity, issued_weight_mg, notes, created_by_user_id, issued_at
                            ) VALUES (
                                @id, @t, @on, @cn, @kid, @kn, @st, @met, @pur, @iw, @notes, @uid, @now
                            );
                            """;
                        ErpSql.AddParam(woCmd, "id", woId);
                        ErpSql.AddParam(woCmd, "t", tenant.TenantId);
                        ErpSql.AddParam(woCmd, "on", woNum);
                        ErpSql.AddParam(woCmd, "cn", custName);
                        ErpSql.AddParam(woCmd, "kid", kid);
                        ErpSql.AddParam(woCmd, "kn", kname);
                        ErpSql.AddParam(woCmd, "st", status);
                        ErpSql.AddParam(woCmd, "met", metal);
                        ErpSql.AddParam(woCmd, "pur", purity);
                        ErpSql.AddParam(woCmd, "iw", issuedMg);
                        ErpSql.AddParam(woCmd, "notes", notes);
                        ErpSql.AddParam(woCmd, "uid", current.UserId);
                        ErpSql.AddParam(woCmd, "now", now);
                        await woCmd.ExecuteNonQueryAsync(ct);

                        imported++;
                    }
                    else
                    {
                        throw new Exception($"Unsupported import entity '{entity}'.");
                    }
                }
                catch (Exception ex)
                {
                    failed++;
                    errors.Add($"Row {i + 1}: {ex.Message}");
                }
            }

            if (e == "products" && !string.IsNullOrWhiteSpace(batchIdStr))
            {
                var batchId = Guid.Parse(batchIdStr);
                await using var closeBatch = conn.CreateCommand();
                closeBatch.CommandText = "UPDATE catalog.stock_entry_batches SET status = 'closed', closed_at = now() WHERE id = @bid";
                ErpSql.AddParam(closeBatch, "bid", batchId);
                await closeBatch.ExecuteNonQueryAsync(ct);
                var closedAt = DateTime.UtcNow;
                var batch = new StockBatchDto(
                    batchId, batchNum, "Excel Bulk Import", "excel_import", "open", "",
                    batchCreatedByName, now, null, imported, importedGrossGrams,
                    importedNetGrams);
                realtimeUpdates.Add((
                    RealtimeEventNames.StockBatchCreated,
                    new { batch }));
                realtimeUpdates.Add((
                    RealtimeEventNames.StockBatchClosed,
                    new { id = batchId, closedAt }));
            }

            await cache.InvalidateTagsAsync(
                CatalogCacheTags.ForTenant(tenant.TenantId),
                CatalogCacheTags.MastersForTenant(tenant.TenantId));
            foreach (var update in realtimeUpdates)
            {
                await realtime.PublishToSellerAsync(
                    tenant, current, update.EventType, update.Payload);
            }
            var result = new { entity = e, imported, failed, batchNumber = batchNum, errors };
            await audit.WriteAsync("erp.excel_import", e, null, null, new { imported, failed, batchNum }, ct);
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.ErpImportCompleted, result);
            return Results.Ok(result);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<(string Id, string Code, string Name, string PayloadJson)> BuildCanonicalMasterImportAsync(
        DbConnection conn,
        Guid tenantId,
        string kind,
        JsonElement row,
        CancellationToken ct)
    {
        var id = $"{kind[..Math.Min(3, kind.Length)]}-{Guid.CreateVersion7():N}";
        string code = "";
        string name = "";
        object payloadObj;

        switch (kind)
        {
            case "purity":
            {
                name = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "Name", "name", "PurityName"));
                if (string.IsNullOrWhiteSpace(name)) throw new Exception("Purity Name is required.");
                var shortCode = MasterDataEndpoints.NormalizeMasterTextValue(
                    Str(row, "ShortCode", "shortCode", "code", "Code", "karat", "Karat"));
                var fineRaw = Str(row, "Fineness", "fineness", "Melt");
                var fineness = 0;
                if (!string.IsNullOrWhiteSpace(fineRaw))
                {
                    if (!int.TryParse(fineRaw, out fineness) || fineness <= 0 || fineness > 1000)
                        throw new Exception($"Fineness '{fineRaw}' must be a whole number between 1 and 1000.");
                }
                var hallmark = Str(row, "HallmarkStandard", "hallmarkStandard", "Hallmark");
                var desc = Str(row, "Description", "description");
                code = shortCode;
                payloadObj = new
                {
                    metalId = "",
                    karat = shortCode,
                    fineness,
                    hallmarkStandard = hallmark,
                    description = desc
                };
                break;
            }
            case "location":
            {
                name = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "Name", "name", "FloorName"));
                if (string.IsNullOrWhiteSpace(name)) throw new Exception("Floor Name is required.");
                code = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "ShortCode", "shortCode", "code", "Code")).ToUpperInvariant();
                var areaType = Str(row, "AreaType", "areaType");
                var cap = Num(row, "CapacityKg", "capacityKg");
                payloadObj = new { code, areaType, capacityKg = cap, securityLevel = "" };
                break;
            }
            case "hsn":
            {
                code = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "Code", "code", "HsnCode"));
                if (string.IsNullOrWhiteSpace(code)) throw new Exception("HSN Code is required.");
                var catName = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "Name", "name", "CategoryName"));
                var desc = Str(row, "Description", "description");
                name = !string.IsNullOrWhiteSpace(catName) ? catName : (!string.IsNullOrWhiteSpace(desc) ? desc : code);
                var gstRaw = Str(row, "GstPercent", "gstPercent", "GST");
                var gst = 0.0;
                if (!string.IsNullOrWhiteSpace(gstRaw) && (!double.TryParse(gstRaw, out gst) || gst < 0))
                    throw new Exception($"Invalid GST % '{gstRaw}'.");
                payloadObj = new
                {
                    code,
                    categoryName = catName,
                    description = desc,
                    gstPercent = gst,
                    cgstPercent = gst / 2.0,
                    sgstPercent = gst / 2.0,
                    igstPercent = gst
                };
                break;
            }
            case "metal":
            {
                name = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "Name", "name", "MetalName"));
                if (string.IsNullOrWhiteSpace(name)) throw new Exception("Metal Name is required.");
                code = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "ShortCode", "shortCode", "code", "Code")).ToUpperInvariant();
                var iconEmoji = Str(row, "IconEmoji", "iconEmoji", "Icon");
                var colorHex = Str(row, "ColorHex", "colorHex", "Color");
                var purityKarat = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "PurityKarat", "purityKarat", "DefaultPurity"));
                var hsnCode = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "HsnCode", "hsnCode", "DefaultHsn"));
                var purityId = "";
                if (!string.IsNullOrWhiteSpace(purityKarat))
                {
                    await using var pCmd = conn.CreateCommand();
                    pCmd.CommandText = """
                        SELECT id FROM catalog.purity_masters
                        WHERE tenant_id = @t AND (lower(trim(code)) = lower(@q) OR lower(trim(name)) = lower(@q))
                        LIMIT 1
                        """;
                    ErpSql.AddParam(pCmd, "t", tenantId);
                    ErpSql.AddParam(pCmd, "q", purityKarat);
                    purityId = (await pCmd.ExecuteScalarAsync(ct))?.ToString() ?? "";
                }
                payloadObj = new
                {
                    shortCode = code,
                    iconEmoji,
                    purityId,
                    purityKarat,
                    hsnId = "",
                    hsnCode,
                    colorHex
                };
                break;
            }
            case "item":
            {
                name = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "Name", "name", "ItemName"));
                if (string.IsNullOrWhiteSpace(name)) throw new Exception("Item Name is required.");
                code = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "ShortCode", "shortCode", "code", "Code")).ToUpperInvariant();
                var metalName = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "MetalName", "metalName", "Metal"));
                var purityKarat = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "PurityKarat", "purityKarat", "Purity"));
                var hsnCode = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "HsnCode", "hsnCode", "HSN"));
                var desc = Str(row, "Description", "description");
                var metalId = "";
                if (!string.IsNullOrWhiteSpace(metalName))
                {
                    await using var mCmd = conn.CreateCommand();
                    mCmd.CommandText = """
                        SELECT id,
                               COALESCE(payload->>'purityKarat', ''),
                               COALESCE(payload->>'hsnCode', '')
                        FROM catalog.metal_masters
                        WHERE tenant_id = @t AND lower(trim(name)) = lower(@m)
                        LIMIT 1
                        """;
                    ErpSql.AddParam(mCmd, "t", tenantId);
                    ErpSql.AddParam(mCmd, "m", metalName);
                    await using var mr = await mCmd.ExecuteReaderAsync(ct);
                    if (await mr.ReadAsync(ct))
                    {
                        metalId = ErpSql.S(mr, 0);
                        if (string.IsNullOrWhiteSpace(purityKarat)) purityKarat = ErpSql.S(mr, 1);
                        if (string.IsNullOrWhiteSpace(hsnCode)) hsnCode = ErpSql.S(mr, 2);
                    }
                }
                payloadObj = new { shortCode = code, metalId, metalName, purityKarat, hsnCode, description = desc };
                break;
            }
            case "stone":
            {
                name = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "Name", "name", "StoneType", "stoneType"));
                if (string.IsNullOrWhiteSpace(name)) throw new Exception("Stone Name is required.");
                var clarity = Str(row, "Clarity", "clarity");
                var colorGrade = Str(row, "ColorGrade", "colorGrade", "Color");
                var cutGrade = Str(row, "CutGrade", "cutGrade", "Cut");
                var cert = Str(row, "DefaultCertAgency", "defaultCertAgency", "CertAgency");
                code = cert;
                payloadObj = new { stoneType = name, clarity, colorGrade, cutGrade, defaultCertAgency = cert };
                break;
            }
            case "shade":
            {
                name = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "Name", "name", "ShadeName"));
                if (string.IsNullOrWhiteSpace(name)) throw new Exception("Shade Name is required.");
                var finishType = Str(row, "FinishType", "finishType", "Finish");
                var colorHex = Str(row, "ColorHex", "colorHex", "Color");
                code = name;
                payloadObj = new { finishType, colorHex, isBestseller = false };
                break;
            }
            case "size":
            {
                var category = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "Category", "category", "ItemName", "itemName", "Item"));
                name = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "Name", "name", "SizeLabel", "sizeLabel"));
                if (string.IsNullOrWhiteSpace(name)) throw new Exception("Size Name is required.");
                var standardMm = Str(row, "StandardMm", "standardMm", "Measurement");
                var gender = MasterDataEndpoints.NormalizeMasterTextValue(Str(row, "Gender", "gender"));
                code = category;
                payloadObj = new { category, sizeLabel = name, standardMm, gender };
                break;
            }
            default:
                throw new Exception($"Unsupported master kind '{kind}'.");
        }

        return (id, code, name, JsonSerializer.Serialize(payloadObj));
    }

    private static string NormalizeJsonKey(string key) =>
        new(key.Where(char.IsLetterOrDigit).Select(char.ToLowerInvariant).ToArray());

    private static bool TryGetNormalizedProperty(JsonElement obj, string key, out JsonElement prop)
    {
        if (obj.TryGetProperty(key, out prop)) return true;
        var normTarget = NormalizeJsonKey(key);
        if (obj.ValueKind == JsonValueKind.Object)
        {
            foreach (var p in obj.EnumerateObject())
            {
                if (NormalizeJsonKey(p.Name) == normTarget)
                {
                    prop = p.Value;
                    return true;
                }
            }
        }
        prop = default;
        return false;
    }

    private static string Str(JsonElement obj, params string[] keys)
    {
        foreach (var k in keys)
        {
            if (TryGetNormalizedProperty(obj, k, out var p) &&
                p.ValueKind is JsonValueKind.String or JsonValueKind.Number)
                return p.ToString().Trim();
        }
        return "";
    }

    private static double Num(JsonElement obj, params string[] keys)
    {
        foreach (var k in keys)
        {
            if (TryGetNormalizedProperty(obj, k, out var p))
            {
                if (p.ValueKind == JsonValueKind.Number && p.TryGetDouble(out var d)) return d;
                if (p.ValueKind == JsonValueKind.String && double.TryParse(p.GetString(), out var ds)) return ds;
            }
        }
        return 0;
    }

    private static async Task<HashSet<Guid>> ResolveCustomerEntityIdsAsync(
        CatalogDbContext db, Guid tenantId, Guid userId, CancellationToken ct)
    {
        var ids = new HashSet<Guid>();
        if (!db.Database.IsRelational()) return ids;
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            string phoneDigits = "";
            await using (var pCmd = conn.CreateCommand())
            {
                pCmd.CommandText = "SELECT COALESCE(phone,'') FROM identity.users WHERE id = @u LIMIT 1";
                ErpSql.AddParam(pCmd, "u", userId);
                var raw = (await pCmd.ExecuteScalarAsync(ct))?.ToString() ?? "";
                var digits = new string(raw.Where(char.IsDigit).ToArray());
                phoneDigits = digits.Length > 10 ? digits[^10..] : digits;
            }

            var toBackfill = new List<Guid>();
            await using (var cmd = conn.CreateCommand())
            {
                cmd.CommandText = """
                    SELECT id, user_id FROM ordering.erp_customers
                    WHERE tenant_id = @t
                      AND (
                        user_id = @u
                        OR (@ph <> '' AND right(regexp_replace(COALESCE(phone,''), '\D', '', 'g'), 10) = @ph)
                      )
                    ORDER BY created_at DESC
                    """;
                ErpSql.AddParam(cmd, "t", tenantId);
                ErpSql.AddParam(cmd, "u", userId);
                ErpSql.AddParam(cmd, "ph", phoneDigits);
                await using var r = await cmd.ExecuteReaderAsync(ct);
                while (await r.ReadAsync(ct))
                {
                    var cid = ErpSql.G(r, 0);
                    ids.Add(cid);
                    if (r.IsDBNull(1)) toBackfill.Add(cid);
                }
            }

            foreach (var cid in toBackfill)
            {
                await using var bf = conn.CreateCommand();
                bf.CommandText = "UPDATE ordering.erp_customers SET user_id = @u WHERE id = @cid AND user_id IS NULL";
                ErpSql.AddParam(bf, "u", userId);
                ErpSql.AddParam(bf, "cid", cid);
                await bf.ExecuteNonQueryAsync(ct);
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return ids;
    }

    private static async Task<Guid> ResolveDefaultSellerIdAsync(DbConnection conn, Guid tenantId, CancellationToken ct)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = "SELECT id FROM identity.sellers WHERE tenant_id = @t ORDER BY is_platform DESC, id LIMIT 1";
        ErpSql.AddParam(cmd, "t", tenantId);
        var res = await cmd.ExecuteScalarAsync(ct);
        if (res is Guid g && g != Guid.Empty) return g;
        return Guid.Parse("00000000-0000-0000-0000-000000000001");
    }

    private static async Task InsertPaymentLogAsync(
        DbConnection conn,
        Guid tenantId,
        Guid? orderId,
        string orderNumber,
        string invoiceNumber,
        Guid? customerId,
        string customerName,
        long amountMinor,
        long remainingDueMinor,
        string paymentType,
        string paymentMode,
        string referenceNo,
        Guid? collectedByUserId,
        string collectedByName,
        string notes,
        CancellationToken ct)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = """
            INSERT INTO ordering.customer_payment_logs (
                id, tenant_id, order_id, order_number, invoice_number,
                customer_id, customer_name, amount_minor, remaining_due_minor,
                payment_type, payment_mode, reference_no, receipt_no,
                collected_by_user_id, collected_by_name, paid_at, notes
            ) VALUES (
                @id, @t, @oid, @on, @inv, @cid, @cn, @amt, @rem,
                @pt, @pm, @ref, @rcp, @uid, @uname, now(), @notes
            );
            """;
        ErpSql.AddParam(cmd, "id", Guid.CreateVersion7());
        ErpSql.AddParam(cmd, "t", tenantId);
        ErpSql.AddParam(cmd, "oid", orderId);
        ErpSql.AddParam(cmd, "on", orderNumber);
        ErpSql.AddParam(cmd, "inv", invoiceNumber);
        ErpSql.AddParam(cmd, "cid", customerId);
        ErpSql.AddParam(cmd, "cn", customerName);
        ErpSql.AddParam(cmd, "amt", amountMinor);
        ErpSql.AddParam(cmd, "rem", remainingDueMinor);
        ErpSql.AddParam(cmd, "pt", paymentType);
        ErpSql.AddParam(cmd, "pm", paymentMode);
        ErpSql.AddParam(cmd, "ref", referenceNo);
        ErpSql.AddParam(cmd, "rcp", $"RCP-{DateTime.UtcNow:yyMMdd}-{Random.Shared.Next(100, 999)}");
        ErpSql.AddParam(cmd, "uid", collectedByUserId);
        ErpSql.AddParam(cmd, "uname", collectedByName);
        ErpSql.AddParam(cmd, "notes", notes);
        await cmd.ExecuteNonQueryAsync(ct);
    }

    private static async Task<List<ErpCustomerDto>> ReadErpCustomersAsync(
        CatalogDbContext db, Guid tenantId, CancellationToken ct)
    {
        var list = new List<ErpCustomerDto>();
        if (!db.Database.IsRelational()) return list;
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT id, user_id, name, firm_name, phone, email, gstin,
                       customer_type, address, state, pincode, credit_limit_minor, loyalty_points, created_at
                FROM ordering.erp_customers
                WHERE tenant_id = @t
                ORDER BY created_at DESC
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                list.Add(new ErpCustomerDto(
                    ErpSql.G(r, 0), ErpSql.GN(r, 1), ErpSql.S(r, 2), ErpSql.S(r, 3), ErpSql.S(r, 4),
                    ErpSql.S(r, 5), ErpSql.S(r, 6), ErpSql.S(r, 7), ErpSql.S(r, 8), ErpSql.S(r, 9),
                    ErpSql.S(r, 10), ErpSql.L(r, 11) / 100.0, ErpSql.I(r, 12), ErpSql.DT(r, 13)));
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return list;
    }

    internal static async Task<List<ErpCustomerOrderDto>> ReadCustomerOrdersAsync(
        CatalogDbContext db, Guid tenantId, string? kind, Guid? customerId, CancellationToken ct)
    {
        var list = new List<ErpCustomerOrderDto>();
        if (!db.Database.IsRelational()) return list;
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var itemsByOrder = new Dictionary<Guid, List<ErpOrderItemDto>>();
            await using (var iCmd = conn.CreateCommand())
            {
                iCmd.CommandText = """
                    SELECT oi.id, oi.order_id, oi.product_id, oi.sku, oi.name, oi.brand, oi.hsn_code,
                           oi.quantity, oi.unit_price_minor, oi.line_net_minor, oi.tax_minor, oi.cancelled,
                           COALESCE(p.stock_status,'available'), p.metal, p.purity,
                           COALESCE(p.net_weight_mg,0), COALESCE(p.gross_weight_mg,0),
                           COALESCE(p.wastage_percent,0), p.making_charge_kind,
                           COALESCE(p.making_charge_value,0), COALESCE(p.stone_value_minor,0),
                           COALESCE(oi.delivered_quantity, 0)
                    FROM ordering.order_items oi
                    JOIN ordering.orders o ON o.id = oi.order_id
                    LEFT JOIN catalog.products p ON p.id = oi.product_id
                    WHERE o.tenant_id = @t
                    """;
                ErpSql.AddParam(iCmd, "t", tenantId);
                await using var ir = await iCmd.ExecuteReaderAsync(ct);
                while (await ir.ReadAsync(ct))
                {
                    var oid = ErpSql.G(ir, 1);
                    if (!itemsByOrder.TryGetValue(oid, out var items))
                    {
                        items = new List<ErpOrderItemDto>();
                        itemsByOrder[oid] = items;
                    }
                    items.Add(new ErpOrderItemDto(
                        ErpSql.G(ir, 0), ErpSql.G(ir, 2), ErpSql.S(ir, 3), ErpSql.S(ir, 4),
                        ErpSql.S(ir, 5), ErpSql.S(ir, 6), ErpSql.I(ir, 7),
                        ErpSql.L(ir, 8) / 100.0, ErpSql.L(ir, 9) / 100.0, ErpSql.L(ir, 10) / 100.0,
                        ErpSql.B(ir, 11), ErpSql.S(ir, 12), ErpSql.S(ir, 13), ErpSql.S(ir, 14),
                        ErpSql.I(ir, 15) / 1000.0, ErpSql.I(ir, 16) / 1000.0, ErpSql.D(ir, 17),
                        ErpSql.S(ir, 18), ErpSql.L(ir, 19) / 100.0, ErpSql.L(ir, 20) / 100.0,
                        ErpSql.I(ir, 21)));
                }
            }

            var logs = await ReadPaymentLogsAsync(db, tenantId, null, ct);
            var logsByOrder = logs
                .Where(l => l.OrderId.HasValue)
                .GroupBy(l => l.OrderId!.Value)
                .ToDictionary(g => g.Key, g => g.ToList());

            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT o.id, o.order_number, o.customer_id, o.customer_name,
                       COALESCE(ec.phone, ''), COALESCE(o.order_kind, 'standard'), COALESCE(o.rate_mode, 'fixed_rate'),
                       COALESCE(o.locked_rate_per_gram_minor, 0), o.rate_locked_at,
                       COALESCE(o.billed_rate_per_gram_minor, 0),
                       CASE o.status WHEN 0 THEN 'placed' WHEN 1 THEN 'confirmed' WHEN 2 THEN 'packed' WHEN 3 THEN 'shipped' WHEN 4 THEN 'out_for_delivery' WHEN 5 THEN 'delivered' WHEN 6 THEN 'cancelled' WHEN 7 THEN 'returned' ELSE o.status::text END,
                       o.payment_status,
                       o.subtotal_minor, o.tax_minor, o.total_minor,
                       COALESCE(o.paid_amount_minor, 0), COALESCE(o.balance_due_minor, 0),
                       COALESCE(o.old_gold_deduction_minor, 0), o.due_since_date, o.due_date, o.hold_expires_at,
                       o.billed_at, COALESCE(o.invoice_number, ''), COALESCE(o.all_items_received, true),
                       o.placed_at, COALESCE(o.custom_spec::text, '{}'),
                       o.expected_delivery_date, o.revised_delivery_date,
                       COALESCE(o.delivery_status, 'pending'),
                       COALESCE((SELECT STRING_AGG(wo.order_number, ', ' ORDER BY wo.issued_at DESC)
                                 FROM workshop.orders wo
                                 WHERE wo.tenant_id = o.tenant_id
                                   AND (wo.customer_order_id = o.id
                                        OR (COALESCE(o.erp_order_number, '') <> '' AND wo.erp_order_number = o.erp_order_number))), ''),
                       COALESCE(o.erp_order_number, '')
                FROM ordering.orders o
                LEFT JOIN ordering.erp_customers ec ON ec.id = o.customer_id
                WHERE o.tenant_id = @t
                  AND (@kd = '' OR lower(COALESCE(o.order_kind, 'standard')) = lower(@kd))
                  AND (CAST(@cid AS uuid) IS NULL OR o.customer_id = @cid)
                ORDER BY o.placed_at DESC
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            ErpSql.AddParam(cmd, "kd", (kind ?? "").Trim());
            ErpSql.AddParam(cmd, "cid", customerId);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            var nowDate = DateTime.UtcNow.Date;
            while (await r.ReadAsync(ct))
            {
                var id = ErpSql.G(r, 0);
                var dueMinor = ErpSql.L(r, 16);
                var dueSince = ErpSql.DTN(r, 18);
                var dueDays = (dueMinor > 0 && dueSince.HasValue)
                    ? Math.Max(0, (int)(nowDate - dueSince.Value.Date).TotalDays)
                    : 0;
                using var specDoc = JsonDocument.Parse(string.IsNullOrWhiteSpace(ErpSql.S(r, 25)) ? "{}" : ErpSql.S(r, 25));

                list.Add(new ErpCustomerOrderDto(
                    id, ErpSql.S(r, 1), ErpSql.G(r, 2), ErpSql.S(r, 3), ErpSql.S(r, 4),
                    ErpSql.S(r, 5), ErpSql.S(r, 6), ErpSql.L(r, 7) / 100.0, ErpSql.DTN(r, 8),
                    ErpSql.L(r, 9) / 100.0, ErpSql.S(r, 10), ErpSql.S(r, 11),
                    ErpSql.L(r, 12) / 100.0, ErpSql.L(r, 13) / 100.0, ErpSql.L(r, 14) / 100.0,
                    ErpSql.L(r, 15) / 100.0, dueMinor / 100.0, ErpSql.L(r, 17) / 100.0,
                    dueSince, dueDays, ErpSql.DTN(r, 19), ErpSql.DTN(r, 20),
                    ErpSql.DTN(r, 21), ErpSql.S(r, 22), ErpSql.B(r, 23), ErpSql.DT(r, 24),
                    specDoc.RootElement.Clone(),
                    itemsByOrder.TryGetValue(id, out var items) ? items : Array.Empty<ErpOrderItemDto>(),
                    logsByOrder.TryGetValue(id, out var plogs) ? plogs : Array.Empty<CustomerPaymentLogDto>(),
                    ErpSql.DTN(r, 26), ErpSql.DTN(r, 27), ErpSql.S(r, 28),
                    itemsByOrder.TryGetValue(id, out var deliveryItems)
                        ? deliveryItems.Sum(item => item.DeliveredQuantity)
                        : 0,
                    itemsByOrder.TryGetValue(id, out var totalItems)
                        ? totalItems.Where(item => !item.Cancelled).Sum(item => item.Quantity)
                        : 0,
                    ErpSql.S(r, 29),
                    ErpSql.S(r, 30)));
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return list;
    }

    private static async Task<List<CustomerPaymentLogDto>> ReadPaymentLogsAsync(
        CatalogDbContext db, Guid tenantId, Guid? orderId, CancellationToken ct)
    {
        var list = new List<CustomerPaymentLogDto>();
        if (!db.Database.IsRelational()) return list;
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT id, order_id, order_number, invoice_number, customer_id, customer_name,
                       amount_minor, remaining_due_minor, payment_type, payment_mode,
                       reference_no, receipt_no, collected_by_name, paid_at, notes
                FROM ordering.customer_payment_logs
                WHERE tenant_id = @t AND (CAST(@oid AS uuid) IS NULL OR order_id = @oid)
                ORDER BY paid_at DESC
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            ErpSql.AddParam(cmd, "oid", orderId);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                list.Add(new CustomerPaymentLogDto(
                    ErpSql.G(r, 0), ErpSql.GN(r, 1), ErpSql.S(r, 2), ErpSql.S(r, 3),
                    ErpSql.GN(r, 4), ErpSql.S(r, 5), ErpSql.L(r, 6) / 100.0, ErpSql.L(r, 7) / 100.0,
                    ErpSql.S(r, 8), ErpSql.S(r, 9), ErpSql.S(r, 10), ErpSql.S(r, 11),
                    ErpSql.S(r, 12), ErpSql.DT(r, 13), ErpSql.S(r, 14)));
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return list;
    }

    private static async Task<List<SalesReturnDto>> ReadSalesReturnsAsync(
        CatalogDbContext db, Guid tenantId, CancellationToken ct)
    {
        var list = new List<SalesReturnDto>();
        if (!db.Database.IsRelational()) return list;
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT id, return_number, invoice_number, order_id, product_id, sku, item_name,
                       customer_id, customer_name, disposition, refund_mode, refund_amount_minor,
                       reason, returned_by_name, returned_at
                FROM ordering.sales_returns
                WHERE tenant_id = @t
                ORDER BY returned_at DESC
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                list.Add(new SalesReturnDto(
                    ErpSql.G(r, 0), ErpSql.S(r, 1), ErpSql.S(r, 2), ErpSql.GN(r, 3),
                    ErpSql.GN(r, 4), ErpSql.S(r, 5), ErpSql.S(r, 6), ErpSql.GN(r, 7),
                    ErpSql.S(r, 8), ErpSql.S(r, 9), ErpSql.S(r, 10), ErpSql.L(r, 11) / 100.0,
                    ErpSql.S(r, 12), ErpSql.S(r, 13), ErpSql.DT(r, 14)));
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return list;
    }

    private static async Task<List<CustomInvoiceDto>> ReadCustomInvoicesAsync(
        CatalogDbContext db, Guid tenantId, string? docType, CancellationToken ct)
    {
        var list = new List<CustomInvoiceDto>();
        if (!db.Database.IsRelational()) return list;
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT id, invoice_number, doc_type, source_id, customer_or_party_name,
                       party_phone, party_gstin, party_address, payload::text,
                       total_minor, paid_minor, due_minor, created_by_name, created_at
                FROM ordering.custom_invoices
                WHERE tenant_id = @t AND (@dt = '' OR lower(doc_type) = lower(@dt))
                ORDER BY created_at DESC
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            ErpSql.AddParam(cmd, "dt", (docType ?? "").Trim());
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                var pStr = ErpSql.S(r, 8);
                using var doc = JsonDocument.Parse(string.IsNullOrWhiteSpace(pStr) ? "{}" : pStr);
                list.Add(new CustomInvoiceDto(
                    ErpSql.G(r, 0), ErpSql.S(r, 1), ErpSql.S(r, 2), ErpSql.S(r, 3),
                    ErpSql.S(r, 4), ErpSql.S(r, 5), ErpSql.S(r, 6), ErpSql.S(r, 7),
                    doc.RootElement.Clone(),
                    ErpSql.L(r, 9) / 100.0, ErpSql.L(r, 10) / 100.0, ErpSql.L(r, 11) / 100.0,
                    ErpSql.S(r, 12), ErpSql.DT(r, 13)));
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return list;
    }

    private static async Task<List<WorkshopOrderDto>> ReadWorkshopOrdersAsync(
        CatalogDbContext db, Guid tenantId, string? status, Guid? customerOrderId, CancellationToken ct)
    {
        var list = new List<WorkshopOrderDto>();
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT o.id, o.order_number, o.customer_order_id, o.customer_name,
                       o.kaarigar_id, o.kaarigar_name, o.status, o.metal, o.purity, o.hsn_code,
                       o.issued_weight_mg, o.consumed_weight_mg, o.returned_weight_mg,
                       o.issued_at, o.due_date, o.revised_date, o.completed_at, o.notes,
                       COALESCE((SELECT COUNT(*) FROM workshop.consumption_logs c WHERE c.workshop_order_id = o.id AND c.pushed_to_stock_product_id IS NULL), 0)::int,
                       COALESCE((SELECT COUNT(*) FROM workshop.consumption_logs c WHERE c.workshop_order_id = o.id), 0)::int
                FROM workshop.orders o
                WHERE o.tenant_id = @t
                  AND (@st = '' OR lower(o.status) = lower(@st))
                  AND (CAST(@co AS uuid) IS NULL OR o.customer_order_id = @co)
                ORDER BY o.issued_at DESC
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            ErpSql.AddParam(cmd, "st", (status ?? "").Trim());
            ErpSql.AddParam(cmd, "co", customerOrderId);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                list.Add(new WorkshopOrderDto(
                    ErpSql.G(r, 0), ErpSql.S(r, 1), ErpSql.GN(r, 2), ErpSql.S(r, 3),
                    ErpSql.S(r, 4), ErpSql.S(r, 5), ErpSql.S(r, 6), ErpSql.S(r, 7), ErpSql.S(r, 8), ErpSql.S(r, 9),
                    ErpSql.I(r, 10) / 1000.0, ErpSql.I(r, 11) / 1000.0, ErpSql.I(r, 12) / 1000.0,
                    ErpSql.DT(r, 13), ErpSql.DTN(r, 14), ErpSql.DTN(r, 15),
                    ErpSql.DTN(r, 16), ErpSql.S(r, 17),
                    Array.Empty<WorkshopMaterialDto>(), ErpSql.I(r, 18), ErpSql.I(r, 19)));
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return list;
    }

    // ─── Custom Order DTOs ───
    // `internal` so WorkshopEndpoints can publish the refreshed order after it
    // converts a custom order into a shop order.
    internal sealed record CustomOrderDto(
        Guid Id,
        string CustomOrderNumber,
        Guid CustomerId,
        string CustomerName,
        string CustomerPhone,
        string Status,
        string? ReviewNotes,
        double? EstimatedTotal,
        DateTime? ExpectedDeliveryDate,
        Guid? ReviewedBy,
        DateTime? ReviewedAt,
        DateTime CreatedAt,
        DateTime UpdatedAt,
        Guid? AssignedShopOrderId,
        List<CustomOrderItemDto> Items,
        DateTime? RevisedDeliveryDate = null,
        string? AssignedShopOrderNumber = null,
        string ErpOrderNumber = "");

    internal sealed record CustomOrderItemDto(
        Guid Id,
        string ItemName,
        string? Category,
        string? Metal,
        string? Purity,
        string? DesignReference,
        string? DesignImagesJson,
        string? DesignVideosJson,
        double? GrossWeightGrams,
        double? NetWeightGrams,
        string? StoneDetails,
        double? StoneWeightGrams,
        int? StoneCount,
        double? MakingCharges,
        double? StoneCharges,
        double? EstimatedRatePerGram,
        double? EstimatedTotal,
        string? Notes,
        double? GrossWeightMinGrams = null,
        double? GrossWeightMaxGrams = null,
        double? NetWeightMinGrams = null,
        double? NetWeightMaxGrams = null,
        int Quantity = 1);

    // ─── Custom Order Endpoints ───
    private static async Task<IResult> CreateCustomOrderAsync(
        CreateCustomOrderRequest req,
        CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
        IRealtimeEventPublisher realtime, CancellationToken ct)
    {
        if (!current.IsAuthenticated)
            return Results.Unauthorized();

        if (req.Items is null || req.Items.Count == 0 ||
            req.Items.Any(i => string.IsNullOrWhiteSpace(i.ItemName)))
            return Results.BadRequest(new { detail = "At least one item with an item name is required." });

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);

        try
        {
            var now = DateTime.UtcNow;
            var customOrderId = Guid.CreateVersion7();
            var numCfg = await OrderNumberGenerator.ReadConfigAsync(db, tenant.TenantId, ct);
            var customOrderNumber = await OrderNumberGenerator.NextCustomOrderNumberAsync(db, tenant.TenantId, current.UserId.ToString(), now, numCfg, ct);
            var erpOrderNumber = await OrderNumberGenerator.NextErpOrderNumberAsync(db, tenant.TenantId, now, numCfg, ct);

            var customerName = string.IsNullOrWhiteSpace(req.CustomerName)
                ? await ErpSql.ResolveUserNameAsync(db, current.UserId, ct)
                : req.CustomerName.Trim();
            var customerPhone = string.IsNullOrWhiteSpace(req.CustomerPhone)
                ? await ErpSql.ResolveUserPhoneAsync(db, current.UserId, ct)
                : req.CustomerPhone.Trim();

            await using (var cmd = conn.CreateCommand())
            {
                cmd.CommandText = """
                    INSERT INTO ordering.custom_orders (
                        id, tenant_id, customer_id, customer_name, customer_phone,
                        custom_order_number, status, estimated_total_minor,
                        expected_delivery_date, revised_delivery_date, erp_order_number, created_at, updated_at
                    ) VALUES (
                        @id, @t, @cid, @cn, @cp, @con, 'submitted', @est,
                        @edd, @rdd, @erp, @now, @now
                    );
                    """;
                ErpSql.AddParam(cmd, "id", customOrderId);
                ErpSql.AddParam(cmd, "t", tenant.TenantId);
                ErpSql.AddParam(cmd, "cid", current.UserId);
                ErpSql.AddParam(cmd, "cn", customerName);
                ErpSql.AddParam(cmd, "cp", customerPhone ?? "");
                ErpSql.AddParam(cmd, "con", customOrderNumber);
                ErpSql.AddParam(cmd, "est", req.EstimatedTotal.HasValue ? (long)Math.Round(req.EstimatedTotal.Value * 100.0) : (long?)null);
                ErpSql.AddParam(cmd, "edd", req.ExpectedDeliveryDate);
                ErpSql.AddParam(cmd, "rdd", req.RevisedDeliveryDate);
                ErpSql.AddParam(cmd, "erp", erpOrderNumber);
                ErpSql.AddParam(cmd, "now", now);
                await cmd.ExecuteNonQueryAsync(ct);
            }

            var itemNumber = 0;
            foreach (var item in req.Items)
            {
                var itemId = Guid.CreateVersion7();
                await using (var cmd = conn.CreateCommand())
                {
                    cmd.CommandText = """
                        INSERT INTO ordering.custom_order_items (
                            id, custom_order_id, item_name, category, metal, purity,
                            design_reference, design_images_json, design_videos_json,
                            gross_weight_grams, gross_weight_min_grams, gross_weight_max_grams,
                            net_weight_grams, net_weight_min_grams, net_weight_max_grams,
                            stone_details, stone_weight_grams, stone_count, making_charges, stone_charges,
                            estimated_rate_per_gram, estimated_total, quantity, notes
                        ) VALUES (
                            @id, @coid, @in, @cat, @met, @pur,
                            @dr, @dimg, @dvid,
                            @gw, @gwmin, @gwmax,
                            @nw, @nwmin, @nwmax,
                            @sd, @sw, @sc, @mc, @stc,
                            @erp, @est, @qty, @notes
                        );
                        """;
                    var resolvedGw = item.GrossWeightGrams ?? item.GrossWeightMaxGrams ?? item.GrossWeightMinGrams;
                    var resolvedNw = item.NetWeightGrams ?? item.NetWeightMaxGrams ?? item.NetWeightMinGrams;
                    ErpSql.AddParam(cmd, "id", itemId);
                    ErpSql.AddParam(cmd, "coid", customOrderId);
                    ErpSql.AddParam(cmd, "in", item.ItemName);
                    ErpSql.AddParam(cmd, "cat", item.Category);
                    ErpSql.AddParam(cmd, "met", item.Metal);
                    ErpSql.AddParam(cmd, "pur", item.Purity);
                    ErpSql.AddParam(cmd, "dr", item.DesignReference);
                    ErpSql.AddParam(cmd, "dimg", item.DesignImagesJson);
                    ErpSql.AddParam(cmd, "dvid", item.DesignVideosJson);
                    ErpSql.AddParam(cmd, "gw", resolvedGw);
                    ErpSql.AddParam(cmd, "gwmin", item.GrossWeightMinGrams);
                    ErpSql.AddParam(cmd, "gwmax", item.GrossWeightMaxGrams);
                    ErpSql.AddParam(cmd, "nw", resolvedNw);
                    ErpSql.AddParam(cmd, "nwmin", item.NetWeightMinGrams);
                    ErpSql.AddParam(cmd, "nwmax", item.NetWeightMaxGrams);
                    ErpSql.AddParam(cmd, "sd", item.StoneDetails);
                    ErpSql.AddParam(cmd, "sw", item.StoneWeightGrams);
                    ErpSql.AddParam(cmd, "sc", item.StoneCount);
                    ErpSql.AddParam(cmd, "mc", item.MakingCharges);
                    ErpSql.AddParam(cmd, "stc", item.StoneCharges);
                    ErpSql.AddParam(cmd, "erp", item.EstimatedRatePerGram);
                    ErpSql.AddParam(cmd, "est", item.EstimatedTotal);
                    ErpSql.AddParam(cmd, "qty", Math.Max(1, item.Quantity ?? 1));
                    ErpSql.AddParam(cmd, "notes", item.Notes);
                    await cmd.ExecuteNonQueryAsync(ct);
                }
                itemNumber++;
            }

            var created = await ReadCustomOrderByIdAsync(db, tenant.TenantId, customOrderId, ct);
            var customerCreated = created is null ? null : ScrubCustomForCustomer(created);
            if (created is not null)
            {
                // Wrapped as `customOrder` — the app reads payload['customOrder'].
                await realtime.PublishToTenantOwnersAsync(
                    tenant, RealtimeEventNames.CustomOrderCreated, new { customOrder = created });
                await realtime.PublishAsync(
                    tenant.TenantId,
                    RealtimeEventNames.CustomOrderCreated,
                    new { customOrder = customerCreated },
                    new RealtimeAudience(UserId: current.UserId),
                    CancellationToken.None);
            }
            return Results.Ok(customerCreated);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<List<CustomOrderDto>> ReadMyCustomOrdersAsync(
        CatalogDbContext db, Guid tenantId, Guid customerUserId, CancellationToken ct)
    {
        var list = new List<CustomOrderDto>();
        if (!db.Database.IsRelational()) return list;
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT id, custom_order_number, customer_id, customer_name, customer_phone,
                       status, review_notes, estimated_total_minor, expected_delivery_date,
                       reviewed_by, reviewed_at, created_at, updated_at, assigned_shop_order_id,
                       revised_delivery_date
                FROM ordering.custom_orders
                WHERE tenant_id = @t AND customer_id = @cid
                ORDER BY created_at DESC
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            ErpSql.AddParam(cmd, "cid", customerUserId);
            var headers = new List<CustomOrderDto>();
            await using (var r = await cmd.ExecuteReaderAsync(ct))
            {
                while (await r.ReadAsync(ct)) headers.Add(ScrubCustomForCustomer(ReadHeader(r)));
            }
            list.AddRange(await MaterializeWithItemsAsync(headers, conn, tenantId, ct));
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return list;
    }

    private static async Task<List<CustomOrderDto>> ReadCustomOrdersAsync(
        CatalogDbContext db, Guid tenantId, string? status, Guid? customerId, CancellationToken ct)
    {
        var list = new List<CustomOrderDto>();
        if (!db.Database.IsRelational()) return list;
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT co.id, co.custom_order_number, co.customer_id, co.customer_name, co.customer_phone,
                       co.status, co.review_notes, co.estimated_total_minor, co.expected_delivery_date,
                       co.reviewed_by, co.reviewed_at, co.created_at, co.updated_at, co.assigned_shop_order_id,
                       co.revised_delivery_date, COALESCE(wo.order_number, ''), COALESCE(co.erp_order_number, '')
                FROM ordering.custom_orders co
                LEFT JOIN workshop.orders wo
                    ON wo.tenant_id = co.tenant_id
                   AND (wo.id = co.assigned_shop_order_id OR wo.custom_order_id = co.id)
                WHERE co.tenant_id = @t
                  AND (@st = '' OR lower(co.status) = lower(@st))
                  AND (CAST(@cid AS uuid) IS NULL OR co.customer_id = @cid)
                ORDER BY co.created_at DESC
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            ErpSql.AddParam(cmd, "st", (status ?? "").Trim());
            ErpSql.AddParam(cmd, "cid", customerId);
            var headers = new List<CustomOrderDto>();
            await using (var r = await cmd.ExecuteReaderAsync(ct))
            {
                while (await r.ReadAsync(ct)) headers.Add(ReadHeader(r));
            }
            list.AddRange(await MaterializeWithItemsAsync(headers, conn, tenantId, ct));
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return list;
    }

    internal static async Task<CustomOrderDto?> ReadCustomOrderByIdAsync(
        CatalogDbContext db, Guid tenantId, Guid customOrderId, CancellationToken ct)
    {
        if (!db.Database.IsRelational()) return null;
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT co.id, co.custom_order_number, co.customer_id, co.customer_name, co.customer_phone,
                       co.status, co.review_notes, co.estimated_total_minor, co.expected_delivery_date,
                       co.reviewed_by, co.reviewed_at, co.created_at, co.updated_at, co.assigned_shop_order_id,
                       co.revised_delivery_date, COALESCE(wo.order_number, ''), COALESCE(co.erp_order_number, '')
                FROM ordering.custom_orders co
                LEFT JOIN workshop.orders wo
                    ON wo.tenant_id = co.tenant_id
                   AND (wo.id = co.assigned_shop_order_id OR wo.custom_order_id = co.id)
                WHERE co.tenant_id = @t AND co.id = @id
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            ErpSql.AddParam(cmd, "id", customOrderId);
            CustomOrderDto? header = null;
            await using (var r = await cmd.ExecuteReaderAsync(ct))
            {
                if (await r.ReadAsync(ct)) header = ReadHeader(r);
            }
            if (header is null) return null;
            return header with
            {
                Items = await ReadCustomOrderItemsAsync(conn, tenantId, header.Id, ct),
            };
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    /// Npgsql allows only one command per connection, so the header reader has
    /// to be fully drained and closed before the per-order item queries run.
    /// Reading items inside the loop threw
    /// `NpgsqlOperationInProgressException` on every list and detail read.
    private static CustomOrderDto ReadHeader(System.Data.Common.DbDataReader r) =>
        new(
            ErpSql.G(r, 0),
            ErpSql.S(r, 1),
            ErpSql.G(r, 2),
            ErpSql.S(r, 3),
            ErpSql.S(r, 4),
            ErpSql.S(r, 5),
            ErpSql.S(r, 6),
            ErpSql.L(r, 7) > 0 ? ErpSql.L(r, 7) / 100.0 : null,
            ErpSql.DTN(r, 8),
            ErpSql.GN(r, 9),
            ErpSql.DTN(r, 10),
            ErpSql.DT(r, 11),
            ErpSql.DT(r, 12),
            ErpSql.GN(r, 13),
            new List<CustomOrderItemDto>(),
            r.FieldCount > 14 ? ErpSql.DTN(r, 14) : null,
            r.FieldCount > 15 ? (string.IsNullOrWhiteSpace(ErpSql.S(r, 15)) ? null : ErpSql.S(r, 15)) : null,
            r.FieldCount > 16 ? ErpSql.S(r, 16) : "");

    public static ErpCustomerOrderDto ScrubForCustomer(ErpCustomerOrderDto order) =>
        order with { LinkedWorkshopOrderNumbers = "", ErpOrderNumber = "" };

    internal static CustomOrderDto ScrubCustomForCustomer(CustomOrderDto order) =>
        order with { AssignedShopOrderId = null, AssignedShopOrderNumber = null, ErpOrderNumber = "" };

    private static async Task<List<CustomOrderDto>> MaterializeWithItemsAsync(
        List<CustomOrderDto> headers,
        DbConnection conn,
        Guid tenantId,
        CancellationToken ct)
    {
        var list = new List<CustomOrderDto>(headers.Count);
        foreach (var header in headers)
        {
            list.Add(header with
            {
                Items = await ReadCustomOrderItemsAsync(conn, tenantId, header.Id, ct),
            });
        }
        return list;
    }

    private static async Task<List<CustomOrderItemDto>> ReadCustomOrderItemsAsync(
        DbConnection conn, Guid tenantId, Guid customOrderId, CancellationToken ct)
    {
        var list = new List<CustomOrderItemDto>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = """
            SELECT id, item_name, category, metal, purity, design_reference,
                   design_images_json, design_videos_json, gross_weight_grams,
                   net_weight_grams, stone_details, stone_weight_grams, stone_count,
                   making_charges, stone_charges, estimated_rate_per_gram,
                   estimated_total, notes,
                   gross_weight_min_grams, gross_weight_max_grams,
                   net_weight_min_grams, net_weight_max_grams, quantity
            FROM ordering.custom_order_items
            WHERE custom_order_id = @coid
            """;
        ErpSql.AddParam(cmd, "coid", customOrderId);
        await using var r = await cmd.ExecuteReaderAsync(ct);
        while (await r.ReadAsync(ct))
        {
            list.Add(new CustomOrderItemDto(
                ErpSql.G(r, 0), ErpSql.S(r, 1), ErpSql.S(r, 2), ErpSql.S(r, 3), ErpSql.S(r, 4),
                ErpSql.S(r, 5), ErpSql.S(r, 6), ErpSql.S(r, 7), ErpSql.DN(r, 8), ErpSql.DN(r, 9),
                ErpSql.S(r, 10), ErpSql.DN(r, 11), ErpSql.IN(r, 12), ErpSql.DN(r, 13),
                ErpSql.DN(r, 14), ErpSql.DN(r, 15), ErpSql.DN(r, 16), ErpSql.S(r, 17),
                ErpSql.DN(r, 18), ErpSql.DN(r, 19), ErpSql.DN(r, 20), ErpSql.DN(r, 21),
                Math.Max(1, ErpSql.I(r, 22))));
        }
        return list;
    }

    private static async Task<IResult> UpdateCustomOrderStatusAsync(
        Guid id, UpdateCustomOrderStatusRequest req,
        CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
        IRealtimeEventPublisher realtime, CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "custom_orders", "edit", ct);
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var validStatuses = new[] { "draft", "submitted", "under_review", "approved", "rejected", "converted_to_shop_order" };
            var newStatus = (req.Status ?? "").Trim().ToLowerInvariant();
            if (!validStatuses.Contains(newStatus))
                return Results.BadRequest("Invalid status");

            await using (var cmd = conn.CreateCommand())
            {
                cmd.CommandText = """
                    UPDATE ordering.custom_orders
                    SET status = @st,
                        review_notes = CASE WHEN @rn = '' THEN review_notes ELSE @rn END,
                        reviewed_by = CASE WHEN @st IN ('approved','rejected') THEN @uid ELSE reviewed_by END,
                        reviewed_at = CASE WHEN @st IN ('approved','rejected') THEN now() ELSE reviewed_at END,
                        assigned_shop_order_id = CASE WHEN @asoi = '00000000-0000-0000-0000-000000000000' THEN assigned_shop_order_id ELSE @asoi END,
                        expected_delivery_date = COALESCE(@edd, expected_delivery_date),
                        revised_delivery_date = COALESCE(@rdd, revised_delivery_date),
                        updated_at = now()
                    WHERE id = @id AND tenant_id = @t
                    """;
                ErpSql.AddParam(cmd, "st", newStatus);
                ErpSql.AddParam(cmd, "rn", req.ReviewNotes ?? "");
                ErpSql.AddParam(cmd, "uid", current.UserId);
                ErpSql.AddParam(cmd, "asoi", req.AssignedShopOrderId ?? Guid.Empty);
                ErpSql.AddParam(cmd, "edd", req.ExpectedDeliveryDate);
                ErpSql.AddParam(cmd, "rdd", req.RevisedDeliveryDate);
                ErpSql.AddParam(cmd, "id", id);
                ErpSql.AddParam(cmd, "t", tenant.TenantId);
                var n = await cmd.ExecuteNonQueryAsync(ct);
                if (n == 0) return Results.NotFound();
            }

            var updated = await ReadCustomOrderByIdAsync(db, tenant.TenantId, id, ct);
            if (updated is not null)
            {
                var envelope = new { customOrder = updated };
                await realtime.PublishToTenantOwnersAsync(
                    tenant, RealtimeEventNames.CustomOrderUpdated, envelope);
                await realtime.PublishToTenantOwnersAsync(
                    tenant, RealtimeEventNames.CustomOrderStatusUpdated, envelope);
                if (updated.CustomerId != Guid.Empty)
                {
                    await realtime.PublishAsync(
                        tenant.TenantId,
                        RealtimeEventNames.CustomOrderStatusUpdated,
                        new { customOrder = ScrubCustomForCustomer(updated) },
                        new RealtimeAudience(UserId: updated.CustomerId),
                        CancellationToken.None);
                }
            }
            return Results.Ok(updated);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    internal sealed record DeliveryDueAlertDto(
        string Id,
        string Kind,
        Guid OrderId,
        string OrderNumber,
        string PartyName,
        DateTime DueDate,
        int DaysUntilDue,
        string Severity,
        string Title,
        string Body,
        string Route);

    private static async Task<List<DeliveryDueAlertDto>> ReadDeliveryDueAlertsAsync(
        CatalogDbContext db, Guid tenantId, int lookaheadDays, CancellationToken ct)
    {
        var list = new List<DeliveryDueAlertDto>();
        if (!db.Database.IsRelational()) return list;
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        var windowDays = Math.Clamp(lookaheadDays, 0, 14);
        var today = DateTime.SpecifyKind(DateTime.UtcNow.Date, DateTimeKind.Utc);
        var horizon = DateTime.SpecifyKind(today.AddDays(windowDays), DateTimeKind.Utc);

        try
        {
            await using (var wCmd = conn.CreateCommand())
            {
                wCmd.CommandText = """
                    SELECT id, order_number, kaarigar_name, customer_name,
                           COALESCE(revised_date, due_date) AS effective_due
                    FROM workshop.orders
                    WHERE tenant_id = @t
                      AND lower(COALESCE(status,'issued')) NOT IN ('consumed','settled','closed','cancelled')
                      AND COALESCE(revised_date, due_date) IS NOT NULL
                      AND COALESCE(revised_date, due_date)::date <= @horizon::date
                    ORDER BY effective_due ASC
                    """;
                ErpSql.AddParam(wCmd, "t", tenantId);
                ErpSql.AddParam(wCmd, "horizon", horizon);
                await using var wr = await wCmd.ExecuteReaderAsync(ct);
                while (await wr.ReadAsync(ct))
                {
                    var oid = ErpSql.G(wr, 0);
                    var num = ErpSql.S(wr, 1);
                    var kaarigar = ErpSql.S(wr, 2);
                    var cust = ErpSql.S(wr, 3);
                    var due = ErpSql.DT(wr, 4).ToUniversalTime();
                    var days = (due.Date - today).Days;
                    var isOverdue = days < 0;
                    var whenLabel = days < 0
                        ? $"{-days}d overdue"
                        : (days == 0 ? "due today" : $"due in {days}d");
                    list.Add(new DeliveryDueAlertDto(
                        $"alert-workshop-{oid}-{due:yyyyMMdd}-{today:yyyyMMdd}",
                        "workshop",
                        oid,
                        num,
                        kaarigar,
                        due,
                        days,
                        isOverdue ? "overdue" : "due_soon",
                        isOverdue
                            ? $"Kaarigar delivery overdue · {num}"
                            : $"Kaarigar delivery due soon · {num}",
                        $"{kaarigar} · {(string.IsNullOrWhiteSpace(cust) ? "Stock lot" : cust)} · {whenLabel}",
                        "/owner/workshop"));
                }
            }

            await using (var oCmd = conn.CreateCommand())
            {
                oCmd.CommandText = """
                    SELECT id, order_number, COALESCE(customer_name,'Customer'),
                           COALESCE(revised_delivery_date, expected_delivery_date) AS effective_due
                    FROM ordering.orders
                    WHERE tenant_id = @t
                      AND COALESCE(status, 0) NOT IN (5, 6, 7)
                      AND lower(COALESCE(delivery_status,'pending')) <> 'delivered'
                      AND COALESCE(revised_delivery_date, expected_delivery_date) IS NOT NULL
                      AND COALESCE(revised_delivery_date, expected_delivery_date)::date <= @horizon::date
                    ORDER BY effective_due ASC
                    """;
                ErpSql.AddParam(oCmd, "t", tenantId);
                ErpSql.AddParam(oCmd, "horizon", horizon);
                await using var or = await oCmd.ExecuteReaderAsync(ct);
                while (await or.ReadAsync(ct))
                {
                    var oid = ErpSql.G(or, 0);
                    var num = ErpSql.S(or, 1);
                    var cust = ErpSql.S(or, 2);
                    var due = ErpSql.DT(or, 3).ToUniversalTime();
                    var days = (due.Date - today).Days;
                    var isOverdue = days < 0;
                    var whenLabel = days < 0
                        ? $"{-days}d overdue"
                        : (days == 0 ? "due today" : $"due in {days}d");
                    list.Add(new DeliveryDueAlertDto(
                        $"alert-order-{oid}-{due:yyyyMMdd}-{today:yyyyMMdd}",
                        "customer_order",
                        oid,
                        num,
                        cust,
                        due,
                        days,
                        isOverdue ? "overdue" : "due_soon",
                        isOverdue
                            ? $"Customer delivery overdue · {num}"
                            : $"Customer delivery due soon · {num}",
                        $"{cust} · {whenLabel}",
                        "/owner/orders"));
                }
            }

            await using (var coCmd = conn.CreateCommand())
            {
                coCmd.CommandText = """
                    SELECT id, custom_order_number, COALESCE(customer_name,'Customer'),
                           COALESCE(revised_delivery_date, expected_delivery_date) AS effective_due
                    FROM ordering.custom_orders
                    WHERE tenant_id = @t
                      AND lower(COALESCE(status,'submitted')) NOT IN ('rejected','converted_to_shop_order')
                      AND COALESCE(revised_delivery_date, expected_delivery_date) IS NOT NULL
                      AND COALESCE(revised_delivery_date, expected_delivery_date)::date <= @horizon::date
                    ORDER BY effective_due ASC
                    """;
                ErpSql.AddParam(coCmd, "t", tenantId);
                ErpSql.AddParam(coCmd, "horizon", horizon);
                await using var cr = await coCmd.ExecuteReaderAsync(ct);
                while (await cr.ReadAsync(ct))
                {
                    var oid = ErpSql.G(cr, 0);
                    var num = ErpSql.S(cr, 1);
                    var cust = ErpSql.S(cr, 2);
                    var due = ErpSql.DT(cr, 3).ToUniversalTime();
                    var days = (due.Date - today).Days;
                    var isOverdue = days < 0;
                    var whenLabel = days < 0
                        ? $"{-days}d overdue"
                        : (days == 0 ? "due today" : $"due in {days}d");
                    list.Add(new DeliveryDueAlertDto(
                        $"alert-custom-{oid}-{due:yyyyMMdd}-{today:yyyyMMdd}",
                        "custom_order",
                        oid,
                        num,
                        cust,
                        due,
                        days,
                        isOverdue ? "overdue" : "due_soon",
                        isOverdue
                            ? $"Custom order delivery overdue · {num}"
                            : $"Custom order delivery due soon · {num}",
                        $"{cust} · {whenLabel}",
                        "/owner/order-review"));
                }
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return list;
    }

    // ─── Request DTOs ───
    private sealed record CreateCustomOrderRequest(
        string CustomerName,
        string CustomerPhone,
        double? EstimatedTotal,
        DateTime? ExpectedDeliveryDate,
        List<CreateCustomOrderItemRequest> Items,
        DateTime? RevisedDeliveryDate = null);

    private sealed record CreateCustomOrderItemRequest(
        string ItemName,
        string? Category,
        string? Metal,
        string? Purity,
        string? DesignReference,
        string? DesignImagesJson,
        string? DesignVideosJson,
        double? GrossWeightGrams,
        double? NetWeightGrams,
        string? StoneDetails,
        double? StoneWeightGrams,
        int? StoneCount,
        double? MakingCharges,
        double? StoneCharges,
        double? EstimatedRatePerGram,
        double? EstimatedTotal,
        string? Notes,
        double? GrossWeightMinGrams = null,
        double? GrossWeightMaxGrams = null,
        double? NetWeightMinGrams = null,
        double? NetWeightMaxGrams = null,
        int? Quantity = null);

    private static readonly HttpClient ExcelImageHttpClient = CreateExcelImageHttpClient();

    private static HttpClient CreateExcelImageHttpClient()
    {
        var client = new HttpClient
        {
            Timeout = TimeSpan.FromSeconds(15),
            MaxResponseContentBufferSize = 10 * 1024 * 1024,
        };
        client.DefaultRequestHeaders.UserAgent.ParseAdd("OrnamentaERP/1.0");
        return client;
    }

    private static async Task<Guid?> TryImportImageFromUrlAsync(
        System.Data.Common.DbConnection conn,
        Guid tenantId,
        Guid productId,
        string altText,
        string rawUrl,
        DateTime now,
        CancellationToken ct)
    {
        try
        {
            var trimmed = rawUrl.Trim();
            if (!Uri.TryCreate(trimmed, UriKind.Absolute, out var uri) ||
                (uri.Scheme != Uri.UriSchemeHttp && uri.Scheme != Uri.UriSchemeHttps))
                return null;

            using var resp = await ExcelImageHttpClient.GetAsync(uri, ct);
            if (!resp.IsSuccessStatusCode) return null;

            var bytes = await resp.Content.ReadAsByteArrayAsync(ct);
            if (bytes.Length == 0 || bytes.Length > 10 * 1024 * 1024) return null;

            var contentType = resp.Content.Headers.ContentType?.MediaType;
            if (string.IsNullOrWhiteSpace(contentType) || !contentType.StartsWith("image/", StringComparison.OrdinalIgnoreCase))
                contentType = "image/jpeg";

            var ext = contentType.ToLowerInvariant() switch
            {
                "image/png" => ".png",
                "image/webp" => ".webp",
                "image/gif" => ".gif",
                _ => ".jpg",
            };
            var mediaId = Guid.CreateVersion7();
            var filename = $"{ErpSql.Slug(altText)}-{mediaId.ToString("N")[..8]}{ext}";

            await using var mCmd = conn.CreateCommand();
            mCmd.CommandText = """
                INSERT INTO catalog.binary_media (id, tenant_id, data, content_type, filename, alt, size_bytes, created_at)
                VALUES (@id, @t, @data, @ct, @fn, @alt, @sz, @now);
                """;
            ErpSql.AddParam(mCmd, "id", mediaId);
            ErpSql.AddParam(mCmd, "t", tenantId);
            ErpSql.AddParam(mCmd, "data", bytes);
            ErpSql.AddParam(mCmd, "ct", contentType);
            ErpSql.AddParam(mCmd, "fn", filename);
            ErpSql.AddParam(mCmd, "alt", altText ?? "");
            ErpSql.AddParam(mCmd, "sz", (long)bytes.Length);
            ErpSql.AddParam(mCmd, "now", now);
            await mCmd.ExecuteNonQueryAsync(ct);

            await using var piCmd = conn.CreateCommand();
            piCmd.CommandText = """
                INSERT INTO catalog.product_images (id, product_id, media_id, position, alt)
                VALUES (@id, @pid, @mid, 0, @alt);
                """;
            ErpSql.AddParam(piCmd, "id", Guid.CreateVersion7());
            ErpSql.AddParam(piCmd, "pid", productId);
            ErpSql.AddParam(piCmd, "mid", mediaId);
            ErpSql.AddParam(piCmd, "alt", altText ?? "");
            await piCmd.ExecuteNonQueryAsync(ct);

            return mediaId;
        }
        catch
        {
            // Keep stock import resilient if a single external image URL fails.
            return null;
        }
    }

    private sealed record UpdateCustomOrderStatusRequest(
        string Status,
        string? ReviewNotes,
        Guid? AssignedShopOrderId,
        DateTime? ExpectedDeliveryDate = null,
        DateTime? RevisedDeliveryDate = null);
}
