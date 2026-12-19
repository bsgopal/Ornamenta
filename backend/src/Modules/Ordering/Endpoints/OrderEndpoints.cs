using System.Text.Json;
using BuildingBlocks.Errors;
using BuildingBlocks.Security;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Ordering.Contracts;
using Ordering.Orders;

namespace Ordering.Endpoints;

public static class OrderEndpoints
{
    public static IEndpointRouteBuilder MapOrderEndpoints(this IEndpointRouteBuilder endpoints)
    {
        var orders = endpoints.MapGroup("/api/v1/orders")
            .RequireAuthorization(AuthPolicies.Customer);

        orders.MapGet("", (string? status, int? limit, OrderService service, CancellationToken ct) =>
            service.ListAsync(status, limit ?? 20, ct));

        orders.MapGet("/{id:guid}", async (Guid id, OrderService service, CancellationToken ct) =>
            await service.GetAsync(id, ct) ?? throw DomainException.NotFound("Order", id));

        // The cancel body is optional (absent = whole order), so it is read manually:
        // a bound body parameter would 415 requests that send no JSON content type.
        orders.MapPost("/{id:guid}/cancel", async (Guid id, HttpContext ctx, OrderService service, CancellationToken ct) =>
        {
            var body = await ReadCancelBodyAsync(ctx, ct);
            return await service.CancelAsync(id, body?.LineIds, body?.Reason, ct);
        });

        var ownerOrders = endpoints.MapGroup("/api/v1/owner/orders")
            .RequireAuthorization(AuthPolicies.SellerOwner);

        ownerOrders.MapGet("", (string? status, int? limit, OrderService service, CancellationToken ct) =>
            service.ListForOwnerAsync(status, limit ?? 50, ct));

        ownerOrders.MapPatch("/{id:guid}/status", (Guid id, UpdateOrderStatusRequest req, OrderService service, CancellationToken ct) =>
            service.UpdateStatusForOwnerAsync(id, req.Status, ct));

        return endpoints;
    }

    private static async Task<CancelOrderRequest?> ReadCancelBodyAsync(HttpContext ctx, CancellationToken ct)
    {
        if (ctx.Request.ContentLength is not > 0 &&
            !ctx.Request.Headers.ContainsKey("Transfer-Encoding"))
            return null;
        try
        {
            return await ctx.Request.ReadFromJsonAsync<CancelOrderRequest>(cancellationToken: ct);
        }
        catch (JsonException)
        {
            throw DomainException.Validation("lineIds", "Request body must be valid JSON.");
        }
    }
}
