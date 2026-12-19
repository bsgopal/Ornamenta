using System.Data;
using System.Data.Common;
using System.Text.Json;
using System.Text.RegularExpressions;
using BuildingBlocks.Audit;
using BuildingBlocks.Caching;
using BuildingBlocks.Errors;
using BuildingBlocks.Realtime;
using BuildingBlocks.Security;
using Catalog.Data;
using Catalog.Data.Entities;
using Catalog.Pricing;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace Catalog.Endpoints;

public sealed record BrandMasterDto(Guid Id, string Name, string Slug, string ShortCode);

public sealed record UpsertBrandRequest(
    Guid? Id,
    string Name,
    string? Slug = null,
    string? ShortCode = null);

public sealed record CategoryMasterDto(
    Guid Id,
    string Name,
    string Slug,
    string? IconEmoji,
    int DisplayOrder,
    bool IsVisible,
    string ShortCode,
    string ItemId,
    string ItemName,
    string MetalName,
    string PurityKarat,
    string HsnCode);

public sealed record UpsertCategoryRequest(
    Guid? Id,
    string Name,
    string? IconEmoji = null,
    int? DisplayOrder = null,
    bool? IsVisible = null,
    string? ShortCode = null,
    string? ItemId = null,
    string? ItemName = null,
    string? MetalName = null,
    string? PurityKarat = null,
    string? HsnCode = null);

public sealed record MasterEntryDto(
    string Id,
    string Kind,
    string Code,
    string Name,
    JsonElement Payload,
    bool IsActive,
    DateTime UpdatedAt);

public sealed record UpsertMasterEntryRequest(
    string? Id,
    string? Code,
    string Name,
    JsonElement? Payload = null,
    bool? IsActive = null);

public sealed record UpsertGoldRateRequest(
    string Metal,
    string Karat,
    double RatePerGram,
    string? Source = null);

public sealed record MastersBundleDto(
    IReadOnlyList<BrandMasterDto> Brands,
    IReadOnlyList<CategoryMasterDto> Categories,
    IReadOnlyList<MasterEntryDto> Metals,
    IReadOnlyList<MasterEntryDto> Purities,
    IReadOnlyList<MasterEntryDto> Items,
    IReadOnlyList<MasterEntryDto> Designs,
    IReadOnlyList<MasterEntryDto> Stones,
    IReadOnlyList<MasterEntryDto> Shades,
    IReadOnlyList<MasterEntryDto> Sizes,
    IReadOnlyList<MasterEntryDto> Locations,
    IReadOnlyList<MasterEntryDto> HsnCodes);

/// <summary>Owner console CMS state, stored as one JSON document per tenant.</summary>
public sealed record CmsStateDto(string Payload);

public sealed record SaveCmsStateRequest(JsonElement? Payload);

/// <summary>
/// PostgreSQL-backed jewellery Master Data Hub endpoints:
/// Purity -> Floor -> HSN -> Metal (no Symbol / no fixed rate) -> Item -> Design -> Brand -> Stones -> Shades -> Sizes,
/// plus Daily Metal+Purity Bullion Rates.
/// </summary>
public static class MasterDataEndpoints
{
    private static readonly HashSet<string> AllowedKinds = new(StringComparer.OrdinalIgnoreCase)
    {
        "metal", "purity", "item", "design", "stone", "shade", "size", "location", "hsn"
    };

    internal static string TableForKind(string kind) => kind switch
    {
        "metal" => "metal_masters",
        "purity" => "purity_masters",
        "item" => "item_masters",
        "design" => "design_masters",
        "stone" => "stone_masters",
        "shade" => "shade_masters",
        "size" => "size_masters",
        "location" => "location_masters",
        "hsn" => "hsn_masters",
        _ => throw new ArgumentOutOfRangeException(nameof(kind), kind, "Unsupported master kind.")
    };

    // ─── What a shopper may read back from the shared CMS row ─────────────────
    // Storefront state is shared: navigation, home order, hero slides,
    // collections, coupons and metal rates all belong to the shop, and a
    // shopper needs them to render the storefront and to apply a coupon at
    // checkout. Everything personal is narrowed to the caller, and the
    // owner-only books are dropped outright.

    private static async Task<string> CmsForShopperAsync(
        CatalogDbContext db,
        Guid userId,
        string raw,
        CancellationToken ct)
    {
        using var doc = JsonDocument.Parse(raw);
        if (doc.RootElement.ValueKind != JsonValueKind.Object) return raw;

        var appId = await ResolveAppCustomerIdAsync(db, userId, ct);

        var shared = new HashSet<string>(StringComparer.Ordinal)
        {
            "v",
            "navHeaderKeys",
            "navDrawerKeys",
            "navPatches",
            "customNavMenus",
            "homeOrder",
            "homeHidden",
            "homeSectionContents",
            "homeTokens",
            "heroSlides",
            "collections",
            "coupons",
            "goldRate",
            "silverRate",
            "platinumRate",
            "ratesUpdatedAt",
        };

        var result = new Dictionary<string, object?>(StringComparer.Ordinal);
        foreach (var prop in doc.RootElement.EnumerateObject())
        {
            if (shared.Contains(prop.Name))
            {
                result[prop.Name] = prop.Value.Clone();
                continue;
            }

            // Owner-only books never leave this endpoint for a shopper.
            if (prop.Name is "customers" or "loyalty" or "staff"
                or "kaarigars" or "kaarigarOrders")
                continue;

            if (prop.Value.ValueKind != JsonValueKind.Array)
                continue;

            var kept = new List<JsonElement>();
            foreach (var item in prop.Value.EnumerateArray())
            {
                if (BelongsToCaller(item, prop.Name, appId)) kept.Add(item.Clone());
            }
            if (kept.Count > 0) result[prop.Name] = kept;
        }

        return JsonSerializer.Serialize(result);
    }

    /// <summary>
    /// Matches an order / notification / viewing against the signed-in shopper.
    /// The app addresses customers as `u-&lt;10 phone digits&gt;`, derived from
    /// `identity.users.phone`; the JWT only carries the backend GUID, so the
    /// two never match without this lookup.
    /// </summary>
    private static bool BelongsToCaller(JsonElement item, string key, string appId)
    {
        if (item.ValueKind != JsonValueKind.Object || appId.Length == 0) return false;

        if (key == "notifications")
        {
            var audience = item.TryGetProperty("audienceId", out var a) ? a.ToString() : "";
            return audience == "*" || audience == appId;
        }

        var owner = item.TryGetProperty("customerId", out var c) ? c.ToString() : "";
        return owner == appId;
    }

    private static async Task<string> ResolveAppCustomerIdAsync(
        CatalogDbContext db,
        Guid userId,
        CancellationToken ct)
    {
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = "SELECT phone FROM identity.users WHERE id = @id LIMIT 1";
            ErpSql.AddParam(cmd, "id", userId);
            var phone = await cmd.ExecuteScalarAsync(ct) as string;
            if (string.IsNullOrWhiteSpace(phone)) return "";
            var digits = new string(phone.Where(char.IsDigit).ToArray());
            return digits.Length < 10 ? "" : "u-" + digits[^10..];
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    public static IEndpointRouteBuilder MapMasterDataEndpoints(this IEndpointRouteBuilder endpoints)
    {
        var api = endpoints.MapGroup("/api/v1");

        api.MapGet("/brands", async (CatalogDbContext db, ITenantContext tenant, CancellationToken ct) =>
        {
            var rows = await ReadBrandsAsync(db, tenant.TenantId, ct);
            return Results.Ok(rows);
        });

        api.MapGet("/masters", async (CatalogDbContext db, ITenantContext tenant, ITaggedCache cache, CancellationToken ct) =>
        {
            static MastersBundleDto BuildBundle(
                List<BrandMasterDto> brands,
                List<CategoryMasterDto> categories,
                List<MasterEntryDto> entries) => new(
                    brands,
                    categories,
                    entries.Where(e => e.Kind == "metal").ToArray(),
                    entries.Where(e => e.Kind == "purity").ToArray(),
                    entries.Where(e => e.Kind == "item").ToArray(),
                    entries.Where(e => e.Kind == "design").ToArray(),
                    entries.Where(e => e.Kind == "stone").ToArray(),
                    entries.Where(e => e.Kind == "shade").ToArray(),
                    entries.Where(e => e.Kind == "size").ToArray(),
                    entries.Where(e => e.Kind == "location").ToArray(),
                    entries.Where(e => e.Kind == "hsn").ToArray());

            if (!db.Database.IsRelational())
            {
                var brands = await ReadBrandsAsync(db, tenant.TenantId, ct);
                var categories = await ReadCategoriesAsync(db, tenant.TenantId, ct);
                var entries = await ReadMasterEntriesAsync(db, tenant.TenantId, ct);
                return Results.Ok(BuildBundle(brands, categories, entries));
            }

            var bundle = await cache.GetOrCreateAsync(
                $"masters:bundle:{tenant.TenantId}",
                TimeSpan.FromSeconds(60),
                [CatalogCacheTags.MastersForTenant(tenant.TenantId)],
                async innerCt =>
                {
                    await ErpSchemaBootstrap.EnsureAsync(db, innerCt);
                    var brands = await ReadBrandsAsync(db, tenant.TenantId, innerCt);
                    var categories = await ReadCategoriesAsync(db, tenant.TenantId, innerCt);
                    var entries = await ReadMasterEntriesAsync(db, tenant.TenantId, innerCt);
                    return BuildBundle(brands, categories, entries);
                },
                ct);
            return Results.Ok(bundle);
        });

        var owner = endpoints.MapGroup("/api/v1/owner").RequireAuthorization();

        owner.MapPost("/brands", async (
            UpsertBrandRequest request,
            CatalogDbContext db,
            ITenantContext tenant,
            ICurrentUser current,
            IAuditLog audit,
            IRealtimeEventPublisher realtime,
            ITaggedCache cache,
            CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "masters", "create", ct);
            await ErpSchemaBootstrap.EnsureAsync(db, ct);

            var name = (request.Name ?? "").Trim();
            if (string.IsNullOrWhiteSpace(name) || name.Length > 200)
                throw DomainException.Validation("name", "Brand name is required (max 200 chars).");

            var slug = ErpSql.Slug(string.IsNullOrWhiteSpace(request.Slug) ? name : request.Slug!);
            if (slug.Length == 0)
                throw DomainException.Validation("name", "Brand name must include letters or numbers.");

            var shortCode = ErpSql.CleanCode(request.ShortCode);
            if (string.IsNullOrWhiteSpace(shortCode))
                shortCode = ErpSql.CleanCode(name.Length >= 3 ? name[..3] : name);

            Brand? entity = null;
            if (request.Id is { } existingId && existingId != Guid.Empty)
                entity = await db.Brands.FirstOrDefaultAsync(b => b.Id == existingId, ct);

            var targetId = entity?.Id ?? (request.Id is { } idVal && idVal != Guid.Empty ? idVal : Guid.CreateVersion7());
            var normalizedName = NormalizeMasterText(name);
            if (db.Database.IsRelational())
            {
                var conn = db.Database.GetDbConnection();
                var close = conn.State != ConnectionState.Open;
                if (close) await conn.OpenAsync(ct);
                try
                {
                    await using var nameCmd = conn.CreateCommand();
                    nameCmd.CommandText = """
                        SELECT 1 FROM catalog.brands
                        WHERE tenant_id = @t AND id <> @id
                          AND (slug = @slug OR lower(regexp_replace(trim(name), '\s+', ' ', 'g')) = lower(@normName))
                        LIMIT 1
                        """;
                    ErpSql.AddParam(nameCmd, "t", tenant.TenantId);
                    ErpSql.AddParam(nameCmd, "id", targetId);
                    ErpSql.AddParam(nameCmd, "slug", slug);
                    ErpSql.AddParam(nameCmd, "normName", normalizedName);
                    if (await nameCmd.ExecuteScalarAsync(ct) is not null)
                        throw DomainException.Conflict($"Brand '{normalizedName}' already exists.", "duplicate_brand");

                    if (!string.IsNullOrWhiteSpace(shortCode))
                    {
                        await using var dupCmd = conn.CreateCommand();
                        dupCmd.CommandText = """
                            SELECT 1 FROM catalog.brands
                            WHERE tenant_id = @t AND id <> @id AND upper(trim(short_code)) = @sc
                            LIMIT 1
                            """;
                        ErpSql.AddParam(dupCmd, "t", tenant.TenantId);
                        ErpSql.AddParam(dupCmd, "id", targetId);
                        ErpSql.AddParam(dupCmd, "sc", shortCode.Trim().ToUpperInvariant());
                        if (await dupCmd.ExecuteScalarAsync(ct) is not null)
                            throw DomainException.Conflict($"Brand short code '{shortCode}' is already in use.", "duplicate_brand_code");
                    }
                }
                finally
                {
                    if (close) await conn.CloseAsync();
                }
            }
            else if (await db.Brands.AnyAsync(b => b.Id != targetId && (b.Slug == slug || b.Name.ToLower() == normalizedName.ToLower()), ct))
            {
                throw DomainException.Conflict($"Brand '{normalizedName}' already exists.", "duplicate_brand");
            }

            var isNew = entity is null;
            if (entity is null)
            {
                entity = new Brand
                {
                    Id = targetId,
                    TenantId = tenant.TenantId,
                    Name = name,
                    Slug = slug
                };
                db.Brands.Add(entity);
            }
            else
            {
                entity.Name = name;
                entity.Slug = slug;
            }

            await db.SaveChangesAsync(ct);

            if (db.Database.IsRelational())
            {
                var conn = db.Database.GetDbConnection();
                var close = conn.State != ConnectionState.Open;
                if (close) await conn.OpenAsync(ct);
                try
                {
                    await using var cmd = conn.CreateCommand();
                    cmd.CommandText = "UPDATE catalog.brands SET short_code = @sc WHERE id = @id";
                    ErpSql.AddParam(cmd, "sc", shortCode);
                    ErpSql.AddParam(cmd, "id", entity.Id);
                    await cmd.ExecuteNonQueryAsync(ct);
                }
                finally
                {
                    if (close) await conn.CloseAsync();
                }
            }

            var brand = new BrandMasterDto(entity.Id, entity.Name, entity.Slug, shortCode);
            await audit.WriteAsync(isNew ? "brand.created" : "brand.updated", "brand", entity.Id, null, brand, ct);
            await cache.InvalidateTagsAsync(
                CatalogCacheTags.MastersForTenant(tenant.TenantId),
                CatalogCacheTags.ForTenant(tenant.TenantId));
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.BrandUpserted, new { brand });
            return Results.Ok(brand);
        });

        owner.MapDelete("/brands/{id:guid}", async (
            Guid id, CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            IAuditLog audit, IRealtimeEventPublisher realtime, ITaggedCache cache, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "masters", "delete", ct);
            var inUse = await db.Products.AnyAsync(p => p.BrandId == id && p.DeletedAt == null, ct);
            if (inUse)
                throw DomainException.Conflict("This brand is assigned to active products.", "brand_in_use");

            var entity = await db.Brands.FirstOrDefaultAsync(b => b.Id == id, ct);
            if (entity is null) return Results.NotFound();
            var before = new { entity.Id, entity.Name, entity.Slug };
            db.Brands.Remove(entity);
            await db.SaveChangesAsync(ct);
            await audit.WriteAsync("brand.deleted", "brand", id, before, null, ct);
            await cache.InvalidateTagsAsync(
                CatalogCacheTags.MastersForTenant(tenant.TenantId),
                CatalogCacheTags.ForTenant(tenant.TenantId));
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.BrandDeleted, new { id });
            return Results.NoContent();
        });

        owner.MapPost("/categories", async (
            UpsertCategoryRequest request,
            CatalogDbContext db,
            ITenantContext tenant,
            ICurrentUser current,
            IRealtimeEventPublisher realtime,
            ITaggedCache cache,
            CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "masters", "create", ct);
            await ErpSchemaBootstrap.EnsureAsync(db, ct);

            var name = (request.Name ?? "").Trim();
            if (string.IsNullOrWhiteSpace(name) || name.Length > 200)
                throw DomainException.Validation("name", "Design / Category name is required (max 200 chars).");

            var slug = ErpSql.Slug(name);
            if (slug.Length == 0)
                throw DomainException.Validation("name", "Name must include letters or numbers.");

            var shortCode = ErpSql.CleanCode(request.ShortCode);
            if (string.IsNullOrWhiteSpace(shortCode))
                shortCode = ErpSql.CleanCode(name.Length >= 3 ? name[..3] : name);

            Category? entity = null;
            if (request.Id is { } existingId && existingId != Guid.Empty)
                entity = await db.Categories.FirstOrDefaultAsync(c => c.Id == existingId, ct);

            var targetId = entity?.Id ?? (request.Id is { } idVal && idVal != Guid.Empty ? idVal : Guid.CreateVersion7());
            var normalizedName = NormalizeMasterText(name);
            if (db.Database.IsRelational())
            {
                var conn = db.Database.GetDbConnection();
                var close = conn.State != ConnectionState.Open;
                if (close) await conn.OpenAsync(ct);
                try
                {
                    await using var nameCmd = conn.CreateCommand();
                    nameCmd.CommandText = """
                        SELECT 1 FROM catalog.categories
                        WHERE tenant_id = @t AND id <> @id
                          AND (slug = @slug OR lower(regexp_replace(trim(name), '\s+', ' ', 'g')) = lower(@normName))
                        LIMIT 1
                        """;
                    ErpSql.AddParam(nameCmd, "t", tenant.TenantId);
                    ErpSql.AddParam(nameCmd, "id", targetId);
                    ErpSql.AddParam(nameCmd, "slug", slug);
                    ErpSql.AddParam(nameCmd, "normName", normalizedName);
                    if (await nameCmd.ExecuteScalarAsync(ct) is not null)
                        throw DomainException.Conflict($"Design / Category '{normalizedName}' already exists.", "duplicate_category");

                    if (!string.IsNullOrWhiteSpace(shortCode))
                    {
                        await using var codeCmd = conn.CreateCommand();
                        codeCmd.CommandText = """
                            SELECT 1 FROM catalog.categories
                            WHERE tenant_id = @t AND id <> @id AND upper(trim(coalesce(short_code, ''))) = @sc
                            LIMIT 1
                            """;
                        ErpSql.AddParam(codeCmd, "t", tenant.TenantId);
                        ErpSql.AddParam(codeCmd, "id", targetId);
                        ErpSql.AddParam(codeCmd, "sc", shortCode.Trim().ToUpperInvariant());
                        if (await codeCmd.ExecuteScalarAsync(ct) is not null)
                            throw DomainException.Conflict($"Design short code '{shortCode}' is already in use.", "duplicate_category_code");
                    }
                }
                finally
                {
                    if (close) await conn.CloseAsync();
                }
            }
            else if (await db.Categories.AnyAsync(c => c.Id != targetId && (c.Slug == slug || c.Name.ToLower() == normalizedName.ToLower()), ct))
            {
                throw DomainException.Conflict($"Design / Category '{normalizedName}' already exists.", "duplicate_category");
            }

            if (entity is null)
            {
                var nextOrder = request.DisplayOrder ?? (await db.Categories.CountAsync(ct) + 1);
                entity = new Category
                {
                    Id = targetId,
                    TenantId = tenant.TenantId,
                    Name = normalizedName,
                    Slug = slug,
                    IconEmoji = string.IsNullOrWhiteSpace(request.IconEmoji) ? null : request.IconEmoji.Trim(),
                    DisplayOrder = nextOrder,
                    IsVisible = request.IsVisible ?? true
                };
                db.Categories.Add(entity);
            }
            else
            {
                entity.Name = normalizedName;
                entity.Slug = slug;
                if (request.IconEmoji is not null)
                    entity.IconEmoji = string.IsNullOrWhiteSpace(request.IconEmoji) ? null : request.IconEmoji.Trim();
                if (request.DisplayOrder.HasValue) entity.DisplayOrder = request.DisplayOrder.Value;
                if (request.IsVisible.HasValue) entity.IsVisible = request.IsVisible.Value;
            }

            await db.SaveChangesAsync(ct);

            var itemId = (request.ItemId ?? "").Trim();
            var itemName = (request.ItemName ?? "").Trim();
            var metalName = (request.MetalName ?? "").Trim();
            var purityKarat = (request.PurityKarat ?? "").Trim();
            var hsnCode = (request.HsnCode ?? "").Trim();

            if (db.Database.IsRelational())
            {
                var conn = db.Database.GetDbConnection();
                var close = conn.State != ConnectionState.Open;
                if (close) await conn.OpenAsync(ct);
                try
                {
                    await using var cmd = conn.CreateCommand();
                    cmd.CommandText = """
                        UPDATE catalog.categories
                        SET short_code = @sc,
                            item_id = @itemId,
                            item_name = @itemName,
                            metal_name = @metalName,
                            purity_karat = @purity,
                            hsn_code = @hsn
                        WHERE id = @id
                        """;
                    ErpSql.AddParam(cmd, "sc", shortCode);
                    ErpSql.AddParam(cmd, "itemId", itemId);
                    ErpSql.AddParam(cmd, "itemName", itemName);
                    ErpSql.AddParam(cmd, "metalName", metalName);
                    ErpSql.AddParam(cmd, "purity", purityKarat);
                    ErpSql.AddParam(cmd, "hsn", hsnCode);
                    ErpSql.AddParam(cmd, "id", entity.Id);
                    await cmd.ExecuteNonQueryAsync(ct);
                }
                finally
                {
                    if (close) await conn.CloseAsync();
                }
            }

            var category = new CategoryMasterDto(
                entity.Id, entity.Name, entity.Slug, entity.IconEmoji, entity.DisplayOrder, entity.IsVisible,
                shortCode, itemId, itemName, metalName, purityKarat, hsnCode);
            await cache.InvalidateTagsAsync(
                CatalogCacheTags.MastersForTenant(tenant.TenantId),
                CatalogCacheTags.ForTenant(tenant.TenantId));
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.CategoryUpserted, new { category });
            return Results.Ok(category);
        });

        owner.MapDelete("/categories/{id:guid}", async (
            Guid id, CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            IRealtimeEventPublisher realtime, ITaggedCache cache, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "masters", "delete", ct);
            var inUse = await db.Products.AnyAsync(p => p.CategoryId == id && p.DeletedAt == null, ct);
            if (inUse)
                throw DomainException.Conflict("This design/category has active products assigned.", "category_in_use");

            var entity = await db.Categories.FirstOrDefaultAsync(c => c.Id == id, ct);
            if (entity is null) return Results.NotFound();
            db.Categories.Remove(entity);
            await db.SaveChangesAsync(ct);
            await cache.InvalidateTagsAsync(
                CatalogCacheTags.MastersForTenant(tenant.TenantId),
                CatalogCacheTags.ForTenant(tenant.TenantId));
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.CategoryDeleted, new { id });
            return Results.NoContent();
        });

        owner.MapDelete("/collections/{id:guid}", async (
            Guid id, CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            IRealtimeEventPublisher realtime, ITaggedCache cache, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "masters", "delete", ct);
            var entity = await db.Collections.FirstOrDefaultAsync(c => c.Id == id, ct);
            if (entity is null) return Results.NotFound();
            db.Collections.Remove(entity);
            await db.SaveChangesAsync(ct);
            await cache.InvalidateTagsAsync(CatalogCacheTags.ForTenant(tenant.TenantId));
            await realtime.PublishAsync(
                tenant.TenantId,
                RealtimeEventNames.StorefrontStateUpdated,
                new { collectionDeleted = id },
                ct: CancellationToken.None);
            return Results.NoContent();
        });

        owner.MapPost("/masters/{kind}", async (
            string kind,
            UpsertMasterEntryRequest request,
            CatalogDbContext db,
            ITenantContext tenant,
            ICurrentUser current,
            TimeProvider clock,
            IRealtimeEventPublisher realtime,
            ITaggedCache cache,
            CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "masters", "create", ct);

            var normalizedKind = kind.Trim().ToLowerInvariant();
            if (!AllowedKinds.Contains(normalizedKind))
                throw DomainException.Validation("kind", $"Unsupported master kind '{kind}'.");

            var name = NormalizeMasterText(request.Name);
            if (string.IsNullOrWhiteSpace(name) || name.Length > 200)
                throw DomainException.Validation("name", "Master name is required (max 200 chars).");

            var id = string.IsNullOrWhiteSpace(request.Id)
                ? $"{normalizedKind[..Math.Min(3, normalizedKind.Length)]}-{Guid.CreateVersion7():N}"
                : request.Id.Trim();
            if (id.Length > 120) id = id[..120];

            var code = NormalizeMasterText(request.Code);
            if (code.Length > 80) code = code[..80];
            var isActive = request.IsActive ?? true;
            var payloadJson = request.Payload is { ValueKind: not JsonValueKind.Undefined and not JsonValueKind.Null } p
                ? p.GetRawText()
                : "{}";

            var now = clock.GetUtcNow().UtcDateTime;

            if (db.Database.IsRelational())
            {
                await ErpSchemaBootstrap.EnsureAsync(db, ct);
                var conn = db.Database.GetDbConnection();
                var shouldClose = conn.State != ConnectionState.Open;
                if (shouldClose) await conn.OpenAsync(ct);
                try
                {
                    var table = TableForKind(normalizedKind);
                    await EnsureNoDuplicateMasterEntryAsync(
                        conn, tenant.TenantId, table, normalizedKind, id, name, code, payloadJson, ct);
                    await using var cmd = conn.CreateCommand();
                    cmd.CommandText = $"""
                        INSERT INTO catalog.{table} (id, tenant_id, code, name, payload, is_active, created_at, updated_at)
                        VALUES (@id, @tenantId, @code, @name, CAST(@payload AS jsonb), @isActive, @now, @now)
                        ON CONFLICT (id) DO UPDATE SET
                            code = EXCLUDED.code,
                            name = EXCLUDED.name,
                            payload = EXCLUDED.payload,
                            is_active = EXCLUDED.is_active,
                            updated_at = EXCLUDED.updated_at;
                        """;
                    ErpSql.AddParam(cmd, "id", id);
                    ErpSql.AddParam(cmd, "tenantId", tenant.TenantId);
                    ErpSql.AddParam(cmd, "kind", normalizedKind);
                    ErpSql.AddParam(cmd, "code", code);
                    ErpSql.AddParam(cmd, "name", name);
                    ErpSql.AddParam(cmd, "payload", payloadJson);
                    ErpSql.AddParam(cmd, "isActive", isActive);
                    ErpSql.AddParam(cmd, "now", now);
                    await cmd.ExecuteNonQueryAsync(ct);
                }
                finally
                {
                    if (shouldClose) await conn.CloseAsync();
                }
            }

            using var doc = JsonDocument.Parse(payloadJson);
            var entry = new MasterEntryDto(id, normalizedKind, code, name, doc.RootElement.Clone(), isActive, now);
            await cache.InvalidateTagsAsync(
                CatalogCacheTags.MastersForTenant(tenant.TenantId),
                CatalogCacheTags.ForTenant(tenant.TenantId));
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.MasterEntryUpserted,
                new { kind = normalizedKind, entry });
            return Results.Ok(entry);
        });

        owner.MapDelete("/masters/{kind}/{id}", async (
            string kind,
            string id,
            CatalogDbContext db,
            ITenantContext tenant,
            ICurrentUser current,
            IRealtimeEventPublisher realtime,
            ITaggedCache cache,
            CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "masters", "delete", ct);

            var normalizedKind = kind.Trim().ToLowerInvariant();
            if (!AllowedKinds.Contains(normalizedKind))
                throw DomainException.Validation("kind", $"Unsupported master kind '{kind}'.");

            if (db.Database.IsRelational())
            {
                await ErpSchemaBootstrap.EnsureAsync(db, ct);
                var conn = db.Database.GetDbConnection();
                var shouldClose = conn.State != ConnectionState.Open;
                if (shouldClose) await conn.OpenAsync(ct);
                try
                {
                    await using var cmd = conn.CreateCommand();
                    var table = TableForKind(normalizedKind);
                    cmd.CommandText = $"DELETE FROM catalog.{table} WHERE id = @id AND tenant_id = @tenantId";
                    ErpSql.AddParam(cmd, "id", id);
                    ErpSql.AddParam(cmd, "tenantId", tenant.TenantId);
                    var affected = await cmd.ExecuteNonQueryAsync(ct);
                    if (affected == 0) return Results.NotFound();
                }
                finally
                {
                    if (shouldClose) await conn.CloseAsync();
                }
            }

            await cache.InvalidateTagsAsync(
                CatalogCacheTags.MastersForTenant(tenant.TenantId),
                CatalogCacheTags.ForTenant(tenant.TenantId));
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.MasterEntryDeleted,
                new { kind = normalizedKind, id });
            return Results.NoContent();
        });

        // ─── Owner console state — single source of truth ──────────────────────
        // This used to live in browser localStorage (Flutter key `cms.v1`).
        // Keeping it in Postgres means a refresh, a new tab or a new device
        // always reloads exactly what was saved.
        owner.MapGet("/cms", async (
            CatalogDbContext db,
            ITenantContext tenant,
            ICurrentUser current,
            CancellationToken ct) =>
        {
            if (!current.IsAuthenticated)
                throw DomainException.Unauthorized("Authentication required.");

            if (!db.Database.IsRelational())
                return Results.Ok(new CmsStateDto("{}"));

            await ErpSchemaBootstrap.EnsureAsync(db, ct);
            var conn = db.Database.GetDbConnection();
            var shouldClose = conn.State != ConnectionState.Open;
            if (shouldClose) await conn.OpenAsync(ct);
            string? raw;
            try
            {
                await using var cmd = conn.CreateCommand();
                cmd.CommandText = "SELECT payload::text FROM platform.cms_state WHERE tenant_id = @t";
                ErpSql.AddParam(cmd, "t", tenant.TenantId);
                raw = await cmd.ExecuteScalarAsync(ct) as string;
            }
            finally
            {
                if (shouldClose) await conn.CloseAsync();
            }

            if (string.IsNullOrWhiteSpace(raw))
                return Results.Ok(new CmsStateDto("{}"));

            // The row is shared by the whole tenant. Sellers get all of it;
            // a shopper gets the storefront half plus only their own rows —
            // never the owner's customer, staff or kaarigar books.
            var isSeller = await ErpSql.HasSellerAccessAsync(db, tenant, current, "masters", "view", ct);
            if (isSeller)
                return Results.Ok(new CmsStateDto(raw));

            return Results.Ok(new CmsStateDto(await CmsForShopperAsync(db, current.UserId, raw, ct)));
        });

        owner.MapPut("/cms", async (
            SaveCmsStateRequest request,
            CatalogDbContext db,
            ITenantContext tenant,
            ICurrentUser current,
            IAuditLog audit,
            IRealtimeEventPublisher realtime,
            TimeProvider clock,
            CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "masters", "create", ct);

            // A missing or null payload must never be coerced into "{}": that
            // silently replaces the tenant's entire owner-console state —
            // customers, coupons, hero slides, collections, navigation and
            // metal rates — with an empty object, and every one of those is
            // unrecoverable once written. Refuse the write instead.
            if (request.Payload is not { ValueKind: JsonValueKind.Object } p)
            {
                throw DomainException.Validation(
                    "payload",
                    "CMS state must be sent as a JSON object; a missing or null payload is refused so an existing state cannot be wiped.");
            }

            var payload = p.GetRawText();

            // The console's `_encodeCms()` always emits at least `v`,
            // `navHeaderKeys` and `homeOrder`, so a zero-key object is a
            // malformed or misdirected write rather than a real save — and
            // accepting one would blank the tenant just the same.
            if (!p.EnumerateObject().MoveNext())
            {
                throw DomainException.Validation(
                    "payload",
                    "Refusing to save an empty CMS state; the console always sends the full object.");
            }

            if (payload.Length > 4_000_000)
                throw DomainException.Validation("payload", "CMS state is too large (4 MB max).");

            if (db.Database.IsRelational())
            {
                await ErpSchemaBootstrap.EnsureAsync(db, ct);
                var conn = db.Database.GetDbConnection();
                var shouldClose = conn.State != ConnectionState.Open;
                if (shouldClose) await conn.OpenAsync(ct);
                try
                {
                    // This endpoint REPLACES the whole blob, so a payload that
                    // is missing keys the tenant already has would silently
                    // discard them — customers, coupons, hero slides,
                    // collections and navigation would just vanish. The console
                    // always sends the complete object, so a legitimate save
                    // carries every existing key; anything less is a partial
                    // write and must not be applied.
                    await using (var check = conn.CreateCommand())
                    {
                        check.CommandText =
                            "SELECT payload FROM platform.cms_state WHERE tenant_id = @t";
                        ErpSql.AddParam(check, "t", tenant.TenantId);
                        if (await check.ExecuteScalarAsync(ct) is string existingJson)
                        {
                            using var existingDoc = JsonDocument.Parse(existingJson);
                            if (existingDoc.RootElement.ValueKind == JsonValueKind.Object)
                            {
                                foreach (var saved in existingDoc.RootElement.EnumerateObject())
                                {
                                    if (!p.TryGetProperty(saved.Name, out _))
                                    {
                                        throw DomainException.Validation(
                                            "payload",
                                            $"CMS state is missing '{saved.Name}', which is already saved. Send the complete object so existing settings are not discarded.");
                                    }
                                }
                            }
                        }
                    }

                    await using var cmd = conn.CreateCommand();
                    cmd.CommandText = """
                        INSERT INTO platform.cms_state (tenant_id, payload, updated_at, updated_by)
                        VALUES (@t, CAST(@p AS jsonb), @now, @u)
                        ON CONFLICT (tenant_id) DO UPDATE SET
                            payload = EXCLUDED.payload,
                            updated_at = EXCLUDED.updated_at,
                            updated_by = EXCLUDED.updated_by;
                        """;
                    ErpSql.AddParam(cmd, "t", tenant.TenantId);
                    ErpSql.AddParam(cmd, "p", payload);
                    ErpSql.AddParam(cmd, "now", clock.GetUtcNow().UtcDateTime);
                    ErpSql.AddParam(cmd, "u", current.UserId);
                    await cmd.ExecuteNonQueryAsync(ct);
                }
                finally
                {
                    if (shouldClose) await conn.CloseAsync();
                }
            }

            using var savedDocument = JsonDocument.Parse(payload);
            await audit.WriteAsync("cms.state.updated", "cms_state", tenant.TenantId, null, new { keyCount = savedDocument.RootElement.EnumerateObject().Count() }, ct);
            var fullState = savedDocument.RootElement.Clone();
            if (current.SellerId is { } sellerId)
            {
                await realtime.PublishAsync(
                    tenant.TenantId,
                    RealtimeEventNames.ShopStateUpdated,
                    new { state = fullState },
                    new RealtimeAudience(SellerId: sellerId),
                    CancellationToken.None);
            }

            var storefrontKeys = new HashSet<string>(StringComparer.Ordinal)
            {
                "v", "navHeaderKeys", "navDrawerKeys", "navPatches", "customNavMenus", "homeOrder",
                "homeHidden", "homeSectionContents", "homeTokens", "heroSlides", "collections",
                "coupons", "goldRate", "silverRate", "platinumRate", "ratesUpdatedAt"
            };
            var storefrontState = new Dictionary<string, JsonElement>(StringComparer.Ordinal);
            foreach (var property in savedDocument.RootElement.EnumerateObject())
            {
                if (storefrontKeys.Contains(property.Name))
                    storefrontState[property.Name] = property.Value.Clone();
            }
            await realtime.PublishAsync(
                tenant.TenantId,
                RealtimeEventNames.StorefrontStateUpdated,
                new { state = storefrontState },
                ct: CancellationToken.None);

            return Results.Ok(new CmsStateDto(payload));
        });

        // Daily Metal + Purity Rates (zero hardcoded fallback)
        owner.MapGet("/gold-rates", async (
            CatalogDbContext db, ITenantContext tenant, ICurrentUser current, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "gold_rate", "view", ct);
            await ErpSchemaBootstrap.EnsureAsync(db, ct);

            var rows = await db.GoldRates.AsNoTracking()
                .OrderByDescending(r => r.EffectiveAt)
                .Take(200)
                .Select(r => new
                {
                    r.Id,
                    r.Metal,
                    r.Karat,
                    r.RatePerGramMinor,
                    RatePerGram = r.RatePerGramMinor / 100.0,
                    RatePer10g = r.RatePerGramMinor / 10.0,
                    r.Source,
                    r.EffectiveAt
                })
                .ToListAsync(ct);
            return Results.Ok(rows);
        });

        owner.MapPost("/gold-rates", async (
            UpsertGoldRateRequest req,
            CatalogDbContext db,
            ITenantContext tenant,
            ICurrentUser current,
            IAuditLog audit,
            TimeProvider clock,
            IRealtimeEventPublisher realtime,
            ITaggedCache cache,
            CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "gold_rate", "create", ct);
            await ErpSchemaBootstrap.EnsureAsync(db, ct);

            var metal = (req.Metal ?? "").Trim();
            var karat = (req.Karat ?? "").Trim();
            if (string.IsNullOrWhiteSpace(metal) || metal.Length > 80)
                throw DomainException.Validation("metal", "Metal name is required (max 80 chars).");
            if (string.IsNullOrWhiteSpace(karat) || karat.Length > 120)
                throw DomainException.Validation("karat", "Purity / Karat is required (max 120 chars).");
            if (req.RatePerGram <= 0)
                throw DomainException.Validation("ratePerGram", "Rate per gram must be greater than 0.");

            var source = string.IsNullOrWhiteSpace(req.Source)
                ? "manual"
                : req.Source.Trim().ToLowerInvariant();
            if (source is not ("feed" or "manual"))
                throw DomainException.Validation("source", "Rate source must be 'feed' or 'manual'.");

            var normalizedFamily = LiveRateBook.NormalizeMetal(metal);
            var allowedFamilies = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
            {
                "gold", "silver", "platinum", "diamond"
            };
            var metalValid = allowedFamilies.Contains(normalizedFamily);
            if (!metalValid && db.Database.IsRelational())
            {
                var conn = db.Database.GetDbConnection();
                var close = conn.State != ConnectionState.Open;
                if (close) await conn.OpenAsync(ct);
                try
                {
                    await using var mCmd = conn.CreateCommand();
                    mCmd.CommandText = """
                        SELECT 1 FROM catalog.metal_masters
                        WHERE tenant_id = @t AND is_active = true AND lower(name) = lower(@m)
                        LIMIT 1
                        """;
                    ErpSql.AddParam(mCmd, "t", tenant.TenantId);
                    ErpSql.AddParam(mCmd, "m", metal);
                    metalValid = await mCmd.ExecuteScalarAsync(ct) is not null;
                }
                finally
                {
                    if (close) await conn.CloseAsync();
                }
            }
            if (!metalValid)
                throw DomainException.Validation("metal", $"Unsupported metal '{metal}'. Use Gold, Silver, Platinum, Diamond, or an active Metal master.");

            var now = clock.GetUtcNow().UtcDateTime;
            var rateMinor = (long)Math.Round(req.RatePerGram * 100.0, MidpointRounding.AwayFromZero);

            var entry = new GoldRate
            {
                Id = Guid.CreateVersion7(),
                TenantId = tenant.TenantId,
                Metal = metal,
                Karat = karat,
                RatePerGramMinor = rateMinor,
                Source = source,
                EffectiveAt = now,
                SetBy = current.UserId
            };
            await db.GoldRates.AddAsync(entry, ct);
            await db.SaveChangesAsync(ct);

            await RecalculateDynamicStockPricesAsync(db, tenant.TenantId, metal, karat, ct);

            var rate = new
            {
                entry.Id,
                entry.Metal,
                entry.Karat,
                entry.RatePerGramMinor,
                RatePerGram = entry.RatePerGramMinor / 100.0,
                RatePer10g = entry.RatePerGramMinor / 10.0,
                entry.Source,
                entry.EffectiveAt
            };
            await audit.WriteAsync("gold_rate.created", "gold_rate", entry.Id, null, rate, ct);
            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.GoldRateCreated, new { rate });
            await realtime.PublishAsync(
                tenant.TenantId, RealtimeEventNames.StorefrontStateUpdated,
                new { goldRateUpdated = new { metal, karat, ratePerGram = entry.RatePerGramMinor / 100.0 } },
                ct: CancellationToken.None);
            await cache.InvalidateTagsAsync(
                CatalogCacheTags.ForTenant(tenant.TenantId),
                CatalogCacheTags.MastersForTenant(tenant.TenantId));
            return Results.Ok(rate);
        });

        owner.MapDelete("/gold-rates/{id:guid}", async (
            Guid id, CatalogDbContext db, ITenantContext tenant, ICurrentUser current,
            IAuditLog audit, IRealtimeEventPublisher realtime, ITaggedCache cache, CancellationToken ct) =>
        {
            await ErpSql.RequireSellerAccessAsync(db, tenant, current, "gold_rate", "delete", ct);
            var entry = await db.GoldRates.FirstOrDefaultAsync(r => r.Id == id, ct);
            if (entry is null) return Results.NotFound();
            var delMetal = entry.Metal;
            var delKarat = entry.Karat;
            db.GoldRates.Remove(entry);
            await db.SaveChangesAsync(ct);
            await audit.WriteAsync("gold_rate.deleted", "gold_rate", id, new { delMetal, delKarat }, null, ct);

            await RecalculateDynamicStockPricesAsync(db, tenant.TenantId, delMetal, delKarat, ct);

            await realtime.PublishToSellerAsync(
                tenant, current, RealtimeEventNames.GoldRateDeleted, new { id });
            await realtime.PublishAsync(
                tenant.TenantId, RealtimeEventNames.StorefrontStateUpdated,
                new { goldRateDeleted = new { metal = delMetal, karat = delKarat } },
                ct: CancellationToken.None);
            await cache.InvalidateTagsAsync(
                CatalogCacheTags.ForTenant(tenant.TenantId),
                CatalogCacheTags.MastersForTenant(tenant.TenantId));
            return Results.NoContent();
        });

        return endpoints;
    }

    private static async Task RecalculateDynamicStockPricesAsync(
        CatalogDbContext db, Guid tenantId, string metal, string karat, CancellationToken ct)
    {
        if (!db.Database.IsRelational()) return;
        var latestRateMinor = await db.GoldRates.AsNoTracking()
            .Where(r => r.TenantId == tenantId &&
                        r.Metal.ToLower() == metal.ToLower() &&
                        r.Karat.ToLower() == karat.ToLower())
            .OrderByDescending(r => r.EffectiveAt)
            .Select(r => (long?)r.RatePerGramMinor)
            .FirstOrDefaultAsync(ct);

        if (latestRateMinor is not { } rateMinor || rateMinor <= 0) return;

        var conn = db.Database.GetDbConnection();
        var shouldClose = conn.State != ConnectionState.Open;
        if (shouldClose) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                UPDATE catalog.products
                SET price_minor = GREATEST(
                        100::bigint,
                        (ROUND((
                            ((COALESCE(net_weight_mg, 0) / 1000.0) * (1.0 + COALESCE(wastage_percent, 0) / 100.0) * @rate)
                            + CASE lower(COALESCE(making_charge_kind, 'per_gram'))
                                WHEN 'flat' THEN COALESCE(making_charge_value, 0)::double precision
                                WHEN 'percent' THEN ((COALESCE(net_weight_mg, 0) / 1000.0) * (1.0 + COALESCE(wastage_percent, 0) / 100.0) * @rate) * (COALESCE(making_charge_value, 0) / 10000.0)
                                ELSE (COALESCE(net_weight_mg, 0) / 1000.0) * COALESCE(making_charge_value, 0)::double precision
                              END
                            + COALESCE(stone_value_minor, 0)::double precision
                        ) / 100.0)::bigint * 100::bigint)
                    ),
                    mrp_minor = GREATEST(
                        GREATEST(
                            100::bigint,
                            (ROUND((
                                ((COALESCE(net_weight_mg, 0) / 1000.0) * (1.0 + COALESCE(wastage_percent, 0) / 100.0) * @rate)
                                + CASE lower(COALESCE(making_charge_kind, 'per_gram'))
                                    WHEN 'flat' THEN COALESCE(making_charge_value, 0)::double precision
                                    WHEN 'percent' THEN ((COALESCE(net_weight_mg, 0) / 1000.0) * (1.0 + COALESCE(wastage_percent, 0) / 100.0) * @rate) * (COALESCE(making_charge_value, 0) / 10000.0)
                                    ELSE (COALESCE(net_weight_mg, 0) / 1000.0) * COALESCE(making_charge_value, 0)::double precision
                                  END
                                + COALESCE(stone_value_minor, 0)::double precision
                            ) / 100.0)::bigint * 100::bigint)
                        ),
                        mrp_minor - price_minor + GREATEST(
                            100::bigint,
                            (ROUND((
                                ((COALESCE(net_weight_mg, 0) / 1000.0) * (1.0 + COALESCE(wastage_percent, 0) / 100.0) * @rate)
                                + CASE lower(COALESCE(making_charge_kind, 'per_gram'))
                                    WHEN 'flat' THEN COALESCE(making_charge_value, 0)::double precision
                                    WHEN 'percent' THEN ((COALESCE(net_weight_mg, 0) / 1000.0) * (1.0 + COALESCE(wastage_percent, 0) / 100.0) * @rate) * (COALESCE(making_charge_value, 0) / 10000.0)
                                    ELSE (COALESCE(net_weight_mg, 0) / 1000.0) * COALESCE(making_charge_value, 0)::double precision
                                  END
                                + COALESCE(stone_value_minor, 0)::double precision
                            ) / 100.0)::bigint * 100::bigint)
                        )
                    ),
                    updated_at = now()
                WHERE tenant_id = @t
                  AND deleted_at IS NULL
                  AND COALESCE(stock_status, 'available') <> 'sold'
                  AND COALESCE(dynamic_live_pricing, true) = true
                  AND COALESCE(net_weight_mg, 0) > 0
                  AND lower(COALESCE(metal, '')) = lower(@m)
                  AND lower(COALESCE(purity, '')) = lower(@k);
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            ErpSql.AddParam(cmd, "rate", (double)rateMinor);
            ErpSql.AddParam(cmd, "m", metal);
            ErpSql.AddParam(cmd, "k", karat);
            await cmd.ExecuteNonQueryAsync(ct);
        }
        finally
        {
            if (shouldClose) await conn.CloseAsync();
        }
    }

    private static async Task<List<BrandMasterDto>> ReadBrandsAsync(
        CatalogDbContext db, Guid tenantId, CancellationToken ct)
    {
        var results = new List<BrandMasterDto>();
        if (!db.Database.IsRelational())
        {
            return await db.Brands.AsNoTracking()
                .OrderBy(b => b.Name)
                .Select(b => new BrandMasterDto(b.Id, b.Name, b.Slug, ""))
                .ToListAsync(ct);
        }

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT id, name, slug, COALESCE(short_code, '')
                FROM catalog.brands
                WHERE tenant_id = @t
                ORDER BY name
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                results.Add(new BrandMasterDto(r.GetGuid(0), ErpSql.S(r, 1), ErpSql.S(r, 2), ErpSql.S(r, 3)));
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return results;
    }

    private static async Task<List<CategoryMasterDto>> ReadCategoriesAsync(
        CatalogDbContext db, Guid tenantId, CancellationToken ct)
    {
        var results = new List<CategoryMasterDto>();
        if (!db.Database.IsRelational())
        {
            return await db.Categories.AsNoTracking()
                .OrderBy(c => c.DisplayOrder).ThenBy(c => c.Name)
                .Select(c => new CategoryMasterDto(
                    c.Id, c.Name, c.Slug, c.IconEmoji, c.DisplayOrder, c.IsVisible, "", "", "", "", "", ""))
                .ToListAsync(ct);
        }

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var close = conn.State != ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT id, name, slug, icon_emoji, display_order, is_visible,
                       COALESCE(short_code, ''), COALESCE(item_id, ''), COALESCE(item_name, ''),
                       COALESCE(metal_name, ''), COALESCE(purity_karat, ''), COALESCE(hsn_code, '')
                FROM catalog.categories
                WHERE tenant_id = @t
                ORDER BY display_order, name
                """;
            ErpSql.AddParam(cmd, "t", tenantId);
            await using var r = await cmd.ExecuteReaderAsync(ct);
            while (await r.ReadAsync(ct))
            {
                results.Add(new CategoryMasterDto(
                    r.GetGuid(0), ErpSql.S(r, 1), ErpSql.S(r, 2),
                    r.IsDBNull(3) ? null : r.GetString(3),
                    ErpSql.I(r, 4), ErpSql.B(r, 5),
                    ErpSql.S(r, 6), ErpSql.S(r, 7), ErpSql.S(r, 8),
                    ErpSql.S(r, 9), ErpSql.S(r, 10), ErpSql.S(r, 11)));
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
        return results;
    }

    private static async Task<List<MasterEntryDto>> ReadMasterEntriesAsync(
        CatalogDbContext db,
        Guid tenantId,
        CancellationToken ct)
    {
        var results = new List<MasterEntryDto>();
        if (!db.Database.IsRelational()) return results;

        await ErpSchemaBootstrap.EnsureAsync(db, ct);
        var conn = db.Database.GetDbConnection();
        var shouldClose = conn.State != ConnectionState.Open;
        if (shouldClose) await conn.OpenAsync(ct);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT id, 'metal' AS kind, code, name, payload::text, is_active, updated_at FROM catalog.metal_masters WHERE tenant_id = @tenantId
                UNION ALL
                SELECT id, 'purity', code, name, payload::text, is_active, updated_at FROM catalog.purity_masters WHERE tenant_id = @tenantId
                UNION ALL
                SELECT id, 'item', code, name, payload::text, is_active, updated_at FROM catalog.item_masters WHERE tenant_id = @tenantId
                UNION ALL
                SELECT id, 'design', code, name, payload::text, is_active, updated_at FROM catalog.design_masters WHERE tenant_id = @tenantId
                UNION ALL
                SELECT id, 'stone', code, name, payload::text, is_active, updated_at FROM catalog.stone_masters WHERE tenant_id = @tenantId
                UNION ALL
                SELECT id, 'shade', code, name, payload::text, is_active, updated_at FROM catalog.shade_masters WHERE tenant_id = @tenantId
                UNION ALL
                SELECT id, 'size', code, name, payload::text, is_active, updated_at FROM catalog.size_masters WHERE tenant_id = @tenantId
                UNION ALL
                SELECT id, 'location', code, name, payload::text, is_active, updated_at FROM catalog.location_masters WHERE tenant_id = @tenantId
                UNION ALL
                SELECT id, 'hsn', code, name, payload::text, is_active, updated_at FROM catalog.hsn_masters WHERE tenant_id = @tenantId
                ORDER BY kind, name
                """;
            ErpSql.AddParam(cmd, "tenantId", tenantId);
            await using var reader = await cmd.ExecuteReaderAsync(ct);
            while (await reader.ReadAsync(ct))
            {
                var payloadStr = reader.IsDBNull(4) ? "{}" : reader.GetString(4);
                using var doc = JsonDocument.Parse(string.IsNullOrWhiteSpace(payloadStr) ? "{}" : payloadStr);
                results.Add(new MasterEntryDto(
                    reader.GetString(0),
                    reader.GetString(1),
                    reader.IsDBNull(2) ? "" : reader.GetString(2),
                    reader.GetString(3),
                    doc.RootElement.Clone(),
                    reader.GetBoolean(5),
                    reader.GetDateTime(6)));
            }
        }
        finally
        {
            if (shouldClose) await conn.CloseAsync();
        }

        return results;
    }

    private static string NormalizeMasterText(string? value) =>
        Regex.Replace((value ?? "").Trim(), @"\s+", " ");

    private static string ReadPayloadString(JsonElement root, string key) =>
        root.ValueKind == JsonValueKind.Object &&
        root.TryGetProperty(key, out var prop) &&
        prop.ValueKind == JsonValueKind.String
            ? NormalizeMasterText(prop.GetString())
            : "";

    internal static string NormalizeMasterTextValue(string? value) => NormalizeMasterText(value);

    internal static async Task EnsureNoDuplicateMasterEntryAsync(
        DbConnection conn,
        Guid tenantId,
        string table,
        string kind,
        string id,
        string name,
        string code,
        string payloadJson,
        CancellationToken ct)
    {
        using var doc = JsonDocument.Parse(string.IsNullOrWhiteSpace(payloadJson) ? "{}" : payloadJson);
        var root = doc.RootElement;
        var normCode = code.Trim().ToUpperInvariant();

        if (kind == "purity")
        {
            var metalScope = ReadPayloadString(root, "metalId");
            if (string.IsNullOrEmpty(metalScope))
                metalScope = ReadPayloadString(root, "metalName");
            var finenessStr = "916";
            if (root.TryGetProperty("fineness", out var finProp))
            {
                if (finProp.ValueKind == JsonValueKind.Number)
                    finenessStr = finProp.GetRawText().Trim();
                else if (finProp.ValueKind == JsonValueKind.String &&
                         !string.IsNullOrWhiteSpace(finProp.GetString()))
                    finenessStr = finProp.GetString()!.Trim();
            }

            await using var cmd = conn.CreateCommand();
            cmd.CommandText = $"""
                SELECT 1 FROM catalog.{table}
                WHERE tenant_id = @tenantId AND id <> @id
                  AND (
                    @metalScope = ''
                    OR coalesce(nullif(lower(trim(payload->>'metalId')), ''), lower(trim(coalesce(payload->>'metalName', '')))) = lower(@metalScope)
                    OR coalesce(nullif(lower(trim(payload->>'metalId')), ''), lower(trim(coalesce(payload->>'metalName', '')))) = ''
                  )
                  AND lower(regexp_replace(trim(name), '\s+', ' ', 'g')) = lower(@name)
                  AND coalesce(nullif(trim(payload->>'fineness'), ''), '916') = @fineness
                LIMIT 1
                """;
            ErpSql.AddParam(cmd, "tenantId", tenantId);
            ErpSql.AddParam(cmd, "id", id);
            ErpSql.AddParam(cmd, "metalScope", metalScope);
            ErpSql.AddParam(cmd, "name", name);
            ErpSql.AddParam(cmd, "fineness", finenessStr);
            if (await cmd.ExecuteScalarAsync(ct) is not null)
                throw DomainException.Conflict(
                    $"Purity '{name}' ({finenessStr}) already exists.",
                    "duplicate_master");
            return;
        }

        if (kind == "size")
        {
            var itemScope = ReadPayloadString(root, "itemId");
            if (string.IsNullOrEmpty(itemScope))
                itemScope = ReadPayloadString(root, "category");
            var genderScope = ReadPayloadString(root, "gender");
            if (string.IsNullOrEmpty(genderScope))
                genderScope = "Unisex";

            await using var cmd = conn.CreateCommand();
            cmd.CommandText = $"""
                SELECT 1 FROM catalog.{table}
                WHERE tenant_id = @tenantId AND id <> @id
                  AND coalesce(nullif(lower(trim(payload->>'itemId')), ''), lower(trim(coalesce(payload->>'category', '')))) = lower(@itemScope)
                  AND lower(trim(coalesce(nullif(payload->>'gender', ''), 'Unisex'))) = lower(@genderScope)
                  AND lower(regexp_replace(trim(name), '\s+', ' ', 'g')) = lower(@name)
                LIMIT 1
                """;
            ErpSql.AddParam(cmd, "tenantId", tenantId);
            ErpSql.AddParam(cmd, "id", id);
            ErpSql.AddParam(cmd, "itemScope", itemScope);
            ErpSql.AddParam(cmd, "genderScope", genderScope);
            ErpSql.AddParam(cmd, "name", name);
            if (await cmd.ExecuteScalarAsync(ct) is not null)
                throw DomainException.Conflict(
                    $"Size '{name}' ({genderScope}) already exists for this item.",
                    "duplicate_master");
            return;
        }

        await using var nameCmd = conn.CreateCommand();
        nameCmd.CommandText = $"""
            SELECT 1 FROM catalog.{table}
            WHERE tenant_id = @tenantId AND id <> @id
              AND lower(regexp_replace(trim(name), '\s+', ' ', 'g')) = lower(@name)
            LIMIT 1
            """;
        ErpSql.AddParam(nameCmd, "tenantId", tenantId);
        ErpSql.AddParam(nameCmd, "id", id);
        ErpSql.AddParam(nameCmd, "name", name);
        if (await nameCmd.ExecuteScalarAsync(ct) is not null)
            throw DomainException.Conflict(
                $"A {kind} named '{name}' already exists.",
                "duplicate_master");

        if (!string.IsNullOrWhiteSpace(normCode))
        {
            await using var codeCmd = conn.CreateCommand();
            codeCmd.CommandText = $"""
                SELECT 1 FROM catalog.{table}
                WHERE tenant_id = @tenantId AND id <> @id
                  AND upper(trim(code)) = @code
                LIMIT 1
                """;
            ErpSql.AddParam(codeCmd, "tenantId", tenantId);
            ErpSql.AddParam(codeCmd, "id", id);
            ErpSql.AddParam(codeCmd, "code", normCode);
            if (await codeCmd.ExecuteScalarAsync(ct) is not null)
                throw DomainException.Conflict(
                    $"Short code '{code}' is already in use in {kind} master.",
                    "duplicate_master_code");
        }
    }
}
