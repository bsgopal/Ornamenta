using System.Collections.Concurrent;
using System.Text.Json;
using BuildingBlocks.Caching;
using BuildingBlocks.Data;
using BuildingBlocks.Data.Platform;
using BuildingBlocks.Errors;
using BuildingBlocks.Security;
using BuildingBlocks.Storage;
using Catalog.Contracts;
using Catalog.Data;
using Catalog.Data.Entities;
using Catalog.Pricing;
using Identity.Contracts;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace Catalog.Endpoints;

internal static class HiddenProductStatusCache
{
    public static readonly IReadOnlySet<Guid> EmptySet = new HashSet<Guid>();
    private static readonly long TtlTicks = TimeSpan.FromSeconds(15).Ticks;
    private static readonly ConcurrentDictionary<Guid, (IReadOnlySet<Guid> Ids, long ExpiresTicks)> Entries = new();

    public static bool TryGet(Guid tenantId, out IReadOnlySet<Guid> ids)
    {
        if (Entries.TryGetValue(tenantId, out var entry) &&
            DateTime.UtcNow.Ticks <= entry.ExpiresTicks)
        {
            ids = entry.Ids;
            return true;
        }
        ids = EmptySet;
        return false;
    }

    public static void Set(Guid tenantId, IReadOnlySet<Guid> ids) =>
        Entries[tenantId] = (ids, DateTime.UtcNow.Ticks + TtlTicks);

    public static void Invalidate(Guid tenantId) => Entries.TryRemove(tenantId, out _);
}

internal static class CatalogCacheTags
{
    public static string ForTenant(Guid tenantId) => $"catalog:{tenantId}";
    public static string MastersForTenant(Guid tenantId) => $"masters:{tenantId}";
    public static string CompanyForTenant(Guid tenantId) => $"company:{tenantId}";
}

public sealed class ProductListRequest
{
    public string? Category { get; init; }
    public string? Metal { get; init; }
    public string? Occasion { get; init; }
    public string? Family { get; init; }
    public string? Style { get; init; }
    public string? Audience { get; init; }
    public string? Purity { get; init; }
    public string? Collection { get; init; }
    public bool? Verified { get; init; }
    public bool? InStock { get; init; }
    public long? MinPrice { get; init; }
    public long? MaxPrice { get; init; }
    public string? Badges { get; init; }
    public string? Q { get; init; }
    public string? Sort { get; init; } = "featured";
    public string? Cursor { get; init; }
    public int? Limit { get; init; } = 20;
}

/// <summary>Public catalogue read API: tenant-scoped filtering, stable keyset pages and batched media/seller lookups.</summary>
public sealed class CatalogReadService(
    CatalogDbContext catalog,
    PlatformDbContext platform,
    ITenantContext tenant,
    ISellerDirectory sellers,
    IObjectStorage storage,
    ITaggedCache cache,
    TimeProvider clock)
{
    private static readonly TimeSpan ReadCacheTtl = TimeSpan.FromSeconds(30);
    private sealed record CursorData(string Sort, long Primary, int Secondary, DateTime? CreatedAt, Guid Id);

    public async Task<ProductPageDto> ListAsync(ProductListRequest request, CancellationToken ct)
    {
        if (request.Limit is { } requested && requested is < 1 or > 100)
            throw DomainException.Validation("limit", "Limit must be between 1 and 100.");
        var sort = NormalizeSort(request.Sort ?? "featured");
        var limit = Math.Clamp(request.Limit ?? 20, 1, 100);
        var cursor = DecodeCursor(request.Cursor, sort);
        if (request.MinPrice is < 0 || request.MaxPrice is < 0)
            throw DomainException.Validation("price", "Price filters cannot be negative.");
        if (request.MinPrice is { } minPriceCheck && minPriceCheck > long.MaxValue / 100)
            throw DomainException.Validation("minPrice", "Minimum price is too large.");
        if (request.MaxPrice is { } maxPriceCheck && maxPriceCheck > long.MaxValue / 100)
            throw DomainException.Validation("maxPrice", "Maximum price is too large.");
        if (request.MinPrice is { } lowerCheck && request.MaxPrice is { } upperCheck && lowerCheck > upperCheck)
            throw DomainException.Validation("price", "minPrice must not exceed maxPrice.");
        var requestedBadges = (request.Badges ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
            .Select(x => x.ToLowerInvariant()).Distinct().ToArray();
        var validBadges = new HashSet<string>(["new", "deal", "verified"], StringComparer.Ordinal);
        var invalidBadge = requestedBadges.FirstOrDefault(x => !validBadges.Contains(x));
        if (invalidBadge is not null) throw DomainException.Validation("badges", $"Unsupported badge '{invalidBadge}'.");
        if (!string.IsNullOrWhiteSpace(request.Q) && request.Q.Trim().Length > 120)
            throw DomainException.Validation("q", "Search text must be at most 120 characters.");

        if (!catalog.Database.IsRelational())
            return await ListUncachedAsync(request, sort, limit, cursor, requestedBadges, ct);

        var key = $"catalog:list:{tenant.TenantId}:{request.Category}:{request.Metal}:{request.Occasion}:{request.Family}:{request.Style}:{request.Audience}:{request.Purity}:{request.Collection}:{request.Verified}:{request.InStock}:{request.MinPrice}:{request.MaxPrice}:{string.Join(',', requestedBadges)}:{request.Q}:{sort}:{request.Cursor}:{limit}";
        return (await cache.GetOrCreateAsync<ProductPageDto>(
            key,
            ReadCacheTtl,
            [CatalogCacheTags.ForTenant(tenant.TenantId)],
            async innerCt => await ListUncachedAsync(request, sort, limit, cursor, requestedBadges, innerCt),
            ct))!;
    }

    private async Task<ProductPageDto> ListUncachedAsync(
        ProductListRequest request,
        string sort,
        int limit,
        CursorData? cursor,
        string[] requestedBadges,
        CancellationToken ct)
    {
        var hiddenIds = await HiddenReservedOrSoldIdsAsync(ct);
        var query = catalog.Products.AsNoTracking()
            .Where(p => p.Status == "active" && p.DeletedAt == null && !hiddenIds.Contains(p.Id))
            .Include(p => p.Brand)
            .Include(p => p.Category)
            .Include(p => p.Stock)
            .Include(p => p.Images)
            .Include(p => p.Variants)
            .Include(p => p.WholesalePriceTiers)
            .Include(p => p.Specs)
            .AsSplitQuery()
            .AsQueryable();

        if (!string.IsNullOrWhiteSpace(request.Category))
        {
            var category = request.Category.Trim();
            query = Guid.TryParse(category, out var categoryId)
                ? query.Where(p => p.CategoryId == categoryId)
                : query.Where(p => p.Category!.Slug == category || p.Category.Name.ToLower() == category.ToLower());
        }
        if (!string.IsNullOrWhiteSpace(request.Metal)) query = query.Where(p => p.Metal == request.Metal);
        if (!string.IsNullOrWhiteSpace(request.Occasion)) query = query.Where(p => p.Occasions.Contains(request.Occasion));
        if (!string.IsNullOrWhiteSpace(request.Family)) query = query.Where(p => p.Family == request.Family);
        if (!string.IsNullOrWhiteSpace(request.Style)) query = query.Where(p => p.Style == request.Style);
        if (!string.IsNullOrWhiteSpace(request.Audience)) query = query.Where(p => p.Audience == request.Audience);
        if (!string.IsNullOrWhiteSpace(request.Purity)) query = query.Where(p => p.Purity == request.Purity);
        if (!string.IsNullOrWhiteSpace(request.Collection))
        {
            var slug = request.Collection.Trim();
            query = query.Where(p => catalog.CollectionProducts.Any(cp =>
                cp.ProductId == p.Id && cp.Collection != null && cp.Collection.Visible && cp.Collection.Slug == slug));
        }
        if (request.MinPrice is { } minPrice)
        {
            query = query.Where(p => p.PriceMinor >= minPrice * 100);
        }
        if (request.MaxPrice is { } maxPrice)
        {
            query = query.Where(p => p.PriceMinor <= maxPrice * 100);
        }
        if (request.InStock == true)
            query = query.Where(p => p.Stock != null && (!p.Stock.TrackInventory || p.Stock.OnHand - p.Stock.Reserved >= p.MinimumOrderQuantity));
        else if (request.InStock == false)
            query = query.Where(p => p.Stock == null || (p.Stock.TrackInventory && p.Stock.OnHand - p.Stock.Reserved < p.MinimumOrderQuantity));
        if (!string.IsNullOrWhiteSpace(request.Q))
        {
            var term = request.Q.Trim();
            var pattern = $"%{term}%";
            query = query.Where(p => EF.Functions.ILike(p.Name, pattern) ||
                                     EF.Functions.ILike(p.Sku, pattern) ||
                                     EF.Functions.ILike(p.SearchText, pattern) ||
                                     EF.Functions.ILike(p.Brand!.Name, pattern));
        }

        if (requestedBadges.Contains("new")) query = query.Where(p => p.CreatedAt >= clock.GetUtcNow().UtcDateTime.AddDays(-14));
        if (requestedBadges.Contains("deal")) query = query.Where(p => p.MrpMinor > p.PriceMinor);
        if (request.Verified == true || requestedBadges.Contains("verified"))
        {
            var verifiedIds = await sellers.GetVerifiedSellerIdsAsync(ct);
            query = query.Where(p => verifiedIds.Contains(p.SellerId));
        }

        List<Product> products;
        CursorData? next;
        if (sort is "featured" or "bestsellers")
        {
            var cutoff = DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime).AddDays(-30);
            var topSales = await catalog.ProductDailyStats.AsNoTracking()
                .Where(s => s.Day >= cutoff)
                .GroupBy(s => s.ProductId)
                .Select(g => new { ProductId = g.Key, Units = g.Sum(s => s.UnitsSold) })
                .ToDictionaryAsync(x => x.ProductId, x => x.Units, ct);

            var candidateRows = await query
                .OrderByDescending(p => p.CreatedAt)
                .ThenByDescending(p => p.Id)
                .Take(limit * 3)
                .ToListAsync(ct);

            var ranked = candidateRows
                .Select(p => new { Product = p, Units = topSales.GetValueOrDefault(p.Id, 0) })
                .OrderByDescending(x => x.Units)
                .ThenByDescending(x => x.Product.CreatedAt)
                .ThenByDescending(x => x.Product.Id)
                .ToList();

            products = ranked.Take(limit).Select(x => x.Product).ToList();
            next = ranked.Count > limit
                ? new CursorData(sort, ranked[limit - 1].Units, 0, ranked[limit - 1].Product.CreatedAt, ranked[limit - 1].Product.Id)
                : null;
        }
        else
        {
            if (cursor is not null)
                query = ApplyCursor(query, sort, cursor);
            query = sort switch
            {
                "newest" => query.OrderByDescending(p => p.CreatedAt).ThenByDescending(p => p.Id),
                "price-asc" => query.OrderBy(p => p.PriceMinor).ThenBy(p => p.Id),
                "price-desc" => query.OrderByDescending(p => p.PriceMinor).ThenByDescending(p => p.Id),
                "discount" => query.OrderByDescending(p => p.DiscountBps).ThenByDescending(p => p.Id),
                "rating" => query.OrderByDescending(p => p.RatingSum).ThenByDescending(p => p.ReviewCount).ThenByDescending(p => p.Id),
                _ => throw DomainException.Validation("sort", "Unsupported product sort."),
            };
            var rows = await query.Take(limit + 1).ToListAsync(ct);
            products = rows.Take(limit).ToList();
            next = rows.Count > limit ? MakeCursor(sort, rows[limit - 1]) : null;
        }

        var dto = await MapProductsAsync(products, ct);
        return new ProductPageDto(dto, next is null ? null : EncodeCursor(next));
    }

    public async Task<ProductDto> GetByIdAsync(Guid id, CancellationToken ct)
    {
        if (!catalog.Database.IsRelational())
        {
            var product = await ProductDetailsQuery().FirstOrDefaultAsync(p => p.Id == id, ct)
                ?? throw DomainException.NotFound("Product", id);
            return (await MapProductsAsync([product], ct))[0];
        }
        return (await cache.GetOrCreateAsync(
            $"catalog:id:{tenant.TenantId}:{id}",
            ReadCacheTtl,
            [CatalogCacheTags.ForTenant(tenant.TenantId)],
            async innerCt =>
            {
                var hiddenIds = await HiddenReservedOrSoldIdsAsync(innerCt);
                if (hiddenIds.Contains(id)) throw DomainException.NotFound("Product", id);
                var product = await ProductDetailsQuery().FirstOrDefaultAsync(p => p.Id == id, innerCt)
                    ?? throw DomainException.NotFound("Product", id);
                return (await MapProductsAsync([product], innerCt))[0];
            },
            ct))!;
    }

    public async Task<ProductDto> GetBySlugAsync(string slug, CancellationToken ct)
    {
        if (!catalog.Database.IsRelational())
        {
            var product = await ProductDetailsQuery().FirstOrDefaultAsync(p => p.Slug == slug, ct)
                ?? throw DomainException.NotFound("Product", slug);
            return (await MapProductsAsync([product], ct))[0];
        }
        return (await cache.GetOrCreateAsync(
            $"catalog:slug:{tenant.TenantId}:{slug}",
            ReadCacheTtl,
            [CatalogCacheTags.ForTenant(tenant.TenantId)],
            async innerCt =>
            {
                var hiddenIds = await HiddenReservedOrSoldIdsAsync(innerCt);
                var product = await ProductDetailsQuery().FirstOrDefaultAsync(p => p.Slug == slug && !hiddenIds.Contains(p.Id), innerCt)
                    ?? throw DomainException.NotFound("Product", slug);
                return (await MapProductsAsync([product], innerCt))[0];
            },
            ct))!;
    }

    private async Task<IReadOnlySet<Guid>> HiddenReservedOrSoldIdsAsync(CancellationToken ct)
    {
        if (!catalog.Database.IsRelational()) return HiddenProductStatusCache.EmptySet;
        if (HiddenProductStatusCache.TryGet(tenant.TenantId, out var cached))
            return cached;
        await ErpSchemaBootstrap.EnsureAsync(catalog, ct);
        var set = new HashSet<Guid>();
        var conn = catalog.Database.GetDbConnection();
        var close = conn.State != System.Data.ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = "SELECT id FROM catalog.products WHERE tenant_id = @t AND COALESCE(stock_status, 'available') <> 'available'";
            ErpSql.AddParam(cmd, "t", tenant.TenantId);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct)) set.Add(r.GetGuid(0));
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        HiddenProductStatusCache.Set(tenant.TenantId, set);
        return set;
    }

    public async Task<IReadOnlyList<CategoryDto>> CategoriesAsync(CancellationToken ct)
    {
        if (!catalog.Database.IsRelational())
            return await ReadCategoriesUncachedAsync(ct);

        return (await cache.GetOrCreateAsync<IReadOnlyList<CategoryDto>>(
            $"catalog:categories:{tenant.TenantId}",
            ReadCacheTtl,
            [CatalogCacheTags.ForTenant(tenant.TenantId)],
            async innerCt => await ReadCategoriesUncachedAsync(innerCt),
            ct))!;
    }

    private async Task<IReadOnlyList<CategoryDto>> ReadCategoriesUncachedAsync(CancellationToken ct)
    {
        var categories = await catalog.Categories.AsNoTracking().Where(c => c.IsVisible)
            .OrderBy(c => c.DisplayOrder).ThenBy(c => c.Name)
            .Select(c => new { c.Id, c.Name, c.Slug, c.IconEmoji, c.DisplayOrder })
            .ToListAsync(ct);
        var leadImages = await catalog.Products.AsNoTracking()
            .Where(p => p.Status == "active" && p.DeletedAt == null)
            .SelectMany(p => p.Images.OrderBy(i => i.Position).Take(1)
                .Select(i => new { p.CategoryId, i.MediaId }))
            .ToListAsync(ct);
        var imageIds = leadImages.Select(x => x.MediaId).Distinct().ToArray();
        var urls = await GetMediaUrlsAsync(imageIds, ct);
        return categories.Select(c =>
        {
            var mediaId = leadImages.FirstOrDefault(x => x.CategoryId == c.Id)?.MediaId;
            return new CategoryDto(c.Id, c.Name, c.Slug, c.IconEmoji, c.DisplayOrder,
                mediaId is { } id && urls.TryGetValue(id, out var url) ? url : null);
        }).ToArray();
    }

    public async Task<IReadOnlyList<CollectionDto>> CollectionsAsync(CancellationToken ct)
    {
        if (!catalog.Database.IsRelational())
            return await ReadCollectionsUncachedAsync(ct);

        return (await cache.GetOrCreateAsync<IReadOnlyList<CollectionDto>>(
            $"catalog:collections:{tenant.TenantId}",
            ReadCacheTtl,
            [CatalogCacheTags.ForTenant(tenant.TenantId)],
            async innerCt => await ReadCollectionsUncachedAsync(innerCt),
            ct))!;
    }

    private async Task<IReadOnlyList<CollectionDto>> ReadCollectionsUncachedAsync(CancellationToken ct)
    {
        var collections = await catalog.Collections.AsNoTracking().Where(c => c.Visible)
            .OrderBy(c => c.Position).ThenBy(c => c.Name)
            .Select(c => new { c.Id, c.Name, c.Slug, c.Route, c.Position, c.ImageMediaId })
            .ToListAsync(ct);
        var urls = await GetMediaUrlsAsync(collections.Where(c => c.ImageMediaId.HasValue)
            .Select(c => c.ImageMediaId!.Value).Distinct().ToArray(), ct);
        return collections.Select(c => new CollectionDto(c.Id, c.Name, c.Slug, c.Route, c.Position,
            c.ImageMediaId is { } id && urls.TryGetValue(id, out var url) ? url : null)).ToArray();
    }

    public async Task<IReadOnlyList<ProductDto>> TrendingAsync(int limit, CancellationToken ct)
    {
        var cutoff = DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime).AddDays(-30);
        var ids = await catalog.ProductDailyStats.AsNoTracking().Where(s => s.Day >= cutoff)
            .GroupBy(s => s.ProductId).Select(g => new { Id = g.Key, Units = g.Sum(s => s.UnitsSold) })
            .OrderByDescending(x => x.Units).ThenBy(x => x.Id).Take(Math.Clamp(limit, 1, 60))
            .Select(x => x.Id).ToListAsync(ct);
        if (ids.Count == 0) return [];
        var products = await ProductDetailsQuery().Where(p => ids.Contains(p.Id)).ToListAsync(ct);
        var byId = products.ToDictionary(p => p.Id);
        return await MapProductsAsync(ids.Where(byId.ContainsKey).Select(id => byId[id]).ToList(), ct);
    }

    public async Task<IReadOnlyList<object>> GoldRatesAsync(CancellationToken ct)
    {
        if (!catalog.Database.IsRelational())
            return await ReadGoldRatesUncachedAsync(ct);

        return (await cache.GetOrCreateAsync<IReadOnlyList<object>>(
            $"catalog:goldrates:{tenant.TenantId}",
            ReadCacheTtl,
            [CatalogCacheTags.ForTenant(tenant.TenantId), CatalogCacheTags.MastersForTenant(tenant.TenantId)],
            async innerCt => await ReadGoldRatesUncachedAsync(innerCt),
            ct))!;
    }

    private async Task<IReadOnlyList<object>> ReadGoldRatesUncachedAsync(CancellationToken ct)
    {
        var allRates = await catalog.GoldRates.AsNoTracking().ToListAsync(ct);
        var rates = allRates
            .GroupBy(r => new { r.Metal, r.Karat })
            .Select(g => g.OrderByDescending(r => r.EffectiveAt).First())
            .OrderBy(r => r.Metal).ThenBy(r => r.Karat)
            .Select(r => new { r.Metal, r.Karat, RatePerGram = WholeRupees(r.RatePerGramMinor), r.EffectiveAt })
            .ToList();
        return rates.Cast<object>().ToArray();
    }

    private IQueryable<Product> ProductDetailsQuery() => catalog.Products.AsNoTracking()
        .Where(p => p.Status == "active" && p.DeletedAt == null)
        .Include(p => p.Brand).Include(p => p.Category).Include(p => p.Stock)
        .Include(p => p.Images).Include(p => p.Variants)
        .Include(p => p.WholesalePriceTiers).Include(p => p.Specs).AsSplitQuery();

    private async Task<IReadOnlyList<ProductDto>> MapProductsAsync(IReadOnlyList<Product> products, CancellationToken ct)
    {
        if (products.Count == 0) return [];
        var mediaIds = products.SelectMany(p => p.Images).Select(i => i.MediaId).Distinct().ToArray();
        var mediaUrls = await GetMediaUrlsAsync(mediaIds, ct);
        var sellerRows = await sellers.GetSellersByIdsAsync(products.Select(p => p.SellerId).Distinct().ToArray(), ct);
        var verified = sellerRows.Where(s => s.IsVerified && s.Status == "active").Select(s => s.Id).ToHashSet();
        var productIds = products.Select(p => p.Id).ToArray();
        var collectionLinks = await catalog.CollectionProducts.AsNoTracking()
            .Where(cp => productIds.Contains(cp.ProductId))
            .Select(cp => new { cp.ProductId, cp.CollectionId })
            .ToListAsync(ct);
        var collectionsByProduct = collectionLinks.GroupBy(x => x.ProductId)
            .ToDictionary(g => g.Key, g => (IReadOnlyList<string>)g.Select(x => x.CollectionId.ToString()).ToArray());
        var now = clock.GetUtcNow().UtcDateTime;

        // Read ERP jewellery details (weights, stones, live pricing flag) + latest bullion rates
        // so storefront cards automatically show stones/weights/design & live today-rate pricing.
        var erpExtras = new Dictionary<Guid, (int? grossMg, int? netMg, int stoneCount, int? stoneWtMg, long stoneValMinor, string stoneLines, double waPct, string mcKind, long mcVal, string designName, string itemName, string huid, bool dynamicPricing)>();
        // Newest-first snapshot of every published rate: the book keeps the
        // first row per key and falls back metal-wide (and to the gold a
        // diamond piece is set in) exactly the way checkout resolves it, so the
        // card and the cart can never disagree about a price.
        var liveRates = LiveRateBook.From(
            await catalog.GoldRates.AsNoTracking()
                .OrderByDescending(r => r.EffectiveAt)
                .ToListAsync(ct));

        if (catalog.Database.IsRelational())
        {
            var conn = catalog.Database.GetDbConnection();
            var shouldClose = conn.State != System.Data.ConnectionState.Open;
            if (shouldClose) await conn.OpenAsync(ct);
            try
            {
                await using var cmd = conn.CreateCommand();
                cmd.CommandText = """
                    SELECT id, gross_weight_mg, net_weight_mg, COALESCE(stone_count,0), stone_weight_mg,
                           COALESCE(stone_value_minor,0), COALESCE(stone_lines::text,'[]'),
                           COALESCE(wastage_percent,0), COALESCE(making_charge_kind,'per_gram'),
                           COALESCE(making_charge_value,0), COALESCE(design_name,''),
                           COALESCE(item_name,''), COALESCE(huid,''), COALESCE(dynamic_live_pricing,true)
                    FROM catalog.products
                    WHERE id = ANY(@ids)
                    """;
                var pParam = cmd.CreateParameter();
                pParam.ParameterName = "ids";
                pParam.Value = productIds;
                cmd.Parameters.Add(pParam);
                await using var r = await cmd.ExecuteReaderAsync(ct);
                while (await r.ReadAsync(ct))
                {
                    erpExtras[r.GetGuid(0)] = (
                        r.IsDBNull(1) ? null : r.GetInt32(1),
                        r.IsDBNull(2) ? null : r.GetInt32(2),
                        r.IsDBNull(3) ? 0 : r.GetInt32(3),
                        r.IsDBNull(4) ? null : r.GetInt32(4),
                        r.IsDBNull(5) ? 0 : r.GetInt64(5),
                        r.IsDBNull(6) ? "[]" : r.GetString(6),
                        r.IsDBNull(7) ? 0 : r.GetDouble(7),
                        r.IsDBNull(8) ? "per_gram" : r.GetString(8),
                        r.IsDBNull(9) ? 0 : r.GetInt64(9),
                        r.IsDBNull(10) ? "" : r.GetString(10),
                        r.IsDBNull(11) ? "" : r.GetString(11),
                        r.IsDBNull(12) ? "" : r.GetString(12),
                        !r.IsDBNull(13) && r.GetBoolean(13)
                    );
                }
            }
            finally
            {
                if (shouldClose) await conn.CloseAsync();
            }
        }

        return products.Select(p =>
        {
            var stock = p.Stock;
            var inStock = stock is not null && (!stock.TrackInventory || stock.Available >= p.MinimumOrderQuantity);
            var available = stock is null
                ? 0
                : (stock.TrackInventory ? stock.Available : Math.Max(p.MinimumOrderQuantity, 999));
            var badges = new List<string>();
            if (p.CreatedAt >= now.AddDays(-14)) badges.Add("new");
            if (p.MrpMinor > p.PriceMinor) badges.Add("deal");
            if (verified.Contains(p.SellerId)) badges.Add("verified");

            var specsDict = p.Specs.OrderBy(s => s.Position).ToDictionary(s => s.FieldKey, s => s.FieldValue, StringComparer.OrdinalIgnoreCase);
            var priceMinor = p.PriceMinor;
            var mrpMinor = p.MrpMinor;

            if (erpExtras.TryGetValue(p.Id, out var ext))
            {
                var grossG = (ext.grossMg ?? p.GrossWeightMg ?? 0) / 1000.0;
                var netG = (ext.netMg ?? p.NetWeightMg ?? 0) / 1000.0;
                var stoneWtG = (ext.stoneWtMg ?? 0) / 1000.0;

                if (netG > 0 && !specsDict.ContainsKey("Net Weight"))
                    specsDict["Net Weight"] = $"{netG:F3} g";
                if (grossG > 0 && !specsDict.ContainsKey("Gross Weight"))
                    specsDict["Gross Weight"] = $"{grossG:F3} g";
                if (!string.IsNullOrWhiteSpace(ext.designName) && !specsDict.ContainsKey("Design"))
                    specsDict["Design"] = ext.designName;
                if (!string.IsNullOrWhiteSpace(ext.huid) && !specsDict.ContainsKey("HUID"))
                    specsDict["HUID"] = ext.huid;
                if (ext.waPct > 0 && !specsDict.ContainsKey("Wastage %"))
                    specsDict["Wastage %"] = $"{ext.waPct:F1}%";
                if (ext.mcVal > 0 && !specsDict.ContainsKey("Making Charge"))
                {
                    specsDict["Making Charge"] = ext.mcKind == "percent"
                        ? $"{ext.mcVal / 100.0:F1}%"
                        : (ext.mcKind == "flat" ? $"₹{ext.mcVal / 100.0:F0}" : $"₹{ext.mcVal / 100.0:F0}/g");
                }

                // Summarize stones cleanly from stone_lines or aggregate stone count/weight
                if (!specsDict.ContainsKey("Stone Details"))
                {
                    var stoneParts = new List<string>();
                    try
                    {
                        using var sdoc = JsonDocument.Parse(string.IsNullOrWhiteSpace(ext.stoneLines) ? "[]" : ext.stoneLines);
                        if (sdoc.RootElement.ValueKind == JsonValueKind.Array)
                        {
                            foreach (var sl in sdoc.RootElement.EnumerateArray())
                            {
                                var sName = sl.TryGetProperty("name", out var np) ? np.GetString() ?? "" : "";
                                var sCnt = sl.TryGetProperty("count", out var cp) && cp.TryGetInt32(out var ci) ? ci : 0;
                                var sWt = sl.TryGetProperty("weightGrams", out var wp) && wp.TryGetDouble(out var wd) ? wd : 0;
                                if (!string.IsNullOrWhiteSpace(sName) || sCnt > 0 || sWt > 0)
                                {
                                    var label = string.IsNullOrWhiteSpace(sName) ? "Stone" : sName.Trim();
                                    if (sCnt > 0 && sWt > 0) label += $" ({sCnt} pcs · {sWt:F2}g)";
                                    else if (sCnt > 0) label += $" ({sCnt} pcs)";
                                    else if (sWt > 0) label += $" ({sWt:F2}g)";
                                    stoneParts.Add(label);
                                }
                            }
                        }
                    }
                    catch { /* ignore malformed stone JSON */ }

                    if (stoneParts.Count > 0)
                        specsDict["Stone Details"] = string.Join(", ", stoneParts);
                    else if (ext.stoneCount > 0 || stoneWtG > 0)
                        specsDict["Stone Details"] = ext.stoneCount > 0 && stoneWtG > 0
                            ? $"{ext.stoneCount} stones · {stoneWtG:F2} g"
                            : (ext.stoneCount > 0 ? $"{ext.stoneCount} stones" : $"Stone {stoneWtG:F2} g");
                }

                if (ext.dynamicPricing && netG > 0)
                {
                    var rate = WeightBasedPricing.RatePerGramMinor(
                        liveRates, p.Metal, p.Purity) ?? 0;
                    var computed = WeightBasedPricing.PriceMinor(
                        netG, ext.waPct, rate, ext.mcKind, ext.mcVal, ext.stoneValMinor);
                    if (computed is long computedMinor && computedMinor > 0)
                    {
                        mrpMinor = computedMinor;
                        priceMinor = WeightBasedPricing.RoundToRupees(
                            WeightBasedPricing.ApplyDiscount(computedMinor, p.DiscountBps));
                    }
                }
            }

            return new ProductDto(
                p.Id, p.Name, p.Brand?.Name ?? "", p.Category?.Name ?? "", p.Sku,
                WholeRupees(priceMinor), WholeRupees(mrpMinor),
                p.ReviewCount == 0 ? 0 : (double)p.RatingSum / p.ReviewCount,
                p.ReviewCount,
                p.Images.OrderBy(i => i.Position)
                    .Where(i => mediaUrls.ContainsKey(i.MediaId))
                    .Select(i => mediaUrls[i.MediaId]).ToArray(),
                p.Variants.Where(v => v.Kind == "size").OrderBy(v => v.Position)
                    .Select(v => new ProductVariantDto(v.Kind, v.Name, v.SwatchHex)).ToArray(),
                p.Variants.Where(v => v.Kind == "shade").OrderBy(v => v.Position)
                    .Select(v => new ProductVariantDto(v.Kind, v.Name, v.SwatchHex)).ToArray(),
                p.WholesalePriceTiers.OrderBy(t => t.MinimumQuantity)
                    .Select(t => new WholesaleTierDto(t.MinimumQuantity, WholeRupees(t.UnitPriceMinor))).ToArray(),
                specsDict,
                p.Description, p.MinimumOrderQuantity, p.DeliveryDays,
                p.SellerId.ToString(), available, inStock, (int)WholeRupees(p.PriceUsdMinor),
                p.Family, p.Style, p.Metal, p.Purity, p.Audience,
                p.Occasions, p.Highlights, badges,
                mrpMinor <= priceMinor || mrpMinor == 0 ? 0 : (int)Math.Round((double)(mrpMinor - priceMinor) * 100 / mrpMinor, MidpointRounding.AwayFromZero),
                p.Slug, p.SeoTitle,
                collectionsByProduct.TryGetValue(p.Id, out var productCollections) ? productCollections : [],
                verified.Contains(p.SellerId), p.Status == "active", p.Xmin, p.CreatedAt);
        }).ToArray();
    }

    private async Task<Dictionary<Guid, string>> GetMediaUrlsAsync(IReadOnlyCollection<Guid> ids, CancellationToken ct)
    {
        if (ids.Count == 0) return [];
        var rows = await platform.MediaAssets.AsNoTracking()
            .Where(m => m.TenantId == tenant.TenantId && ids.Contains(m.Id) && !m.IsPrivate && m.Status == "ready")
            .Select(m => new { m.Id, m.StorageKey, m.Variants })
            .ToListAsync(ct);
        var result = new Dictionary<Guid, string>(rows.Count);
        foreach (var row in rows)
        {
            try
            {
                using var json = JsonDocument.Parse(row.Variants);
                if (json.RootElement.TryGetProperty("medium", out var medium) && medium.ValueKind == JsonValueKind.String)
                    result[row.Id] = medium.GetString()!;
                else
                    result[row.Id] = storage.GetPublicUrl(row.StorageKey);
            }
            catch (JsonException)
            {
                result[row.Id] = storage.GetPublicUrl(row.StorageKey);
            }
        }
        var missingIds = ids.Where(id => !result.ContainsKey(id)).ToArray();
        if (missingIds.Length > 0 && catalog.Database.IsRelational())
        {
            var conn = catalog.Database.GetDbConnection();
            var shouldClose = conn.State != System.Data.ConnectionState.Open;
            if (shouldClose) await conn.OpenAsync(ct);
            try
            {
                await using var cmd = conn.CreateCommand();
                cmd.CommandText = "SELECT id FROM catalog.binary_media WHERE id = ANY(@ids)";
                var p = cmd.CreateParameter();
                p.ParameterName = "ids";
                p.Value = missingIds;
                cmd.Parameters.Add(p);
                await using var r = await cmd.ExecuteReaderAsync(ct);
                while (await r.ReadAsync(ct))
                {
                    var bid = r.GetGuid(0);
                    result[bid] = $"/api/images/{bid}";
                }
            }
            finally
            {
                if (shouldClose) await conn.CloseAsync();
            }
        }
        return result;
    }

    private static IQueryable<Product> ApplyCursor(IQueryable<Product> query, string sort, CursorData cursor) => sort switch
    {
        "newest" => query.Where(p => p.CreatedAt < cursor.CreatedAt || (p.CreatedAt == cursor.CreatedAt && p.Id.CompareTo(cursor.Id) < 0)),
        "price-asc" => query.Where(p => p.PriceMinor > cursor.Primary || (p.PriceMinor == cursor.Primary && p.Id.CompareTo(cursor.Id) > 0)),
        "price-desc" => query.Where(p => p.PriceMinor < cursor.Primary || (p.PriceMinor == cursor.Primary && p.Id.CompareTo(cursor.Id) < 0)),
        "discount" => query.Where(p => p.DiscountBps < cursor.Primary || (p.DiscountBps == cursor.Primary && p.Id.CompareTo(cursor.Id) < 0)),
        "rating" => query.Where(p => p.RatingSum < cursor.Primary ||
            (p.RatingSum == cursor.Primary && p.ReviewCount < cursor.Secondary) ||
            (p.RatingSum == cursor.Primary && p.ReviewCount == cursor.Secondary && p.Id.CompareTo(cursor.Id) < 0)),
        _ => throw DomainException.Validation("cursor", "This cursor cannot be used with the selected sort."),
    };

    private static CursorData MakeCursor(string sort, Product product) => sort switch
    {
        "newest" => new(sort, 0, 0, product.CreatedAt, product.Id),
        "price-asc" or "price-desc" => new(sort, product.PriceMinor, 0, null, product.Id),
        "discount" => new(sort, product.DiscountBps, 0, null, product.Id),
        "rating" => new(sort, product.RatingSum, product.ReviewCount, null, product.Id),
        _ => throw new InvalidOperationException("Ranked sorts create their cursor from the sales projection."),
    };

    private static string NormalizeSort(string? sort)
    {
        var value = string.IsNullOrWhiteSpace(sort) ? "featured" : sort.Trim().ToLowerInvariant();
        return value is "featured" or "newest" or "price-asc" or "price-desc" or "discount" or "rating" or "bestsellers"
            ? value
            : throw DomainException.Validation("sort", "Sort must be featured, newest, price-asc, price-desc, discount, rating, or bestsellers.");
    }

    private static CursorData? DecodeCursor(string? token, string sort)
    {
        if (string.IsNullOrWhiteSpace(token)) return null;
        try
        {
            var base64 = token.Replace('-', '+').Replace('_', '/');
            base64 = base64.PadRight(base64.Length + ((4 - base64.Length % 4) % 4), '=');
            var cursor = JsonSerializer.Deserialize<CursorData>(Convert.FromBase64String(base64));
            if (cursor is null || cursor.Sort != sort || cursor.Id == Guid.Empty ||
                ((sort is "newest" or "featured" or "bestsellers") && cursor.CreatedAt is null))
                throw new FormatException();
            return cursor;
        }
        catch (Exception ex) when (ex is FormatException or JsonException)
        {
            throw DomainException.Validation("cursor", "Cursor is invalid or does not match the selected sort.");
        }
    }

    private static string EncodeCursor(CursorData cursor)
    {
        var token = Convert.ToBase64String(JsonSerializer.SerializeToUtf8Bytes(cursor));
        return token.TrimEnd('=').Replace('+', '-').Replace('/', '_');
    }

    private static long WholeRupees(long minor) => checked((long)Math.Round(minor / 100m, MidpointRounding.AwayFromZero));
}

public static class CatalogEndpoints
{
    public static IEndpointRouteBuilder MapCatalogEndpoints(this IEndpointRouteBuilder endpoints)
    {
        var api = endpoints.MapGroup("/api/v1");
        api.MapGet("/products", ([AsParameters] ProductListRequest request, CatalogReadService service, CancellationToken ct) =>
            service.ListAsync(request, ct));
        api.MapGet("/products/{id:guid}", (Guid id, CatalogReadService service, CancellationToken ct) =>
            service.GetByIdAsync(id, ct));
        api.MapGet("/products/by-slug/{slug}", (string slug, CatalogReadService service, CancellationToken ct) =>
            service.GetBySlugAsync(slug, ct));
        api.MapGet("/products/{id:guid}/related", async (Guid id, CatalogDbContext db, CatalogReadService service, CancellationToken ct) =>
        {
            var category = await db.Products.AsNoTracking().Where(p => p.Id == id && p.Status == "active" && p.DeletedAt == null)
                .Select(p => p.Category!.Slug).FirstOrDefaultAsync(ct)
                ?? throw DomainException.NotFound("Product", id);
            var page = await service.ListAsync(new ProductListRequest { Category = category, Sort = "featured", Limit = 12 }, ct);
            return page.Products.Where(p => p.Id != id).Take(8).ToArray();
        });
        api.MapGet("/categories", (CatalogReadService service, CancellationToken ct) => service.CategoriesAsync(ct));
        api.MapGet("/collections", (CatalogReadService service, CancellationToken ct) => service.CollectionsAsync(ct));
        api.MapGet("/trending", (int? limit, CatalogReadService service, CancellationToken ct) =>
            service.TrendingAsync(limit ?? 20, ct));
        api.MapGet("/meta/gold-rates", (CatalogReadService service, CancellationToken ct) => service.GoldRatesAsync(ct));
        api.MapGet("/search", SearchAsync);
        api.MapGet("/search/suggest", SearchAsync);

        var owner = endpoints.MapGroup("/api/v1/owner").RequireAuthorization();
        owner.MapGet("/products", (int? limit, string? cursor, CatalogOwnerService service, CancellationToken ct) =>
            service.ListAsync(limit ?? 50, cursor, ct));
        owner.MapGet("/products/{id:guid}", (Guid id, CatalogOwnerService service, CancellationToken ct) =>
            service.GetByIdForOwnerAsync(id, ct));
        owner.MapPost("/products", (OwnerProductUpsertRequest request, CatalogOwnerService service, CancellationToken ct) =>
            service.CreateAsync(request, ct));
        owner.MapPost("/products/bulk-publish", (BulkProductPublicationRequest request, CatalogOwnerService service, CancellationToken ct) =>
            service.BulkSetPublicationAsync(request, ct));
        owner.MapPut("/products/{id:guid}", (Guid id, OwnerProductUpsertRequest request, CatalogOwnerService service, CancellationToken ct) =>
            service.UpdateAsync(id, request, ct));
        owner.MapPatch("/products/{id:guid}/publication", (
            Guid id, OwnerProductPublicationRequest request, CatalogOwnerService service, CancellationToken ct) =>
            service.SetPublicationAsync(id, request, ct));
        owner.MapDelete("/products/{id:guid}", async (Guid id, CatalogOwnerService service, CancellationToken ct) =>
        {
            await service.ArchiveAsync(id, ct);
            return Results.NoContent();
        }).RequireAuthorization(AuthPolicies.Admin);
        owner.MapPatch("/products/{id:guid}/stock", async (Guid id, StockDeltaRequest request, CatalogOwnerService service, CancellationToken ct) =>
        {
            await service.AdjustStockAsync(new StockAdjustmentRequest(id, request.Delta, request.Reason), ct);
            return Results.Ok(new { status = "adjusted" });
        });
        owner.MapPost("/inventory/adjust", async (StockAdjustmentRequest request, CatalogOwnerService service, CancellationToken ct) =>
        {
            await service.AdjustStockAsync(request, ct);
            return Results.Ok(new { status = "adjusted" });
        });
        return endpoints;
    }

    private static async Task<IResult> SearchAsync(
        string? q, CatalogReadService service, CatalogDbContext db, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(q))
            return Results.Ok(new SearchResponseDto([], [], []));
        var term = q.Trim();
        if (term.Length > 120) throw DomainException.Validation("q", "Search text must be at most 120 characters.");
        var products = await service.ListAsync(new ProductListRequest { Q = term, Sort = "featured", Limit = 8 }, ct);
        var pattern = $"%{term}%";
        var categories = await db.Categories.AsNoTracking().Where(c => c.IsVisible && EF.Functions.ILike(c.Name, pattern))
            .OrderBy(c => c.DisplayOrder).Take(6)
            .Select(c => new CategoryDto(c.Id, c.Name, c.Slug, c.IconEmoji, c.DisplayOrder, null)).ToListAsync(ct);
        var suggestions = products.Products.Select(p => p.Name).Distinct(StringComparer.OrdinalIgnoreCase).Take(6).ToArray();
        return Results.Ok(new SearchResponseDto(products.Products, categories, suggestions));
    }
}
