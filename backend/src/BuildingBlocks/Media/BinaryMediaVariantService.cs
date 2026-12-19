using System.Text.Json;
using Npgsql;
using SkiaSharp;

namespace BuildingBlocks.Media;

public sealed record BinaryMediaVariantBlob(
    string Name,
    int Width,
    int Height,
    string ContentType,
    byte[] Data);

public sealed record BinaryMediaProcessed(
    int Width,
    int Height,
    IReadOnlyList<BinaryMediaVariantBlob> Variants);

/// <summary>
/// Extracts intrinsic image dimensions and generates sized WebP variants
/// (thumb 400w, medium 900w, large 1600w) for BYTEA uploads in catalog.binary_media.
/// </summary>
public static class BinaryMediaVariantService
{
    public static readonly (string Name, int MaxWidth)[] VariantSpecs =
    [
        ("thumb", 400),
        ("medium", 900),
        ("large", 1600),
    ];

    private static volatile bool _schemaEnsured;
    private static readonly SemaphoreSlim SchemaGate = new(1, 1);

    public static async Task EnsureSchemaAsync(NpgsqlConnection conn, CancellationToken ct = default)
    {
        if (_schemaEnsured) return;
        await SchemaGate.WaitAsync(ct);
        try
        {
            if (_schemaEnsured) return;
            await using var cmd = new NpgsqlCommand("""
                CREATE SCHEMA IF NOT EXISTS catalog;

                CREATE TABLE IF NOT EXISTS catalog.binary_media (
                    id uuid PRIMARY KEY,
                    data bytea NOT NULL,
                    content_type text NOT NULL DEFAULT 'image/jpeg',
                    filename text NOT NULL DEFAULT 'media.bin'
                );

                ALTER TABLE catalog.binary_media
                    ADD COLUMN IF NOT EXISTS tenant_id uuid NULL,
                    ADD COLUMN IF NOT EXISTS alt text NOT NULL DEFAULT '',
                    ADD COLUMN IF NOT EXISTS width integer NULL,
                    ADD COLUMN IF NOT EXISTS height integer NULL,
                    ADD COLUMN IF NOT EXISTS size_bytes bigint NULL,
                    ADD COLUMN IF NOT EXISTS variants_json jsonb NOT NULL DEFAULT '{}'::jsonb,
                    ADD COLUMN IF NOT EXISTS created_at timestamptz NOT NULL DEFAULT now();

                CREATE INDEX IF NOT EXISTS ix_binary_media_created
                    ON catalog.binary_media (created_at DESC);

                CREATE TABLE IF NOT EXISTS catalog.binary_media_variants (
                    media_id uuid NOT NULL REFERENCES catalog.binary_media(id) ON DELETE CASCADE,
                    variant text NOT NULL,
                    data bytea NOT NULL,
                    content_type text NOT NULL DEFAULT 'image/webp',
                    width integer NOT NULL,
                    height integer NOT NULL,
                    size_bytes bigint NOT NULL DEFAULT 0,
                    PRIMARY KEY (media_id, variant)
                );
                """, conn);
            await cmd.ExecuteNonQueryAsync(ct);
            _schemaEnsured = true;
        }
        finally
        {
            SchemaGate.Release();
        }
    }

    public static async Task<BinaryMediaProcessed> ProcessAsync(
        byte[] bytes,
        string contentType,
        CancellationToken ct = default)
    {
        var normalized = (contentType ?? string.Empty).Trim().ToLowerInvariant();
        var isPassthrough =
            !normalized.StartsWith("image/", StringComparison.Ordinal) ||
            normalized is "image/svg+xml" or "image/gif" or "image/avif" or "image/heic" or "image/heif";
        if (isPassthrough || bytes.Length == 0)
            return new BinaryMediaProcessed(0, 0, Array.Empty<BinaryMediaVariantBlob>());

        try
        {
            ct.ThrowIfCancellationRequested();
            using var bitmap = SKBitmap.Decode(bytes);
            if (bitmap is null || bitmap.Width <= 0 || bitmap.Height <= 0)
                return new BinaryMediaProcessed(0, 0, Array.Empty<BinaryMediaVariantBlob>());

            var origW = bitmap.Width;
            var origH = bitmap.Height;
            var variants = new List<BinaryMediaVariantBlob>(VariantSpecs.Length);

            foreach (var (name, maxWidth) in VariantSpecs)
            {
                ct.ThrowIfCancellationRequested();
                var data = SkiaImageHelper.ResizeAndEncode(
                    bitmap, maxWidth, SKEncodedImageFormat.Webp, 82, out var outW, out var outH);
                if (data.Length == 0) continue;
                variants.Add(new BinaryMediaVariantBlob(
                    name,
                    outW,
                    outH,
                    "image/webp",
                    data));
            }

            return new BinaryMediaProcessed(origW, origH, variants);
        }
        catch (OperationCanceledException)
        {
            throw;
        }
        catch
        {
            // Fall back safely so unsupported formats still upload as originals.
            return new BinaryMediaProcessed(0, 0, Array.Empty<BinaryMediaVariantBlob>());
        }
    }

    public static Dictionary<string, string> BuildVariantUrls(Guid id, IEnumerable<string> availableVariants)
    {
        var map = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
        {
            ["original"] = $"/api/images/{id}",
        };
        foreach (var variant in availableVariants)
            map[variant] = $"/api/images/{id}?variant={variant}";
        return map;
    }

    public static string SerializeVariantMeta(Guid id, IReadOnlyList<BinaryMediaVariantBlob> variants)
    {
        if (variants.Count == 0) return "{}";
        var dict = new Dictionary<string, object>(StringComparer.OrdinalIgnoreCase);
        foreach (var v in variants)
        {
            dict[v.Name] = new
            {
                url = $"/api/images/{id}?variant={v.Name}",
                width = v.Width,
                height = v.Height,
                contentType = v.ContentType,
                size = v.Data.Length,
            };
        }
        return JsonSerializer.Serialize(dict);
    }
}
