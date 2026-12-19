using SkiaSharp;

namespace BuildingBlocks.Media;

/// <summary>
/// Shared SkiaSharp resize and encode utilities used by MediaService and BinaryMediaVariantService.
/// </summary>
internal static class SkiaImageHelper
{
    public static byte[] ResizeAndEncode(
        SKBitmap source,
        int maxWidth,
        SKEncodedImageFormat format,
        int quality,
        out int outputWidth,
        out int outputHeight)
    {
        var origW = Math.Max(1, source.Width);
        var origH = Math.Max(1, source.Height);
        var targetW = maxWidth > 0 && origW > maxWidth ? maxWidth : origW;
        var targetH = (int)Math.Max(1, Math.Round((double)origH * targetW / origW));

        SKBitmap? resized = null;
        try
        {
            var bitmap = source;
            if (targetW != origW || targetH != origH)
            {
                var info = new SKImageInfo(targetW, targetH, source.ColorType, source.AlphaType);
                resized = source.Resize(info, SKSamplingOptions.Default);
                if (resized is not null)
                    bitmap = resized;
            }

            outputWidth = bitmap.Width;
            outputHeight = bitmap.Height;

            using var image = SKImage.FromBitmap(bitmap);
            using var encoded = image.Encode(format, quality);
            return encoded?.ToArray() ?? [];
        }
        finally
        {
            resized?.Dispose();
        }
    }
}
