using BuildingBlocks.Data;
using BuildingBlocks.Realtime;
using BuildingBlocks.Security;
using Content.Data;
using Content.Data.Entities;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace Content.Endpoints;

public sealed record HeroSlideDto(
    string Title,
    string Subtitle,
    string Cta,
    string Location,
    string ImageUrl = "",
    string ThemeFormat = "emerald",
    bool Enabled = true,
    string CollectionId = "",
    string ProductId = "",
    int MaxWidth = 1920,
    int DesktopHeight = 360,
    int MobileHeight = 280,
    string ImageShape = "rectangle",
    string ImageFit = "cover");

public sealed record UpsertHeroSlidesRequest(IReadOnlyList<HeroSlideDto> Slides);

public static class ContentEndpoints
{
    public static IEndpointRouteBuilder MapContentEndpoints(this IEndpointRouteBuilder endpoints)
    {
        var api = endpoints.MapGroup("/api/v1/content");
        api.MapGet("/hero-slides", async (ContentDbContext db, CancellationToken ct) =>
        {
            var rows = await db.HeroSlides.AsNoTracking()
                .OrderBy(s => s.Position)
                .ToListAsync(ct);
            return Results.Ok(rows.Select(ToDto));
        });

        var owner = endpoints.MapGroup("/api/v1/owner/content")
            .RequireAuthorization(AuthPolicies.SellerOwner);

        owner.MapPut("/hero-slides", async (
            UpsertHeroSlidesRequest body,
            ContentDbContext db,
            ITenantContext tenant,
            IUnitOfWork unitOfWork,
            IRealtimeEventPublisher realtime,
            CancellationToken ct) =>
        {
            List<HeroSlideDto> saved = [];
            await unitOfWork.ExecuteAsync(async token =>
            {
                var existing = await db.HeroSlides.ToListAsync(token);
                db.HeroSlides.RemoveRange(existing);

                var slides = body.Slides ?? [];
                for (var i = 0; i < slides.Count; i++)
                {
                    var s = slides[i];
                    var title = (s.Title ?? "").Trim();
                    if (title.Length > 200) title = title[..200];
                    var subtitle = (s.Subtitle ?? "").Trim();
                    if (subtitle.Length > 300) subtitle = subtitle[..300];
                    var cta = string.IsNullOrWhiteSpace(s.Cta) ? "Explore" : s.Cta.Trim();
                    if (cta.Length > 100) cta = cta[..100];
                    var location = EncodeLocation(
                        s.Location,
                        s.ThemeFormat,
                        s.ImageUrl,
                        s.CollectionId,
                        s.ProductId,
                        s.MaxWidth,
                        s.DesktopHeight,
                        s.MobileHeight,
                        s.ImageShape,
                        s.ImageFit);

                    var entity = new HeroSlide
                    {
                        Id = Guid.CreateVersion7(),
                        TenantId = tenant.TenantId,
                        Position = i,
                        Title = title,
                        Subtitle = subtitle,
                        Cta = cta,
                        Location = location,
                        ImageMediaId = ParseMediaGuid(s.ImageUrl),
                        Enabled = s.Enabled
                    };
                    db.HeroSlides.Add(entity);
                    saved.Add(ToDto(entity));
                }
                await db.SaveChangesAsync(token);
            }, ct);

            await realtime.PublishAsync(
            tenant.TenantId,
            RealtimeEventNames.HeroSlidesUpdated,
            new { slides = saved },
            ct: CancellationToken.None);
            return Results.Ok(saved);
        });

        owner.MapDelete("/hero-slides", async (
            ContentDbContext db,
            ITenantContext tenant,
            IUnitOfWork unitOfWork,
            IRealtimeEventPublisher realtime,
            CancellationToken ct) =>
        {
            await unitOfWork.ExecuteAsync(async token =>
            {
                var existing = await db.HeroSlides.ToListAsync(token);
                db.HeroSlides.RemoveRange(existing);
                await db.SaveChangesAsync(token);
            }, ct);
            await realtime.PublishAsync(
                tenant.TenantId,
                RealtimeEventNames.HeroSlidesUpdated,
                new { slides = Array.Empty<HeroSlideDto>() },
                ct: CancellationToken.None);
            return Results.NoContent();
        });

        return endpoints;
    }

    private static Guid? ParseMediaGuid(string? imageUrl)
    {
        if (string.IsNullOrWhiteSpace(imageUrl)) return null;
        var marker = "/api/images/";
        var idx = imageUrl.IndexOf(marker, StringComparison.OrdinalIgnoreCase);
        if (idx == -1) return null;
        var raw = imageUrl[(idx + marker.Length)..].Split('?', '#')[0].Trim();
        return Guid.TryParse(raw, out var id) ? id : null;
    }

    private static string EncodeLocation(
        string? location,
        string? themeFormat,
        string? imageUrl,
        string? collectionId,
        string? productId,
        int maxWidth,
        int desktopHeight,
        int mobileHeight,
        string? imageShape,
        string? imageFit)
    {
        var route = string.IsNullOrWhiteSpace(location) ? "/catalogue" : location.Trim();
        var theme = string.IsNullOrWhiteSpace(themeFormat) ? "emerald" : themeFormat.Trim();
        var externalImg = ParseMediaGuid(imageUrl) is null && !string.IsNullOrWhiteSpace(imageUrl) &&
                          !imageUrl.StartsWith("data:", StringComparison.OrdinalIgnoreCase) &&
                          imageUrl.Length <= 220
            ? imageUrl.Trim()
            : "";
        var collection = string.IsNullOrWhiteSpace(collectionId) ? "" : collectionId.Trim();
        var product = string.IsNullOrWhiteSpace(productId) ? "" : productId.Trim();
        maxWidth = Math.Clamp(maxWidth, 280, 1920);
        desktopHeight = Math.Clamp(desktopHeight, 160, 640);
        mobileHeight = Math.Clamp(mobileHeight, 160, 640);
        var shape = imageShape is "square" or "circle" or "pentagon" or "rectangle" ? imageShape : "rectangle";
        var fit = string.Equals(imageFit, "contain", StringComparison.OrdinalIgnoreCase) ? "contain" : "cover";
        var packed =
            $"{route}||{theme}||{externalImg}||{collection}||{product}||{maxWidth}||{desktopHeight}||{mobileHeight}||{shape}||{fit}";
        return packed.Length <= 500 ? packed : route;
    }

    private static HeroSlideDto ToDto(HeroSlide slide)
    {
        var rawLoc = slide.Location ?? "/catalogue";
        var parts = rawLoc.Split("||", StringSplitOptions.None);
        var route = parts.Length > 0 && !string.IsNullOrWhiteSpace(parts[0]) ? parts[0] : "/catalogue";
        var theme = parts.Length > 1 && !string.IsNullOrWhiteSpace(parts[1]) ? parts[1] : "maroon";
        var extImg = parts.Length > 2 ? parts[2] : "";
        var collectionId = parts.Length > 3 ? parts[3] : "";
        var productId = parts.Length > 4 ? parts[4] : "";
        var maxWidth = parts.Length > 5 && int.TryParse(parts[5], out var parsedWidth)
            ? Math.Clamp(parsedWidth, 280, 1920)
            : 1920;
        var desktopHeight = parts.Length > 6 && int.TryParse(parts[6], out var parsedDesktopHeight)
            ? Math.Clamp(parsedDesktopHeight, 160, 640)
            : 360;
        var mobileHeight = parts.Length > 7 && int.TryParse(parts[7], out var parsedMobileHeight)
            ? Math.Clamp(parsedMobileHeight, 160, 640)
            : 280;
        var imageShape = parts.Length > 8 && parts[8] is "square" or "circle" or "pentagon" or "rectangle"
            ? parts[8]
            : "rectangle";
        var imageFit = parts.Length > 9 && string.Equals(parts[9], "contain", StringComparison.OrdinalIgnoreCase)
            ? "contain"
            : "cover";
        var imgUrl = slide.ImageMediaId is { } id
            ? $"/api/images/{id}"
            : extImg;
        return new HeroSlideDto(
            slide.Title,
            slide.Subtitle,
            slide.Cta,
            route,
            imgUrl,
            theme,
            slide.Enabled,
            collectionId,
            productId,
            maxWidth,
            desktopHeight,
            mobileHeight,
            imageShape,
            imageFit);
    }
}
