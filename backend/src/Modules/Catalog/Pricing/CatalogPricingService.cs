using System.Text.Json;
using BuildingBlocks.Data;
using BuildingBlocks.Data.Platform;
using BuildingBlocks.Security;
using BuildingBlocks.Storage;
using Catalog.Contracts;
using Catalog.Data;
using Catalog.Data.Entities;
using Microsoft.EntityFrameworkCore;

namespace Catalog.Pricing;

/// <summary>Batch-shaped read port used by Ordering; keeps module table access inside Catalog.</summary>
public sealed class CatalogPricingService(
    CatalogDbContext catalog,
    PlatformDbContext platform,
    ITenantContext tenant,
    IObjectStorage storage) : ICatalogPricing
{
    public async Task<IReadOnlyDictionary<Guid, ProductQuote>> GetQuotesAsync(
        IReadOnlyCollection<Guid> productIds, CancellationToken cancellationToken = default)
    {
        if (productIds.Count == 0) return new Dictionary<Guid, ProductQuote>();
        var ids = productIds.Distinct().ToArray();
        var products = await catalog.Products.AsNoTracking()
            .Where(p => ids.Contains(p.Id) && p.Status == "active" && p.DeletedAt == null)
            .Include(p => p.Brand)
            .Include(p => p.Stock)
            .Include(p => p.Variants)
            .Include(p => p.WholesalePriceTiers)
            .Include(p => p.Images)
            .AsSplitQuery()
            .ToListAsync(cancellationToken);

        var imageIds = products.Select(p => p.Images.OrderBy(i => i.Position).Select(i => (Guid?)i.MediaId).FirstOrDefault())
            .Where(id => id.HasValue).Select(id => id!.Value).Distinct().ToArray();
        var media = await platform.MediaAssets.AsNoTracking()
            .Where(m => imageIds.Contains(m.Id) && m.TenantId == tenant.TenantId && !m.IsPrivate && m.Status == "ready")
            .Select(m => new { m.Id, m.StorageKey, m.Variants })
            .ToListAsync(cancellationToken);
        var imageUrls = new Dictionary<Guid, string>();
        foreach (var asset in media)
        {
            try
            {
                using var json = JsonDocument.Parse(asset.Variants);
                imageUrls[asset.Id] = json.RootElement.TryGetProperty("medium", out var medium) && medium.ValueKind == JsonValueKind.String
                    ? medium.GetString()!
                    : storage.GetPublicUrl(asset.StorageKey);
            }
            catch (JsonException)
            {
                imageUrls[asset.Id] = storage.GetPublicUrl(asset.StorageKey);
            }
        }

        var valuation = await ValueWeightBasedAsync(products, cancellationToken);

        return products.ToDictionary(p => p.Id, p =>
        {
            // null when the product has no live valuation: every fixed-price
            // line, and any weight-based line that is static or has no rate yet.
            // Dereferencing it made adding those products to the cart a 500.
            var live = valuation.GetValueOrDefault(p.Id);
            return new ProductQuote(
                p.Id,
                p.TenantId,
                p.SellerId,
                p.Name,
                p.Brand?.Name ?? "",
                p.Sku,
                p.HsnCode,
                p.PricingMode,
                live?.Price ?? p.PriceMinor,
                live?.Mrp ?? p.MrpMinor,
                p.MinimumOrderQuantity,
                p.DeliveryDays,
                p.Stock?.Available ?? 0,
                p.Stock?.TrackInventory ?? false,
                p.WholesalePriceTiers.OrderBy(t => t.MinimumQuantity)
                    .Select(t => new WholesalePriceQuote(t.MinimumQuantity, t.UnitPriceMinor)).ToArray(),
                p.Variants.Where(v => v.Kind == "size").Select(v => v.Name).ToArray(),
                p.Variants.Where(v => v.Kind == "shade").Select(v => v.Name).ToArray(),
                p.NetWeightMg,
                p.StoneValueMinor,
                p.MakingChargeKind,
                p.MakingChargeValue,
                p.Metal,
                p.Purity,
                p.Images.OrderBy(i => i.Position).Select(i => imageUrls.GetValueOrDefault(i.MediaId)).FirstOrDefault(),
                live?.Rate);
        });
    }

    /// <summary>
    /// Re-values weight-based lines from the shop's newest published rate
    /// (design §5.3).
    ///
    /// The storefront already does this when it draws a card. Without it the
    /// cart would either quote a stale published price or — before this
    /// existed — refuse the line outright no matter how current the rate was,
    /// which is what stopped every order on the shop.
    /// </summary>
    private async Task<Dictionary<Guid, LiveValuation>> ValueWeightBasedAsync(
        IReadOnlyList<Product> products, CancellationToken cancellationToken)
    {
        var result = new Dictionary<Guid, LiveValuation>();
        var targets = products.Where(p => p.PricingMode == "weight_based").ToList();
        if (targets.Count == 0) return result;

        var rateRows = await catalog.GoldRates.AsNoTracking()
            .OrderByDescending(r => r.EffectiveAt)
            .ToListAsync(cancellationToken);
        var rates = LiveRateBook.From(rateRows);

        var extras = await ReadValuationInputsAsync(targets, cancellationToken);
        foreach (var p in targets)
        {
            if (!extras.TryGetValue(p.Id, out var ext) || !ext.Dynamic) continue;

            var rate = WeightBasedPricing.RatePerGramMinor(rates, p.Metal, p.Purity);
            if (rate is not long rateMinor || rateMinor <= 0) continue;

            var computed = WeightBasedPricing.PriceMinor(
                ext.NetGrams,
                ext.WastagePercent,
                rateMinor,
                ext.MakingChargeKind,
                ext.MakingChargeValue,
                ext.StoneValueMinor);
            if (computed is not long computedMinor || computedMinor <= 0) continue;

            result[p.Id] = new LiveValuation(
                WeightBasedPricing.RoundToRupees(
                    WeightBasedPricing.ApplyDiscount(computedMinor, p.DiscountBps)),
                computedMinor,
                rateMinor);
        }
        return result;
    }

    /// <summary>
    /// Wastage and the dynamic-pricing switch live on the table but not on the
    /// mapped entity, so they are read the same way the storefront read does.
    /// </summary>
    private async Task<Dictionary<Guid, ValuationInputs>> ReadValuationInputsAsync(
        IReadOnlyList<Product> targets, CancellationToken cancellationToken)
    {
        var map = new Dictionary<Guid, ValuationInputs>();

        if (!catalog.Database.IsRelational())
        {
            foreach (var p in targets)
            {
                map[p.Id] = new ValuationInputs(
                    (p.NetWeightMg ?? 0) / 1000.0,
                    0,
                    p.MakingChargeKind ?? "per_gram",
                    p.MakingChargeValue ?? 0,
                    p.StoneValueMinor,
                    true);
            }
            return map;
        }

        var conn = catalog.Database.GetDbConnection();
        var shouldClose = conn.State != System.Data.ConnectionState.Open;
        if (shouldClose) await conn.OpenAsync(cancellationToken);
        try
        {
            await using var cmd = conn.CreateCommand();
            cmd.CommandText = """
                SELECT id, COALESCE(net_weight_mg,0), COALESCE(wastage_percent,0),
                       COALESCE(making_charge_kind,'per_gram'), COALESCE(making_charge_value,0),
                       COALESCE(stone_value_minor,0), COALESCE(dynamic_live_pricing,true)
                FROM catalog.products
                WHERE id = ANY(@ids)
                """;
            var param = cmd.CreateParameter();
            param.ParameterName = "ids";
            param.Value = targets.Select(p => p.Id).ToArray();
            cmd.Parameters.Add(param);

            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            while (await reader.ReadAsync(cancellationToken))
            {
                map[reader.GetGuid(0)] = new ValuationInputs(
                    reader.GetInt32(1) / 1000.0,
                    reader.GetDouble(2),
                    reader.GetString(3),
                    reader.GetInt64(4),
                    reader.GetInt64(5),
                    reader.IsDBNull(6) || reader.GetBoolean(6));
            }
        }
        finally
        {
            if (shouldClose) await conn.CloseAsync();
        }
        return map;
    }

    private sealed record ValuationInputs(
        double NetGrams,
        double WastagePercent,
        string MakingChargeKind,
        long MakingChargeValue,
        long StoneValueMinor,
        bool Dynamic);

    private sealed record LiveValuation(long? Price, long? Mrp, long? Rate);
}
