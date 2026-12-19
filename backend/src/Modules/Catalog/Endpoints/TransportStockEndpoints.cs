using System.Data;
using System.Data.Common;
using System.Text.Json;
using BuildingBlocks.Errors;
using BuildingBlocks.Realtime;
using BuildingBlocks.Security;
using Catalog.Data;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace Catalog.Endpoints;

public sealed record TransportStockItemInput(
    string? Id,
    string? ProductId,
    string? Name,
    int Quantity = 1,
    double WeightGrams = 0,
    double Value = 0,
    List<string>? Images = null,
    string? Huid = null,
    double? GrossWeightGrams = null,
    double? NetWeightGrams = null,
    string? Purity = null,
    string? Metal = null,
    string? Category = null);

public sealed record CreateTransportStockRequest(
    Guid? CustomerOrderId,
    string? CustomerOrderNumber,
    Guid? WorkshopOrderId,
    string? WorkshopOrderNumber,
    string? CustomerName,
    string? CustomerPhone,
    string? CustomerAddress,
    string? AssignedDriverName,
    string? AssignedDriverPhone,
    string? VehicleNumber,
    string? TransporterName,
    string? TrackingNumber,
    string? EwayBillNumber,
    List<TransportStockItemInput>? Items,
    double TotalWeightGrams = 0,
    double TotalValue = 0,
    string? Notes = null);

public sealed record UpdateTransportStockStatusRequest(
    string? Status,
    string? TrackingNumber = null,
    string? EwayBillNumber = null);

public sealed record TransportStockDto(
    Guid Id,
    string TransportNumber,
    Guid? CustomerOrderId,
    string? CustomerOrderNumber,
    Guid? WorkshopOrderId,
    string? WorkshopOrderNumber,
    string CustomerName,
    string CustomerPhone,
    string CustomerAddress,
    string? AssignedDriverName,
    string? AssignedDriverPhone,
    string? VehicleNumber,
    string? TransporterName,
    string Status,
    DateTime? PackedAt,
    DateTime? ShippedAt,
    DateTime? OutForDeliveryAt,
    DateTime? DeliveredAt,
    DateTime? ReturnedAt,
    string? TrackingNumber,
    string? EwayBillNumber,
    JsonElement Items,
    double TotalWeightGrams,
    double TotalValue,
    string? Notes,
    DateTime CreatedAt,
    DateTime? UpdatedAt,
    string CreatedByName);

/// <summary>
/// Post-billing transport & dispatch record creation and live delivery status tracking.
/// </summary>
public static class TransportStockEndpoints
{
    private static readonly HashSet<string> ValidStatuses = new(StringComparer.Ordinal)
    {
        "reserved",
        "packed",
        "shipped",
        "outForDelivery",
        "delivered",
        "returned"
    };

    public static IEndpointRouteBuilder MapTransportStockEndpoints(this IEndpointRouteBuilder endpoints)
    {
        var owner = endpoints.MapGroup("/api/v1/owner").RequireAuthorization();

        owner.MapGet("/transport-stocks", async (
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "billing", "view", ct);
            return Results.Ok(await ReadTransportStocksAsync(db, tenant.TenantId, ct));
        });

        owner.MapPost("/transport-stocks", CreateTransportStockAsync);
        owner.MapPatch("/transport-stocks/{id:guid}/status", UpdateTransportStockStatusAsync);

        return endpoints;
    }

    private static async Task<IResult> CreateTransportStockAsync(
        CreateTransportStockRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "billing", "create", ct);
        await ErpSchemaBootstrap.EnsureAsync(db, ct);

        var customerName = (req.CustomerName ?? "").Trim();
        var customerPhone = (req.CustomerPhone ?? "").Trim();
        var customerAddress = (req.CustomerAddress ?? "").Trim();
        var customerOrderNumber = TrimOrNull(req.CustomerOrderNumber);

        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            if (req.CustomerOrderId is { } orderId && orderId != Guid.Empty)
            {
                await using (var dupCmd = conn.CreateCommand())
                {
                    dupCmd.CommandText = """
                        SELECT id FROM ordering.transport_stocks
                        WHERE tenant_id = @t AND customer_order_id = @oid AND status <> 'returned'
                        LIMIT 1
                        """;
                    ErpSql.AddParam(dupCmd, "t", tenant.TenantId);
                    ErpSql.AddParam(dupCmd, "oid", orderId);
                    var existing = await dupCmd.ExecuteScalarAsync(ct);
                    if (existing is Guid)
                        throw DomainException.Conflict(
                            "A transport record already exists for this billed order.",
                            "transport_already_exists");
                }

                await using var ordCmd = conn.CreateCommand();
                ordCmd.CommandText = """
                    SELECT order_number, customer_name
                    FROM ordering.orders
                    WHERE id = @oid AND tenant_id = @t
                    LIMIT 1
                    """;
                ErpSql.AddParam(ordCmd, "oid", orderId);
                ErpSql.AddParam(ordCmd, "t", tenant.TenantId);
                await using var or = await ordCmd.ExecuteReaderAsync(ct);
                if (!await or.ReadAsync(ct))
                    return Results.NotFound();
                customerOrderNumber ??= ErpSql.S(or, 0);
                if (string.IsNullOrWhiteSpace(customerName))
                    customerName = ErpSql.S(or, 1);
            }

            if (string.IsNullOrWhiteSpace(customerName))
                throw DomainException.Validation("customerName", "Customer name is required.");

            var createdByName = await ErpSql.ResolveUserNameAsync(db, current.UserId, ct);
            var now = DateTime.UtcNow;
            var id = Guid.CreateVersion7();
            var transportNo = $"TRP-{now:yyyyMMdd}-{Random.Shared.Next(1000, 9999)}";
            var items = req.Items ?? new List<TransportStockItemInput>();
            var itemsJson = JsonSerializer.Serialize(items, new JsonSerializerOptions(JsonSerializerDefaults.Web));
            var totalWeight = req.TotalWeightGrams > 0
                ? req.TotalWeightGrams
                : items.Sum(i => i.GrossWeightGrams ?? i.WeightGrams);
            var totalValue = req.TotalValue > 0
                ? req.TotalValue
                : items.Sum(i => i.Value);

            await using (var ins = conn.CreateCommand())
            {
                ins.CommandText = """
                    INSERT INTO ordering.transport_stocks (
                        id, tenant_id, transport_number, customer_order_id, customer_order_number,
                        workshop_order_id, workshop_order_number, customer_name, customer_phone, customer_address,
                        assigned_driver_name, assigned_driver_phone, vehicle_number, transporter_name,
                        status, tracking_number, eway_bill_number, items_json,
                        total_weight_grams, total_value, notes,
                        created_by_user_id, created_by_name, created_at
                    ) VALUES (
                        @id, @t, @tn, @coid, @cono,
                        @woid, @wono, @cn, @cp, @ca,
                        @dn, @dp, @vn, @trn,
                        'reserved', @trk, @eway, CAST(@items AS jsonb),
                        @tw, @tv, @notes,
                        @cbu, @cbn, @now
                    );
                    """;
                ErpSql.AddParam(ins, "id", id);
                ErpSql.AddParam(ins, "t", tenant.TenantId);
                ErpSql.AddParam(ins, "tn", transportNo);
                ErpSql.AddParam(ins, "coid", req.CustomerOrderId is { } c && c != Guid.Empty ? c : DBNull.Value);
                ErpSql.AddParam(ins, "cono", (object?)customerOrderNumber ?? DBNull.Value);
                ErpSql.AddParam(ins, "woid", req.WorkshopOrderId is { } w && w != Guid.Empty ? w : DBNull.Value);
                ErpSql.AddParam(ins, "wono", (object?)TrimOrNull(req.WorkshopOrderNumber) ?? DBNull.Value);
                ErpSql.AddParam(ins, "cn", customerName);
                ErpSql.AddParam(ins, "cp", customerPhone);
                ErpSql.AddParam(ins, "ca", customerAddress);
                ErpSql.AddParam(ins, "dn", (object?)TrimOrNull(req.AssignedDriverName) ?? DBNull.Value);
                ErpSql.AddParam(ins, "dp", (object?)TrimOrNull(req.AssignedDriverPhone) ?? DBNull.Value);
                ErpSql.AddParam(ins, "vn", (object?)TrimOrNull(req.VehicleNumber) ?? DBNull.Value);
                ErpSql.AddParam(ins, "trn", (object?)TrimOrNull(req.TransporterName) ?? DBNull.Value);
                ErpSql.AddParam(ins, "trk", (object?)TrimOrNull(req.TrackingNumber) ?? DBNull.Value);
                ErpSql.AddParam(ins, "eway", (object?)TrimOrNull(req.EwayBillNumber) ?? DBNull.Value);
                ErpSql.AddParam(ins, "items", itemsJson);
                ErpSql.AddParam(ins, "tw", totalWeight);
                ErpSql.AddParam(ins, "tv", totalValue);
                ErpSql.AddParam(ins, "notes", (object?)TrimOrNull(req.Notes) ?? DBNull.Value);
                ErpSql.AddParam(ins, "cbu", current.UserId);
                ErpSql.AddParam(ins, "cbn", createdByName);
                ErpSql.AddParam(ins, "now", (DateTime?)now);
                await ins.ExecuteNonQueryAsync(ct);
            }

            if (req.CustomerOrderId is { } linkedOrderId && linkedOrderId != Guid.Empty)
            {
                await SyncOrderDeliveryStatusAsync(conn, tenant.TenantId, linkedOrderId, "reserved", now, ct);
            }

            await WriteAuditAsync(
                conn,
                tenant.TenantId,
                current,
                "transport_stock.created",
                id,
                null,
                new { transportNo, customerOrderId = req.CustomerOrderId, transporterName = req.TransporterName },
                now,
                ct);

            var created = (await ReadTransportStocksAsync(conn, tenant.TenantId, id, ct)).First();
            await realtime.PublishToTenantOwnersAsync(
                tenant,
                RealtimeEventNames.ErpTransportStockCreated,
                new { transportStock = created });
            await PublishTransportToCustomerAsync(
                conn, tenant.TenantId, created, RealtimeEventNames.ErpTransportStockCreated, realtime, ct);

            return Results.Ok(created);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> UpdateTransportStockStatusAsync(
        Guid id,
        UpdateTransportStockStatusRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "billing", "edit", ct);
        await ErpSchemaBootstrap.EnsureAsync(db, ct);

        var status = NormalizeStatus(req.Status);
        if (status is null)
            throw DomainException.Validation(
                "status",
                "Status must be reserved, packed, shipped, outForDelivery, delivered, or returned.");

        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var existing = (await ReadTransportStocksAsync(conn, tenant.TenantId, id, ct)).FirstOrDefault();
            if (existing is null) return Results.NotFound();

            var now = DateTime.UtcNow;
            var trk = TrimOrNull(req.TrackingNumber);
            var eway = TrimOrNull(req.EwayBillNumber);

            await using (var cmd = conn.CreateCommand())
            {
                cmd.CommandText = """
                    UPDATE ordering.transport_stocks
                    SET status = @st,
                        packed_at = CASE WHEN @st = 'packed' THEN COALESCE(packed_at, @now) ELSE packed_at END,
                        shipped_at = CASE WHEN @st = 'shipped' THEN COALESCE(shipped_at, @now) ELSE shipped_at END,
                        out_for_delivery_at = CASE WHEN @st = 'outForDelivery' THEN COALESCE(out_for_delivery_at, @now) ELSE out_for_delivery_at END,
                        delivered_at = CASE WHEN @st = 'delivered' THEN COALESCE(delivered_at, @now) ELSE delivered_at END,
                        returned_at = CASE WHEN @st = 'returned' THEN COALESCE(returned_at, @now) ELSE returned_at END,
                        tracking_number = COALESCE(@trk, tracking_number),
                        eway_bill_number = COALESCE(@eway, eway_bill_number),
                        updated_at = @now
                    WHERE id = @id AND tenant_id = @t;
                    """;
                ErpSql.AddParam(cmd, "st", status);
                ErpSql.AddParam(cmd, "now", (DateTime?)now);
                ErpSql.AddParam(cmd, "trk", (object?)trk ?? DBNull.Value);
                ErpSql.AddParam(cmd, "eway", (object?)eway ?? DBNull.Value);
                ErpSql.AddParam(cmd, "id", id);
                ErpSql.AddParam(cmd, "t", tenant.TenantId);
                await cmd.ExecuteNonQueryAsync(ct);
            }

            if (existing.CustomerOrderId is { } linkedOrderId && linkedOrderId != Guid.Empty)
            {
                var orderDeliveryStatus = status == "outForDelivery" ? "out_for_delivery" : status;
                await SyncOrderDeliveryStatusAsync(conn, tenant.TenantId, linkedOrderId, orderDeliveryStatus, now, ct);
            }

            await WriteAuditAsync(
                conn,
                tenant.TenantId,
                current,
                "transport_stock.status_updated",
                id,
                new { status = existing.Status },
                new { status, trackingNumber = trk ?? existing.TrackingNumber },
                now,
                ct);

            var updated = (await ReadTransportStocksAsync(conn, tenant.TenantId, id, ct)).First();
            await realtime.PublishToTenantOwnersAsync(
                tenant,
                RealtimeEventNames.ErpTransportStockStatusUpdated,
                new { transportStock = updated });
            await PublishTransportToCustomerAsync(
                conn, tenant.TenantId, updated, RealtimeEventNames.ErpTransportStockStatusUpdated, realtime, ct);

            return Results.Ok(updated);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<List<TransportStockDto>> ReadTransportStocksAsync(
        CatalogDbContext db,
        Guid tenantId,
        CancellationToken ct)
    {
        if (!db.Database.IsRelational()) return new List<TransportStockDto>();
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            return await ReadTransportStocksAsync(conn, tenantId, null, ct);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<List<TransportStockDto>> ReadTransportStocksAsync(
        DbConnection conn,
        Guid tenantId,
        Guid? singleId,
        CancellationToken ct)
    {
        var list = new List<TransportStockDto>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = singleId.HasValue
            ? """
              SELECT id, transport_number, customer_order_id, customer_order_number,
                     workshop_order_id, workshop_order_number, customer_name, customer_phone, customer_address,
                     assigned_driver_name, assigned_driver_phone, vehicle_number, transporter_name,
                     status, packed_at, shipped_at, out_for_delivery_at, delivered_at, returned_at,
                     tracking_number, eway_bill_number, items_json::text, total_weight_grams, total_value,
                     notes, created_at, updated_at, created_by_name
              FROM ordering.transport_stocks
              WHERE tenant_id = @t AND id = @id
              ORDER BY created_at DESC;
              """
            : """
              SELECT id, transport_number, customer_order_id, customer_order_number,
                     workshop_order_id, workshop_order_number, customer_name, customer_phone, customer_address,
                     assigned_driver_name, assigned_driver_phone, vehicle_number, transporter_name,
                     status, packed_at, shipped_at, out_for_delivery_at, delivered_at, returned_at,
                     tracking_number, eway_bill_number, items_json::text, total_weight_grams, total_value,
                     notes, created_at, updated_at, created_by_name
              FROM ordering.transport_stocks
              WHERE tenant_id = @t
              ORDER BY created_at DESC;
              """;
        ErpSql.AddParam(cmd, "t", tenantId);
        if (singleId is { } sid) ErpSql.AddParam(cmd, "id", sid);
        await using var r = await cmd.ExecuteReaderAsync(ct);
        while (await r.ReadAsync(ct))
        {
            var itemsRaw = ErpSql.S(r, 21);
            using var doc = JsonDocument.Parse(string.IsNullOrWhiteSpace(itemsRaw) ? "[]" : itemsRaw);
            list.Add(new TransportStockDto(
                Id: ErpSql.G(r, 0),
                TransportNumber: ErpSql.S(r, 1),
                CustomerOrderId: ErpSql.GN(r, 2),
                CustomerOrderNumber: r.IsDBNull(3) ? null : ErpSql.S(r, 3),
                WorkshopOrderId: ErpSql.GN(r, 4),
                WorkshopOrderNumber: r.IsDBNull(5) ? null : ErpSql.S(r, 5),
                CustomerName: ErpSql.S(r, 6),
                CustomerPhone: ErpSql.S(r, 7),
                CustomerAddress: ErpSql.S(r, 8),
                AssignedDriverName: r.IsDBNull(9) ? null : ErpSql.S(r, 9),
                AssignedDriverPhone: r.IsDBNull(10) ? null : ErpSql.S(r, 10),
                VehicleNumber: r.IsDBNull(11) ? null : ErpSql.S(r, 11),
                TransporterName: r.IsDBNull(12) ? null : ErpSql.S(r, 12),
                Status: ErpSql.S(r, 13),
                PackedAt: ErpSql.DTN(r, 14),
                ShippedAt: ErpSql.DTN(r, 15),
                OutForDeliveryAt: ErpSql.DTN(r, 16),
                DeliveredAt: ErpSql.DTN(r, 17),
                ReturnedAt: ErpSql.DTN(r, 18),
                TrackingNumber: r.IsDBNull(19) ? null : ErpSql.S(r, 19),
                EwayBillNumber: r.IsDBNull(20) ? null : ErpSql.S(r, 20),
                Items: doc.RootElement.Clone(),
                TotalWeightGrams: ErpSql.D(r, 22),
                TotalValue: ErpSql.D(r, 23),
                Notes: r.IsDBNull(24) ? null : ErpSql.S(r, 24),
                CreatedAt: ErpSql.DT(r, 25),
                UpdatedAt: ErpSql.DTN(r, 26),
                CreatedByName: ErpSql.S(r, 27)));
        }
        return list;
    }

    private static string? NormalizeStatus(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return null;
        var trimmed = raw.Trim();
        if (string.Equals(trimmed, "out_for_delivery", StringComparison.OrdinalIgnoreCase) ||
            string.Equals(trimmed, "outForDelivery", StringComparison.OrdinalIgnoreCase))
        {
            return "outForDelivery";
        }
        var lower = trimmed.ToLowerInvariant();
        return ValidStatuses.Contains(lower) ? lower : null;
    }

    private static string? TrimOrNull(string? value)
    {
        var trimmed = (value ?? "").Trim();
        return trimmed.Length == 0 ? null : trimmed;
    }

    private static async Task SyncOrderDeliveryStatusAsync(
        DbConnection conn,
        Guid tenantId,
        Guid orderId,
        string deliveryStatus,
        DateTime now,
        CancellationToken ct)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = """
            UPDATE ordering.orders
            SET delivery_status = @ds,
                updated_at = @now
            WHERE id = @oid AND tenant_id = @t;
            """;
        ErpSql.AddParam(cmd, "ds", deliveryStatus);
        ErpSql.AddParam(cmd, "now", (DateTime?)now);
        ErpSql.AddParam(cmd, "oid", orderId);
        ErpSql.AddParam(cmd, "t", tenantId);
        await cmd.ExecuteNonQueryAsync(ct);
    }

    private static async Task PublishTransportToCustomerAsync(
        DbConnection conn,
        Guid tenantId,
        TransportStockDto transport,
        string eventType,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        Guid customerId = Guid.Empty;
        if (transport.CustomerOrderId is { } orderId && orderId != Guid.Empty)
        {
            await using var ordCmd = conn.CreateCommand();
            ordCmd.CommandText = "SELECT customer_id FROM ordering.orders WHERE id = @oid AND tenant_id = @t LIMIT 1";
            ErpSql.AddParam(ordCmd, "oid", orderId);
            ErpSql.AddParam(ordCmd, "t", tenantId);
            var raw = await ordCmd.ExecuteScalarAsync(ct);
            if (raw is Guid gid && gid != Guid.Empty) customerId = gid;
        }
        if (customerId == Guid.Empty && string.IsNullOrWhiteSpace(transport.CustomerPhone)) return;

        await ErpSql.PublishToCustomerUsersAsync(
            realtime,
            conn,
            tenantId,
            customerId,
            eventType,
            new { transportStock = transport },
            transport.CustomerPhone,
            ct);
    }

    private static async Task WriteAuditAsync(
        DbConnection conn,
        Guid tenantId,
        ICurrentUser current,
        string action,
        Guid entityId,
        object? before,
        object? after,
        DateTime at,
        CancellationToken ct)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = """
            INSERT INTO platform.audit_log (
                id, tenant_id, actor_user_id, actor_role, action, entity_type, entity_id, before, after, at
            ) VALUES (
                @id, @t, @au, @ar, @act, 'transport_stock', @eid,
                CAST(@before AS jsonb), CAST(@after AS jsonb), @at
            );
            """;
        ErpSql.AddParam(cmd, "id", Guid.CreateVersion7());
        ErpSql.AddParam(cmd, "t", tenantId);
        ErpSql.AddParam(cmd, "au", current.IsAuthenticated && current.UserId != Guid.Empty ? current.UserId : DBNull.Value);
        ErpSql.AddParam(cmd, "ar", (object?)current.Role ?? DBNull.Value);
        ErpSql.AddParam(cmd, "act", action);
        ErpSql.AddParam(cmd, "eid", entityId);
        ErpSql.AddParam(cmd, "before", before is null ? DBNull.Value : JsonSerializer.Serialize(before));
        ErpSql.AddParam(cmd, "after", after is null ? DBNull.Value : JsonSerializer.Serialize(after));
        ErpSql.AddParam(cmd, "at", (DateTime?)at);
        await cmd.ExecuteNonQueryAsync(ct);
    }
}
