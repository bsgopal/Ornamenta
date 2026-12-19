using BuildingBlocks.Realtime;
using BuildingBlocks.Security;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;

namespace Catalog.Endpoints;

public sealed record PublishPromotionNotificationRequest(
    string Code,
    int FlatOffInr,
    int MinSubtotal,
    string? Description,
    DateTime? StartsAt,
    DateTime? EndsAt,
    int UsageLimit,
    int UsedCount);

public static class PromotionNotificationEndpoints
{
    public static void MapPromotionNotificationEndpoints(
        this IEndpointRouteBuilder endpoints)
    {
        var owner = endpoints.MapGroup("/api/v1/owner/promotions")
            .RequireAuthorization(AuthPolicies.SellerOwner);
        owner.MapPost("/notifications", PublishAsync);
        owner.MapDelete("/notifications/{code}", RemoveAsync);
    }

    private static async Task<IResult> PublishAsync(
        PublishPromotionNotificationRequest request,
        ITenantContext tenant,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        var code = request.Code.Trim().ToUpperInvariant();
        if (code.Length is 0 or > 40 ||
            request.FlatOffInr <= 0 ||
            request.MinSubtotal < 0 ||
            request.UsageLimit < 0 ||
            (request.UsageLimit > 0 && request.UsedCount > request.UsageLimit) ||
            (request.StartsAt is not null &&
             request.EndsAt is not null &&
             request.EndsAt < request.StartsAt))
        {
            return Results.ValidationProblem(new Dictionary<string, string[]>
            {
                ["promotion"] = ["Promotion details are invalid."]
            });
        }

        await realtime.PublishAsync(
            tenant.TenantId,
            RealtimeEventNames.PromotionPublished,
            new
            {
                coupon = new
                {
                    code,
                    flatOffInr = request.FlatOffInr,
                    minSubtotal = request.MinSubtotal,
                    description = request.Description?.Trim() ?? "",
                    startsAt = request.StartsAt,
                    endsAt = request.EndsAt,
                    usageLimit = request.UsageLimit,
                    usedCount = request.UsedCount
                }
            },
            ct: ct);
        return Results.Accepted();
    }

    private static async Task<IResult> RemoveAsync(
        string code,
        ITenantContext tenant,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        var normalizedCode = code.Trim().ToUpperInvariant();
        if (normalizedCode.Length is 0 or > 40)
        {
            return Results.ValidationProblem(new Dictionary<string, string[]>
            {
                ["code"] = ["A valid promotion code is required."]
            });
        }

        await realtime.PublishAsync(
            tenant.TenantId,
            RealtimeEventNames.PromotionRemoved,
            new { code = normalizedCode },
            ct: ct);
        return Results.Accepted();
    }
}
