namespace BuildingBlocks.Media;

/// <summary>
/// Server-side magic-byte MIME validation and size/limit checks for rich media
/// uploads. Never trusts file extension or Content-Type header alone.
/// </summary>
public static class MediaValidation
{
    public const long MaxImageBytes = 10L * 1024 * 1024; // 10 MB
    public const long MaxGifBytes = 10L * 1024 * 1024;   // 10 MB
    public const long MaxVideoBytes = 50L * 1024 * 1024; // 50 MB
    public const int MaxVideoDurationSeconds = 30;
    public const int MaxMediaPerProduct = 8;

    public sealed record ValidationResult(
        bool IsValid,
        string? DetectedMime,
        string? MediaType, // "image" | "video"
        string? Error);

    /// <summary>Detects true MIME type from leading file magic bytes.</summary>
    public static string? SniffMimeType(ReadOnlySpan<byte> header)
    {
        if (header.Length >= 3 &&
            header[0] == 0xFF && header[1] == 0xD8 && header[2] == 0xFF)
            return "image/jpeg";

        if (header.Length >= 8 &&
            header[0] == 0x89 && header[1] == 0x50 && header[2] == 0x4E && header[3] == 0x47 &&
            header[4] == 0x0D && header[5] == 0x0A && header[6] == 0x1A && header[7] == 0x0A)
            return "image/png";

        if (header.Length >= 12 &&
            header[0] == 0x52 && header[1] == 0x49 && header[2] == 0x46 && header[3] == 0x46 &&
            header[8] == 0x57 && header[9] == 0x45 && header[10] == 0x42 && header[11] == 0x50)
            return "image/webp";

        if (header.Length >= 6 &&
            header[0] == 0x47 && header[1] == 0x49 && header[2] == 0x46 && header[3] == 0x38 &&
            (header[4] == 0x37 || header[4] == 0x39) && header[5] == 0x61)
            return "image/gif";

        // ISO Base Media File Format: ftyp box at offset 4.
        if (header.Length >= 12 &&
            header[4] == 0x66 && header[5] == 0x74 && header[6] == 0x79 && header[7] == 0x70)
        {
            var brand = System.Text.Encoding.ASCII.GetString(header.Slice(8, 4));
            if (brand is "heic" or "heix" or "hevc" or "hevx" or "heim" or "heis" or "hevm" or "hevs" or "mif1" or "msf1")
                return "image/heic";
            if (brand is "qt  ")
                return "video/quicktime";
            return "video/mp4";
        }

        return null;
    }

    public static ValidationResult Validate(
        ReadOnlySpan<byte> header,
        long totalBytes,
        int? durationSeconds = null)
    {
        if (totalBytes <= 0)
            return new ValidationResult(false, null, null, "File is empty.");

        var mime = SniffMimeType(header);
        if (mime is null)
            return new ValidationResult(
                false, null, null,
                "Unsupported file signature. Allowed: JPG, PNG, WebP, HEIC, GIF, MP4, MOV.");

        var isVideo = mime.StartsWith("video/", StringComparison.Ordinal);
        if (isVideo)
        {
            if (totalBytes > MaxVideoBytes)
                return new ValidationResult(
                    false, mime, "video",
                    "Video exceeds 50 MB limit.");
            if (durationSeconds is > MaxVideoDurationSeconds)
                return new ValidationResult(
                    false, mime, "video",
                    $"Video duration exceeds {MaxVideoDurationSeconds} seconds.");
            return new ValidationResult(true, mime, "video", null);
        }

        if (mime == "image/heic")
            return new ValidationResult(
                false, mime, "image",
                "HEIC images are not decoded on the 512 MB server to prevent memory spikes. Please export as JPG, PNG, or WebP before uploading.");

        var maxBytes = mime == "image/gif" ? MaxGifBytes : MaxImageBytes;
        if (totalBytes > maxBytes)
            return new ValidationResult(
                false, mime, "image",
                $"{(mime == "image/gif" ? "GIF" : "Image")} exceeds 10 MB limit.");

        return new ValidationResult(true, mime, "image", null);
    }
}
