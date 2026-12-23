using System.Text.Json;
using BuildingBlocks.Media;
using BuildingBlocks.Security;
using Catalog.Data;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace Catalog.Endpoints;

public sealed record ProductMediaLayoutItem(
    Guid MediaId,
    int Position,
    string MediaType = "image",
    Guid? PosterMediaId = null,
    int? DurationSeconds = null,
    bool IsCover = false,
    string? CropJson = null,
    string Alt = "");

public sealed record UpdateProductRichMediaRequest(
    string CardMediaLayout, // "carousel" | "collage"
    bool IsFeaturedWide,
    List<ProductMediaLayoutItem> Items);

/// <summary>
/// Additive owner endpoints for managing rich product media (reorder, cover,
/// 1:1 crop metadata, carousel/collage layout, wide featured flag, and delete).
/// Preserves existing auth policies and legacy /api/images/{id} compatibility.
/// </summary>
public static class ProductRichMediaEndpoints
{
    public static IEndpointRouteBuilder MapProductRichMediaEndpoints(this IEndpointRouteBuilder endpoints)
    {
        var group = endpoints.MapGroup("/api/v1/owner/products")
            .RequireAuthorization(AuthPolicies.SellerStaff);

        group.MapPut("/{productId:guid}/media", async Task<IResult> (
            Guid productId,
            UpdateProductRichMediaRequest request,
            CatalogDbContext db,
            ITenantContext tenant,
            CancellationToken ct) =>
        {
            await ErpSchemaBootstrap.EnsureAsync(db, ct);

            var layout = (request.CardMediaLayout ?? "carousel").Trim().ToLowerInvariant();
            if (layout is not ("carousel" or "collage"))
                layout = "carousel";

            if (request.Items.Count > MediaValidation.MaxMediaPerProduct)
                return Results.ValidationProblem(new Dictionary<string, string[]>
                {
                    ["items"] = [$"Maximum {MediaValidation.MaxMediaPerProduct} media items allowed per product."]
                });

            foreach (var item in request.Items)
            {
                if (item.DurationSeconds is > MediaValidation.MaxVideoDurationSeconds)
                    return Results.ValidationProblem(new Dictionary<string, string[]>
                    {
                        ["durationSeconds"] = [$"Video duration cannot exceed {MediaValidation.MaxVideoDurationSeconds} seconds."]
                    });
            }

            var conn = (NpgsqlConnection)db.Database.GetDbConnection();
            var shouldClose = conn.State != System.Data.ConnectionState.Open;
            if (shouldClose) await conn.OpenAsync(ct);
            try
            {
                await using var tx = await conn.BeginTransactionAsync(ct);

                await using (var prodCmd = new NpgsqlCommand("""
                    UPDATE catalog.products
                    SET card_media_layout = @layout,
                        is_featured_wide = @wide,
                        updated_at = now()
                    WHERE id = @id AND tenant_id = @tenant
                    """, conn, tx))
                {
                    prodCmd.Parameters.AddWithValue("layout", layout);
                    prodCmd.Parameters.AddWithValue("wide", request.IsFeaturedWide);
                    prodCmd.Parameters.AddWithValue("id", productId);
                    prodCmd.Parameters.AddWithValue("tenant", tenant.TenantId);
                    var affected = await prodCmd.ExecuteNonQueryAsync(ct);
                    if (affected == 0)
                    {
                        await tx.RollbackAsync(ct);
                        return Results.NotFound();
                    }
                }

                await using (var delCmd = new NpgsqlCommand(
                    "DELETE FROM catalog.product_images WHERE product_id = @id", conn, tx))
                {
                    delCmd.Parameters.AddWithValue("id", productId);
                    await delCmd.ExecuteNonQueryAsync(ct);
                }

                var ordered = request.Items
                    .OrderBy(i => i.IsCover ? -1 : i.Position)
                    .ThenBy(i => i.Position)
                    .ToList();

                for (var idx = 0; idx < ordered.Count; idx++)
                {
                    var item = ordered[idx];
                    var mediaType = item.MediaType.Trim().ToLowerInvariant() == "video" ? "video" : "image";
                    var isCover = item.IsCover || (idx == 0 && !ordered.Any(x => x.IsCover));
                    var cropJson = string.IsNullOrWhiteSpace(item.CropJson) ? null : item.CropJson;
                    if (cropJson is not null)
                    {
                        try { using var _ = JsonDocument.Parse(cropJson); }
                        catch { cropJson = null; }
                    }

                    await using var insCmd = new NpgsqlCommand("""
                        INSERT INTO catalog.product_images (
                            id, product_id, media_id, position, alt,
                            media_type, poster_media_id, duration_seconds, is_cover, crop_json
                        ) VALUES (
                            @imgId, @productId, @mediaId, @pos, @alt,
                            @mediaType, @posterId, @duration, @isCover,
                            CASE WHEN @cropJson IS NULL THEN NULL ELSE @cropJson::jsonb END
                        )
                        """, conn, tx);
                    insCmd.Parameters.AddWithValue("imgId", Guid.CreateVersion7());
                    insCmd.Parameters.AddWithValue("productId", productId);
                    insCmd.Parameters.AddWithValue("mediaId", item.MediaId);
                    insCmd.Parameters.AddWithValue("pos", idx);
                    insCmd.Parameters.AddWithValue("alt", item.Alt ?? string.Empty);
                    insCmd.Parameters.AddWithValue("mediaType", mediaType);
                    insCmd.Parameters.AddWithValue("posterId", (object?)item.PosterMediaId ?? DBNull.Value);
                    insCmd.Parameters.AddWithValue("duration", (object?)item.DurationSeconds ?? DBNull.Value);
                    insCmd.Parameters.AddWithValue("isCover", isCover);
                    insCmd.Parameters.AddWithValue("cropJson", (object?)cropJson ?? DBNull.Value);
                    await insCmd.ExecuteNonQueryAsync(ct);
                }

                await tx.CommitAsync(ct);
                return Results.Ok(new
                {
                    productId,
                    cardMediaLayout = layout,
                    isFeaturedWide = request.IsFeaturedWide,
                    count = ordered.Count
                });
            }
            finally
            {
                if (shouldClose) await conn.CloseAsync();
            }
        });

        group.MapDelete("/{productId:guid}/media/{mediaId:guid}", async Task<IResult> (
            Guid productId,
            Guid mediaId,
            CatalogDbContext db,
            ITenantContext tenant,
            CancellationToken ct) =>
        {
            await ErpSchemaBootstrap.EnsureAsync(db, ct);
            var conn = (NpgsqlConnection)db.Database.GetDbConnection();
            var shouldClose = conn.State != System.Data.ConnectionState.Open;
            if (shouldClose) await conn.OpenAsync(ct);
            try
            {
                await using var cmd = new NpgsqlCommand("""
                    DELETE FROM catalog.product_images pi
                    USING catalog.products p
                    WHERE pi.product_id = p.id
                      AND p.id = @productId
                      AND p.tenant_id = @tenant
                      AND pi.media_id = @mediaId
                    """, conn);
                cmd.Parameters.AddWithValue("productId", productId);
                cmd.Parameters.AddWithValue("tenant", tenant.TenantId);
                cmd.Parameters.AddWithValue("mediaId", mediaId);
                var deleted = await cmd.ExecuteNonQueryAsync(ct);
                return deleted > 0 ? Results.NoContent() : Results.NotFound();
            }
            finally
            {
                if (shouldClose) await conn.CloseAsync();
            }
        });

        return endpoints;
    }
}
