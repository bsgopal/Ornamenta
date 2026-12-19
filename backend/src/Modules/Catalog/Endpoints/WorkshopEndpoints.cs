using System.Data;
using System.Text.Json;
using BuildingBlocks.Audit;
using BuildingBlocks.Errors;
using BuildingBlocks.Realtime;
using BuildingBlocks.Security;
using Catalog.Data;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace Catalog.Endpoints;

public sealed record KaarigarVisibilityDto(
    bool Orders = true,
    bool Payments = true,
    bool Designs = true,
    bool Delivery = false);

public sealed record KaarigarDto(
    string Id,
    Guid? UserId,
    string Name,
    string Phone,
    string Email,
    string WorkshopName,
    string Specialty,
    double WastageAllowancePct,
    long RatePerGramMinor,
    long PendingDuesMinor,
    bool IsActive,
    DateTime CreatedAt,
    KaarigarVisibilityDto? Visibility = null);

public sealed record UpsertKaarigarRequest(
    string? Id,
    string Name,
    string Phone,
    string? Email,
    string? WorkshopName,
    string? Specialty,
    double WastageAllowancePct,
    double RatePerGram,
    bool? IsActive,
    KaarigarVisibilityDto? Visibility = null);

public sealed record WorkshopMaterialDto(
    Guid Id,
    string Kind,
    string MaterialName,
    string Purity,
    int QtyCount,
    double WeightGrams,
    string Unit,
    double RatePerUnit,
    string Notes);

public sealed record CreateWorkshopMaterialInput(
    string Kind,
    string MaterialName,
    string? Purity,
    int QtyCount,
    double WeightGrams,
    string? Unit,
    double RatePerUnit,
    string? Notes);

public sealed record WorkshopOrderDto(
    Guid Id,
    string OrderNumber,
    Guid? CustomerOrderId,
    string CustomerName,
    string KaarigarId,
    string KaarigarName,
    string Status,
    string Metal,
    string Purity,
    string HsnCode,
    double IssuedWeightGrams,
    double ConsumedWeightGrams,
    double ReturnedWeightGrams,
    DateTime IssuedAt,
    DateTime? DueDate,
    DateTime? RevisedDate,
    DateTime? CompletedAt,
    string Notes,
    IReadOnlyList<WorkshopMaterialDto> Materials,
    int UnstockedCount,
    int TotalConsumedCount,
    IReadOnlyList<string>? Images = null,
    IReadOnlyList<string>? Videos = null,
    bool KaarigarCanEdit = true,
    bool KaarigarCanDelete = false,
    Guid? CustomOrderId = null,
    string CustomerOrderNumber = "",
    string CustomOrderNumber = "",
    string ErpOrderNumber = "");

public sealed record UpdateWorkshopOrderRequest(
    string? Status,
    string? KaarigarId,
    string? KaarigarName,
    Guid? CustomerOrderId,
    Guid? CustomOrderId,
    string? CustomerName,
    string? Metal,
    string? Purity,
    string? HsnCode,
    DateTime? DueDate,
    DateTime? RevisedDate,
    bool ClearDueDate = false,
    bool ClearRevisedDate = false,
    string? Notes = null,
    List<CreateWorkshopMaterialInput>? Materials = null,
    IReadOnlyList<string>? Images = null,
    IReadOnlyList<string>? Videos = null,
    bool ClearCustomerOrderLink = false,
    bool ClearCustomOrderLink = false);

public sealed record CreateWorkshopOrderRequest(
    string? OrderNumber,
    Guid? CustomerOrderId,
    string? CustomerName,
    string KaarigarId,
    string? KaarigarName,
    string? Metal,
    string? Purity,
    string? HsnCode,
    DateTime? DueDate,
    DateTime? RevisedDate,
    string? Notes,
    List<CreateWorkshopMaterialInput>? Materials,
    IReadOnlyList<string>? Images = null,
    IReadOnlyList<string>? Videos = null);

/// <summary>Body posted by the ERP when a custom order becomes a shop order.</summary>
public sealed record CreateWorkshopOrderFromCustomOrderRequest(
    Guid CustomOrderId,
    string? CustomerName,
    string KaarigarId,
    string? KaarigarName,
    string? Metal,
    string? Purity,
    string? HsnCode,
    DateTime? DueDate,
    DateTime? RevisedDate,
    string? Notes,
    List<CreateWorkshopMaterialInput>? Materials,
    IReadOnlyList<string>? Images = null,
    IReadOnlyList<string>? Videos = null);

public sealed record UpdateWorkshopScheduleRequest(
    DateTime? ExpectedDate,
    DateTime? RevisedDate);

public sealed record ConsumeWorkshopOrderRequest(
    string? ConsumptionType,
    string ItemName,
    string Metal,
    string? ItemCategory,
    string? Design,
    string Purity,
    string? HsnCode,
    double GrossWeightGrams,
    double TareWeight1Grams,
    double TareWeight2Grams,
    string? StoneMasterId,
    string? StoneName,
    int StoneCountUsed,
    double StoneWeightGrams,
    double StoneRate,
    int StoneCountReturned,
    double StoneWeightReturnedGrams,
    double WastagePercent,
    string? MakingChargeKind,
    double MakingChargeValue,
    double LabourPayable,
    double MetalReturnedGrams,
    string? Notes,
    IReadOnlyList<string>? Images = null,
    IReadOnlyList<string>? Videos = null);

public sealed record BatchConsumeWorkshopOrderRequest(
    string? KaarigarId,
    string? ConsumedByName,
    string? ConsumptionType,
    List<ConsumeWorkshopOrderRequest>? Items);

public sealed record WorkshopConsumptionDto(
    Guid Id,
    Guid WorkshopOrderId,
    string WorkshopOrderNumber,
    string CustomerName,
    Guid? CustomerOrderId,
    string KaarigarId,
    string KaarigarName,
    DateTime ConsumedAt,
    string ConsumedByName,
    string ConsumptionType,
    string ItemName,
    string Metal,
    string ItemCategory,
    string Design,
    string Purity,
    string HsnCode,
    double GrossWeightGrams,
    double TareWeight1Grams,
    double TareWeight2Grams,
    string StoneMasterId,
    string StoneName,
    int StoneCountUsed,
    double StoneWeightGrams,
    double StoneRate,
    int StoneCountReturned,
    double StoneWeightReturnedGrams,
    double NetWeightGrams,
    double WastagePercent,
    string MakingChargeKind,
    double MakingChargeValue,
    double LabourPayable,
    double MetalReturnedGrams,
    Guid? PushedToStockProductId,
    string Notes,
    IReadOnlyList<string>? Images = null,
    IReadOnlyList<string>? Videos = null);

public sealed record UnstockedWorkshopOrderDto(
    Guid WorkshopOrderId,
    string OrderNumber,
    Guid? CustomerOrderId,
    string CustomerName,
    string KaarigarName,
    string Status,
    IReadOnlyList<WorkshopConsumptionDto> UnstockedItems);

public sealed record KaarigarPaymentDto(
    Guid Id,
    string KaarigarId,
    string KaarigarName,
    Guid? WorkshopOrderId,
    string WorkshopOrderNumber,
    Guid? ConsumptionLogId,
    double Amount,
    string PaymentStatus,
    string PaymentMode,
    string ReferenceNo,
    DateTime PaidAt,
    string CreatedByName,
    string Notes);

public sealed record CreateKaarigarPaymentRequest(
    string KaarigarId,
    string? KaarigarName,
    Guid? WorkshopOrderId,
    string? WorkshopOrderNumber,
    Guid? ConsumptionLogId,
    double Amount,
    string? PaymentStatus,
    string? PaymentMode,
    string? ReferenceNo,
    string? Notes);

/// <summary>
/// Workshop Management endpoints: Kaarigars, Workshop Orders & Material Issuance,
/// Partial/Full Consumption Logs, Unstocked Item Queue for Stock Add, and Kaarigar Payments.
/// </summary>
public static class WorkshopEndpoints
{
    public static IEndpointRouteBuilder MapWorkshopEndpoints(this IEndpointRouteBuilder endpoints)
    {
        var owner = endpoints.MapGroup("/api/v1/owner/workshop").RequireAuthorization();

        // Kaarigars (Created ONLY under Workshop Management)
        owner.MapGet("/kaarigars", async (
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "workshop", "view", ct);
            return Results.Ok(await ReadKaarigarsAsync(db, tenant.TenantId, ct));
        });

        owner.MapPost("/kaarigars", UpsertKaarigarAsync);

        owner.MapDelete("/kaarigars/{id}", async (
            string id, CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            IRealtimeEventPublisher realtime, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "workshop", "delete", ct);
            if (!db.Database.IsRelational()) return Results.NoContent();
            await ErpSchemaBootstrap.EnsureAsync(db, ct);
            var conn = db.Database.GetDbConnection();
            var close = conn.State != ConnectionState.Open;
            if (close) await conn.OpenAsync(ct);
            try
            {
                await using var cmd = conn.CreateCommand();
                cmd.CommandText = "DELETE FROM workshop.kaarigars WHERE id = @id AND tenant_id = @t";
                ErpSql.AddParam(cmd, "id", id);
                ErpSql.AddParam(cmd, "t", tenant.TenantId);
                var n = await cmd.ExecuteNonQueryAsync(ct);
                if (n == 0) return Results.NotFound();
                await realtime.PublishToTenantOwnersAsync(
                    tenant, RealtimeEventNames.WorkshopKaarigarDeleted,
                    new { id });
                return Results.NoContent();
            }
            finally
            {
                if (close) await conn.CloseAsync();
            }
        });

        // Workshop Orders
        owner.MapGet("/orders", async (
            string? status, Guid? customerOrderId,
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "workshop", "view", ct);
            return Results.Ok(await ReadWorkshopOrdersAsync(db, tenant.TenantId, status, customerOrderId, ct));
        });

        owner.MapPost("/orders", CreateWorkshopOrderAsync);

        // Converts a customer's design request (ordering.custom_orders) into a
        // shop order issued to a kaarigar. The app posts here when the ERP turns
        // a custom order into work for the workshop.
        owner.MapPost("/orders/from-custom-order", CreateWorkshopOrderFromCustomOrderAsync);

        owner.MapPatch("/orders/{id:guid}", UpdateWorkshopOrderAsync);

        owner.MapPatch("/orders/{id:guid}/status", async (
            Guid id, JsonElement body,
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            IAuditLog audit, IRealtimeEventPublisher realtime, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "workshop", "edit", ct);
            return await UpdateWorkshopOrderStatusCoreAsync(
                id, body, db, tenant, current, audit, realtime, requireKaarigarOwnership: false, ct);
        });

        owner.MapDelete("/orders/{id:guid}", async (
            Guid id, CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            IAuditLog audit, IRealtimeEventPublisher realtime, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "workshop", "delete", ct);
            if (!db.Database.IsRelational()) return Results.NoContent();
            await ErpSchemaBootstrap.EnsureAsync(db, ct);
            var conn = db.Database.GetDbConnection();
            var close = conn.State != ConnectionState.Open;
            if (close) await conn.OpenAsync(ct);
            try
            {
                object? before = null;
                string? deletedKaarigarId = null;
                await using (var snap = conn.CreateCommand())
                {
                    snap.CommandText = "SELECT order_number, kaarigar_id, status, issued_weight_mg FROM workshop.orders WHERE id = @id AND tenant_id = @t";
                    ErpSql.AddParam(snap, "id", id);
                    ErpSql.AddParam(snap, "t", tenant.TenantId);
                    await using var r = await snap.ExecuteReaderAsync(ct);
                    if (!await r.ReadAsync(ct)) return Results.NotFound();
                    deletedKaarigarId = ErpSql.S(r, 1);
                    before = new
                    {
                        orderNumber = ErpSql.S(r, 0),
                        kaarigarId = deletedKaarigarId,
                        status = ErpSql.S(r, 2),
                        issuedWeightGrams = ErpSql.I(r, 3) / 1000.0
                    };
                }

                await using var tx = await conn.BeginTransactionAsync(ct);
                await using (var payDel = conn.CreateCommand())
                {
                    payDel.Transaction = tx;
                    payDel.CommandText = "DELETE FROM workshop.kaarigar_payments WHERE workshop_order_id = @id AND tenant_id = @t";
                    ErpSql.AddParam(payDel, "id", id);
                    ErpSql.AddParam(payDel, "t", tenant.TenantId);
                    await payDel.ExecuteNonQueryAsync(ct);
                }
                await using (var logDel = conn.CreateCommand())
                {
                    logDel.Transaction = tx;
                    logDel.CommandText = "DELETE FROM workshop.consumption_logs WHERE workshop_order_id = @id AND tenant_id = @t";
                    ErpSql.AddParam(logDel, "id", id);
                    ErpSql.AddParam(logDel, "t", tenant.TenantId);
                    await logDel.ExecuteNonQueryAsync(ct);
                }
                await using (var matDel = conn.CreateCommand())
                {
                    matDel.Transaction = tx;
                    matDel.CommandText = "DELETE FROM workshop.order_materials WHERE workshop_order_id = @id";
                    ErpSql.AddParam(matDel, "id", id);
                    await matDel.ExecuteNonQueryAsync(ct);
                }
                int deleted;
                await using (var cmd = conn.CreateCommand())
                {
                    cmd.Transaction = tx;
                    cmd.CommandText = "DELETE FROM workshop.orders WHERE id = @id AND tenant_id = @t";
                    ErpSql.AddParam(cmd, "id", id);
                    ErpSql.AddParam(cmd, "t", tenant.TenantId);
                    deleted = await cmd.ExecuteNonQueryAsync(ct);
                }
                await tx.CommitAsync(ct);
                if (deleted == 0) return Results.NotFound();
                await audit.WriteAsync("workshop.order.deleted", "workshop_order", id, before, null, ct);
                await realtime.PublishToTenantOwnersAsync(
                    tenant, RealtimeEventNames.WorkshopOrderDeleted, new { id });
                if (!string.IsNullOrWhiteSpace(deletedKaarigarId))
                {
                    var deletedKaarigarUserId = await ResolveKaarigarUserIdAsync(conn, tenant.TenantId, deletedKaarigarId, ct);
                    if (deletedKaarigarUserId.HasValue)
                    {
                        await realtime.PublishAsync(
                            tenant.TenantId,
                            RealtimeEventNames.WorkshopOrderDeleted,
                            new { id },
                            new RealtimeAudience(UserId: deletedKaarigarUserId.Value),
                            CancellationToken.None);
                    }
                }
                return Results.NoContent();
            }
            finally
            {
                if (close) await conn.CloseAsync();
            }
        });

        owner.MapPatch("/orders/{id:guid}/schedule", async (
            Guid id, UpdateWorkshopScheduleRequest req,
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            IRealtimeEventPublisher realtime, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "workshop", "edit", ct);
            await ErpSchemaBootstrap.EnsureAsync(db, ct);
            var conn = db.Database.GetDbConnection();
            var close = conn.State != ConnectionState.Open;
            if (close) await conn.OpenAsync(ct);
            try
            {
                await using var cmd = conn.CreateCommand();
                cmd.CommandText = """
                    UPDATE workshop.orders
                    SET due_date = @expected,
                        revised_date = @revised,
                        updated_at = now()
                    WHERE id = @id AND tenant_id = @t
                    """;
                ErpSql.AddParam(cmd, "expected", req.ExpectedDate);
                ErpSql.AddParam(cmd, "revised", req.RevisedDate);
                ErpSql.AddParam(cmd, "id", id);
                ErpSql.AddParam(cmd, "t", tenant.TenantId);
                if (await cmd.ExecuteNonQueryAsync(ct) == 0) return Results.NotFound();

                var order = (await ReadWorkshopOrdersAsync(db, tenant.TenantId, null, null, ct))
                    .FirstOrDefault(item => item.Id == id);
                if (order is null) return Results.NotFound();
                await PublishWorkshopOrderEventAsync(
                    realtime, conn, tenant, RealtimeEventNames.WorkshopOrderScheduleUpdated, order, ct);
                return Results.Ok(order);
            }
            finally
            {
                if (close) await conn.CloseAsync();
            }
        });

        // Consumption & Unstocked queue
        owner.MapGet("/consumption-logs", async (
            Guid? workshopOrderId, CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "workshop", "view", ct);
            return Results.Ok(await ReadConsumptionLogsAsync(db, tenant.TenantId, workshopOrderId, onlyUnstocked: false, ct));
        });

        owner.MapGet("/unstocked-orders", async (
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "products", "view", ct);
            var orders = await ReadWorkshopOrdersAsync(db, tenant.TenantId, null, null, ct);
            var unstocked = await ReadConsumptionLogsAsync(db, tenant.TenantId, null, onlyUnstocked: true, ct);
            var grouped = unstocked.GroupBy(c => c.WorkshopOrderId).ToDictionary(g => g.Key, g => g.ToList());

            var result = orders
                .Where(o => grouped.ContainsKey(o.Id))
                .Select(o => new UnstockedWorkshopOrderDto(
                    o.Id, o.OrderNumber, o.CustomerOrderId, o.CustomerName, o.KaarigarName, o.Status,
                    grouped[o.Id]))
                .ToList();
            return Results.Ok(result);
        });

        owner.MapPost("/orders/{id:guid}/consume", async (
            Guid id, ConsumeWorkshopOrderRequest req,
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            IAuditLog audit, IRealtimeEventPublisher realtime, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "workshop", "edit", ct);
            return await ConsumeWorkshopOrderCoreAsync(
                id, req, db, tenant, current, audit, realtime, requireKaarigarOwnership: false, ct);
        });

        // Kaarigar Payments
        owner.MapGet("/payments", async (
            string? kaarigarId, CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "workshop", "view", ct);
            return Results.Ok(await ReadKaarigarPaymentsAsync(db, tenant.TenantId, kaarigarId, ct));
        });

        owner.MapPost("/payments", CreateKaarigarPaymentAsync);

        endpoints.MapGet("/api/v1/kaarigar/me", async (
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            if (!current.IsAuthenticated) return Results.Unauthorized();
            if (!current.IsInRole(Roles.Kaarigar, Roles.SellerStaff, Roles.SellerOwner, Roles.Admin))
                return Results.Forbid();
            var kaarigar = (await ReadKaarigarsAsync(db, tenant.TenantId, ct))
                .FirstOrDefault(k => k.UserId == current.UserId && k.IsActive);
            return kaarigar is null
                ? Results.NotFound(new { message = "No active kaarigar profile is linked to this account." })
                : Results.Ok(kaarigar);
        }).RequireAuthorization();

        // Self-service Kaarigar portal endpoints (matched by authenticated userId)
        endpoints.MapGet("/api/v1/kaarigar/my-orders", async (
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            if (!current.IsAuthenticated)
                return Results.Unauthorized();
            if (!current.IsInRole(Roles.Kaarigar, Roles.SellerStaff, Roles.SellerOwner, Roles.Admin))
                return Results.Forbid();
            await ErpSchemaBootstrap.EnsureAsync(db, ct);
            var allOrders = await ReadWorkshopOrdersAsync(db, tenant.TenantId, null, null, ct);
            var kaarigars = await ReadKaarigarsAsync(db, tenant.TenantId, ct);
            var matchedIds = kaarigars
                .Where(k => k.UserId == current.UserId)
                .Select(k => k.Id)
                .ToHashSet(StringComparer.OrdinalIgnoreCase);

            var isSeller = current.IsInRole(Roles.SellerOwner, Roles.Admin);
            var filtered = isSeller
                ? allOrders
                : allOrders
                    .Where(o => matchedIds.Contains(o.KaarigarId))
                    .Select(ScrubForKaarigar)
                    .ToList();
            return Results.Ok(filtered);
        }).RequireAuthorization();

        endpoints.MapPatch("/api/v1/kaarigar/my-orders/{id:guid}/status", async (
            Guid id, JsonElement body,
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            IAuditLog audit, IRealtimeEventPublisher realtime, CancellationToken ct) =>
        {
            if (!current.IsAuthenticated) return Results.Unauthorized();
            if (!current.IsInRole(Roles.Kaarigar, Roles.SellerStaff, Roles.SellerOwner, Roles.Admin))
                return Results.Forbid();
            var isSeller = current.IsInRole(Roles.SellerOwner, Roles.Admin);
            return await UpdateWorkshopOrderStatusCoreAsync(
                id, body, db, tenant, current, audit, realtime, requireKaarigarOwnership: !isSeller, ct);
        }).RequireAuthorization();

        endpoints.MapPost("/api/v1/kaarigar/my-orders/{id:guid}/consume", async (
            Guid id, ConsumeWorkshopOrderRequest req,
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            IAuditLog audit, IRealtimeEventPublisher realtime, CancellationToken ct) =>
        {
            if (!current.IsAuthenticated) return Results.Unauthorized();
            if (!current.IsInRole(Roles.Kaarigar, Roles.SellerStaff, Roles.SellerOwner, Roles.Admin))
                return Results.Forbid();
            var isSeller = current.IsInRole(Roles.SellerOwner, Roles.Admin);
            return await ConsumeWorkshopOrderCoreAsync(
                id, req, db, tenant, current, audit, realtime, requireKaarigarOwnership: !isSeller, ct);
        }).RequireAuthorization();

        endpoints.MapPost("/api/v1/kaarigar/workshop-orders/{id:guid}/consumption", async (
            Guid id, BatchConsumeWorkshopOrderRequest req,
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            IAuditLog audit, IRealtimeEventPublisher realtime, CancellationToken ct) =>
        {
            if (!current.IsAuthenticated) return Results.Unauthorized();
            if (!current.IsInRole(Roles.Kaarigar, Roles.SellerStaff, Roles.SellerOwner, Roles.Admin))
                return Results.Forbid();
            var isSeller = current.IsInRole(Roles.SellerOwner, Roles.Admin);
            var items = req.Items ?? [];
            if (items.Count == 0)
                throw DomainException.Validation("items", "At least one material consumption item is required.");
            WorkshopConsumptionDto? lastResult = null;
            foreach (var item in items)
            {
                var res = await ConsumeWorkshopOrderCoreAsync(
                    id, item, db, tenant, current, audit, realtime, requireKaarigarOwnership: !isSeller, ct);
                if (res is Microsoft.AspNetCore.Http.HttpResults.Ok<WorkshopConsumptionDto> ok)
                {
                    lastResult = ok.Value;
                }
                else
                {
                    return res;
                }
            }
            return Results.Ok(lastResult);
        }).RequireAuthorization();

        endpoints.MapGet("/api/v1/kaarigar/my-consumption-logs", async (
            Guid? workshopOrderId,
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            if (!current.IsAuthenticated) return Results.Unauthorized();
            if (!current.IsInRole(Roles.Kaarigar, Roles.SellerStaff, Roles.SellerOwner, Roles.Admin))
                return Results.Forbid();
            var allLogs = await ReadConsumptionLogsAsync(db, tenant.TenantId, workshopOrderId, onlyUnstocked: false, ct);
            if (current.IsInRole(Roles.SellerOwner, Roles.Admin))
                return Results.Ok(allLogs);
            var myKaarigarIds = (await ReadKaarigarsAsync(db, tenant.TenantId, ct))
                .Where(k => k.UserId == current.UserId)
                .Select(k => k.Id)
                .ToHashSet(StringComparer.OrdinalIgnoreCase);
            return Results.Ok(allLogs
                .Where(l => myKaarigarIds.Contains(l.KaarigarId))
                .Select(l => l with { CustomerName = "", CustomerOrderId = null })
                .ToList());
        }).RequireAuthorization();

        endpoints.MapGet("/api/v1/kaarigar/my-payments", async (
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            if (!current.IsAuthenticated) return Results.Unauthorized();
            if (!current.IsInRole(Roles.Kaarigar, Roles.SellerStaff, Roles.SellerOwner, Roles.Admin))
                return Results.Forbid();
            if (current.IsInRole(Roles.SellerOwner, Roles.Admin))
                return Results.Ok(await ReadKaarigarPaymentsAsync(db, tenant.TenantId, null, ct));
            var myKaarigar = (await ReadKaarigarsAsync(db, tenant.TenantId, ct))
                .FirstOrDefault(k => k.UserId == current.UserId && k.IsActive);
            if (myKaarigar is null)
                return Results.Ok(Array.Empty<KaarigarPaymentDto>());
            return Results.Ok(await ReadKaarigarPaymentsAsync(db, tenant.TenantId, myKaarigar.Id, ct));
        }).RequireAuthorization();

        return endpoints;
    }

    private static string NormalizeWorkshopStatus(string? rawStatus) =>
        (rawStatus ?? "").Trim().ToLowerInvariant() switch
        {
            "draft" => "draft",
            "issued" => "issued",
            "in_progress" or "inprogress" => "in_progress",
            "partially_delivered" or "partial" or "partiallydelivered" => "partially_delivered",
            "delivered" or "fully_delivered" or "consumed" or "full_complete" or "full" => "consumed",
            "settled" => "settled",
            "closed" => "closed",
            "redesigning" or "rework" => "redesigning",
            "cancelled" => "cancelled",
            _ => "",
        };

    private static IReadOnlyList<string> ParseJsonStringList(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return Array.Empty<string>();
        try
        {
            return JsonSerializer.Deserialize<List<string>>(raw) ?? [];
        }
        catch
        {
            return Array.Empty<string>();
        }
    }

    private static KaarigarVisibilityDto ParseVisibility(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return new KaarigarVisibilityDto();
        try
        {
            return JsonSerializer.Deserialize<KaarigarVisibilityDto>(
                raw, new JsonSerializerOptions { PropertyNameCaseInsensitive = true })
                ?? new KaarigarVisibilityDto();
        }
        catch
        {
            return new KaarigarVisibilityDto();
        }
    }

    private static async Task<IResult> UpdateWorkshopOrderAsync(
        Guid id,
        UpdateWorkshopOrderRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IAuditLog audit,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "workshop", "edit", ct);
        await ErpSchemaBootstrap.EnsureAsync(db, ct);

        string? normalizedStatus = null;
        if (!string.IsNullOrWhiteSpace(req.Status))
        {
            normalizedStatus = NormalizeWorkshopStatus(req.Status);
            if (string.IsNullOrEmpty(normalizedStatus))
                throw DomainException.Validation("status", "Invalid workshop status.");
        }

        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            Guid? oldCustomerOrderId = null;
            Guid? oldCustomOrderId = null;
            string currentStatus = "issued";
            string currentKaarigarId = "";
            string currentKaarigarName = "";
            string currentCustomerName = "";
            string currentMetal = "";
            string currentPurity = "";
            string currentHsn = "";
            DateTime? currentDueDate = null;
            DateTime? currentRevisedDate = null;
            string currentNotes = "";
            string currentImagesJson = "[]";
            string currentVideosJson = "[]";
            int currentIssuedMg = 0;

            await using (var snap = conn.CreateCommand())
            {
                snap.CommandText = """
                    SELECT status, kaarigar_id, kaarigar_name, customer_order_id, custom_order_id,
                           customer_name, metal, purity, hsn_code, due_date, revised_date,
                           notes, COALESCE(images_json, '[]'), COALESCE(videos_json, '[]'),
                           issued_weight_mg
                    FROM workshop.orders
                    WHERE id = @id AND tenant_id = @t
                    LIMIT 1
                    """;
                ErpSql.AddParam(snap, "id", id);
                ErpSql.AddParam(snap, "t", tenant.TenantId);
                await using var r = await snap.ExecuteReaderAsync(ct);
                if (!await r.ReadAsync(ct)) return Results.NotFound();
                currentStatus = ErpSql.S(r, 0);
                currentKaarigarId = ErpSql.S(r, 1);
                currentKaarigarName = ErpSql.S(r, 2);
                oldCustomerOrderId = ErpSql.GN(r, 3);
                oldCustomOrderId = ErpSql.GN(r, 4);
                currentCustomerName = ErpSql.S(r, 5);
                currentMetal = ErpSql.S(r, 6);
                currentPurity = ErpSql.S(r, 7);
                currentHsn = ErpSql.S(r, 8);
                currentDueDate = ErpSql.DTN(r, 9);
                currentRevisedDate = ErpSql.DTN(r, 10);
                currentNotes = ErpSql.S(r, 11);
                currentImagesJson = ErpSql.S(r, 12);
                currentVideosJson = ErpSql.S(r, 13);
                currentIssuedMg = ErpSql.I(r, 14);
            }

            var nextKaarigarId = string.IsNullOrWhiteSpace(req.KaarigarId) ? currentKaarigarId : req.KaarigarId.Trim();
            var nextKaarigarName = (req.KaarigarName ?? "").Trim();
            if (string.IsNullOrWhiteSpace(nextKaarigarName))
            {
                if (!string.Equals(nextKaarigarId, currentKaarigarId, StringComparison.OrdinalIgnoreCase))
                {
                    await using var kCmd = conn.CreateCommand();
                    kCmd.CommandText = "SELECT name FROM workshop.kaarigars WHERE id = @id LIMIT 1";
                    ErpSql.AddParam(kCmd, "id", nextKaarigarId);
                    nextKaarigarName = (await kCmd.ExecuteScalarAsync(ct))?.ToString() ?? "";
                }
                else
                {
                    nextKaarigarName = currentKaarigarName;
                }
            }

            var nextCustomerOrderId = req.ClearCustomerOrderLink
                ? null
                : (req.CustomerOrderId ?? oldCustomerOrderId);
            var nextCustomOrderId = req.ClearCustomOrderLink
                ? null
                : (req.CustomOrderId ?? oldCustomOrderId);

            if (nextCustomOrderId.HasValue && nextCustomOrderId != oldCustomOrderId)
            {
                await using var dupCmd = conn.CreateCommand();
                dupCmd.CommandText = "SELECT id FROM workshop.orders WHERE custom_order_id = @cid AND tenant_id = @t AND id <> @id LIMIT 1";
                ErpSql.AddParam(dupCmd, "cid", nextCustomOrderId.Value);
                ErpSql.AddParam(dupCmd, "t", tenant.TenantId);
                ErpSql.AddParam(dupCmd, "id", id);
                if (await dupCmd.ExecuteScalarAsync(ct) is not null)
                    throw DomainException.Conflict("That custom order is already assigned to another workshop order.", "custom_order_already_converted");
            }

            var nextCustomerName = req.CustomerName is not null ? req.CustomerName.Trim() : currentCustomerName;
            if (string.IsNullOrWhiteSpace(nextCustomerName))
            {
                if (nextCustomerOrderId.HasValue)
                {
                    await using var cCmd = conn.CreateCommand();
                    cCmd.CommandText = "SELECT customer_name FROM ordering.orders WHERE id = @oid AND tenant_id = @t LIMIT 1";
                    ErpSql.AddParam(cCmd, "oid", nextCustomerOrderId.Value);
                    ErpSql.AddParam(cCmd, "t", tenant.TenantId);
                    nextCustomerName = (await cCmd.ExecuteScalarAsync(ct))?.ToString() ?? "";
                }
                else if (nextCustomOrderId.HasValue)
                {
                    await using var cCmd = conn.CreateCommand();
                    cCmd.CommandText = "SELECT customer_name FROM ordering.custom_orders WHERE id = @cid AND tenant_id = @t LIMIT 1";
                    ErpSql.AddParam(cCmd, "cid", nextCustomOrderId.Value);
                    ErpSql.AddParam(cCmd, "t", tenant.TenantId);
                    nextCustomerName = (await cCmd.ExecuteScalarAsync(ct))?.ToString() ?? "";
                }
            }

            var nextStatus = normalizedStatus ?? currentStatus;
            var nextMetal = req.Metal is not null ? req.Metal.Trim() : currentMetal;
            var nextPurity = req.Purity is not null ? req.Purity.Trim() : currentPurity;
            var nextHsn = req.HsnCode is not null ? req.HsnCode.Trim() : currentHsn;
            var nextDueDate = req.ClearDueDate ? null : (req.DueDate?.ToUniversalTime() ?? currentDueDate);
            var nextRevisedDate = req.ClearRevisedDate ? null : (req.RevisedDate?.ToUniversalTime() ?? currentRevisedDate);
            var nextNotes = req.Notes is not null ? req.Notes.Trim() : currentNotes;
            var nextImagesJson = req.Images is not null
                ? JsonSerializer.Serialize(req.Images.Where(s => !string.IsNullOrWhiteSpace(s)).Select(s => s.Trim()).ToList())
                : currentImagesJson;
            var nextVideosJson = req.Videos is not null
                ? JsonSerializer.Serialize(req.Videos.Where(s => !string.IsNullOrWhiteSpace(s)).Select(s => s.Trim()).ToList())
                : currentVideosJson;
            var nextIssuedMg = req.Materials is not null
                ? (int)Math.Round(req.Materials.Sum(m => Math.Max(0, m.WeightGrams)) * 1000.0)
                : currentIssuedMg;

            await using var tx = await conn.BeginTransactionAsync(ct);

            await using (var upd = conn.CreateCommand())
            {
                upd.Transaction = tx;
                upd.CommandText = """
                    UPDATE workshop.orders
                    SET status = @s,
                        kaarigar_id = @kid,
                        kaarigar_name = @kn,
                        customer_order_id = @coid,
                        custom_order_id = @custoid,
                        customer_name = @cn,
                        metal = @met,
                        purity = @pur,
                        hsn_code = @hsn,
                        issued_weight_mg = @iw,
                        due_date = @dd,
                        revised_date = @rd,
                        notes = @notes,
                        images_json = @imgs,
                        videos_json = @vids,
                        completed_at = CASE WHEN @s IN ('consumed','settled','closed') THEN COALESCE(completed_at, now()) ELSE completed_at END,
                        updated_at = now()
                    WHERE id = @id AND tenant_id = @t
                    """;
                ErpSql.AddParam(upd, "s", nextStatus);
                ErpSql.AddParam(upd, "kid", nextKaarigarId);
                ErpSql.AddParam(upd, "kn", nextKaarigarName);
                ErpSql.AddParam(upd, "coid", nextCustomerOrderId);
                ErpSql.AddParam(upd, "custoid", nextCustomOrderId);
                ErpSql.AddParam(upd, "cn", nextCustomerName);
                ErpSql.AddParam(upd, "met", nextMetal);
                ErpSql.AddParam(upd, "pur", nextPurity);
                ErpSql.AddParam(upd, "hsn", nextHsn);
                ErpSql.AddParam(upd, "iw", nextIssuedMg);
                ErpSql.AddParam(upd, "dd", nextDueDate);
                ErpSql.AddParam(upd, "rd", nextRevisedDate);
                ErpSql.AddParam(upd, "notes", nextNotes);
                ErpSql.AddParam(upd, "imgs", nextImagesJson);
                ErpSql.AddParam(upd, "vids", nextVideosJson);
                ErpSql.AddParam(upd, "id", id);
                ErpSql.AddParam(upd, "t", tenant.TenantId);
                await upd.ExecuteNonQueryAsync(ct);
            }

            if (req.Materials is not null)
            {
                await using (var delMat = conn.CreateCommand())
                {
                    delMat.Transaction = tx;
                    delMat.CommandText = "DELETE FROM workshop.order_materials WHERE workshop_order_id = @id";
                    ErpSql.AddParam(delMat, "id", id);
                    await delMat.ExecuteNonQueryAsync(ct);
                }
                foreach (var m in req.Materials)
                {
                    await using var mCmd = conn.CreateCommand();
                    mCmd.Transaction = tx;
                    mCmd.CommandText = """
                        INSERT INTO workshop.order_materials (
                            id, workshop_order_id, kind, material_name, purity,
                            qty_count, weight_mg, unit, rate_per_unit_minor, notes
                        ) VALUES (
                            @id, @wo, @k, @mn, @p, @qc, @wmg, @u, @r, @n
                        );
                        """;
                    ErpSql.AddParam(mCmd, "id", Guid.CreateVersion7());
                    ErpSql.AddParam(mCmd, "wo", id);
                    ErpSql.AddParam(mCmd, "k", (m.Kind ?? "metal_bar").Trim());
                    ErpSql.AddParam(mCmd, "mn", (m.MaterialName ?? "").Trim());
                    ErpSql.AddParam(mCmd, "p", (m.Purity ?? "").Trim());
                    ErpSql.AddParam(mCmd, "qc", m.QtyCount);
                    ErpSql.AddParam(mCmd, "wmg", (int)Math.Round(m.WeightGrams * 1000.0));
                    ErpSql.AddParam(mCmd, "u", (m.Unit ?? "grams").Trim());
                    ErpSql.AddParam(mCmd, "r", (long)Math.Round(m.RatePerUnit * 100.0));
                    ErpSql.AddParam(mCmd, "n", (m.Notes ?? "").Trim());
                    await mCmd.ExecuteNonQueryAsync(ct);
                }
            }

            if (oldCustomOrderId.HasValue && oldCustomOrderId != nextCustomOrderId)
            {
                await using var releaseCo = conn.CreateCommand();
                releaseCo.Transaction = tx;
                releaseCo.CommandText = """
                    UPDATE ordering.custom_orders
                    SET assigned_shop_order_id = NULL,
                        status = CASE WHEN status = 'converted_to_shop_order' THEN 'approved' ELSE status END,
                        updated_at = now()
                    WHERE id = @cid AND tenant_id = @t AND assigned_shop_order_id = @wid
                    """;
                ErpSql.AddParam(releaseCo, "cid", oldCustomOrderId.Value);
                ErpSql.AddParam(releaseCo, "t", tenant.TenantId);
                ErpSql.AddParam(releaseCo, "wid", id);
                await releaseCo.ExecuteNonQueryAsync(ct);
            }
            if (nextCustomOrderId.HasValue && nextCustomOrderId != oldCustomOrderId)
            {
                await using var linkCo = conn.CreateCommand();
                linkCo.Transaction = tx;
                linkCo.CommandText = """
                    UPDATE ordering.custom_orders
                    SET assigned_shop_order_id = @wid,
                        status = 'converted_to_shop_order',
                        updated_at = now()
                    WHERE id = @cid AND tenant_id = @t
                    """;
                ErpSql.AddParam(linkCo, "wid", id);
                ErpSql.AddParam(linkCo, "cid", nextCustomOrderId.Value);
                ErpSql.AddParam(linkCo, "t", tenant.TenantId);
                await linkCo.ExecuteNonQueryAsync(ct);
            }

            await tx.CommitAsync(ct);

            if (oldCustomerOrderId.HasValue)
                await RefreshCustomerOrderReceivedFlagAsync(conn, tenant.TenantId, oldCustomerOrderId.Value, ct);
            if (nextCustomerOrderId.HasValue && nextCustomerOrderId != oldCustomerOrderId)
                await RefreshCustomerOrderReceivedFlagAsync(conn, tenant.TenantId, nextCustomerOrderId.Value, ct);

            var updated = (await ReadWorkshopOrdersAsync(db, tenant.TenantId, null, null, ct))
                .FirstOrDefault(o => o.Id == id);
            await audit.WriteAsync("workshop.order.updated", "workshop_order", id, null, new { nextStatus, nextKaarigarId }, ct);
            if (updated is not null)
            {
                await realtime.PublishToTenantOwnersAsync(
                    tenant, RealtimeEventNames.WorkshopOrderStatusUpdated,
                    new { id, status = updated.Status, order = updated });
                var assignedKaarigarUserId = await ResolveKaarigarUserIdAsync(conn, tenant.TenantId, updated.KaarigarId, ct);
                if (assignedKaarigarUserId.HasValue)
                {
                    await realtime.PublishAsync(
                        tenant.TenantId,
                        RealtimeEventNames.WorkshopOrderStatusUpdated,
                        new { id, status = updated.Status, order = ScrubForKaarigar(updated) },
                        new RealtimeAudience(UserId: assignedKaarigarUserId.Value),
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

    private static async Task<IResult> UpdateWorkshopOrderStatusCoreAsync(
        Guid id,
        JsonElement body,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IAuditLog audit,
        IRealtimeEventPublisher realtime,
        bool requireKaarigarOwnership,
        CancellationToken ct)
    {
        var rawStatus = body.TryGetProperty("status", out var sProp) ? sProp.GetString() : "";
        var status = NormalizeWorkshopStatus(rawStatus);
        if (string.IsNullOrEmpty(status))
            throw DomainException.Validation("status", "Invalid workshop status.");

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            if (requireKaarigarOwnership)
            {
                var myIds = (await ReadKaarigarsAsync(db, tenant.TenantId, ct))
                    .Where(k => k.UserId == current.UserId && k.IsActive)
                    .Select(k => k.Id)
                    .ToHashSet(StringComparer.OrdinalIgnoreCase);
                await using var ownCmd = conn.CreateCommand();
                ownCmd.CommandText = "SELECT kaarigar_id FROM workshop.orders WHERE id = @id AND tenant_id = @t";
                ErpSql.AddParam(ownCmd, "id", id);
                ErpSql.AddParam(ownCmd, "t", tenant.TenantId);
                var foundKid = await ownCmd.ExecuteScalarAsync(ct);
                if (foundKid is null) return Results.NotFound();
                if (!myIds.Contains(foundKid.ToString() ?? ""))
                    return Results.Forbid();
            }

            DateTime? dueDate = body.TryGetProperty("dueDate", out var dd) && dd.ValueKind == JsonValueKind.String
                && DateTime.TryParse(dd.GetString(), out var pdd) ? pdd.ToUniversalTime() : null;
            DateTime? revisedDate = body.TryGetProperty("revisedDate", out var rd) && rd.ValueKind == JsonValueKind.String
                && DateTime.TryParse(rd.GetString(), out var prd) ? prd.ToUniversalTime() : null;
            string? notes = body.TryGetProperty("notes", out var nProp) && nProp.ValueKind == JsonValueKind.String
                ? nProp.GetString()?.Trim()
                : null;
            string? imagesJson = body.TryGetProperty("images", out var iProp) && iProp.ValueKind == JsonValueKind.Array
                ? JsonSerializer.Serialize(iProp.EnumerateArray().Select(e => e.GetString() ?? "").Where(s => !string.IsNullOrWhiteSpace(s)).ToList())
                : null;
            string? videosJson = body.TryGetProperty("videos", out var vProp) && vProp.ValueKind == JsonValueKind.Array
                ? JsonSerializer.Serialize(vProp.EnumerateArray().Select(e => e.GetString() ?? "").Where(s => !string.IsNullOrWhiteSpace(s)).ToList())
                : null;

            Guid? custOrderId = null;
            await using (var cmd = conn.CreateCommand())
            {
                cmd.CommandText = """
                    UPDATE workshop.orders
                    SET status = @s,
                        due_date = COALESCE(@dd, due_date),
                        revised_date = COALESCE(@rd, revised_date),
                        notes = COALESCE(@notes, notes),
                        images_json = COALESCE(@imgs, images_json),
                        videos_json = COALESCE(@vids, videos_json),
                        completed_at = CASE WHEN @s IN ('consumed','settled','closed') THEN COALESCE(completed_at, now()) ELSE completed_at END,
                        updated_at = now()
                    WHERE id = @id AND tenant_id = @t
                    RETURNING customer_order_id;
                    """;
                ErpSql.AddParam(cmd, "s", status);
                ErpSql.AddParam(cmd, "dd", dueDate);
                ErpSql.AddParam(cmd, "rd", revisedDate);
                ErpSql.AddParam(cmd, "notes", notes);
                ErpSql.AddParam(cmd, "imgs", imagesJson);
                ErpSql.AddParam(cmd, "vids", videosJson);
                ErpSql.AddParam(cmd, "id", id);
                ErpSql.AddParam(cmd, "t", tenant.TenantId);
                var res = await cmd.ExecuteScalarAsync(ct);
                if (res is null) return Results.NotFound();
                if (res is Guid gid && gid != Guid.Empty) custOrderId = gid;
            }
            if (custOrderId.HasValue)
            {
                await RefreshCustomerOrderReceivedFlagAsync(conn, tenant.TenantId, custOrderId.Value, ct);
                var customerOrder = (await ErpBillingAndOrdersEndpoints.ReadCustomerOrdersAsync(
                    db, tenant.TenantId, null, custOrderId, ct))
                    .FirstOrDefault(item => item.Id == custOrderId.Value);
                if (customerOrder is not null)
                {
                    await realtime.PublishToTenantOwnersAsync(
                        tenant, RealtimeEventNames.ErpCustomerOrderUpdated,
                        new { order = customerOrder });
                    await ErpSql.PublishToCustomerUsersAsync(
                        realtime,
                        conn,
                        tenant.TenantId,
                        customerOrder.CustomerId,
                        RealtimeEventNames.ErpCustomerOrderUpdated,
                        new { order = ErpBillingAndOrdersEndpoints.ScrubForCustomer(customerOrder) },
                        customerOrder.CustomerPhone,
                        ct);
                }
            }
            var order = (await ReadWorkshopOrdersAsync(db, tenant.TenantId, null, null, ct))
                .FirstOrDefault(item => item.Id == id);
            if (order is null) return Results.NotFound();
            await audit.WriteAsync("workshop.order.status_updated", "workshop_order", id, null, new { status = order.Status, orderNumber = order.OrderNumber }, ct);
            await PublishWorkshopOrderEventAsync(
                realtime, conn, tenant, RealtimeEventNames.WorkshopOrderStatusUpdated, order, ct);
            return Results.Ok(requireKaarigarOwnership ? ScrubForKaarigar(order) : order);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> UpsertKaarigarAsync(
        UpsertKaarigarRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "workshop", "create", ct);
        if (string.IsNullOrWhiteSpace(req.Name))
            throw DomainException.Validation("name", "Kaarigar name is required.");
        if (string.IsNullOrWhiteSpace(req.Phone))
            throw DomainException.Validation("phone", "Kaarigar mobile number is required for OTP login.");

        if (!db.Database.IsRelational())
            return Results.Ok(new KaarigarDto("k-mem", null, req.Name, req.Phone, req.Email ?? "", req.WorkshopName ?? "", req.Specialty ?? "", req.WastageAllowancePct, 0, 0, true, DateTime.UtcNow));

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var userId = await ErpSql.EnsureIdentityUserAsync(
                conn, tenant.TenantId, req.Name, req.Phone, req.Email, Roles.Kaarigar, ct, current.SellerId);

            var id = string.IsNullOrWhiteSpace(req.Id) ? $"K-{Guid.CreateVersion7():N}"[..16] : req.Id.Trim();
            var rateMinor = (long)Math.Round(req.RatePerGram * 100.0, MidpointRounding.AwayFromZero);
            var isActive = req.IsActive ?? true;
            var vis = req.Visibility ?? new KaarigarVisibilityDto();
            var visJson = JsonSerializer.Serialize(vis);

            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                INSERT INTO workshop.kaarigars (
                    id, tenant_id, user_id, name, phone, email, workshop_name, specialty,
                    wastage_allowance_pct, rate_per_gram_minor, is_active, visibility, created_at
                ) VALUES (
                    @id, @t, @u, @n, @ph, @em, @wn, @sp, @wa, @rpg, @act, CAST(@vis AS jsonb), now()
                )
                ON CONFLICT (id) DO UPDATE SET
                    user_id = EXCLUDED.user_id,
                    name = EXCLUDED.name,
                    phone = EXCLUDED.phone,
                    email = EXCLUDED.email,
                    workshop_name = EXCLUDED.workshop_name,
                    specialty = EXCLUDED.specialty,
                    wastage_allowance_pct = EXCLUDED.wastage_allowance_pct,
                    rate_per_gram_minor = EXCLUDED.rate_per_gram_minor,
                    is_active = EXCLUDED.is_active,
                    visibility = EXCLUDED.visibility
                RETURNING pending_dues_minor, created_at;
                """;
            ErpSql.AddParam(cmd, "id", id);
            ErpSql.AddParam(cmd, "t", tenant.TenantId);
            ErpSql.AddParam(cmd, "u", userId);
            ErpSql.AddParam(cmd, "n", req.Name.Trim());
            ErpSql.AddParam(cmd, "ph", req.Phone.Trim());
            ErpSql.AddParam(cmd, "em", (req.Email ?? "").Trim());
            ErpSql.AddParam(cmd, "wn", (req.WorkshopName ?? "").Trim());
            ErpSql.AddParam(cmd, "sp", (req.Specialty ?? "").Trim());
            ErpSql.AddParam(cmd, "wa", req.WastageAllowancePct);
            ErpSql.AddParam(cmd, "rpg", rateMinor);
            ErpSql.AddParam(cmd, "act", isActive);
            ErpSql.AddParam(cmd, "vis", visJson);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            await r.ReadAsync(ct);
            var kaarigar = new KaarigarDto(
                id, userId, req.Name.Trim(), req.Phone.Trim(), (req.Email ?? "").Trim(),
                (req.WorkshopName ?? "").Trim(), (req.Specialty ?? "").Trim(),
                req.WastageAllowancePct, rateMinor, ErpSql.L(r, 0), isActive, ErpSql.DT(r, 1), vis);
            await realtime.PublishToTenantOwnersAsync(
                tenant, RealtimeEventNames.WorkshopKaarigarUpserted,
                new { kaarigar });
            if (userId != Guid.Empty)
            {
                await realtime.PublishAsync(
                    tenant.TenantId,
                    RealtimeEventNames.WorkshopKaarigarUpserted,
                    new { kaarigar },
                    new RealtimeAudience(UserId: userId),
                    CancellationToken.None);
            }
            return Results.Ok(kaarigar);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> CreateWorkshopOrderAsync(
        CreateWorkshopOrderRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IAuditLog audit,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "workshop", "create", ct);
        if (string.IsNullOrWhiteSpace(req.KaarigarId))
            throw DomainException.Validation("kaarigarId", "Select a Kaarigar for the workshop order.");

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var id = Guid.CreateVersion7();
            var mats = req.Materials ?? new List<CreateWorkshopMaterialInput>();
            var issuedMg = (int)Math.Round(mats.Sum(m => Math.Max(0, m.WeightGrams)) * 1000.0);

            string? resolvedCustomerId = null;
            string linkedErpOrderNumber = "";
            if (req.CustomerOrderId.HasValue && req.CustomerOrderId.Value != Guid.Empty)
            {
                await using var coCustCmd = conn.CreateCommand();
                coCustCmd.CommandText = "SELECT customer_id::text, COALESCE(erp_order_number, '') FROM ordering.orders WHERE id = @oid AND tenant_id = @t LIMIT 1";
                ErpSql.AddParam(coCustCmd, "oid", req.CustomerOrderId.Value);
                ErpSql.AddParam(coCustCmd, "t", tenant.TenantId);
                await using var cr = await coCustCmd.ExecuteReaderAsync(ct);
                if (await cr.ReadAsync(ct))
                {
                    resolvedCustomerId = cr.IsDBNull(0) ? null : cr.GetString(0);
                    linkedErpOrderNumber = cr.IsDBNull(1) ? "" : cr.GetString(1);
                }
            }

            var now = DateTime.UtcNow;
            var numCfg = await OrderNumberGenerator.ReadConfigAsync(db, tenant.TenantId, ct);
            var orderNumber = string.IsNullOrWhiteSpace(req.OrderNumber)
                ? await OrderNumberGenerator.NextWorkshopOrderNumberAsync(db, tenant.TenantId, req.KaarigarId, resolvedCustomerId, now, numCfg, ct)
                : req.OrderNumber.Trim().ToUpperInvariant();
            var erpOrderNumber = !string.IsNullOrWhiteSpace(linkedErpOrderNumber)
                ? linkedErpOrderNumber
                : await OrderNumberGenerator.NextErpOrderNumberAsync(db, tenant.TenantId, now, numCfg, ct);

            var kaarigarName = (req.KaarigarName ?? "").Trim();
            if (string.IsNullOrWhiteSpace(kaarigarName))
            {
                await using var kCmd = conn.CreateCommand();
                kCmd.CommandText = "SELECT name FROM workshop.kaarigars WHERE id = @id LIMIT 1";
                ErpSql.AddParam(kCmd, "id", req.KaarigarId);
                kaarigarName = (await kCmd.ExecuteScalarAsync(ct))?.ToString() ?? "";
            }

            var imagesJson = JsonSerializer.Serialize(
                (req.Images ?? []).Where(s => !string.IsNullOrWhiteSpace(s)).Select(s => s.Trim()).ToList());
            var videosJson = JsonSerializer.Serialize(
                (req.Videos ?? []).Where(s => !string.IsNullOrWhiteSpace(s)).Select(s => s.Trim()).ToList());

            await using (var cmd = conn.CreateCommand())
            {
                cmd.CommandText = """
                    INSERT INTO workshop.orders (
                        id, tenant_id, order_number, customer_order_id, customer_name,
                        kaarigar_id, kaarigar_name, status, metal, purity, hsn_code,
                        issued_weight_mg, due_date, notes, images_json, videos_json, created_by_user_id,
                        issued_at, revised_date, erp_order_number
                    ) VALUES (
                        @id, @t, @on, @co, @cn, @kid, @kn, 'issued', @met, @pur, @hsn,
                        @iw, @due, @notes, @imgs, @vids, @cby, now(), @revised, @erp
                    );
                    """;
                ErpSql.AddParam(cmd, "id", id);
                ErpSql.AddParam(cmd, "t", tenant.TenantId);
                ErpSql.AddParam(cmd, "on", orderNumber);
                ErpSql.AddParam(cmd, "co", req.CustomerOrderId);
                ErpSql.AddParam(cmd, "cn", (req.CustomerName ?? "").Trim());
                ErpSql.AddParam(cmd, "kid", req.KaarigarId.Trim());
                ErpSql.AddParam(cmd, "kn", kaarigarName);
                ErpSql.AddParam(cmd, "met", (req.Metal ?? "").Trim());
                ErpSql.AddParam(cmd, "pur", (req.Purity ?? "").Trim());
                ErpSql.AddParam(cmd, "hsn", (req.HsnCode ?? "").Trim());
                ErpSql.AddParam(cmd, "iw", issuedMg);
                ErpSql.AddParam(cmd, "due", req.DueDate);
                ErpSql.AddParam(cmd, "revised", req.RevisedDate);
                ErpSql.AddParam(cmd, "notes", (req.Notes ?? "").Trim());
                ErpSql.AddParam(cmd, "imgs", imagesJson);
                ErpSql.AddParam(cmd, "vids", videosJson);
                ErpSql.AddParam(cmd, "cby", current.UserId);
                ErpSql.AddParam(cmd, "erp", erpOrderNumber);
                await cmd.ExecuteNonQueryAsync(ct);
            }

            foreach (var m in mats)
            {
                await using var mCmd = conn.CreateCommand();
                mCmd.CommandText = """
                    INSERT INTO workshop.order_materials (
                        id, workshop_order_id, kind, material_name, purity,
                        qty_count, weight_mg, unit, rate_per_unit_minor, notes
                    ) VALUES (
                        @id, @wo, @k, @mn, @p, @qc, @wmg, @u, @r, @n
                    );
                    """;
                ErpSql.AddParam(mCmd, "id", Guid.CreateVersion7());
                ErpSql.AddParam(mCmd, "wo", id);
                ErpSql.AddParam(mCmd, "k", (m.Kind ?? "metal_bar").Trim());
                ErpSql.AddParam(mCmd, "mn", (m.MaterialName ?? "").Trim());
                ErpSql.AddParam(mCmd, "p", (m.Purity ?? "").Trim());
                ErpSql.AddParam(mCmd, "qc", m.QtyCount);
                ErpSql.AddParam(mCmd, "wmg", (int)Math.Round(m.WeightGrams * 1000.0));
                ErpSql.AddParam(mCmd, "u", (m.Unit ?? "grams").Trim());
                ErpSql.AddParam(mCmd, "r", (long)Math.Round(m.RatePerUnit * 100.0));
                ErpSql.AddParam(mCmd, "n", (m.Notes ?? "").Trim());
                await mCmd.ExecuteNonQueryAsync(ct);
            }

            if (req.CustomerOrderId is { } coId && coId != Guid.Empty)
            {
                await RefreshCustomerOrderReceivedFlagAsync(conn, tenant.TenantId, coId, ct);
            }

            var created = (await ReadWorkshopOrdersAsync(db, tenant.TenantId, null, null, ct)).First(o => o.Id == id);
            await audit.WriteAsync("workshop.order.created", "workshop_order", id, null, new { created.OrderNumber, created.KaarigarId, created.IssuedWeightGrams }, ct);
            await PublishWorkshopOrderEventAsync(
                realtime, conn, tenant, RealtimeEventNames.WorkshopOrderCreated, created, ct);
            if (req.CustomerOrderId is { } customerOrderId && customerOrderId != Guid.Empty)
            {
                var customerOrder = (await ErpBillingAndOrdersEndpoints.ReadCustomerOrdersAsync(
                    db, tenant.TenantId, null, customerOrderId, ct))
                    .FirstOrDefault(item => item.Id == customerOrderId);
                if (customerOrder is not null)
                {
                    await realtime.PublishToTenantOwnersAsync(
                        tenant, RealtimeEventNames.ErpCustomerOrderUpdated,
                        new { order = customerOrder });
                    await ErpSql.PublishToCustomerUsersAsync(
                        realtime,
                        conn,
                        tenant.TenantId,
                        customerOrder.CustomerId,
                        RealtimeEventNames.ErpCustomerOrderUpdated,
                        new { order = ErpBillingAndOrdersEndpoints.ScrubForCustomer(customerOrder) },
                        customerOrder.CustomerPhone,
                        ct);
                }
            }
            return Results.Ok(created);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    /// <summary>
    /// Turns a customer's design request into a shop order issued to a kaarigar,
    /// then flags the custom order as converted so the ERP stops offering it.
    /// </summary>
    private static async Task<IResult> CreateWorkshopOrderFromCustomOrderAsync(
        CreateWorkshopOrderFromCustomOrderRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IAuditLog audit,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "workshop", "create", ct);
        if (string.IsNullOrWhiteSpace(req.KaarigarId))
            throw DomainException.Validation("kaarigarId", "Select a Kaarigar for the shop order.");
        if (req.CustomOrderId == Guid.Empty)
            throw DomainException.Validation("customOrderId", "Select the custom order to convert.");

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var customerName = (req.CustomerName ?? "").Trim();
            var customOrderNumber = "";
            var erpOrderNumber = "";
            string? resolvedCustId = null;
            await using (var co = conn.CreateCommand())
            {
                co.CommandText = """
                    SELECT custom_order_number, customer_name, status, assigned_shop_order_id, customer_id::text, COALESCE(erp_order_number, '')
                    FROM ordering.custom_orders
                    WHERE id = @id AND tenant_id = @t
                    """;
                ErpSql.AddParam(co, "id", req.CustomOrderId);
                ErpSql.AddParam(co, "t", tenant.TenantId);
                await using var r = await co.ExecuteReaderAsync(ct);
                if (!await r.ReadAsync(ct))
                    return Results.NotFound(new { detail = "Custom order not found." });
                customOrderNumber = ErpSql.S(r, 0);
                if (string.IsNullOrWhiteSpace(customerName))
                    customerName = ErpSql.S(r, 1);
                var coStatus = ErpSql.S(r, 2);
                var assignedShopOrder = ErpSql.GN(r, 3);
                resolvedCustId = ErpSql.S(r, 4);
                erpOrderNumber = ErpSql.S(r, 5);
                if (string.Equals(coStatus, "converted_to_shop_order", StringComparison.OrdinalIgnoreCase)
                    || (assignedShopOrder.HasValue && assignedShopOrder.Value != Guid.Empty))
                {
                    throw DomainException.Conflict(
                        "This custom order has already been converted into a workshop order.",
                        "custom_order_already_converted");
                }
            }

            await using (var dup = conn.CreateCommand())
            {
                dup.CommandText = "SELECT id FROM workshop.orders WHERE custom_order_id = @cid AND tenant_id = @t LIMIT 1";
                ErpSql.AddParam(dup, "cid", req.CustomOrderId);
                ErpSql.AddParam(dup, "t", tenant.TenantId);
                if (await dup.ExecuteScalarAsync(ct) is not null)
                {
                    throw DomainException.Conflict(
                        "A workshop order already exists for this custom order.",
                        "custom_order_already_converted");
                }
            }

            var id = Guid.CreateVersion7();
            var mats = req.Materials ?? new List<CreateWorkshopMaterialInput>();
            var issuedMg = (int)Math.Round(mats.Sum(m => Math.Max(0, m.WeightGrams)) * 1000.0);
            var now = DateTime.UtcNow;
            var numCfg = await OrderNumberGenerator.ReadConfigAsync(db, tenant.TenantId, ct);
            var orderNumber = await OrderNumberGenerator.NextWorkshopOrderNumberAsync(db, tenant.TenantId, req.KaarigarId, resolvedCustId, now, numCfg, ct);
            if (string.IsNullOrWhiteSpace(erpOrderNumber))
                erpOrderNumber = await OrderNumberGenerator.NextErpOrderNumberAsync(db, tenant.TenantId, now, numCfg, ct);

            var kaarigarName = (req.KaarigarName ?? "").Trim();
            if (string.IsNullOrWhiteSpace(kaarigarName))
            {
                await using var kCmd = conn.CreateCommand();
                kCmd.CommandText = "SELECT name FROM workshop.kaarigars WHERE id = @id LIMIT 1";
                ErpSql.AddParam(kCmd, "id", req.KaarigarId);
                kaarigarName = (await kCmd.ExecuteScalarAsync(ct))?.ToString() ?? "";
            }

            var notes = string.IsNullOrWhiteSpace(req.Notes)
                ? $"Converted from custom order {customOrderNumber}."
                : $"{req.Notes.Trim()} (from {customOrderNumber})";

            var coImages = (req.Images ?? []).Where(s => !string.IsNullOrWhiteSpace(s)).Select(s => s.Trim()).ToList();
            var coVideos = (req.Videos ?? []).Where(s => !string.IsNullOrWhiteSpace(s)).Select(s => s.Trim()).ToList();
            if (coImages.Count == 0 || coVideos.Count == 0)
            {
                await using var mediaCmd = conn.CreateCommand();
                mediaCmd.CommandText = """
                    SELECT design_images_json::text, design_videos_json::text
                    FROM ordering.custom_order_items
                    WHERE custom_order_id = @cid
                    """;
                ErpSql.AddParam(mediaCmd, "cid", req.CustomOrderId);
                await using var mr = await mediaCmd.ExecuteReaderAsync(ct);
                while (await mr.ReadAsync(ct))
                {
                    if (req.Images is null || req.Images.Count == 0)
                        coImages.AddRange(ParseJsonStringList(mr.IsDBNull(0) ? null : mr.GetString(0)).Where(s => !string.IsNullOrWhiteSpace(s)));
                    if (req.Videos is null || req.Videos.Count == 0)
                        coVideos.AddRange(ParseJsonStringList(mr.IsDBNull(1) ? null : mr.GetString(1)).Where(s => !string.IsNullOrWhiteSpace(s)));
                }
            }
            var coImagesJson = JsonSerializer.Serialize(coImages.Distinct(StringComparer.Ordinal).ToList());
            var coVideosJson = JsonSerializer.Serialize(coVideos.Distinct(StringComparer.Ordinal).ToList());

            await using var tx = await conn.BeginTransactionAsync(ct);
            await using (var cmd = conn.CreateCommand())
            {
                cmd.Transaction = tx;
                cmd.CommandText = """
                    INSERT INTO workshop.orders (
                        id, tenant_id, order_number, customer_order_id, custom_order_id, customer_name,
                        kaarigar_id, kaarigar_name, status, metal, purity, hsn_code,
                        issued_weight_mg, due_date, notes, images_json, videos_json, created_by_user_id,
                        issued_at, revised_date, erp_order_number
                    ) VALUES (
                        @id, @t, @on, NULL, @coid, @cn, @kid, @kn, 'issued', @met, @pur, @hsn,
                        @iw, @due, @notes, @imgs, @vids, @cby, now(), @revised, @erp
                    );
                    """;
                ErpSql.AddParam(cmd, "id", id);
                ErpSql.AddParam(cmd, "t", tenant.TenantId);
                ErpSql.AddParam(cmd, "on", orderNumber);
                ErpSql.AddParam(cmd, "coid", req.CustomOrderId);
                ErpSql.AddParam(cmd, "cn", customerName);
                ErpSql.AddParam(cmd, "kid", req.KaarigarId.Trim());
                ErpSql.AddParam(cmd, "kn", kaarigarName);
                ErpSql.AddParam(cmd, "met", (req.Metal ?? "").Trim());
                ErpSql.AddParam(cmd, "pur", (req.Purity ?? "").Trim());
                ErpSql.AddParam(cmd, "hsn", (req.HsnCode ?? "").Trim());
                ErpSql.AddParam(cmd, "iw", issuedMg);
                ErpSql.AddParam(cmd, "due", req.DueDate);
                ErpSql.AddParam(cmd, "revised", req.RevisedDate);
                ErpSql.AddParam(cmd, "notes", notes);
                ErpSql.AddParam(cmd, "imgs", coImagesJson);
                ErpSql.AddParam(cmd, "vids", coVideosJson);
                ErpSql.AddParam(cmd, "cby", current.UserId);
                ErpSql.AddParam(cmd, "erp", erpOrderNumber);
                await cmd.ExecuteNonQueryAsync(ct);
            }

            foreach (var m in mats)
            {
                await using var mCmd = conn.CreateCommand();
                mCmd.Transaction = tx;
                mCmd.CommandText = """
                    INSERT INTO workshop.order_materials (
                        id, workshop_order_id, kind, material_name, purity,
                        qty_count, weight_mg, unit, rate_per_unit_minor, notes
                    ) VALUES (
                        @id, @wo, @k, @mn, @p, @qc, @wmg, @u, @r, @n
                    );
                    """;
                ErpSql.AddParam(mCmd, "id", Guid.CreateVersion7());
                ErpSql.AddParam(mCmd, "wo", id);
                ErpSql.AddParam(mCmd, "k", (m.Kind ?? "metal_bar").Trim());
                ErpSql.AddParam(mCmd, "mn", (m.MaterialName ?? "").Trim());
                ErpSql.AddParam(mCmd, "p", (m.Purity ?? "").Trim());
                ErpSql.AddParam(mCmd, "qc", m.QtyCount);
                ErpSql.AddParam(mCmd, "wmg", (int)Math.Round(m.WeightGrams * 1000.0));
                ErpSql.AddParam(mCmd, "u", (m.Unit ?? "grams").Trim());
                ErpSql.AddParam(mCmd, "r", (long)Math.Round(m.RatePerUnit * 100.0));
                ErpSql.AddParam(mCmd, "n", (m.Notes ?? "").Trim());
                await mCmd.ExecuteNonQueryAsync(ct);
            }

            await using (var upd = conn.CreateCommand())
            {
                upd.Transaction = tx;
                upd.CommandText = """
                    UPDATE ordering.custom_orders
                    SET status = 'converted_to_shop_order',
                        assigned_shop_order_id = @wid,
                        erp_order_number = CASE WHEN COALESCE(erp_order_number, '') = '' THEN @erp ELSE erp_order_number END,
                        updated_at = now()
                    WHERE id = @id AND tenant_id = @t
                    """;
                ErpSql.AddParam(upd, "wid", id);
                ErpSql.AddParam(upd, "erp", erpOrderNumber);
                ErpSql.AddParam(upd, "id", req.CustomOrderId);
                ErpSql.AddParam(upd, "t", tenant.TenantId);
                await upd.ExecuteNonQueryAsync(ct);
            }

            await tx.CommitAsync(ct);

            var created = (await ReadWorkshopOrdersAsync(db, tenant.TenantId, null, null, ct))
                .First(o => o.Id == id);
            await audit.WriteAsync("workshop.order.converted_from_custom_order", "workshop_order", id, new { req.CustomOrderId }, new { created.OrderNumber, created.KaarigarId }, ct);

            // Shop order first: owner receives full context, kaarigar receives scrubbed assignment.
            await PublishWorkshopOrderEventAsync(
                realtime, conn, tenant, RealtimeEventNames.WorkshopOrderCreated, created, ct);

            // Then tell every ERP screen and customer the custom order is now converted.
            var updatedCustomOrder = await ErpBillingAndOrdersEndpoints.ReadCustomOrderByIdAsync(
                db, tenant.TenantId, req.CustomOrderId, ct);
            if (updatedCustomOrder is not null)
            {
                var envelope = new { customOrder = updatedCustomOrder };
                await realtime.PublishToTenantOwnersAsync(
                    tenant, RealtimeEventNames.CustomOrderStatusUpdated, envelope);
                await realtime.PublishToTenantOwnersAsync(
                    tenant, RealtimeEventNames.CustomOrderUpdated, envelope);
                if (updatedCustomOrder.CustomerId != Guid.Empty)
                {
                    await realtime.PublishAsync(
                        tenant.TenantId,
                        RealtimeEventNames.CustomOrderStatusUpdated,
                        new { customOrder = ErpBillingAndOrdersEndpoints.ScrubCustomForCustomer(updatedCustomOrder) },
                        new RealtimeAudience(UserId: updatedCustomOrder.CustomerId),
                        CancellationToken.None);
                }
            }

            return Results.Ok(created);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> ConsumeWorkshopOrderCoreAsync(
        Guid id,
        ConsumeWorkshopOrderRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IAuditLog audit,
        IRealtimeEventPublisher realtime,
        bool requireKaarigarOwnership,
        CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(req.ItemName))
            throw DomainException.Validation("itemName", "Finished Item name is required for consumption.");

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var staffName = await ErpSql.ResolveUserNameAsync(db, current.UserId, ct);

        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            if (requireKaarigarOwnership)
            {
                var myIds = (await ReadKaarigarsAsync(db, tenant.TenantId, ct))
                    .Where(k => k.UserId == current.UserId && k.IsActive)
                    .Select(k => k.Id)
                    .ToHashSet(StringComparer.OrdinalIgnoreCase);
                await using var ownCmd = conn.CreateCommand();
                ownCmd.CommandText = "SELECT kaarigar_id FROM workshop.orders WHERE id = @id AND tenant_id = @t";
                ErpSql.AddParam(ownCmd, "id", id);
                ErpSql.AddParam(ownCmd, "t", tenant.TenantId);
                var foundKid = await ownCmd.ExecuteScalarAsync(ct);
                if (foundKid is null) return Results.NotFound();
                if (!myIds.Contains(foundKid.ToString() ?? ""))
                    return Results.Forbid();
            }

            string woNum = "", custName = "", kid = "", kname = "";
            Guid? custOrderId = null;
            int issuedMg = 0, alreadyConsumedMg = 0, alreadyReturnedMg = 0;

            await using (var find = conn.CreateCommand())
            {
                find.CommandText = """
                    SELECT order_number, customer_name, customer_order_id, kaarigar_id, kaarigar_name,
                           issued_weight_mg, consumed_weight_mg, returned_weight_mg
                    FROM workshop.orders
                    WHERE id = @id AND tenant_id = @t
                    """;
                ErpSql.AddParam(find, "id", id);
                ErpSql.AddParam(find, "t", tenant.TenantId);
                await using var r = await find.ExecuteReaderAsync(ct);
                if (!await r.ReadAsync(ct))
                    return Results.NotFound();
                woNum = ErpSql.S(r, 0);
                custName = ErpSql.S(r, 1);
                custOrderId = ErpSql.GN(r, 2);
                kid = ErpSql.S(r, 3);
                kname = ErpSql.S(r, 4);
                issuedMg = ErpSql.I(r, 5);
                alreadyConsumedMg = ErpSql.I(r, 6);
                alreadyReturnedMg = ErpSql.I(r, 7);
            }

            var rawCType = (req.ConsumptionType ?? "partial").Trim().ToLowerInvariant();
            var isFullComplete = rawCType is "full_complete" or "full" or "delivered";
            var cType = isFullComplete ? "full_complete" : "partial";
            var grossMg = (int)Math.Round(Math.Max(0, req.GrossWeightGrams) * 1000.0);
            var tare1Mg = (int)Math.Round(Math.Max(0, req.TareWeight1Grams) * 1000.0);
            var tare2Mg = (int)Math.Round(Math.Max(0, req.TareWeight2Grams) * 1000.0);
            var stoneWtMg = (int)Math.Round(Math.Max(0, req.StoneWeightGrams) * 1000.0);
            var stoneRetMg = (int)Math.Round(Math.Max(0, req.StoneWeightReturnedGrams) * 1000.0);
            var metalRetMg = (int)Math.Round(Math.Max(0, req.MetalReturnedGrams) * 1000.0);
            var netMg = Math.Max(0, grossMg - tare1Mg - tare2Mg - stoneWtMg);

            var remainingMg = Math.Max(0L, (long)issuedMg - alreadyConsumedMg - alreadyReturnedMg);
            var totalAccountedMg = (long)netMg + metalRetMg;
            if (totalAccountedMg > remainingMg + 1)
            {
                throw DomainException.Validation(
                    "grossWeightGrams",
                    $"Consumed + returned weight ({totalAccountedMg / 1000.0:F3} g) exceeds remaining issued weight ({remainingMg / 1000.0:F3} g).");
            }

            var stoneRateMinor = (long)Math.Round(Math.Max(0, req.StoneRate) * 100.0);
            var mcVal = (long)Math.Round(Math.Max(0, req.MakingChargeValue) * 100.0);
            var labourMinor = (long)Math.Round(Math.Max(0, req.LabourPayable) * 100.0);
            var imgsJson = JsonSerializer.Serialize(req.Images ?? Array.Empty<string>());
            var vidsJson = JsonSerializer.Serialize(req.Videos ?? Array.Empty<string>());

            var cid = Guid.CreateVersion7();
            await using (var ins = conn.CreateCommand())
            {
                ins.CommandText = """
                    INSERT INTO workshop.consumption_logs (
                        id, tenant_id, workshop_order_id, workshop_order_number,
                        customer_name, customer_order_id, kaarigar_id, kaarigar_name,
                        consumed_at, consumed_by_user_id, consumed_by_name, consumption_type,
                        item_name, metal, item_category, design, purity, hsn_code,
                        gross_weight_mg, tare_weight1_mg, tare_weight2_mg,
                        stone_master_id, stone_name, stone_count_used, stone_weight_mg, stone_rate_minor,
                        stone_count_returned, stone_weight_returned_mg, net_weight_mg,
                        wastage_percent, making_charge_kind, making_charge_value,
                        labour_payable_minor, metal_returned_mg, notes, images_json, videos_json
                    ) VALUES (
                        @id, @t, @wo, @won, @cn, @co, @kid, @kn,
                        now(), @uid, @uname, @ctype,
                        @in, @met, @icat, @des, @pur, @hsn,
                        @gmg, @t1mg, @t2mg,
                        @smid, @sname, @scused, @swmg, @srate,
                        @scret, @swrmg, @nmg,
                        @wa, @mck, @mcv, @lab, @mret, @notes, @imgs, @vids
                    );
                    """;
                ErpSql.AddParam(ins, "id", cid);
                ErpSql.AddParam(ins, "t", tenant.TenantId);
                ErpSql.AddParam(ins, "wo", id);
                ErpSql.AddParam(ins, "won", woNum);
                ErpSql.AddParam(ins, "cn", custName);
                ErpSql.AddParam(ins, "co", custOrderId);
                ErpSql.AddParam(ins, "kid", kid);
                ErpSql.AddParam(ins, "kn", kname);
                ErpSql.AddParam(ins, "uid", current.UserId);
                ErpSql.AddParam(ins, "uname", staffName);
                ErpSql.AddParam(ins, "ctype", cType);
                ErpSql.AddParam(ins, "in", req.ItemName.Trim());
                ErpSql.AddParam(ins, "met", (req.Metal ?? "").Trim());
                ErpSql.AddParam(ins, "icat", (req.ItemCategory ?? req.ItemName).Trim());
                ErpSql.AddParam(ins, "des", (req.Design ?? "").Trim());
                ErpSql.AddParam(ins, "pur", (req.Purity ?? "").Trim());
                ErpSql.AddParam(ins, "hsn", (req.HsnCode ?? "").Trim());
                ErpSql.AddParam(ins, "gmg", grossMg);
                ErpSql.AddParam(ins, "t1mg", tare1Mg);
                ErpSql.AddParam(ins, "t2mg", tare2Mg);
                ErpSql.AddParam(ins, "smid", (req.StoneMasterId ?? "").Trim());
                ErpSql.AddParam(ins, "sname", (req.StoneName ?? "").Trim());
                ErpSql.AddParam(ins, "scused", req.StoneCountUsed);
                ErpSql.AddParam(ins, "swmg", stoneWtMg);
                ErpSql.AddParam(ins, "srate", stoneRateMinor);
                ErpSql.AddParam(ins, "scret", req.StoneCountReturned);
                ErpSql.AddParam(ins, "swrmg", stoneRetMg);
                ErpSql.AddParam(ins, "nmg", netMg);
                ErpSql.AddParam(ins, "wa", req.WastagePercent);
                ErpSql.AddParam(ins, "mck", (req.MakingChargeKind ?? "per_gram").Trim());
                ErpSql.AddParam(ins, "mcv", mcVal);
                ErpSql.AddParam(ins, "lab", labourMinor);
                ErpSql.AddParam(ins, "mret", metalRetMg);
                ErpSql.AddParam(ins, "notes", (req.Notes ?? "").Trim());
                ErpSql.AddParam(ins, "imgs", imgsJson);
                ErpSql.AddParam(ins, "vids", vidsJson);
                await ins.ExecuteNonQueryAsync(ct);
            }

            await using (var upd = conn.CreateCommand())
            {
                upd.CommandText = """
                    UPDATE workshop.orders
                    SET consumed_weight_mg = consumed_weight_mg + @net,
                        returned_weight_mg = returned_weight_mg + @ret,
                        status = CASE WHEN @ctype = 'full_complete' THEN 'consumed' ELSE 'in_progress' END,
                        completed_at = CASE WHEN @ctype = 'full_complete' THEN now() ELSE completed_at END
                    WHERE id = @id;
                    """;
                ErpSql.AddParam(upd, "net", netMg);
                ErpSql.AddParam(upd, "ret", metalRetMg);
                ErpSql.AddParam(upd, "ctype", cType);
                ErpSql.AddParam(upd, "id", id);
                await upd.ExecuteNonQueryAsync(ct);
            }

            if (labourMinor > 0 && !string.IsNullOrWhiteSpace(kid))
            {
                await using var dueCmd = conn.CreateCommand();
                dueCmd.CommandText = "UPDATE workshop.kaarigars SET pending_dues_minor = pending_dues_minor + @d WHERE id = @kid";
                ErpSql.AddParam(dueCmd, "d", labourMinor);
                ErpSql.AddParam(dueCmd, "kid", kid);
                await dueCmd.ExecuteNonQueryAsync(ct);
            }

            if (custOrderId.HasValue)
            {
                await RefreshCustomerOrderReceivedFlagAsync(conn, tenant.TenantId, custOrderId.Value, ct);
                var customerOrder = (await ErpBillingAndOrdersEndpoints.ReadCustomerOrdersAsync(
                    db, tenant.TenantId, null, custOrderId, ct))
                    .FirstOrDefault(item => item.Id == custOrderId.Value);
                if (customerOrder is not null)
                {
                    await realtime.PublishToTenantOwnersAsync(
                        tenant, RealtimeEventNames.ErpCustomerOrderUpdated,
                        new { order = customerOrder });
                    await ErpSql.PublishToCustomerUsersAsync(
                        realtime,
                        conn,
                        tenant.TenantId,
                        customerOrder.CustomerId,
                        RealtimeEventNames.ErpCustomerOrderUpdated,
                        new { order = ErpBillingAndOrdersEndpoints.ScrubForCustomer(customerOrder) },
                        customerOrder.CustomerPhone,
                        ct);
                }
            }

            var rows = await ReadConsumptionLogsAsync(db, tenant.TenantId, id, onlyUnstocked: false, ct);
            var consumption = rows.First(x => x.Id == cid);
            var order = (await ReadWorkshopOrdersAsync(db, tenant.TenantId, null, null, ct))
                .First(x => x.Id == id);
            var pendingLogs = await ReadConsumptionLogsAsync(
                db, tenant.TenantId, id, onlyUnstocked: true, ct);
            var unstockedOrder = pendingLogs.Count == 0
                ? null
                : new UnstockedWorkshopOrderDto(
                    order.Id, order.OrderNumber, order.CustomerOrderId, order.CustomerName,
                    order.KaarigarName, order.Status, pendingLogs);
            var kaarigar = (await ReadKaarigarsAsync(db, tenant.TenantId, ct))
                .FirstOrDefault(item => item.Id == kid);
            await audit.WriteAsync("workshop.order.consumed", "workshop_order", id, null, new { consumptionId = cid, cType, netGrams = netMg / 1000.0, returnedGrams = metalRetMg / 1000.0 }, ct);
            await realtime.PublishToTenantOwnersAsync(
                tenant, RealtimeEventNames.WorkshopOrderConsumed,
                new { order, consumption, unstockedOrder, kaarigar });
            if (kaarigar?.UserId is { } consumedKaarigarUserId && consumedKaarigarUserId != Guid.Empty)
            {
                await realtime.PublishAsync(
                    tenant.TenantId,
                    RealtimeEventNames.WorkshopOrderConsumed,
                    new
                    {
                        order = ScrubForKaarigar(order),
                        consumption = consumption with { CustomerName = "" },
                        kaarigar
                    },
                    new RealtimeAudience(UserId: consumedKaarigarUserId),
                    CancellationToken.None);
            }
            return Results.Ok(consumption);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private static async Task<IResult> CreateKaarigarPaymentAsync(
        CreateKaarigarPaymentRequest req,
        CatalogDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IAuditLog audit,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        await ErpSql.RequireSellerAccessAsync(db, tenant, current, "workshop", "edit", ct);
        if (string.IsNullOrWhiteSpace(req.KaarigarId))
            throw DomainException.Validation("kaarigarId", "Kaarigar is required.");
        if (req.Amount <= 0)
            throw DomainException.Validation("amount", "Payment amount must be greater than zero.");

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var staffName = await ErpSql.ResolveUserNameAsync(db, current.UserId, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var id = Guid.CreateVersion7();
            var amtMinor = (long)Math.Round(Math.Max(0, req.Amount) * 100.0);
            var status = (req.PaymentStatus ?? "paid").Trim().ToLowerInvariant() == "pending" ? "pending" : "paid";
            var kName = (req.KaarigarName ?? "").Trim();

            if (string.IsNullOrWhiteSpace(kName))
            {
                await using var knCmd = conn.CreateCommand();
                knCmd.CommandText = "SELECT name FROM workshop.kaarigars WHERE id = @id LIMIT 1";
                ErpSql.AddParam(knCmd, "id", req.KaarigarId);
                kName = (await knCmd.ExecuteScalarAsync(ct))?.ToString() ?? "";
            }

            await using (var cmd = conn.CreateCommand())
            {
                cmd.CommandText = """
                    INSERT INTO workshop.kaarigar_payments (
                        id, tenant_id, kaarigar_id, kaarigar_name, workshop_order_id, workshop_order_number,
                        consumption_log_id, amount_minor, payment_status, payment_mode, reference_no,
                        paid_at, created_by_user_id, created_by_name, notes
                    ) VALUES (
                        @id, @t, @kid, @kn, @woid, @won, @clid, @amt, @st, @mode, @ref, now(), @uid, @uname, @notes
                    );
                    """;
                ErpSql.AddParam(cmd, "id", id);
                ErpSql.AddParam(cmd, "t", tenant.TenantId);
                ErpSql.AddParam(cmd, "kid", req.KaarigarId.Trim());
                ErpSql.AddParam(cmd, "kn", kName);
                ErpSql.AddParam(cmd, "woid", req.WorkshopOrderId);
                ErpSql.AddParam(cmd, "won", (req.WorkshopOrderNumber ?? "").Trim());
                ErpSql.AddParam(cmd, "clid", req.ConsumptionLogId);
                ErpSql.AddParam(cmd, "amt", amtMinor);
                ErpSql.AddParam(cmd, "st", status);
                ErpSql.AddParam(cmd, "mode", (req.PaymentMode ?? "upi").Trim());
                ErpSql.AddParam(cmd, "ref", (req.ReferenceNo ?? "").Trim());
                ErpSql.AddParam(cmd, "uid", current.UserId);
                ErpSql.AddParam(cmd, "uname", staffName);
                ErpSql.AddParam(cmd, "notes", (req.Notes ?? "").Trim());
                await cmd.ExecuteNonQueryAsync(ct);
            }

            if (status == "paid" && amtMinor > 0)
            {
                await using var upd = conn.CreateCommand();
                upd.CommandText = """
                    UPDATE workshop.kaarigars
                    SET pending_dues_minor = GREATEST(0, pending_dues_minor - @amt)
                    WHERE id = @kid
                    """;
                ErpSql.AddParam(upd, "amt", amtMinor);
                ErpSql.AddParam(upd, "kid", req.KaarigarId.Trim());
                await upd.ExecuteNonQueryAsync(ct);
            }

            var list = await ReadKaarigarPaymentsAsync(db, tenant.TenantId, req.KaarigarId, ct);
            var payment = list.First(p => p.Id == id);
            var kaarigar = (await ReadKaarigarsAsync(db, tenant.TenantId, ct))
                .FirstOrDefault(item => item.Id == req.KaarigarId);
            await audit.WriteAsync("workshop.payment.created", "kaarigar_payment", id, null, new { req.KaarigarId, req.Amount, status }, ct);
            await realtime.PublishToTenantOwnersAsync(
                tenant, RealtimeEventNames.WorkshopPaymentCreated,
                new { payment, kaarigar });
            if (kaarigar?.UserId is { } paidKaarigarUserId && paidKaarigarUserId != Guid.Empty)
            {
                await realtime.PublishAsync(
                    tenant.TenantId,
                    RealtimeEventNames.WorkshopPaymentCreated,
                    new { payment, kaarigar },
                    new RealtimeAudience(UserId: paidKaarigarUserId),
                    CancellationToken.None);
            }
            return Results.Ok(payment);
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    internal static async Task RefreshCustomerOrderReceivedFlagAsync(
        System.Data.Common.DbConnection conn, Guid tenantId, Guid customerOrderId, CancellationToken ct)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = """
            UPDATE ordering.orders
            SET all_items_received = NOT EXISTS (
                SELECT 1 FROM workshop.orders wo
                WHERE wo.tenant_id = @t
                  AND wo.customer_order_id = @co
                  AND wo.status NOT IN ('consumed', 'settled')
            )
            WHERE id = @co AND tenant_id = @t;
            """;
        ErpSql.AddParam(cmd, "t", tenantId);
        ErpSql.AddParam(cmd, "co", customerOrderId);
        await cmd.ExecuteNonQueryAsync(ct);
    }

    private static async Task<List<KaarigarDto>> ReadKaarigarsAsync(
        CatalogDbContext db, Guid tenantId, CancellationToken ct)
    {
        var list = new List<KaarigarDto>();
        if (!db.Database.IsRelational()) return list;
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT id, user_id, name, phone, email, workshop_name, specialty,
                       wastage_allowance_pct, rate_per_gram_minor, pending_dues_minor, is_active, created_at,
                       visibility::text
                FROM workshop.kaarigars
                WHERE tenant_id = @t
                ORDER BY name
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                list.Add(new KaarigarDto(
                    ErpSql.S(r, 0), ErpSql.GN(r, 1), ErpSql.S(r, 2), ErpSql.S(r, 3), ErpSql.S(r, 4),
                    ErpSql.S(r, 5), ErpSql.S(r, 6), ErpSql.D(r, 7), ErpSql.L(r, 8), ErpSql.L(r, 9),
                    ErpSql.B(r, 10), ErpSql.DT(r, 11), ParseVisibility(ErpSql.S(r, 12))));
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
        if (!db.Database.IsRelational()) return list;
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var matMap = new Dictionary<Guid, List<WorkshopMaterialDto>>();
            await using (var mCmd = conn.CreateCommand())
            {
                mCmd.CommandText = """
                    SELECT m.id, m.workshop_order_id, m.kind, m.material_name, m.purity,
                           m.qty_count, m.weight_mg, m.unit, m.rate_per_unit_minor, m.notes
                    FROM workshop.order_materials m
                    JOIN workshop.orders o ON o.id = m.workshop_order_id
                    WHERE o.tenant_id = @t
                    """;
                ErpSql.AddParam(mCmd, "t", tenantId);
                await using var mr = await mCmd.ExecuteReaderAsync(ct);
                while (await mr.ReadAsync(ct))
                {
                    var woId = ErpSql.G(mr, 1);
                    if (!matMap.TryGetValue(woId, out var items))
                    {
                        items = new List<WorkshopMaterialDto>();
                        matMap[woId] = items;
                    }
                    items.Add(new WorkshopMaterialDto(
                        ErpSql.G(mr, 0), ErpSql.S(mr, 2), ErpSql.S(mr, 3), ErpSql.S(mr, 4),
                        ErpSql.I(mr, 5), ErpSql.I(mr, 6) / 1000.0, ErpSql.S(mr, 7),
                        ErpSql.L(mr, 8) / 100.0, ErpSql.S(mr, 9)));
                }
            }

            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT o.id, o.order_number, o.customer_order_id, o.customer_name,
                       o.kaarigar_id, o.kaarigar_name, o.status, o.metal, o.purity, o.hsn_code,
                       o.issued_weight_mg, o.consumed_weight_mg, o.returned_weight_mg,
                       o.issued_at, o.due_date, o.revised_date, o.completed_at, o.notes,
                       COALESCE((SELECT COUNT(*) FROM workshop.consumption_logs c WHERE c.workshop_order_id = o.id AND c.pushed_to_stock_product_id IS NULL), 0)::int AS unstocked_cnt,
                       COALESCE((SELECT COUNT(*) FROM workshop.consumption_logs c WHERE c.workshop_order_id = o.id), 0)::int AS total_cnt,
                       o.images_json, o.videos_json, o.kaarigar_can_edit, o.kaarigar_can_delete,
                       o.custom_order_id,
                       COALESCE(ord.order_number, ''),
                       COALESCE(cord.custom_order_number, ''),
                       COALESCE(NULLIF(o.erp_order_number, ''), COALESCE(ord.erp_order_number, COALESCE(cord.erp_order_number, '')))
                FROM workshop.orders o
                LEFT JOIN ordering.orders ord ON ord.id = o.customer_order_id
                LEFT JOIN ordering.custom_orders cord ON cord.id = o.custom_order_id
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
                var woId = ErpSql.G(r, 0);
                list.Add(new WorkshopOrderDto(
                    woId, ErpSql.S(r, 1), ErpSql.GN(r, 2), ErpSql.S(r, 3),
                    ErpSql.S(r, 4), ErpSql.S(r, 5), ErpSql.S(r, 6), ErpSql.S(r, 7), ErpSql.S(r, 8), ErpSql.S(r, 9),
                    ErpSql.I(r, 10) / 1000.0, ErpSql.I(r, 11) / 1000.0, ErpSql.I(r, 12) / 1000.0,
                    ErpSql.DT(r, 13), ErpSql.DTN(r, 14), ErpSql.DTN(r, 15),
                    ErpSql.DTN(r, 16), ErpSql.S(r, 17),
                    matMap.TryGetValue(woId, out var mats) ? mats : Array.Empty<WorkshopMaterialDto>(),
                    ErpSql.I(r, 18), ErpSql.I(r, 19),
                    ParseJsonStringList(ErpSql.S(r, 20)),
                    ParseJsonStringList(ErpSql.S(r, 21)),
                    ErpSql.B(r, 22), ErpSql.B(r, 23), ErpSql.GN(r, 24),
                    ErpSql.S(r, 25), ErpSql.S(r, 26), ErpSql.S(r, 27)));
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return list;
    }

    public static WorkshopOrderDto ScrubForKaarigar(WorkshopOrderDto order) =>
        order with
        {
            CustomerName = "",
            CustomerOrderNumber = "",
            CustomOrderNumber = "",
            ErpOrderNumber = "",
        };

    private static async Task<Guid?> ResolveKaarigarUserIdAsync(
        System.Data.Common.DbConnection conn, Guid tenantId, string kaarigarId, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(kaarigarId)) return null;
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = "SELECT user_id FROM workshop.kaarigars WHERE tenant_id = @t AND id = @kid LIMIT 1";
        ErpSql.AddParam(cmd, "t", tenantId);
        ErpSql.AddParam(cmd, "kid", kaarigarId);
        var res = await cmd.ExecuteScalarAsync(ct);
        return res is Guid g && g != Guid.Empty ? g : null;
    }

    private static async Task PublishWorkshopOrderEventAsync(
        IRealtimeEventPublisher realtime,
        System.Data.Common.DbConnection conn,
        ITenantContext tenant,
        string eventType,
        WorkshopOrderDto order,
        CancellationToken ct)
    {
        await realtime.PublishToTenantOwnersAsync(tenant, eventType, new { order });
        var kaarigarUserId = await ResolveKaarigarUserIdAsync(conn, tenant.TenantId, order.KaarigarId, ct);
        if (kaarigarUserId.HasValue)
        {
            await realtime.PublishAsync(
                tenant.TenantId,
                eventType,
                new { order = ScrubForKaarigar(order) },
                new RealtimeAudience(UserId: kaarigarUserId.Value),
                CancellationToken.None);
        }
    }

    private static async Task<List<WorkshopConsumptionDto>> ReadConsumptionLogsAsync(
        CatalogDbContext db, Guid tenantId, Guid? workshopOrderId, bool onlyUnstocked, CancellationToken ct)
    {
        var list = new List<WorkshopConsumptionDto>();
        if (!db.Database.IsRelational()) return list;
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT id, workshop_order_id, workshop_order_number, customer_name, customer_order_id,
                       kaarigar_id, kaarigar_name, consumed_at, consumed_by_name, consumption_type,
                       item_name, metal, item_category, design, purity, hsn_code,
                       gross_weight_mg, tare_weight1_mg, tare_weight2_mg,
                       stone_master_id, stone_name, stone_count_used, stone_weight_mg, stone_rate_minor,
                       stone_count_returned, stone_weight_returned_mg, net_weight_mg,
                       wastage_percent, making_charge_kind, making_charge_value,
                       labour_payable_minor, metal_returned_mg, pushed_to_stock_product_id, notes,
                       images_json, videos_json
                FROM workshop.consumption_logs
                WHERE tenant_id = @t
                  AND (CAST(@wo AS uuid) IS NULL OR workshop_order_id = @wo)
                  AND (@unstocked = false OR pushed_to_stock_product_id IS NULL)
                ORDER BY consumed_at DESC
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            ErpSql.AddParam(cmd, "wo", workshopOrderId);
            ErpSql.AddParam(cmd, "unstocked", onlyUnstocked);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                list.Add(new WorkshopConsumptionDto(
                    ErpSql.G(r, 0), ErpSql.G(r, 1), ErpSql.S(r, 2), ErpSql.S(r, 3), ErpSql.GN(r, 4),
                    ErpSql.S(r, 5), ErpSql.S(r, 6), ErpSql.DT(r, 7), ErpSql.S(r, 8), ErpSql.S(r, 9),
                    ErpSql.S(r, 10), ErpSql.S(r, 11), ErpSql.S(r, 12), ErpSql.S(r, 13), ErpSql.S(r, 14), ErpSql.S(r, 15),
                    ErpSql.I(r, 16) / 1000.0, ErpSql.I(r, 17) / 1000.0, ErpSql.I(r, 18) / 1000.0,
                    ErpSql.S(r, 19), ErpSql.S(r, 20), ErpSql.I(r, 21), ErpSql.I(r, 22) / 1000.0, ErpSql.L(r, 23) / 100.0,
                    ErpSql.I(r, 24), ErpSql.I(r, 25) / 1000.0, ErpSql.I(r, 26) / 1000.0,
                    ErpSql.D(r, 27), ErpSql.S(r, 28), ErpSql.L(r, 29) / 100.0,
                    ErpSql.L(r, 30) / 100.0, ErpSql.I(r, 31) / 1000.0, ErpSql.GN(r, 32), ErpSql.S(r, 33),
                    ParseJsonStringList(ErpSql.S(r, 34)), ParseJsonStringList(ErpSql.S(r, 35))));
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return list;
    }

    private static async Task<List<KaarigarPaymentDto>> ReadKaarigarPaymentsAsync(
        CatalogDbContext db, Guid tenantId, string? kaarigarId, CancellationToken ct)
    {
        var list = new List<KaarigarPaymentDto>();
        if (!db.Database.IsRelational()) return list;
        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT id, kaarigar_id, kaarigar_name, workshop_order_id, workshop_order_number,
                       consumption_log_id, amount_minor, payment_status, payment_mode, reference_no,
                       paid_at, created_by_name, notes
                FROM workshop.kaarigar_payments
                WHERE tenant_id = @t AND (@kid = '' OR kaarigar_id = @kid)
                ORDER BY paid_at DESC
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            ErpSql.AddParam(cmd, "kid", (kaarigarId ?? "").Trim());
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                list.Add(new KaarigarPaymentDto(
                    ErpSql.G(r, 0), ErpSql.S(r, 1), ErpSql.S(r, 2), ErpSql.GN(r, 3), ErpSql.S(r, 4),
                    ErpSql.GN(r, 5), ErpSql.L(r, 6) / 100.0, ErpSql.S(r, 7), ErpSql.S(r, 8), ErpSql.S(r, 9),
                    ErpSql.DT(r, 10), ErpSql.S(r, 11), ErpSql.S(r, 12)));
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return list;
    }
}
