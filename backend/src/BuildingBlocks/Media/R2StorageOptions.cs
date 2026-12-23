namespace BuildingBlocks.Media;

/// <summary>
/// Cloudflare R2 configuration read strictly from environment variables.
/// Keys must never be committed to Git or bundled into Flutter.
/// When unconfigured, the app starts normally and only new R2 uploads are disabled.
/// </summary>
public sealed class R2StorageOptions
{
    public string Endpoint { get; init; } = "";
    public string AccessKey { get; init; } = "";
    public string SecretKey { get; init; } = "";
    public string Bucket { get; init; } = "";
    public string PublicBaseUrl { get; init; } = "";
    public int PresignMinutes { get; init; } = 10;

    public bool IsConfigured =>
        !string.IsNullOrWhiteSpace(Endpoint) &&
        !string.IsNullOrWhiteSpace(AccessKey) &&
        !string.IsNullOrWhiteSpace(SecretKey) &&
        !string.IsNullOrWhiteSpace(Bucket) &&
        !string.IsNullOrWhiteSpace(PublicBaseUrl);

    public static R2StorageOptions FromEnvironment() => new()
    {
        Endpoint = Environment.GetEnvironmentVariable("R2__Endpoint") ?? "",
        AccessKey = Environment.GetEnvironmentVariable("R2__AccessKey") ?? "",
        SecretKey = Environment.GetEnvironmentVariable("R2__SecretKey") ?? "",
        Bucket = Environment.GetEnvironmentVariable("R2__Bucket") ?? "",
        PublicBaseUrl = (Environment.GetEnvironmentVariable("R2__PublicBaseUrl") ?? "").TrimEnd('/'),
        PresignMinutes = int.TryParse(
            Environment.GetEnvironmentVariable("R2__PresignMinutes"), out var m) && m is >= 1 and <= 30
            ? m
            : 10,
    };
}
