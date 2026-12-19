using System.Text.Json;
using BuildingBlocks.Audit;
using BuildingBlocks.Caching;
using BuildingBlocks.Data;
using BuildingBlocks.Data.Platform;
using BuildingBlocks.Errors;
using BuildingBlocks.Outbox;
using BuildingBlocks.Realtime;
using BuildingBlocks.Security;
using Catalog.Contracts;
using Catalog.Data;
using Catalog.Data.Entities;
using Identity.Contracts;
using Microsoft.EntityFrameworkCore;

namespace Catalog.Endpoints;

public sealed record OwnerProductUpsertRequest(
    Guid BrandId,
    Guid CategoryId,
    string Name,
    string Sku,
    string Description,
    long Price,
    long Mrp,
    int MinimumOrderQuantity,
    int InitialStock,
    int DeliveryDays,
    string Family,
    string Style,
    string Metal,
    string Purity,
    string Audience,
    string[] Occasions,
    string[] Highlights,
    Guid[] ImageMediaIds,
    OwnerVariantRequest[] Sizes,
    OwnerVariantRequest[] Shades,
    OwnerTierRequest[] WholesalePriceTiers,
    Dictionary<string, string> Specs,
    uint? Version,
    string? BrandName = null,
    string? CategoryName = null,
    string? Status = null,
    int? GrossWeightMg = null,
    int? NetWeightMg = null,
    long? StoneValueMinor = null,
    string? MakingChargeKind = null,
    long? MakingChargeValue = null,
    string? HsnCode = null,
    string? ItemName = null,
    string? DesignName = null,
    string? FloorName = null,
    string? KaarigarId = null,
    string? KaarigarName = null,
    int? TareWeight1Mg = null,
    int? TareWeight2Mg = null,
    int? StoneCount = null,
    int? StoneWeightMg = null,
    long? StoneRateMinor = null,
    JsonElement? StoneLines = null,
    double? WastagePercent = null,
    string? StockStatus = null,
    Guid? ReservedForCustomerId = null,
    Guid? ReservedOrderId = null,
    string? SourceOrderKind = null,
    Guid? SourceOrderId = null,
    Guid? SourceConsumptionId = null,
    Guid? BatchId = null,
    string? BatchNumber = null,
    string? Huid = null,
    bool? DynamicLivePricing = null,
    double? Rating = null);

public sealed record OwnerVariantRequest(string Name, string? SwatchHex);
public sealed record OwnerTierRequest(int MinimumQuantity, long UnitPrice);
public sealed record StockDeltaRequest(int Delta, string Reason);
public sealed record StockAdjustmentRequest(Guid ProductId, int Delta, string Reason);
public sealed record OwnerProductPublicationRequest(uint Version, bool IsPublished);
public sealed record BulkProductPublicationRequest(Guid[] ProductIds, bool IsPublished);
public sealed record OwnerProductMutationDto(Guid Id, string Slug, string Status, uint Version);

/// <summary>Seller-scoped catalogue mutations; stock changes are atomic and ledgered.</summary>
public sealed class CatalogOwnerService(
    CatalogDbContext catalog,
    PlatformDbContext platform,
    ITenantContext tenant,
    ICurrentUser current,
    ISellerDirectory sellerDirectory,
    IUnitOfWork unitOfWork,
    IAuditLog audit,
    IOutbox outbox,
    IRealtimeEventPublisher realtime,
    CatalogReadService catalogRead,
    ITaggedCache cache,
    TimeProvider clock)
{
    private sealed record OwnerCursor(DateTime UpdatedAt, Guid Id);

    public async Task<OwnerProductPageDto> ListAsync(int requestedLimit, string? token, CancellationToken ct)
    {
        var sellerId = await ActiveSellerIdAsync(ct);
        var limit = Math.Clamp(requestedLimit, 1, 100);
        OwnerCursor? cursor = null;
        if (!string.IsNullOrWhiteSpace(token))
        {
            try
            {
                var value = token.Replace('-', '+').Replace('_', '/');
                value = value.PadRight(value.Length + ((4 - value.Length % 4) % 4), '=');
                cursor = JsonSerializer.Deserialize<OwnerCursor>(Convert.FromBase64String(value));
                if (cursor is null || cursor.Id == Guid.Empty) throw new FormatException();
            }
            catch (Exception ex) when (ex is FormatException or JsonException)
            {
                throw DomainException.Validation("cursor", "Cursor is invalid.");
            }
        }

        var query = catalog.Products.AsNoTracking().Where(p => p.SellerId == sellerId);
        if (cursor is not null)
            query = query.Where(p => p.UpdatedAt < cursor.UpdatedAt ||
                (p.UpdatedAt == cursor.UpdatedAt && p.Id.CompareTo(cursor.Id) < 0));
        var rows = await query.OrderByDescending(p => p.UpdatedAt).ThenByDescending(p => p.Id)
            .Select(p => new
            {
                p.Id, p.Name, p.Sku, p.PriceMinor, p.MrpMinor, p.Status,
                Stock = p.Stock == null ? 0 : p.Stock.OnHand,
                Reserved = p.Stock == null ? 0 : p.Stock.Reserved,
                p.MinimumOrderQuantity, p.Xmin, p.UpdatedAt
            })
            .Take(limit + 1).ToListAsync(ct);
        var page = rows.Take(limit).ToArray();
        var next = rows.Count > limit
            ? new OwnerCursor(page[^1].UpdatedAt, page[^1].Id)
            : null;
        var nextToken = next is null ? null : Convert.ToBase64String(JsonSerializer.SerializeToUtf8Bytes(next))
            .TrimEnd('=').Replace('+', '-').Replace('/', '_');
        return new OwnerProductPageDto(page.Select(p => new OwnerProductSummaryDto(
            p.Id, p.Name, p.Sku, WholeRupees(p.PriceMinor), WholeRupees(p.MrpMinor), p.Status,
            p.Stock, p.Reserved, p.MinimumOrderQuantity, p.Xmin, p.UpdatedAt)).ToArray(), nextToken);
    }

    public async Task<OwnerProductMutationDto> CreateAsync(OwnerProductUpsertRequest request, CancellationToken ct)
    {
        var sellerId = await ActiveSellerIdAsync(ct);
        Validate(request, requireVersion: false);
        await EnsureSkuAvailableAsync(request.Sku, null, ct);
        request = await EnsureReferencesAsync(request, sellerId, ct);
        var productId = Guid.CreateVersion7();
        var slug = await UniqueSlugAsync(Slug(request.Name), null, ct);
        var now = clock.GetUtcNow().UtcDateTime;

        var product = MakeProduct(request, productId, sellerId, slug, now);
        product.TenantId = tenant.TenantId;
        product.Status = "draft";
        product.Stock = new StockLevel
        {
            ProductId = productId,
            TrackInventory = true,
            OnHand = request.InitialStock,
            Reserved = 0,
            UpdatedAt = now
        };
        if (request.InitialStock > 0)
            catalog.StockMovements.Add(new StockMovement
            {
                Id = Guid.CreateVersion7(), ProductId = productId,
                OnHandDelta = request.InitialStock, Reason = "import", ActorId = current.UserId,
                CreatedAt = now
            });
        catalog.Products.Add(product);

        await unitOfWork.ExecuteAsync(async token =>
        {
            await catalog.SaveChangesAsync(token);
            await audit.WriteAsync("catalog.product.created", "product", productId, null,
                new { product.Name, product.Sku, product.Status }, token);
            outbox.Enqueue("Catalog.ProductChanged", "Product", productId,
                new { productId, tenantId = tenant.TenantId, change = "created" }, tenant.TenantId);
        }, ct);
        await PersistExtendedStockFieldsAsync(product.Id, request, ct);
        await realtime.PublishAsync(tenant.TenantId, RealtimeEventNames.OwnerProductCreated, new
        {
            product = new
            {
                id = product.Id,
                name = product.Name,
                sku = product.Sku,
                brand = request.BrandName ?? "",
                category = request.CategoryName ?? "",
                metal = request.Metal,
                purity = request.Purity,
                price = request.Price,
                mrp = request.Mrp,
                stock = request.InitialStock,
                onHand = request.InitialStock,
                createdAt = product.CreatedAt,
                isPublished = product.Status == "active",
                version = product.Xmin,
                imageMediaId = product.Images.OrderBy(i => i.Position)
                    .Select(i => (Guid?)i.MediaId).FirstOrDefault(),
                sourceOrderId = request.SourceOrderId,
                sourceConsumptionId = request.SourceConsumptionId
            }
        }, new RealtimeAudience(SellerId: sellerId), CancellationToken.None);
        await realtime.PublishAsync(tenant.TenantId, RealtimeEventNames.StockChanged, new
        {
            productId,
            availableStock = request.InitialStock,
            onHand = request.InitialStock,
            reserved = 0
        }, ct: CancellationToken.None);
        await cache.InvalidateTagsAsync(CatalogCacheTags.ForTenant(tenant.TenantId));
        return new OwnerProductMutationDto(product.Id, product.Slug, product.Status, product.Xmin);
    }

    public async Task<object> GetByIdForOwnerAsync(Guid id, CancellationToken ct)
    {
        var sellerId = await ActiveSellerIdAsync(ct);
        var product = await catalog.Products.AsNoTracking()
            .Include(p => p.Brand)
            .Include(p => p.Category)
            .Include(p => p.Stock)
            .Include(p => p.Images)
            .Include(p => p.Variants)
            .Include(p => p.Specs)
            .FirstOrDefaultAsync(p => p.Id == id && p.SellerId == sellerId && p.DeletedAt == null, ct)
            ?? throw DomainException.NotFound("Product", id);

        string itemName = "", designName = "", floorName = "", huid = "", batchNumber = "", stoneLinesJson = "[]";
        string stockStatus = "available", sourceOrderKind = "normal", kaarigarName = "";
        int? tare1Mg = null, tare2Mg = null, stoneWeightMg = null;
        int stoneCount = 0;
        double wastagePercent = 0;
        bool dynamicLivePricing = true;
        Guid? reservedForCustomerId = null, reservedOrderId = null, batchId = null;

        if (catalog.Database.IsRelational())
        {
            await ErpSchemaBootstrap.EnsureAsync(catalog, ct);
            var conn = catalog.Database.GetDbConnection();
            var close = conn.State != System.Data.ConnectionState.Open;
            if (close) await conn.OpenAsync(ct);
            try
            {
                await using var cmd = conn.CreateCommand();
                cmd.CommandText = """
                    SELECT COALESCE(item_name,''), COALESCE(design_name,''), COALESCE(floor_name,''),
                           COALESCE(huid,''), COALESCE(batch_number,''), COALESCE(stone_lines::text,'[]'),
                           tare_weight1_mg, tare_weight2_mg, COALESCE(stone_count,0), stone_weight_mg,
                           COALESCE(wastage_percent,0), COALESCE(dynamic_live_pricing,true),
                           reserved_for_customer_id, reserved_order_id, batch_id,
                           COALESCE(stock_status,'available'), COALESCE(source_order_kind,'normal'),
                           COALESCE(kaarigar_name,'')
                    FROM catalog.products WHERE id = @pid
                    """;
                ErpSql.AddParam(cmd, "pid", id);
                await using var r = await cmd.ExecuteReaderAsync(ct);
                if (await r.ReadAsync(ct))
                {
                    itemName = ErpSql.S(r, 0);
                    designName = ErpSql.S(r, 1);
                    floorName = ErpSql.S(r, 2);
                    huid = ErpSql.S(r, 3);
                    batchNumber = ErpSql.S(r, 4);
                    stoneLinesJson = ErpSql.S(r, 5);
                    tare1Mg = r.IsDBNull(6) ? null : r.GetInt32(6);
                    tare2Mg = r.IsDBNull(7) ? null : r.GetInt32(7);
                    stoneCount = ErpSql.I(r, 8);
                    stoneWeightMg = r.IsDBNull(9) ? null : r.GetInt32(9);
                    wastagePercent = ErpSql.D(r, 10);
                    dynamicLivePricing = !r.IsDBNull(11) && r.GetBoolean(11);
                    reservedForCustomerId = r.IsDBNull(12) ? null : r.GetGuid(12);
                    reservedOrderId = r.IsDBNull(13) ? null : r.GetGuid(13);
                    batchId = r.IsDBNull(14) ? null : r.GetGuid(14);
                    stockStatus = ErpSql.S(r, 15);
                    sourceOrderKind = ErpSql.S(r, 16);
                    kaarigarName = ErpSql.S(r, 17);
                }
            }
            finally
            {
                if (close) await conn.CloseAsync();
            }
        }

        using var stoneDoc = JsonDocument.Parse(string.IsNullOrWhiteSpace(stoneLinesJson) ? "[]" : stoneLinesJson);
        return new
        {
            id = product.Id,
            name = product.Name,
            sku = product.Sku,
            brandName = product.Brand?.Name ?? "",
            categoryName = product.Category?.Name ?? "",
            description = product.Description,
            price = WholeRupees(product.PriceMinor),
            mrp = WholeRupees(product.MrpMinor),
            stock = product.Stock?.OnHand ?? 0,
            isPublished = product.Status == "active",
            status = product.Status,
            version = product.Xmin,
            metal = product.Metal,
            purity = product.Purity,
            hsnCode = product.HsnCode ?? "",
            itemName = string.IsNullOrWhiteSpace(itemName) ? product.Family : itemName,
            designName = string.IsNullOrWhiteSpace(designName) ? product.Style : designName,
            floorName,
            huid,
            batchId,
            batchNumber,
            stockStatus,
            sourceOrderKind,
            kaarigarName,
            reservedForCustomerId,
            reservedOrderId,
            grossWeightGrams = (product.GrossWeightMg ?? 0) / 1000.0,
            netWeightGrams = (product.NetWeightMg ?? 0) / 1000.0,
            tare1Grams = (tare1Mg ?? 0) / 1000.0,
            tare2Grams = (tare2Mg ?? 0) / 1000.0,
            stoneCount,
            stoneWeightGrams = (stoneWeightMg ?? 0) / 1000.0,
            stoneValue = product.StoneValueMinor / 100.0,
            wastagePercent,
            makingChargeKind = product.MakingChargeKind ?? "per_gram",
            makingChargeValue = (product.MakingChargeValue ?? 0) / 100.0,
            dynamicLivePricing,
            rating = product.ReviewCount == 0 ? 0 : (double)product.RatingSum / product.ReviewCount,
            reviewCount = product.ReviewCount,
            images = product.Images.OrderBy(i => i.Position).Select(i => $"/api/images/{i.MediaId}").ToArray(),
            sizes = product.Variants.Where(v => v.Kind == "size").OrderBy(v => v.Position).Select(v => v.Name).ToArray(),
            shades = product.Variants.Where(v => v.Kind == "shade").OrderBy(v => v.Position).Select(v => v.Name).ToArray(),
            stoneLines = stoneDoc.RootElement.Clone(),
            specs = product.Specs.OrderBy(s => s.Position).ToDictionary(s => s.FieldKey, s => s.FieldValue)
        };
    }

    public async Task<IReadOnlyList<object>> BulkSetPublicationAsync(
        BulkProductPublicationRequest request,
        CancellationToken ct)
    {
        var sellerId = await ActiveSellerIdAsync(ct);
        var ids = (request.ProductIds ?? []).Where(id => id != Guid.Empty).Distinct().ToArray();
        if (ids.Length == 0) return [];

        var isAdmin = current.IsInRole(Roles.Admin);
        var products = await catalog.Products
            .Include(p => p.Stock)
            .Include(p => p.Images)
            .Where(p =>
                ids.Contains(p.Id) &&
                p.TenantId == tenant.TenantId &&
                (isAdmin || p.SellerId == sellerId) &&
                p.DeletedAt == null)
            .ToListAsync(ct);
        if (products.Count == 0)
            throw DomainException.NotFound("Product", ids[0]);

        var targetStatus = request.IsPublished ? "active" : "draft";
        var now = clock.GetUtcNow().UtcDateTime;
        var changed = new List<(Product product, bool wasPublished)>();

        await unitOfWork.ExecuteAsync(async token =>
        {
            foreach (var p in products)
            {
                var wasPublished = p.Status == "active";
                if (wasPublished == request.IsPublished) continue;
                p.Status = targetStatus;
                p.UpdatedAt = now;
                changed.Add((p, wasPublished));
                await audit.WriteAsync(
                    "catalog.product.publication.updated",
                    "product",
                    p.Id,
                    new { status = wasPublished ? "active" : "draft" },
                    new { status = targetStatus },
                    token);
                outbox.Enqueue(
                    "Catalog.ProductChanged",
                    "Product",
                    p.Id,
                    new { productId = p.Id, tenantId = tenant.TenantId, change = request.IsPublished ? "published" : "unpublished" },
                    tenant.TenantId);
            }
            if (changed.Count > 0) await catalog.SaveChangesAsync(token);
        }, ct);

        foreach (var (product, wasPublished) in changed)
        {
            if (request.IsPublished)
            {
                var liveProduct = await catalogRead.GetByIdAsync(product.Id, ct);
                await realtime.PublishAsync(
                    tenant.TenantId,
                    wasPublished ? RealtimeEventNames.ProductUpdated : RealtimeEventNames.ProductCreated,
                    new { productId = product.Id, product = liveProduct },
                    ct: CancellationToken.None);
            }
            else
            {
                await realtime.PublishAsync(
                    tenant.TenantId,
                    RealtimeEventNames.ProductDeleted,
                    new { productId = product.Id },
                    ct: CancellationToken.None);
            }
            await realtime.PublishAsync(
                tenant.TenantId,
                RealtimeEventNames.OwnerProductUpdated,
                new
                {
                    product = new
                    {
                        id = product.Id,
                        name = product.Name,
                        sku = product.Sku,
                        metal = product.Metal,
                        purity = product.Purity,
                        stock = product.Stock?.Available ?? 0,
                        onHand = product.Stock?.OnHand ?? 0,
                        isPublished = request.IsPublished,
                        version = product.Xmin,
                        imageMediaId = product.Images.OrderBy(i => i.Position)
                            .Select(i => (Guid?)i.MediaId).FirstOrDefault()
                    }
                },
                new RealtimeAudience(SellerId: sellerId),
                CancellationToken.None);
        }

        await cache.InvalidateTagsAsync(CatalogCacheTags.ForTenant(tenant.TenantId));
        return products.Select(p => (object)new
        {
            id = p.Id,
            isPublished = p.Status == "active",
            version = p.Xmin
        }).ToArray();
    }

    public async Task<OwnerProductMutationDto> UpdateAsync(Guid id, OwnerProductUpsertRequest request, CancellationToken ct)
    {
        var sellerId = await ActiveSellerIdAsync(ct);
        Validate(request, requireVersion: true);
        await EnsureSkuAvailableAsync(request.Sku, id, ct);
        request = await EnsureReferencesAsync(request, sellerId, ct);
        var product = await catalog.Products
            .Include(p => p.Images).Include(p => p.Variants)
            .Include(p => p.WholesalePriceTiers).Include(p => p.Specs)
            .FirstOrDefaultAsync(p => p.Id == id && p.SellerId == sellerId && p.DeletedAt == null, ct)
            ?? throw DomainException.NotFound("Product", id);
        if (product.Xmin != request.Version)
            throw DomainException.Conflict("This product changed since it was opened. Reload it before saving.", "stale_product");

        var before = new { product.Name, product.Sku, product.PriceMinor, product.MrpMinor, product.Status };
        var slug = await UniqueSlugAsync(Slug(request.Name), product.Id, ct);
        var now = clock.GetUtcNow().UtcDateTime;
        ApplyProduct(product, request, slug, now);
        catalog.ProductImages.RemoveRange(product.Images);
        product.Images = request.ImageMediaIds.Select((mediaId, position) => new ProductImage
        {
            Id = Guid.CreateVersion7(), ProductId = product.Id, MediaId = mediaId, Position = position
        }).ToList();
        catalog.ProductVariants.RemoveRange(product.Variants);
        product.Variants = MakeVariants(product.Id, request);
        catalog.WholesalePriceTiers.RemoveRange(product.WholesalePriceTiers);
        product.WholesalePriceTiers = request.WholesalePriceTiers.Select(t => new WholesalePriceTier
        {
            Id = Guid.CreateVersion7(), ProductId = product.Id,
            MinimumQuantity = t.MinimumQuantity, UnitPriceMinor = ToMinor(t.UnitPrice)
        }).ToList();
        catalog.ProductSpecs.RemoveRange(product.Specs);
        product.Specs = request.Specs.Select((s, index) => new ProductSpec
        {
            Id = Guid.CreateVersion7(), ProductId = product.Id,
            FieldKey = s.Key.Trim(), FieldValue = s.Value.Trim(), Position = index
        }).ToList();
        product.UpdatedAt = now;
        catalog.Entry(product).Property(p => p.Xmin).OriginalValue = request.Version!.Value;

        await unitOfWork.ExecuteAsync(async token =>
        {
            try
            {
                await catalog.SaveChangesAsync(token);
            }
            catch (DbUpdateConcurrencyException)
            {
                throw DomainException.Conflict("This product changed while you were saving it. Reload and try again.", "stale_product");
            }
            await audit.WriteAsync("catalog.product.updated", "product", product.Id, before,
                new { product.Name, product.Sku, product.PriceMinor, product.MrpMinor, product.Status }, token);
            outbox.Enqueue("Catalog.ProductChanged", "Product", product.Id,
                new { productId = product.Id, tenantId = tenant.TenantId, change = "updated" }, tenant.TenantId);
        }, ct);
        await PersistExtendedStockFieldsAsync(product.Id, request, ct);
        if (product.Status == "active")
        {
            var liveProduct = await catalogRead.GetByIdAsync(product.Id, ct);
            await realtime.PublishAsync(tenant.TenantId, RealtimeEventNames.ProductUpdated, new
            {
                productId = product.Id,
                product = liveProduct
            }, ct: CancellationToken.None);
        }
        else
        {
            await realtime.PublishAsync(tenant.TenantId, RealtimeEventNames.ProductDeleted, new
            {
                productId = product.Id
            }, ct: CancellationToken.None);
        }
        await realtime.PublishAsync(tenant.TenantId, RealtimeEventNames.OwnerProductUpdated, new
        {
            product = new
            {
                id = product.Id,
                name = product.Name,
                sku = product.Sku,
                brand = request.BrandName ?? "",
                category = request.CategoryName ?? "",
                metal = request.Metal,
                purity = request.Purity,
                price = request.Price,
                mrp = request.Mrp,
                stock = product.Stock?.Available ?? 0,
                onHand = product.Stock?.OnHand ?? 0,
                createdAt = product.CreatedAt,
                isPublished = product.Status == "active",
                version = product.Xmin,
                imageMediaId = product.Images.OrderBy(i => i.Position)
                    .Select(i => (Guid?)i.MediaId).FirstOrDefault(),
                sourceOrderId = request.SourceOrderId,
                sourceConsumptionId = request.SourceConsumptionId
            }
        }, new RealtimeAudience(SellerId: sellerId), CancellationToken.None);
        await cache.InvalidateTagsAsync(CatalogCacheTags.ForTenant(tenant.TenantId));
        return new OwnerProductMutationDto(product.Id, product.Slug, product.Status, product.Xmin);
    }

    public async Task<OwnerProductMutationDto> SetPublicationAsync(
        Guid id,
        OwnerProductPublicationRequest request,
        CancellationToken ct)
    {
        var sellerId = await ActiveSellerIdAsync(ct);
        var isAdmin = current.IsInRole(Roles.Admin);
        var product = await catalog.Products.Include(p => p.Stock).FirstOrDefaultAsync(
            p => p.Id == id &&
                 p.TenantId == tenant.TenantId &&
                 (isAdmin || p.SellerId == sellerId) &&
                 p.DeletedAt == null, ct)
            ?? throw DomainException.NotFound("Product", id);

        if (product.Xmin != request.Version)
            throw DomainException.Conflict(
                "This product changed since it was opened. Refresh the stock list before changing its visibility.",
                "stale_product");

        var wasPublished = product.Status == "active";
        if (wasPublished == request.IsPublished)
            return new OwnerProductMutationDto(product.Id, product.Slug, product.Status, product.Xmin);

        var previousStatus = product.Status;
        product.Status = request.IsPublished ? "active" : "draft";
        product.UpdatedAt = clock.GetUtcNow().UtcDateTime;
        catalog.Entry(product).Property(p => p.Xmin).OriginalValue = request.Version;

        await unitOfWork.ExecuteAsync(async token =>
        {
            try
            {
                await catalog.SaveChangesAsync(token);
            }
            catch (DbUpdateConcurrencyException)
            {
                throw DomainException.Conflict(
                    "This product changed while its visibility was being updated. Refresh the stock list and try again.",
                    "stale_product");
            }
            await audit.WriteAsync(
                "catalog.product.publication.updated",
                "product",
                product.Id,
                new { status = previousStatus },
                new { status = product.Status },
                token);
            outbox.Enqueue(
                "Catalog.ProductChanged",
                "Product",
                product.Id,
                new
                {
                    productId = product.Id,
                    tenantId = tenant.TenantId,
                    change = request.IsPublished ? "published" : "unpublished"
                },
                tenant.TenantId);
        }, ct);

        if (request.IsPublished)
        {
            var liveProduct = await catalogRead.GetByIdAsync(product.Id, ct);
            await realtime.PublishAsync(
                tenant.TenantId,
                wasPublished ? RealtimeEventNames.ProductUpdated : RealtimeEventNames.ProductCreated,
                new { productId = product.Id, product = liveProduct },
                ct: CancellationToken.None);
        }
        else
        {
            await realtime.PublishAsync(
                tenant.TenantId,
                RealtimeEventNames.ProductDeleted,
                new { productId = product.Id },
                ct: CancellationToken.None);
        }

        await realtime.PublishAsync(
            tenant.TenantId,
            RealtimeEventNames.OwnerProductUpdated,
            new
            {
                product = new
                {
                    id = product.Id,
                    name = product.Name,
                    sku = product.Sku,
                    metal = product.Metal,
                    purity = product.Purity,
                    stock = product.Stock?.Available ?? 0,
                    onHand = product.Stock?.OnHand ?? 0,
                    isPublished = request.IsPublished,
                    version = product.Xmin,
                    imageMediaId = product.Images.OrderBy(i => i.Position)
                        .Select(i => (Guid?)i.MediaId).FirstOrDefault()
                }
            },
            new RealtimeAudience(SellerId: sellerId),
            CancellationToken.None);

        await cache.InvalidateTagsAsync(CatalogCacheTags.ForTenant(tenant.TenantId));
        return new OwnerProductMutationDto(product.Id, product.Slug, product.Status, product.Xmin);
    }

    public async Task ArchiveAsync(Guid id, CancellationToken ct)
    {
        if (!current.IsAdmin)
            throw DomainException.Forbidden("Only Super Admin can delete stock items.");
        var sellerId = await ActiveSellerIdAsync(ct);
        var product = await catalog.Products.FirstOrDefaultAsync(
            p => p.Id == id && p.SellerId == sellerId && p.DeletedAt == null, ct)
            ?? throw DomainException.NotFound("Product", id);
        var now = clock.GetUtcNow().UtcDateTime;
        var before = new { product.Status, product.DeletedAt };
        product.Status = "archived";
        product.DeletedAt = now;
        product.UpdatedAt = now;
        await unitOfWork.ExecuteAsync(async token =>
        {
            await catalog.SaveChangesAsync(token);
            await audit.WriteAsync("catalog.product.archived", "product", product.Id, before,
                new { product.Status, product.DeletedAt }, token);
            outbox.Enqueue("Catalog.ProductChanged", "Product", product.Id,
                new { productId = product.Id, tenantId = tenant.TenantId, change = "archived" }, tenant.TenantId);
        }, ct);
        await realtime.PublishAsync(tenant.TenantId, RealtimeEventNames.ProductDeleted, new
        {
            productId = product.Id
        }, ct: CancellationToken.None);
        await realtime.PublishAsync(tenant.TenantId, RealtimeEventNames.OwnerProductDeleted, new
        {
            productId = product.Id
        }, new RealtimeAudience(SellerId: sellerId), CancellationToken.None);
        await cache.InvalidateTagsAsync(CatalogCacheTags.ForTenant(tenant.TenantId));
    }

    public async Task AdjustStockAsync(StockAdjustmentRequest request, CancellationToken ct)
    {
        var sellerId = await ActiveSellerIdAsync(ct);
        if (request.Delta == 0 || request.Delta == int.MinValue || Math.Abs(request.Delta) > 1_000_000)
            throw DomainException.Validation("delta", "Stock adjustment must be non-zero and no larger than 1,000,000 units.");
        var reason = request.Reason?.Trim().ToLowerInvariant();
        if (reason is not ("restock" or "adjust" or "return" or "import"))
            throw DomainException.Validation("reason", "Reason must be restock, adjust, return, or import.");
        var ownsProduct = await catalog.Products.AsNoTracking().AnyAsync(
            p => p.Id == request.ProductId && p.SellerId == sellerId && p.DeletedAt == null, ct);
        if (!ownsProduct) throw DomainException.NotFound("Product", request.ProductId);
        var now = clock.GetUtcNow().UtcDateTime;
        await unitOfWork.ExecuteAsync(async token =>
        {
            var changed = await catalog.StockLevels
                .Where(s => s.ProductId == request.ProductId && s.OnHand + request.Delta >= s.Reserved && s.OnHand + request.Delta >= 0)
                .ExecuteUpdateAsync(setters => setters
                    .SetProperty(s => s.OnHand, s => s.OnHand + request.Delta)
                    .SetProperty(s => s.UpdatedAt, now), token);
            if (changed == 0)
                throw DomainException.Conflict("Stock cannot be reduced below reserved units.", "stock_reserved");
            catalog.StockMovements.Add(new StockMovement
            {
                Id = Guid.CreateVersion7(), ProductId = request.ProductId,
                OnHandDelta = request.Delta, Reason = reason, ActorId = current.UserId, CreatedAt = now
            });
            await catalog.SaveChangesAsync(token);
            await audit.WriteAsync("catalog.stock.adjusted", "product", request.ProductId, null,
                new { delta = request.Delta, reason }, token);
            outbox.Enqueue("Catalog.StockChanged", "Product", request.ProductId,
                new { productId = request.ProductId, tenantId = tenant.TenantId }, tenant.TenantId);
        }, ct);
        var stockState = await catalog.StockLevels.AsNoTracking()
            .Where(s => s.ProductId == request.ProductId)
            .Select(s => new { s.OnHand, s.Reserved })
            .SingleAsync(ct);
        await realtime.PublishAsync(tenant.TenantId, RealtimeEventNames.StockChanged, new
        {
            productId = request.ProductId,
            availableStock = stockState.OnHand - stockState.Reserved,
            stockState.OnHand,
            stockState.Reserved
        }, ct: CancellationToken.None);
        await cache.InvalidateTagsAsync(CatalogCacheTags.ForTenant(tenant.TenantId));
    }

    private async Task PersistExtendedStockFieldsAsync(Guid productId, OwnerProductUpsertRequest request, CancellationToken ct)
    {
        if (!catalog.Database.IsRelational()) return;
        await ErpSchemaBootstrap.EnsureAsync(catalog, ct);
        var staffName = await ErpSql.ResolveUserNameAsync(catalog, current.UserId, ct);
        var conn = catalog.Database.GetDbConnection();
        var close = conn.State != System.Data.ConnectionState.Open;
        if (close) await conn.OpenAsync(ct);
        try
        {
            var statusVal = string.IsNullOrWhiteSpace(request.StockStatus)
                ? (request.ReservedForCustomerId is { } cid && cid != Guid.Empty ? "reserved" : "available")
                : request.StockStatus.Trim().ToLowerInvariant();
            var stoneLinesJson = request.StoneLines is { ValueKind: JsonValueKind.Array } arr ? arr.GetRawText() : "[]";

            await using (var cmd = conn.CreateCommand())
            {
                cmd.CommandText = """
                    UPDATE catalog.products
                    SET item_name = COALESCE(NULLIF(@in, ''), item_name),
                        design_name = COALESCE(NULLIF(@dn, ''), design_name),
                        floor_name = COALESCE(NULLIF(@fl, ''), floor_name),
                        kaarigar_id = COALESCE(NULLIF(@kid, ''), kaarigar_id),
                        kaarigar_name = COALESCE(NULLIF(@kn, ''), kaarigar_name),
                        tare_weight1_mg = COALESCE(CAST(@t1 AS integer), tare_weight1_mg),
                        tare_weight2_mg = COALESCE(CAST(@t2 AS integer), tare_weight2_mg),
                        stone_count = COALESCE(CAST(@scnt AS integer), stone_count),
                        stone_weight_mg = COALESCE(CAST(@swmg AS integer), stone_weight_mg),
                        stone_rate_minor = COALESCE(CAST(@srate AS bigint), stone_rate_minor),
                        stone_lines = CAST(@slines AS jsonb),
                        wastage_percent = COALESCE(CAST(@wa AS double precision), wastage_percent),
                        stock_status = @st,
                        reserved_for_customer_id = @rcid,
                        reserved_order_id = @roid,
                        source_order_kind = COALESCE(NULLIF(@sk, ''), source_order_kind),
                        source_order_id = COALESCE(NULLIF(CAST(@soid AS text), ''), source_order_id),
                        source_consumption_id = COALESCE(NULLIF(CAST(@scid AS text), ''), source_consumption_id),
                        batch_id = COALESCE(@bid, batch_id),
                        batch_number = COALESCE(NULLIF(@bn, ''), batch_number),
                        created_by_user_id = COALESCE(created_by_user_id, @uid),
                        created_by_name = CASE WHEN created_by_name = '' THEN @uname ELSE created_by_name END,
                        huid = COALESCE(NULLIF(@huid, ''), huid),
                        dynamic_live_pricing = COALESCE(CAST(@dlp AS boolean), dynamic_live_pricing)
                    WHERE id = @pid;
                    """;
                ErpSql.AddParam(cmd, "in", request.ItemName ?? request.Family);
                ErpSql.AddParam(cmd, "dn", request.DesignName ?? request.CategoryName);
                ErpSql.AddParam(cmd, "fl", request.FloorName ?? "");
                ErpSql.AddParam(cmd, "kid", request.KaarigarId ?? "");
                ErpSql.AddParam(cmd, "kn", request.KaarigarName ?? "");
                ErpSql.AddParam(cmd, "t1", request.TareWeight1Mg);
                ErpSql.AddParam(cmd, "t2", request.TareWeight2Mg);
                ErpSql.AddParam(cmd, "scnt", request.StoneCount);
                ErpSql.AddParam(cmd, "swmg", request.StoneWeightMg);
                ErpSql.AddParam(cmd, "srate", request.StoneRateMinor);
                ErpSql.AddParam(cmd, "slines", stoneLinesJson);
                ErpSql.AddParam(cmd, "wa", request.WastagePercent);
                ErpSql.AddParam(cmd, "st", statusVal);
                ErpSql.AddParam(cmd, "rcid", request.ReservedForCustomerId);
                ErpSql.AddParam(cmd, "roid", request.ReservedOrderId);
                ErpSql.AddParam(cmd, "sk", request.SourceOrderKind ?? "");
                ErpSql.AddParam(cmd, "soid", request.SourceOrderId);
                ErpSql.AddParam(cmd, "scid", request.SourceConsumptionId);
                ErpSql.AddParam(cmd, "bid", request.BatchId);
                ErpSql.AddParam(cmd, "bn", request.BatchNumber ?? "");
                ErpSql.AddParam(cmd, "uid", current.UserId);
                ErpSql.AddParam(cmd, "uname", staffName);
                ErpSql.AddParam(cmd, "huid", request.Huid ?? "");
                ErpSql.AddParam(cmd, "dlp", request.DynamicLivePricing);
                ErpSql.AddParam(cmd, "pid", productId);
                await cmd.ExecuteNonQueryAsync(ct);
                HiddenProductStatusCache.Invalidate(tenant.TenantId);
                await cache.InvalidateTagsAsync(CatalogCacheTags.ForTenant(tenant.TenantId));
            }

            if (request.SourceConsumptionId is { } consId && consId != Guid.Empty)
            {
                await using var linkCmd = conn.CreateCommand();
                linkCmd.CommandText = "UPDATE workshop.consumption_logs SET pushed_to_stock_product_id = @pid WHERE id = @cid";
                ErpSql.AddParam(linkCmd, "pid", productId);
                ErpSql.AddParam(linkCmd, "cid", consId);
                await linkCmd.ExecuteNonQueryAsync(ct);
            }
        }
        finally
        {
            if (close) await conn.CloseAsync();
        }
    }

    private async Task<OwnerProductUpsertRequest> EnsureReferencesAsync(OwnerProductUpsertRequest request, Guid sellerId, CancellationToken ct)
    {
        var brandId = request.BrandId;
        if (brandId == Guid.Empty && !string.IsNullOrWhiteSpace(request.BrandName))
        {
            var brandName = request.BrandName.Trim();
            var brandSlug = Slug(brandName);
            if (brandSlug.Length == 0) brandSlug = "brand";
            var existingBrand = await catalog.Brands
                .FirstOrDefaultAsync(b => b.Slug == brandSlug || b.Name.ToLower() == brandName.ToLower(), ct);
            if (existingBrand is not null)
            {
                brandId = existingBrand.Id;
            }
            else
            {
                var createdBrand = new Brand
                {
                    Id = Guid.CreateVersion7(),
                    TenantId = tenant.TenantId,
                    Name = brandName,
                    Slug = brandSlug
                };
                catalog.Brands.Add(createdBrand);
                await catalog.SaveChangesAsync(ct);
                brandId = createdBrand.Id;
            }
        }
        else if (!await catalog.Brands.AnyAsync(b => b.Id == brandId, ct))
        {
            throw DomainException.Validation("brandId", "Brand does not exist for this store.");
        }

        var categoryId = request.CategoryId;
        if (categoryId == Guid.Empty && !string.IsNullOrWhiteSpace(request.CategoryName))
        {
            var catName = request.CategoryName.Trim();
            var catSlug = Slug(catName);
            if (catSlug.Length == 0) catSlug = "jewellery";
            var existingCat = await catalog.Categories
                .FirstOrDefaultAsync(c => c.Slug == catSlug || c.Name.ToLower() == catName.ToLower(), ct);
            if (existingCat is not null)
            {
                categoryId = existingCat.Id;
            }
            else
            {
                var count = await catalog.Categories.CountAsync(ct);
                var createdCat = new Category
                {
                    Id = Guid.CreateVersion7(),
                    TenantId = tenant.TenantId,
                    Name = catName,
                    Slug = catSlug,
                    IconEmoji = "✨",
                    DisplayOrder = count + 1,
                    IsVisible = true
                };
                catalog.Categories.Add(createdCat);
                await catalog.SaveChangesAsync(ct);
                categoryId = createdCat.Id;
            }
        }
        else if (!await catalog.Categories.AnyAsync(c => c.Id == categoryId, ct))
        {
            throw DomainException.Validation("categoryId", "Category does not exist for this store.");
        }

        request = request with { BrandId = brandId, CategoryId = categoryId };

        if (request.ImageMediaIds.Length == 0) return request;
        var ids = request.ImageMediaIds.Distinct().ToArray();
        if (ids.Length != request.ImageMediaIds.Length)
            throw DomainException.Validation("imageMediaIds", "An image may only be listed once.");
        var mediaCount = await platform.MediaAssets.CountAsync(m => ids.Contains(m.Id) &&
            m.TenantId == tenant.TenantId && m.SellerId == sellerId && m.Purpose == "product" &&
            m.Status == "ready" && !m.IsPrivate, ct);
        if (mediaCount != ids.Length && catalog.Database.IsRelational())
        {
            var mediaIds = await platform.MediaAssets
                .Where(m => ids.Contains(m.Id) && m.TenantId == tenant.TenantId && m.SellerId == sellerId && m.Purpose == "product" && m.Status == "ready" && !m.IsPrivate)
                .Select(m => m.Id).ToListAsync(ct);

            // Also accept binary media uploaded directly via /api/images or /api/images/base64.
            var binaryIds = new HashSet<Guid>();
            var conn = catalog.Database.GetDbConnection();
            var shouldClose = conn.State != System.Data.ConnectionState.Open;
            if (shouldClose) await conn.OpenAsync(ct);
            try
            {
                await using var cmd = conn.CreateCommand();
                cmd.CommandText = "SELECT id FROM catalog.binary_media WHERE id = ANY(@ids)";
                var p = cmd.CreateParameter();
                p.ParameterName = "ids";
                p.Value = ids;
                cmd.Parameters.Add(p);
                await using var r = await cmd.ExecuteReaderAsync(ct);
                while (await r.ReadAsync(ct)) binaryIds.Add(r.GetGuid(0));
            }
            finally
            {
                if (shouldClose) await conn.CloseAsync();
            }

            var validCount = ids.Count(id => binaryIds.Contains(id) || mediaIds.Contains(id));
            if (validCount != ids.Length)
                throw DomainException.Validation("imageMediaIds", "Every image must be a ready product image uploaded by this seller.");
        }
        if (!catalog.Database.IsRelational() && mediaCount != ids.Length)
            throw DomainException.Validation("imageMediaIds", "Every image must be a ready product image uploaded by this seller.");
        return request;
    }

    private async Task<string> UniqueSlugAsync(string value, Guid? exceptId, CancellationToken ct)
    {
        if (value.Length == 0) throw DomainException.Validation("name", "Name must include letters or numbers.");
        var slug = value;
        for (var suffix = 2; await catalog.Products.AnyAsync(p => p.DeletedAt == null && p.Slug == slug && p.Id != exceptId, ct); suffix++)
            slug = $"{value}-{suffix}";
        return slug;
    }

    private async Task EnsureSkuAvailableAsync(string sku, Guid? exceptId, CancellationToken ct)
    {
        var normalized = sku.Trim().ToUpperInvariant();
        var exists = await catalog.Products.AnyAsync(p => p.DeletedAt == null && p.Sku == normalized && p.Id != exceptId, ct);
        if (exists) throw DomainException.Conflict("SKU is already used by another active product.", "duplicate_sku");
    }

    private static Product MakeProduct(OwnerProductUpsertRequest request, Guid id, Guid sellerId, string slug, DateTime now)
    {
        var product = new Product
        {
            Id = id, TenantId = Guid.Empty, SellerId = sellerId, CreatedAt = now, UpdatedAt = now,
            Status = "draft"
        };
        ApplyProduct(product, request, slug, now);
        product.Images = request.ImageMediaIds.Select((mediaId, position) => new ProductImage
        {
            Id = Guid.CreateVersion7(), ProductId = id, MediaId = mediaId, Position = position
        }).ToList();
        product.Variants = MakeVariants(id, request);
        product.WholesalePriceTiers = request.WholesalePriceTiers.Select(t => new WholesalePriceTier
        {
            Id = Guid.CreateVersion7(), ProductId = id,
            MinimumQuantity = t.MinimumQuantity, UnitPriceMinor = ToMinor(t.UnitPrice)
        }).ToList();
        product.Specs = request.Specs.Select((s, index) => new ProductSpec
        {
            Id = Guid.CreateVersion7(), ProductId = id,
            FieldKey = s.Key.Trim(), FieldValue = s.Value.Trim(), Position = index
        }).ToList();
        return product;
    }

    private static void ApplyProduct(Product product, OwnerProductUpsertRequest request, string slug, DateTime now)
    {
        product.BrandId = request.BrandId;
        product.CategoryId = request.CategoryId;
        product.Name = request.Name.Trim();
        product.Sku = request.Sku.Trim().ToUpperInvariant();
        product.Slug = slug;
        product.SeoTitle = request.Name.Trim();
        product.Description = request.Description.Trim();
        product.PriceMinor = ToMinor(request.Price);
        product.MrpMinor = ToMinor(request.Mrp);
        if (!string.IsNullOrWhiteSpace(request.HsnCode))
            product.HsnCode = request.HsnCode.Trim().Length > 20 ? request.HsnCode.Trim()[..20] : request.HsnCode.Trim();
        product.GrossWeightMg = request.GrossWeightMg is > 0 ? request.GrossWeightMg : null;
        product.NetWeightMg = request.NetWeightMg is > 0 ? request.NetWeightMg : null;
        product.StoneValueMinor = request.StoneValueMinor is >= 0 ? request.StoneValueMinor.Value : 0;
        var mcKind = request.MakingChargeKind?.Trim().ToLowerInvariant();
        if (mcKind is "percent" or "per_gram" or "flat" && request.MakingChargeValue is >= 0)
        {
            product.MakingChargeKind = mcKind;
            product.MakingChargeValue = request.MakingChargeValue;
        }
        else
        {
            product.MakingChargeKind = null;
            product.MakingChargeValue = null;
        }
        product.MinimumOrderQuantity = request.MinimumOrderQuantity;
        product.DeliveryDays = request.DeliveryDays;
        product.Family = request.Family.Trim();
        product.Style = request.Style.Trim();
        product.Metal = request.Metal.Trim();
        product.Purity = request.Purity.Trim();
        product.Audience = request.Audience.Trim();
        product.Occasions = request.Occasions.Select(x => x.Trim()).Where(x => x.Length > 0).Distinct(StringComparer.OrdinalIgnoreCase).ToArray();
        product.Highlights = request.Highlights.Select(x => x.Trim()).Where(x => x.Length > 0).ToArray();
        product.SearchText = string.Join(' ', new[] { product.Name, product.Sku, product.Family, product.Style,
            product.Metal, product.Purity, product.Audience, string.Join(' ', product.Occasions) });
        if (request.Rating is >= 1 and <= 5 && product.ReviewCount == 0)
        {
            var rating = (int)Math.Round(request.Rating.Value, MidpointRounding.AwayFromZero);
            rating = Math.Clamp(rating, 1, 5);
            product.RatingSum = rating;
            product.ReviewCount = 1;
        }
        product.UpdatedAt = now;
    }

    private static List<ProductVariant> MakeVariants(Guid productId, OwnerProductUpsertRequest request) =>
        request.Sizes.Select((v, i) => new ProductVariant
        {
            Id = Guid.CreateVersion7(), ProductId = productId, Kind = "size", Name = v.Name.Trim(), Position = i
        }).Concat(request.Shades.Select((v, i) => new ProductVariant
        {
            Id = Guid.CreateVersion7(), ProductId = productId, Kind = "shade", Name = v.Name.Trim(),
            SwatchHex = v.SwatchHex, Position = i
        })).ToList();

    private static void Validate(OwnerProductUpsertRequest request, bool requireVersion)
    {
        if (string.IsNullOrWhiteSpace(request.Name) || request.Name.Trim().Length > 300)
            throw DomainException.Validation("name", "Name is required and must be at most 300 characters.");
        if (string.IsNullOrWhiteSpace(request.Sku) || request.Sku.Trim().Length > 100)
            throw DomainException.Validation("sku", "SKU is required and must be at most 100 characters.");
        if (request.Description is null || request.Description.Length > 20_000)
            throw DomainException.Validation("description", "Description must be at most 20,000 characters.");
        if (request.Price <= 0 || request.Price > long.MaxValue / 100 ||
            request.Mrp < request.Price || request.Mrp > long.MaxValue / 100)
            throw DomainException.Validation("price", "Price must be positive and MRP must be at least the price.");
        if (request.MinimumOrderQuantity < 1) throw DomainException.Validation("minimumOrderQuantity", "MOQ must be at least one.");
        if (request.InitialStock < 0) throw DomainException.Validation("initialStock", "Stock cannot be negative.");
        if (request.DeliveryDays is < 0 or > 365) throw DomainException.Validation("deliveryDays", "Delivery days must be between 0 and 365.");
        if (request.Occasions is null || request.Highlights is null || request.ImageMediaIds is null ||
            request.Sizes is null || request.Shades is null || request.WholesalePriceTiers is null || request.Specs is null)
            throw DomainException.Validation("product", "Product lists and specs cannot be null.");
        if (request.Occasions.Length > 20 || request.Highlights.Length > 20 || request.ImageMediaIds.Length > 20 ||
            request.Sizes.Length > 50 || request.Shades.Length > 50)
            throw DomainException.Validation("product", "A product may have at most 20 occasions, highlights, and images.");
        if (request.Specs.Count > 50 || request.Specs.Any(x => string.IsNullOrWhiteSpace(x.Key) || x.Key.Length > 100 || x.Value is null || x.Value.Length > 500) ||
            request.Specs.Keys.Distinct(StringComparer.OrdinalIgnoreCase).Count() != request.Specs.Count)
            throw DomainException.Validation("specs", "Product specs exceed the allowed key or value limits.");
        if (request.Occasions.Any(x => string.IsNullOrWhiteSpace(x) || x.Length > 100) ||
            request.Highlights.Any(x => string.IsNullOrWhiteSpace(x) || x.Length > 500))
            throw DomainException.Validation("product", "Occasions or highlights contain an empty or oversized value.");
        if (request.Sizes.Any(v => v is null || string.IsNullOrWhiteSpace(v.Name) || v.Name.Length > 200) ||
            request.Shades.Any(v => v is null || string.IsNullOrWhiteSpace(v.Name) || v.Name.Length > 200 ||
                (v.SwatchHex is not null && (v.SwatchHex.Length != 7 || v.SwatchHex[0] != '#' ||
                    !v.SwatchHex.AsSpan(1).ToString().All(Uri.IsHexDigit)))) ||
            request.Sizes.Select(v => v.Name).Distinct(StringComparer.OrdinalIgnoreCase).Count() != request.Sizes.Length ||
            request.Shades.Select(v => v.Name).Distinct(StringComparer.OrdinalIgnoreCase).Count() != request.Shades.Length)
            throw DomainException.Validation("variants", "Variant names and colour swatches are invalid.");
        if (request.WholesalePriceTiers.Any(t => t is null))
            throw DomainException.Validation("wholesalePriceTiers", "Price tiers cannot contain null values.");
        if (requireVersion && request.Version is null) throw DomainException.Validation("version", "Version is required to update a product.");
        var lastQuantity = 0;
        var previousPrice = ToMinor(request.Price);
        foreach (var tier in request.WholesalePriceTiers.OrderBy(t => t.MinimumQuantity))
        {
            if (tier.MinimumQuantity <= lastQuantity || tier.MinimumQuantity < Math.Max(2, request.MinimumOrderQuantity) ||
                tier.UnitPrice <= 0 || tier.UnitPrice > long.MaxValue / 100 || ToMinor(tier.UnitPrice) >= previousPrice)
                throw DomainException.Validation("wholesalePriceTiers", "Tier quantities must increase from MOQ and each tier price must be lower than the preceding price.");
            lastQuantity = tier.MinimumQuantity;
            previousPrice = ToMinor(tier.UnitPrice);
        }
    }

    private async Task<Guid> ActiveSellerIdAsync(CancellationToken ct)
    {
        if (!current.IsSeller || current.SellerId is not { } sellerId)
            throw DomainException.Forbidden("An active seller account is required.");
        var seller = await sellerDirectory.GetSellerAsync(sellerId, ct);
        if (seller is null || seller.Status != "active")
            throw DomainException.Forbidden("This seller account is not active.");
        return sellerId;
    }

    private static long ToMinor(long rupees) => checked(rupees * 100);
    private static long WholeRupees(long minor) => checked((long)Math.Round(minor / 100m, MidpointRounding.AwayFromZero));

    private static string Slug(string value)
    {
        var chars = value.Trim().ToLowerInvariant().Select(c => char.IsLetterOrDigit(c) ? c : '-').ToArray();
        var slug = new string(chars);
        while (slug.Contains("--", StringComparison.Ordinal)) slug = slug.Replace("--", "-", StringComparison.Ordinal);
        return slug.Trim('-');
    }
}
