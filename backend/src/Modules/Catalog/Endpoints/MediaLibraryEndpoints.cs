using System.Text.Json;
using BuildingBlocks.Media;
using BuildingBlocks.Security;
using Catalog.Data;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Npgsql;

namespace Catalog.Endpoints;

public sealed record MediaLibraryItemDto(
    Guid Id,
    string Filename,
    string ContentType,
    string Alt,
    int Width,
    int Height,
    long SizeBytes,
    string Url,
    string ThumbUrl,
    string MediumUrl,
    string LargeUrl,
    DateTime CreatedAt);

public sealed record UpdateMediaLibraryItemRequest(
    string? Alt = null,
    string? Filename = null);

/// <summary>
/// Owner Media Library CRUD backed by catalog.binary_media + catalog.binary_media_variants.
/// </summary>
public static class MediaLibraryEndpoints
{
    public static void MapMediaLibraryEndpoints(this IEndpointRouteBuilder endpoints)
    {
        var owner = endpoints.MapGroup("/api/v1/owner/media-library")
            .WithTags("Owner Media Library")
            .RequireAuthorization();

        owner.MapGet("", async (
            string? search,
            int? limit,
            CatalogDbContext db,
            ITenantContext tenant,
            ICurrentUser current,
            Microsoft.Extensions.Configuration.IConfiguration config,
            CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "masters", "view", ct);

            var maxRows = Math.Clamp(limit ?? 120, 1, 300);
            var connStr = config.GetConnectionString("Postgres");
            await using var conn = new NpgsqlConnection(connStr);
            await conn.OpenAsync(ct);
            await BinaryMediaVariantService.EnsureSchemaAsync(conn, ct);

            var hasSearch = !string.IsNullOrWhiteSpace(search);
            var sql = hasSearch
                ? """
                  SELECT id, filename, content_type, COALESCE(alt, '') AS alt,
                         COALESCE(width, 0) AS width, COALESCE(height, 0) AS height,
                         COALESCE(size_bytes, octet_length(data)) AS size_bytes,
                         COALESCE(variants_json::text, '{}') AS variants_json,
                         COALESCE(created_at, now()) AS created_at
                  FROM catalog.binary_media
                  WHERE (tenant_id IS NULL OR tenant_id = @tenantId)
                    AND (filename ILIKE @q OR alt ILIKE @q)
                  ORDER BY created_at DESC
                  LIMIT @limit
                  """
                : """
                  SELECT id, filename, content_type, COALESCE(alt, '') AS alt,
                         COALESCE(width, 0) AS width, COALESCE(height, 0) AS height,
                         COALESCE(size_bytes, octet_length(data)) AS size_bytes,
                         COALESCE(variants_json::text, '{}') AS variants_json,
                         COALESCE(created_at, now()) AS created_at
                  FROM catalog.binary_media
                  WHERE (tenant_id IS NULL OR tenant_id = @tenantId)
                  ORDER BY created_at DESC
                  LIMIT @limit
                  """;

            await using var cmd = new NpgsqlCommand(sql, conn);
            cmd.Parameters.AddWithValue("tenantId", tenant.TenantId);
            cmd.Parameters.AddWithValue("limit", maxRows);
            if (hasSearch)
                cmd.Parameters.AddWithValue("q", $"%{search!.Trim()}%");

            var items = new List<MediaLibraryItemDto>();
            await using var reader = await cmd.ExecuteReaderAsync(ct);
            while (await reader.ReadAsync(ct))
            {
                var id = reader.GetGuid(0);
                var filename = reader.IsDBNull(1) ? "media.bin" : reader.GetString(1);
                var ctype = reader.IsDBNull(2) ? "image/jpeg" : reader.GetString(2);
                var alt = reader.IsDBNull(3) ? "" : reader.GetString(3);
                var width = reader.IsDBNull(4) ? 0 : reader.GetInt32(4);
                var height = reader.IsDBNull(5) ? 0 : reader.GetInt32(5);
                var sizeBytes = reader.IsDBNull(6) ? 0L : reader.GetInt64(6);
                var variantsText = reader.IsDBNull(7) ? "{}" : reader.GetString(7);
                var createdAt = reader.IsDBNull(8) ? DateTime.UtcNow : reader.GetDateTime(8);

                var baseUrl = $"/api/images/{id}";
                var thumbUrl = baseUrl;
                var mediumUrl = baseUrl;
                var largeUrl = baseUrl;
                try
                {
                    using var doc = JsonDocument.Parse(variantsText);
                    if (doc.RootElement.ValueKind == JsonValueKind.Object)
                    {
                        if (doc.RootElement.TryGetProperty("thumb", out _))
                            thumbUrl = $"{baseUrl}?variant=thumb";
                        if (doc.RootElement.TryGetProperty("medium", out _))
                            mediumUrl = $"{baseUrl}?variant=medium";
                        if (doc.RootElement.TryGetProperty("large", out _))
                            largeUrl = $"{baseUrl}?variant=large";
                    }
                }
                catch
                {
                    // Legacy row without variants_json keeps baseUrl fallback.
                }

                items.Add(new MediaLibraryItemDto(
                    id,
                    filename,
                    ctype,
                    alt,
                    width,
                    height,
                    sizeBytes,
                    baseUrl,
                    thumbUrl,
                    mediumUrl,
                    largeUrl,
                    createdAt));
            }

            return Results.Ok(new { items });
        });

        owner.MapPatch("/{id:guid}", async (
            Guid id,
            UpdateMediaLibraryItemRequest request,
            CatalogDbContext db,
            ITenantContext tenant,
            ICurrentUser current,
            Microsoft.Extensions.Configuration.IConfiguration config,
            CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "masters", "edit", ct);

            var connStr = config.GetConnectionString("Postgres");
            await using var conn = new NpgsqlConnection(connStr);
            await conn.OpenAsync(ct);
            await BinaryMediaVariantService.EnsureSchemaAsync(conn, ct);

            await using var cmd = new NpgsqlCommand("""
                UPDATE catalog.binary_media
                SET alt = COALESCE(@alt, alt),
                    filename = COALESCE(NULLIF(@fname, ''), filename)
                WHERE id = @id
                  AND (tenant_id IS NULL OR tenant_id = @tenantId)
                """, conn);
            cmd.Parameters.AddWithValue("id", id);
            cmd.Parameters.AddWithValue("tenantId", tenant.TenantId);
            cmd.Parameters.AddWithValue("alt", (object?)request.Alt?.Trim() ?? DBNull.Value);
            cmd.Parameters.AddWithValue("fname", (object?)request.Filename?.Trim() ?? DBNull.Value);

            var affected = await cmd.ExecuteNonQueryAsync(ct);
            if (affected == 0) return Results.NotFound();

            return Results.Ok(new { id, updated = true });
        });

        owner.MapDelete("/{id:guid}", async (
            Guid id,
            CatalogDbContext db,
            ITenantContext tenant,
            ICurrentUser current,
            Microsoft.Extensions.Configuration.IConfiguration config,
            CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "masters", "delete", ct);

            var connStr = config.GetConnectionString("Postgres");
            await using var conn = new NpgsqlConnection(connStr);
            await conn.OpenAsync(ct);
            await BinaryMediaVariantService.EnsureSchemaAsync(conn, ct);

            await using var cmd = new NpgsqlCommand("""
                DELETE FROM catalog.binary_media
                WHERE id = @id
                  AND (tenant_id IS NULL OR tenant_id = @tenantId)
                """, conn);
            cmd.Parameters.AddWithValue("id", id);
            cmd.Parameters.AddWithValue("tenantId", tenant.TenantId);

            var affected = await cmd.ExecuteNonQueryAsync(ct);
            if (affected == 0) return Results.NotFound();

            return Results.NoContent();
        });
    }
}
