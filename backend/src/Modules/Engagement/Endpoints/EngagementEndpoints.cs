using System.Data.Common;
using System.Security.Cryptography;
using System.Text;
using BuildingBlocks.Realtime;
using BuildingBlocks.Security;
using Engagement.Data;
using Engagement.Data.Entities;
using Identity.Contracts;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;
using Microsoft.Extensions.Logging;

namespace Engagement.Endpoints;

public sealed record SubmitRatingRequest(
    int Rating,
    string? Title = null,
    string? Comment = null);
public sealed record ProductRatingHistogramResponse(
    int FiveStar,
    int FourStar,
    int ThreeStar,
    int TwoStar,
    int OneStar);
public sealed record ProductReviewItemResponse(
    Guid Id,
    Guid UserId,
    string AuthorName,
    int Rating,
    string Title,
    string Comment,
    bool VerifiedPurchase,
    DateTimeOffset CreatedAt);
public sealed record ProductRatingResponse(
    double Rating,
    int ReviewCount,
    long Version,
    ProductRatingHistogramResponse? Histogram = null,
    ProductReviewItemResponse? Review = null);
public sealed record ProductReviewsResponse(
    Guid ProductId,
    double Rating,
    int ReviewCount,
    ProductRatingHistogramResponse Histogram,
    IReadOnlyList<ProductReviewItemResponse> Reviews);
public sealed record ProblemReportRequest(
    string? Category,
    string? Screen,
    string? Operation,
    string? Message,
    int? Rating,
    int? StatusCode);
public sealed record NotificationReadRequest(bool IsRead);

internal sealed record ProductRatingSnapshot(
    int RatingSum,
    int ReviewCount,
    long Version);

public static class EngagementEndpoints
{
    public static void Map(IEndpointRouteBuilder endpoints)
    {
        endpoints.MapGet(
            "/api/v1/engagement/products/{productId:guid}/reviews",
            ListProductReviewsAsync);

        var engagement = endpoints.MapGroup("/api/v1/engagement")
            .RequireAuthorization();

        engagement.MapPost(
            "/products/{productId:guid}/rating",
            SubmitRatingAsync).RequireAuthorization(AuthPolicies.Customer);

        engagement.MapPost("/problem-reports", CreateProblemReportAsync);

        var owner = engagement.MapGroup("/notifications")
            .RequireAuthorization(AuthPolicies.SellerOwner);
        owner.MapGet("", ListNotificationsAsync);
        owner.MapPatch("/{id:guid}", SetNotificationReadAsync);
        owner.MapPut("/read", MarkAllNotificationsReadAsync);
        owner.MapDelete("", ClearNotificationsAsync);
    }

    private static async Task<IResult> ListProductReviewsAsync(
        Guid productId,
        EngagementDbContext db,
        ITenantContext tenant,
        CancellationToken ct)
    {
        await db.Database.OpenConnectionAsync(ct);

        var aggregate = await ReadProductRatingAggregateAsync(
            db,
            productId,
            tenant.TenantId,
            ct);
        if (aggregate is null) return Results.NotFound();

        var histogram = await LoadProductHistogramAsync(db, productId, ct);
        var reviews = await LoadPublishedProductReviewsAsync(db, productId, tenant.TenantId, ct);
        var rating = aggregate.ReviewCount == 0
            ? 0
            : Math.Round((double)aggregate.RatingSum / aggregate.ReviewCount, 1);

        return Results.Ok(new ProductReviewsResponse(
            productId,
            rating,
            aggregate.ReviewCount,
            histogram,
            reviews));
    }

    private static async Task<IResult> SubmitRatingAsync(
        Guid productId,
        SubmitRatingRequest request,
        EngagementDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IUserDirectory users,
        IRealtimeEventPublisher realtime,
        CancellationToken ct)
    {
        if (request.Rating is < 1 or > 5)
        {
            return Results.ValidationProblem(new Dictionary<string, string[]>
            {
                ["rating"] = ["Rating must be between 1 and 5."]
            });
        }

        var normalizedTitle = request.Title is null
            ? null
            : Normalize(request.Title, 180);
        var normalizedComment = request.Comment is null
            ? null
            : Normalize(request.Comment, 3500, preserveLineBreaks: true);

        await using var transaction = await db.Database.BeginTransactionAsync(ct);

        // Lock the catalogue row before changing the review and aggregate so
        // concurrent first-time ratings cannot lose an increment.
        if (await LockProductRatingAsync(db, productId, tenant.TenantId, ct) is null)
            return Results.NotFound();

        var review = await db.Reviews.SingleOrDefaultAsync(
            item => item.ProductId == productId && item.UserId == current.UserId,
            ct);
        var verifiedOrderItemId = review?.OrderItemId ?? await FindVerifiedOrderItemIdAsync(
            db,
            productId,
            current.UserId,
            tenant.TenantId,
            ct);

        var ratingDelta = request.Rating;
        var countDelta = 1;
        if (review is null)
        {
            review = new Review
            {
                Id = Guid.CreateVersion7(),
                ProductId = productId,
                UserId = current.UserId,
                OrderItemId = verifiedOrderItemId,
                Rating = (short)request.Rating,
                Title = normalizedTitle ?? "",
                Body = normalizedComment ?? "",
                Status = "published",
                CreatedAt = DateTime.UtcNow
            };
            db.Reviews.Add(review);
        }
        else
        {
            if (review.Status == "published")
            {
                ratingDelta -= review.Rating;
                countDelta = 0;
            }
            review.Rating = (short)request.Rating;
            review.OrderItemId ??= verifiedOrderItemId;
            if (normalizedTitle is not null) review.Title = normalizedTitle;
            if (normalizedComment is not null) review.Body = normalizedComment;
            review.Status = "published";
            review.CreatedAt = DateTime.UtcNow;
        }

        await db.SaveChangesAsync(ct);
        if (ratingDelta != 0 || countDelta != 0)
        {
            await db.Database.ExecuteSqlInterpolatedAsync(
                $"""
                 UPDATE catalog.products
                 SET rating_sum = rating_sum + {ratingDelta},
                     review_count = review_count + {countDelta}
                 WHERE id = {productId} AND tenant_id = {tenant.TenantId}
                 """,
                ct);
        }

        var aggregate = await LockProductRatingAsync(
            db,
            productId,
            tenant.TenantId,
            ct);
        if (aggregate is null) return Results.NotFound();
        await transaction.CommitAsync(ct);

        var histogram = await LoadProductHistogramAsync(db, productId, ct);
        var userSnapshot = await users.GetUserAsync(current.UserId, ct);
        var authorName = !string.IsNullOrWhiteSpace(userSnapshot?.Name)
            ? userSnapshot!.Name.Trim()
            : "Verified Buyer";
        var savedReview = new ProductReviewItemResponse(
            review.Id,
            review.UserId,
            authorName,
            review.Rating,
            review.Title,
            review.Body,
            review.OrderItemId is not null,
            new DateTimeOffset(DateTime.SpecifyKind(review.CreatedAt, DateTimeKind.Utc)));

        var total = aggregate.RatingSum;
        var count = aggregate.ReviewCount;
        var response = new ProductRatingResponse(
            count == 0 ? 0 : Math.Round((double)total / count, 1),
            count,
            aggregate.Version,
            histogram,
            savedReview);

        await realtime.PublishAsync(
            tenant.TenantId,
            RealtimeEventNames.ProductRatingUpdated,
            new
            {
                productId,
                rating = response.Rating,
                reviewCount = response.ReviewCount,
                version = response.Version,
                histogram = response.Histogram,
                review = response.Review
            },
            ct: CancellationToken.None);

        return Results.Ok(response);
    }

    private static async Task<ProductRatingSnapshot?> ReadProductRatingAggregateAsync(
        EngagementDbContext db,
        Guid productId,
        Guid tenantId,
        CancellationToken ct)
    {
        var connection = db.Database.GetDbConnection();
        await using var command = connection.CreateCommand();
        command.CommandText =
            """
            SELECT rating_sum, review_count, xmin::text::bigint
            FROM catalog.products
            WHERE id = @productId
              AND tenant_id = @tenantId
              AND status = 'active'
            """;
        command.Transaction = db.Database.CurrentTransaction?.GetDbTransaction();

        var productIdParameter = command.CreateParameter();
        productIdParameter.ParameterName = "productId";
        productIdParameter.Value = productId;
        command.Parameters.Add(productIdParameter);

        var tenantIdParameter = command.CreateParameter();
        tenantIdParameter.ParameterName = "tenantId";
        tenantIdParameter.Value = tenantId;
        command.Parameters.Add(tenantIdParameter);

        await using var reader = await command.ExecuteReaderAsync(ct);
        if (!await reader.ReadAsync(ct)) return null;
        return new ProductRatingSnapshot(
            reader.GetInt32(0),
            reader.GetInt32(1),
            reader.GetInt64(2));
    }

    private static async Task<Guid?> FindVerifiedOrderItemIdAsync(
        EngagementDbContext db,
        Guid productId,
        Guid userId,
        Guid tenantId,
        CancellationToken ct)
    {
        var connection = db.Database.GetDbConnection();
        await using var command = connection.CreateCommand();
        command.CommandText =
            """
            SELECT oi.id
            FROM ordering.order_items oi
            JOIN ordering.orders o ON o.id = oi.order_id
            WHERE o.tenant_id = @tenantId
              AND o.customer_id = @userId
              AND oi.product_id = @productId
              AND o.cancelled_reason IS NULL
            ORDER BY o.placed_at DESC
            LIMIT 1
            """;
        command.Transaction = db.Database.CurrentTransaction?.GetDbTransaction();

        var productIdParam = command.CreateParameter();
        productIdParam.ParameterName = "productId";
        productIdParam.Value = productId;
        command.Parameters.Add(productIdParam);

        var userIdParam = command.CreateParameter();
        userIdParam.ParameterName = "userId";
        userIdParam.Value = userId;
        command.Parameters.Add(userIdParam);

        var tenantIdParam = command.CreateParameter();
        tenantIdParam.ParameterName = "tenantId";
        tenantIdParam.Value = tenantId;
        command.Parameters.Add(tenantIdParam);

        var result = await command.ExecuteScalarAsync(ct);
        return result is Guid id ? id : null;
    }

    private static async Task<ProductRatingHistogramResponse> LoadProductHistogramAsync(
        EngagementDbContext db,
        Guid productId,
        CancellationToken ct)
    {
        var buckets = await db.Reviews
            .AsNoTracking()
            .Where(item => item.ProductId == productId && item.Status == "published")
            .GroupBy(item => item.Rating)
            .Select(group => new { Rating = (int)group.Key, Count = group.Count() })
            .ToListAsync(ct);

        var counts = buckets.ToDictionary(item => item.Rating, item => item.Count);
        return new ProductRatingHistogramResponse(
            FiveStar: counts.GetValueOrDefault(5),
            FourStar: counts.GetValueOrDefault(4),
            ThreeStar: counts.GetValueOrDefault(3),
            TwoStar: counts.GetValueOrDefault(2),
            OneStar: counts.GetValueOrDefault(1));
    }

    private static async Task<IReadOnlyList<ProductReviewItemResponse>> LoadPublishedProductReviewsAsync(
        EngagementDbContext db,
        Guid productId,
        Guid tenantId,
        CancellationToken ct)
    {
        var connection = db.Database.GetDbConnection();
        await using var command = connection.CreateCommand();
        command.CommandText =
            """
            SELECT r.id,
                   r.user_id,
                   COALESCE(NULLIF(TRIM(u.name), ''), 'Verified Buyer') AS author_name,
                   r.rating,
                   r.title,
                   r.body,
                   (r.order_item_id IS NOT NULL) AS verified_purchase,
                   r.created_at
            FROM engagement.reviews r
            JOIN catalog.products p ON p.id = r.product_id AND p.tenant_id = @tenantId
            LEFT JOIN identity.users u ON u.id = r.user_id
            WHERE r.product_id = @productId
              AND r.status = 'published'
            ORDER BY r.created_at DESC
            LIMIT 100
            """;
        command.Transaction = db.Database.CurrentTransaction?.GetDbTransaction();

        var productIdParam = command.CreateParameter();
        productIdParam.ParameterName = "productId";
        productIdParam.Value = productId;
        command.Parameters.Add(productIdParam);

        var tenantIdParam = command.CreateParameter();
        tenantIdParam.ParameterName = "tenantId";
        tenantIdParam.Value = tenantId;
        command.Parameters.Add(tenantIdParam);

        var items = new List<ProductReviewItemResponse>();
        await using var reader = await command.ExecuteReaderAsync(ct);
        while (await reader.ReadAsync(ct))
        {
            var createdAt = reader.GetDateTime(7);
            items.Add(new ProductReviewItemResponse(
                Id: reader.GetGuid(0),
                UserId: reader.GetGuid(1),
                AuthorName: reader.GetString(2),
                Rating: reader.GetInt16(3),
                Title: reader.IsDBNull(4) ? "" : reader.GetString(4),
                Comment: reader.IsDBNull(5) ? "" : reader.GetString(5),
                VerifiedPurchase: reader.GetBoolean(6),
                CreatedAt: new DateTimeOffset(DateTime.SpecifyKind(createdAt, DateTimeKind.Utc))));
        }

        return items;
    }

    private static async Task<ProductRatingSnapshot?> LockProductRatingAsync(
        EngagementDbContext db,
        Guid productId,
        Guid tenantId,
        CancellationToken ct)
    {
        var connection = db.Database.GetDbConnection();
        await using var command = connection.CreateCommand();
        command.CommandText =
            """
            SELECT rating_sum, review_count, xmin::text::bigint
            FROM catalog.products
            WHERE id = @productId
              AND tenant_id = @tenantId
              AND status = 'active'
            FOR UPDATE
            """;
        command.Transaction = db.Database.CurrentTransaction?.GetDbTransaction();

        var productIdParameter = command.CreateParameter();
        productIdParameter.ParameterName = "productId";
        productIdParameter.Value = productId;
        command.Parameters.Add(productIdParameter);

        var tenantIdParameter = command.CreateParameter();
        tenantIdParameter.ParameterName = "tenantId";
        tenantIdParameter.Value = tenantId;
        command.Parameters.Add(tenantIdParameter);

        await using var reader = await command.ExecuteReaderAsync(ct);
        if (!await reader.ReadAsync(ct)) return null;
        return new ProductRatingSnapshot(
            reader.GetInt32(0),
            reader.GetInt32(1),
            reader.GetInt64(2));
    }

    private static async Task<IResult> CreateProblemReportAsync(
        ProblemReportRequest request,
        EngagementDbContext db,
        ITenantContext tenant,
        ICurrentUser current,
        IUserDirectory users,
        ISellerDirectory sellers,
        IRealtimeEventPublisher realtime,
        ILoggerFactory loggerFactory,
        CancellationToken ct)
    {
        var category = Normalize(request.Category, 40).ToLowerInvariant();
        if (category is not ("api_error" or "app_error" or "customer_report"))
        {
            return Results.ValidationProblem(new Dictionary<string, string[]>
            {
                ["category"] = ["Unsupported problem report category."]
            });
        }

        var screen = Normalize(request.Screen, 100);
        var operation = Normalize(request.Operation, 120);
        if (screen.Length == 0) screen = "Unknown screen";
        if (operation.Length == 0) operation = "Unknown operation";
        var message = Normalize(request.Message, 700, preserveLineBreaks: true);

        // Keep technical / API failures strictly in server diagnostics — never
        // surface internal HTTP/exception alerts as user-facing notifications.
        if (category != "customer_report")
        {
            loggerFactory
                .CreateLogger("Engagement.ProblemReports")
                .LogWarning(
                    "Client diagnostic [{Category}] on {Screen} during {Operation} (status={StatusCode}): {Message}",
                    category,
                    screen,
                    operation,
                    request.StatusCode,
                    message);
            return Results.Accepted();
        }
        if (category == "customer_report" &&
            message.Length == 0 &&
            request.Rating is not (>= 1 and <= 5))
        {
            return Results.ValidationProblem(new Dictionary<string, string[]>
            {
                ["message"] = ["Enter a message or choose a rating."]
            });
        }

        if (request.Rating is not null && request.Rating is not (>= 1 and <= 5))
        {
            return Results.ValidationProblem(new Dictionary<string, string[]>
            {
                ["rating"] = ["Rating must be between 1 and 5."]
            });
        }

        if (request.StatusCode is < 100 or > 599)
        {
            return Results.ValidationProblem(new Dictionary<string, string[]>
            {
                ["statusCode"] = ["HTTP status code must be between 100 and 599."]
            });
        }

        var sellerId = current.SellerId;
        if (sellerId is null)
        {
            var tenantSellers = (await sellers.GetSellersAsync(ct))
                .Where(seller =>
                    seller.TenantId == tenant.TenantId &&
                    !seller.IsPlatform &&
                    seller.Status == "active")
                .ToArray();
            if (tenantSellers.Length != 1)
            {
                return Results.Problem(
                    "The shop for this report could not be determined.",
                    statusCode: StatusCodes.Status409Conflict);
            }

            sellerId = tenantSellers[0].Id;
        }

        var ownerIds = (await users.GetUsersForSellerAsync(sellerId.Value, ct))
            .Where(user => string.Equals(
                user.Role,
                Roles.SellerOwner,
                StringComparison.OrdinalIgnoreCase))
            .Select(user => user.Id)
            .ToHashSet();
        if (current.IsInRole(Roles.SellerOwner)) ownerIds.Add(current.UserId);
        if (ownerIds.Count == 0)
        {
            return Results.Problem(
                "No active shop owner can receive this report.",
                statusCode: StatusCodes.Status503ServiceUnavailable);
        }

        var title = category switch
        {
            "customer_report" => "Customer problem report",
            "app_error" => "Application error",
            _ => "Application/API failure"
        };
        var body = BuildReportBody(
            category,
            screen,
            operation,
            message,
            request.Rating,
            request.StatusCode);

        var minuteBucket = DateTimeOffset.UtcNow.ToUnixTimeSeconds() / 60;
        var fiveMinuteBucket = minuteBucket / 5;
        var dedupeKey = category == "customer_report"
            ? $"customer:{Hash($"{current.UserId}|{message}|{request.Rating}|{minuteBucket}")}"
            : $"system:{Hash($"{category}|{screen}|{operation}|{request.StatusCode}|{fiveMinuteBucket}")}";
        await using var transaction = await db.Database.BeginTransactionAsync(ct);
        await db.Database.ExecuteSqlInterpolatedAsync(
            $"SELECT pg_advisory_xact_lock(hashtext({dedupeKey}))",
            ct);
        var existing = await db.Notifications.AsNoTracking()
            .Where(item => ownerIds.Contains(item.UserId) && item.DedupeKey == dedupeKey)
            .Select(item => item.UserId)
            .ToListAsync(ct);
        var existingIds = existing.ToHashSet();
        var createdAt = DateTime.UtcNow;

        var createdNotifications = new List<Notification>();
        foreach (var ownerId in ownerIds.Where(id => !existingIds.Contains(id)))
        {
            var notification = new Notification
            {
                Id = Guid.CreateVersion7(),
                UserId = ownerId,
                Type = "system",
                Title = title,
                Body = body,
                Route = "/owner/notifications",
                DedupeKey = dedupeKey,
                CreatedAt = createdAt
            };
            db.Notifications.Add(notification);
            createdNotifications.Add(notification);
        }

        var added = await db.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
        if (added > 0)
        {
            foreach (var notification in createdNotifications)
            {
                await realtime.PublishAsync(
                    tenant.TenantId,
                    RealtimeEventNames.OwnerNotificationCreated,
                    new
                    {
                        notification = new
                        {
                            id = notification.Id,
                            type = notification.Type,
                            title = notification.Title,
                            body = notification.Body,
                            audienceId = "owner",
                            route = notification.Route,
                            createdAt = notification.CreatedAt,
                            read = notification.IsRead
                        }
                    },
                    new RealtimeAudience(UserId: notification.UserId),
                    CancellationToken.None);
            }
        }

        return Results.Accepted();
    }

    private static async Task<IResult> ListNotificationsAsync(
        EngagementDbContext db,
        ICurrentUser current,
        CancellationToken ct)
    {
        var items = await db.Notifications.AsNoTracking()
            .Where(item =>
                item.UserId == current.UserId &&
                item.Title != "Application/API failure" &&
                item.Title != "Application error")
            .OrderByDescending(item => item.CreatedAt)
            .ThenByDescending(item => item.Id)
            .Take(100)
            .Select(item => new
            {
                id = item.Id,
                type = item.Type,
                title = item.Title,
                body = item.Body,
                audienceId = "owner",
                route = item.Route,
                createdAt = item.CreatedAt,
                read = item.IsRead
            })
            .ToListAsync(ct);

        return Results.Ok(items);
    }

    private static async Task<IResult> SetNotificationReadAsync(
        Guid id,
        NotificationReadRequest request,
        EngagementDbContext db,
        ICurrentUser current,
        CancellationToken ct)
    {
        var notification = await db.Notifications
            .SingleOrDefaultAsync(
                item => item.Id == id && item.UserId == current.UserId,
                ct);
        if (notification is null) return Results.NotFound();

        notification.IsRead = request.IsRead;
        await db.SaveChangesAsync(ct);
        return Results.NoContent();
    }

    private static async Task<IResult> MarkAllNotificationsReadAsync(
        EngagementDbContext db,
        ICurrentUser current,
        CancellationToken ct)
    {
        await db.Notifications
            .Where(item => item.UserId == current.UserId && !item.IsRead)
            .ExecuteUpdateAsync(
                update => update.SetProperty(item => item.IsRead, true),
                ct);
        return Results.NoContent();
    }

    private static async Task<IResult> ClearNotificationsAsync(
        EngagementDbContext db,
        ICurrentUser current,
        CancellationToken ct)
    {
        await db.Notifications
            .Where(item => item.UserId == current.UserId)
            .ExecuteDeleteAsync(ct);
        return Results.NoContent();
    }

    private static string BuildReportBody(
        string category,
        string screen,
        string operation,
        string message,
        int? rating,
        int? statusCode)
    {
        if (category == "customer_report")
        {
            var prefix = $"Customer report from {screen}";
            if (rating is not null) prefix += $" · {rating}/5 rating";
            return message.Length == 0 ? prefix : $"{prefix}: {message}";
        }

        var status = statusCode is null ? "network" : $"HTTP {statusCode}";
        return $"{status} issue in {screen} during {operation}.";
    }

    private static string Normalize(string? value, int maxLength, bool preserveLineBreaks = false)
    {
        if (string.IsNullOrWhiteSpace(value)) return "";
        var normalized = new string(value
            .Where(character =>
                !char.IsControl(character) ||
                (preserveLineBreaks && character is '\r' or '\n' or '\t'))
            .ToArray())
            .Trim();
        return normalized.Length <= maxLength
            ? normalized
            : normalized[..maxLength];
    }

    private static string Hash(string value) =>
        Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(value)))[..32];
}
