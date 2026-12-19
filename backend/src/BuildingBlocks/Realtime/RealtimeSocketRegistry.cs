using System.Collections.Concurrent;
using System.Net.WebSockets;
using System.Text;
using System.Text.Json;
using BuildingBlocks.Security;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.Logging;
using Npgsql;

namespace BuildingBlocks.Realtime;

public interface IRealtimeEventPublisher
{
    Guid Register(
        Guid tenantId,
        Guid userId,
        Guid? sellerId,
        WebSocket socket,
        bool isStaffOrSeller = false,
        bool isErpStaff = false);
    void Unregister(Guid tenantId, Guid connectionId);
    Task PublishAsync(
        Guid tenantId,
        string eventType,
        object payload,
        RealtimeAudience? audience = null,
        CancellationToken ct = default);
}

public static class RealtimeEventNames
{
    public const string ProductCreated = "product.created";
    public const string ProductUpdated = "product.updated";
    public const string ProductDeleted = "product.deleted";
    public const string ProductRatingUpdated = "product.rating.updated";
    public const string PromotionPublished = "promotion.published";
    public const string PromotionRemoved = "promotion.removed";
    public const string OwnerNotificationCreated = "owner.notification.created";
    public const string StockChanged = "stock.changed";
    public const string OrderCreated = "order.created";
    public const string OrderUpdated = "order.updated";
    public const string PaymentUpdated = "payment.updated";
    public const string ShopStateUpdated = "shop.state.updated";
    public const string StorefrontStateUpdated = "shop.storefront.updated";
    public const string UserPrefsUpdated = "user.prefs.updated";
    public const string OwnerProductCreated = "owner.product.created";
    public const string OwnerProductUpdated = "owner.product.updated";
    public const string OwnerProductDeleted = "owner.product.deleted";
    public const string UserProfileUpdated = "user.profile.updated";
    public const string BuyerProfileUpdated = "buyer.profile.updated";
    public const string AddressCreated = "address.created";
    public const string AddressUpdated = "address.updated";
    public const string AddressDeleted = "address.deleted";
    public const string HeroSlidesUpdated = "hero.slides.updated";
    public const string CompanySettingsUpdated = "company.settings.updated";
    public const string SkuBatchConfigUpdated = "company.sku_batch.updated";
    public const string StockBatchCreated = "company.batch.created";
    public const string StockBatchClosed = "company.batch.closed";
    public const string InvoiceTemplateUpdated = "company.invoice_template.updated";
    public const string StaffPermissionsUpdated = "company.staff_permissions.updated";
    public const string SkuGenerated = "company.sku.generated";
    public const string BrandUpserted = "master.brand.upserted";
    public const string BrandDeleted = "master.brand.deleted";
    public const string CategoryUpserted = "master.category.upserted";
    public const string CategoryDeleted = "master.category.deleted";
    public const string MasterEntryUpserted = "master.entry.upserted";
    public const string MasterEntryDeleted = "master.entry.deleted";
    public const string GoldRateCreated = "master.gold_rate.created";
    public const string GoldRateDeleted = "master.gold_rate.deleted";
    public const string ErpCustomerUpserted = "erp.customer.upserted";
    public const string ErpCustomerDeleted = "erp.customer.deleted";
    public const string ErpCustomerOrderCreated = "erp.customer_order.created";
    public const string ErpCustomerOrderUpdated = "erp.customer_order.updated";
    public const string ErpCustomerOrderDeliveryUpdated = "erp.customer_order.delivery.updated";
    public const string ErpCustomerPaymentRecorded = "erp.customer_order.payment.recorded";
    public const string ErpBillingItemDetached = "erp.billing.item.detached";
    public const string ErpBillingCompleted = "erp.billing.completed";
    public const string ErpSalesReturnCreated = "erp.sales_return.created";
    public const string ErpInvoiceCreated = "erp.invoice.created";
    public const string ErpImportCompleted = "erp.import.completed";
    public const string WorkshopKaarigarUpserted = "workshop.kaarigar.upserted";
    public const string WorkshopKaarigarDeleted = "workshop.kaarigar.deleted";
    public const string WorkshopOrderCreated = "workshop.order.created";
    public const string WorkshopOrderStatusUpdated = "workshop.order.status.updated";
    public const string WorkshopOrderDeleted = "workshop.order.deleted";
    public const string WorkshopOrderConsumed = "workshop.order.consumed";
    public const string WorkshopOrderScheduleUpdated = "workshop.order.schedule.updated";
    public const string WorkshopOrderOverdue = "workshop.order.overdue";
    public const string WorkshopPaymentCreated = "workshop.payment.created";
    /// Prefixed `erp.` to match every listener in the app — the customer and
    /// owner stores both subscribe to `erp.custom_order.*`, so publishing the
    /// bare name left the ERP screen waiting for a refresh that never came.
    public const string CustomOrderCreated = "erp.custom_order.created";
    public const string CustomOrderUpdated = "erp.custom_order.updated";
    public const string CustomOrderStatusUpdated = "erp.custom_order.status.updated";
    public const string ErpDeliveryDueAlert = "erp.delivery.due_alert";
    public const string ErpTransportStockCreated = "erp.transport_stock.created";
    public const string ErpTransportStockUpdated = "erp.transport_stock.updated";
    public const string ErpTransportStockStatusUpdated = "erp.transport_stock.status.updated";
}

public sealed record RealtimeAudience(
    Guid? UserId = null,
    Guid? SellerId = null,
    bool IncludeTenantStaff = false,
    bool IncludeTenantOwners = false);

public static class RealtimeEventPublisherExtensions
{
    public static Task PublishToSellerAsync(
        this IRealtimeEventPublisher publisher,
        ITenantContext tenant,
        ICurrentUser current,
        string eventType,
        object payload) =>
        current.SellerId is { } sellerId
            ? publisher.PublishAsync(
                tenant.TenantId,
                eventType,
                payload,
                new RealtimeAudience(SellerId: sellerId),
                CancellationToken.None)
            : Task.CompletedTask;

    /// <summary>
    /// Broadcasts an event to every authenticated seller owner, admin, or
    /// kaarigar/staff socket connected to the tenant regardless of per-user SellerId.
    /// Customers are never matched.
    /// </summary>
    public static Task PublishToTenantStaffAsync(
        this IRealtimeEventPublisher publisher,
        ITenantContext tenant,
        string eventType,
        object payload) =>
        publisher.PublishAsync(
            tenant.TenantId,
            eventType,
            payload,
            new RealtimeAudience(IncludeTenantStaff: true),
            CancellationToken.None);

    /// <summary>
    /// Broadcasts an event strictly to seller owners, admins, and authorized
    /// ERP staff — never to kaarigars or customers.
    /// </summary>
    public static Task PublishToTenantOwnersAsync(
        this IRealtimeEventPublisher publisher,
        ITenantContext tenant,
        string eventType,
        object payload) =>
        publisher.PublishAsync(
            tenant.TenantId,
            eventType,
            payload,
            new RealtimeAudience(IncludeTenantOwners: true),
            CancellationToken.None);
}

public sealed class RealtimeSocketRegistry(ILogger<RealtimeSocketRegistry> logger)
    : IRealtimeEventPublisher
{
    private sealed class Connection(
        Guid userId,
        Guid? sellerId,
        bool isStaffOrSeller,
        bool isErpStaff,
        WebSocket socket)
    {
        public Guid UserId { get; } = userId;
        public Guid? SellerId { get; } = sellerId;
        public bool IsStaffOrSeller { get; } = isStaffOrSeller;
        public bool IsErpStaff { get; } = isErpStaff;
        public WebSocket Socket { get; } = socket;
        public SemaphoreSlim SendLock { get; } = new(1, 1);
    }

    private static readonly JsonSerializerOptions WebJsonOptions = new(JsonSerializerDefaults.Web);

    private readonly ConcurrentDictionary<Guid, ConcurrentDictionary<Guid, Connection>> _connections = new();

    public Guid Register(
        Guid tenantId,
        Guid userId,
        Guid? sellerId,
        WebSocket socket,
        bool isStaffOrSeller = false,
        bool isErpStaff = false)
    {
        var id = Guid.CreateVersion7();
        _connections.GetOrAdd(tenantId, _ => new ConcurrentDictionary<Guid, Connection>())
            .TryAdd(
                id,
                new Connection(
                    userId,
                    sellerId,
                    isStaffOrSeller || sellerId.HasValue || isErpStaff,
                    isErpStaff,
                    socket));
        return id;
    }

    public void Unregister(Guid tenantId, Guid connectionId)
    {
        if (!_connections.TryGetValue(tenantId, out var tenantConnections)) return;
        if (tenantConnections.TryRemove(connectionId, out _))
        {
            if (tenantConnections.IsEmpty) _connections.TryRemove(tenantId, out _);
        }
    }

    public async Task PublishAsync(
        Guid tenantId,
        string eventType,
        object payload,
        RealtimeAudience? audience = null,
        CancellationToken ct = default)
    {
        if (!_connections.TryGetValue(tenantId, out var tenantConnections))
        {
            LogRealtimeDelivery(eventType, 0);
            return;
        }
        var message = Encoding.UTF8.GetBytes(JsonSerializer.Serialize(new
        {
            type = eventType,
            tenantId,
            payload
        }, WebJsonOptions));
        var deliveredConnections = 0;

        foreach (var (id, connection) in tenantConnections)
        {
            if (audience is not null)
            {
                var matchesUser = audience.UserId is { } userId &&
                                  userId == connection.UserId;
                var matchesSeller = audience.SellerId is { } sellerId &&
                                    sellerId == connection.SellerId;
                var matchesStaff = audience.IncludeTenantStaff && connection.IsStaffOrSeller;
                var matchesOwners = audience.IncludeTenantOwners && connection.IsErpStaff;
                if (!matchesUser && !matchesSeller && !matchesStaff && !matchesOwners) continue;
            }
            try
            {
                await connection.SendLock.WaitAsync(ct);
                try
                {
                    if (connection.Socket.State == WebSocketState.Open)
                    {
                        await connection.Socket.SendAsync(
                            new ArraySegment<byte>(message),
                            WebSocketMessageType.Text,
                            endOfMessage: true,
                            ct);
                        deliveredConnections += 1;
                    }
                }
                finally
                {
                    connection.SendLock.Release();
                }
            }
            catch (WebSocketException exception)
            {
                logger.LogWarning(exception, "Realtime socket send failed for {ConnectionId}", id);
                Unregister(tenantId, id);
            }
        }
        LogRealtimeDelivery(eventType, deliveredConnections);
    }

    private void LogRealtimeDelivery(string eventType, int deliveredConnections)
    {
        if (eventType is RealtimeEventNames.StorefrontStateUpdated
            or RealtimeEventNames.ProductCreated
            or RealtimeEventNames.ProductUpdated
            or RealtimeEventNames.ProductDeleted
            or RealtimeEventNames.OwnerProductCreated
            or RealtimeEventNames.OwnerProductUpdated
            or RealtimeEventNames.OwnerProductDeleted
            or RealtimeEventNames.StockChanged)
        {
            logger.LogInformation(
                "Realtime event {EventType} sent to {ConnectionCount} active connection(s).",
                eventType,
                deliveredConnections);
        }
    }
}

public static class RealtimeWebSocketEndpoint
{
    public static IEndpointRouteBuilder MapRealtimeWebSocket(this IEndpointRouteBuilder endpoints)
    {
        endpoints.MapGet("/api/v1/realtime", ConnectAsync).RequireAuthorization();
        return endpoints;
    }

    private static async Task ConnectAsync(
        HttpContext context,
        ITenantContext tenant,
        ICurrentUser current,
        IRealtimeEventPublisher publisher)
    {
        if (!context.WebSockets.IsWebSocketRequest)
        {
            context.Response.StatusCode = StatusCodes.Status400BadRequest;
            await context.Response.WriteAsJsonAsync(
                new { detail = "A WebSocket connection is required." });
            return;
        }

        var isErpStaff = await ResolveIsErpStaffAsync(context, tenant.TenantId, current);
        using var socket = await context.WebSockets.AcceptWebSocketAsync();
        var connectionId = publisher.Register(
            tenant.TenantId,
            current.UserId,
            // Kaarigars share seller_staff + seller_id with the shop owner; keep
            // SellerId null on non-ERP staff sockets so PublishToSellerAsync never
            // leaks owner/customer PII to kaarigar workbenches.
            isErpStaff ? current.SellerId : null,
            socket,
            isStaffOrSeller: current.IsSeller || current.IsAdmin,
            isErpStaff: isErpStaff);
        var buffer = new byte[1024];
        try
        {
            while (socket.State == WebSocketState.Open && !context.RequestAborted.IsCancellationRequested)
            {
                var result = await socket.ReceiveAsync(
                    new ArraySegment<byte>(buffer),
                    context.RequestAborted);
                if (result.MessageType == WebSocketMessageType.Close) break;
            }
        }
        catch (OperationCanceledException) when (context.RequestAborted.IsCancellationRequested)
        {
        }
        finally
        {
            publisher.Unregister(tenant.TenantId, connectionId);
            if (socket.State is WebSocketState.Open or WebSocketState.CloseReceived)
            {
                await socket.CloseOutputAsync(
                    WebSocketCloseStatus.NormalClosure,
                    "Connection closed",
                    CancellationToken.None);
            }
        }

    }

    private static async Task<bool> ResolveIsErpStaffAsync(
        HttpContext context,
        Guid tenantId,
        ICurrentUser current)
    {
        if (current.IsInRole(Roles.SellerOwner, Roles.Admin)) return true;
        if (!current.IsInRole(Roles.SellerStaff)) return false;

        var dataSource = context.RequestServices.GetService(typeof(NpgsqlDataSource)) as NpgsqlDataSource;
        if (dataSource is null) return false;
        try
        {
            await using var conn = await dataSource.OpenConnectionAsync(context.RequestAborted);
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT EXISTS (
                    SELECT 1 FROM identity.staff_permissions
                    WHERE tenant_id = @t AND user_id = @u AND is_active = true
                ) AND NOT EXISTS (
                    SELECT 1 FROM workshop.kaarigars
                    WHERE tenant_id = @t AND user_id = @u
                )
                """;
            cmd.Parameters.AddWithValue("t", tenantId);
            cmd.Parameters.AddWithValue("u", current.UserId);
            return await cmd.ExecuteScalarAsync(context.RequestAborted) is true;
        }
        catch
        {
            return false;
        }
    }
}
