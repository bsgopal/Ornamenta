using Catalog.Data.Entities;

namespace Catalog.Pricing;

/// <summary>
/// Live valuation for weight-based jewellery (design §5.3).
///
/// The storefront card, the cart and checkout must quote the same number for
/// the same product, so they all go through this one formula. The price is
/// recomputed from the newest <c>catalog.gold_rates</c> row on every read —
/// nothing is frozen when the product is published — which is what keeps
/// yesterday's rate out of today's order.
/// </summary>
public static class WeightBasedPricing
{
    /// <summary>
    /// Picks the rate to value a product with.
    ///
    /// Resolution order: exact (metal, purity) → newest rate for that metal →
    /// for stone-set pieces listed under <c>DIAMOND</c>, the gold they are set
    /// in (there is no diamond bullion rate, but the metal value still comes
    /// from the gold). Returns <c>null</c> when the shop has published no
    /// usable rate at all, which is the only case checkout should refuse.
    /// </summary>
    public static long? RatePerGramMinor(LiveRateBook rates, string metal, string purity)
        => rates.For(metal, purity);

    /// <summary>
    /// Metal + making charge + stones, in minor units and rounded to whole
    /// rupees — matching what the storefront card shows.
    /// </summary>
    public static long? PriceMinor(
        double netGrams,
        double wastagePercent,
        long ratePerGramMinor,
        string? makingChargeKind,
        long? makingChargeValue,
        long stoneValueMinor)
    {
        if (netGrams <= 0 || ratePerGramMinor <= 0) return null;

        var effectiveGrams = netGrams * (1.0 + wastagePercent / 100.0);
        var metalMinor = effectiveGrams * ratePerGramMinor;
        var makingMinor = makingChargeKind?.Trim().ToLowerInvariant() switch
        {
            "flat" => (double)(makingChargeValue ?? 0),
            // making_charge_value is stored in basis points for a percentage.
            "percent" => metalMinor * (makingChargeValue ?? 0) / 10_000.0,
            _ => netGrams * (makingChargeValue ?? 0), // per_gram
        };

        var total = metalMinor + makingMinor + stoneValueMinor;
        if (total <= 0) return null;
        return (long)Math.Round(total / 100.0, MidpointRounding.AwayFromZero) * 100L;
    }

    /// <summary>Applies the product's <c>discount_bps</c> the same way the card does.</summary>
    public static long ApplyDiscount(long computedMinor, int discountBps)
    {
        var bps = Math.Clamp(discountBps, 0, 9_999);
        if (bps == 0) return computedMinor;
        return (long)Math.Round(
            (decimal)computedMinor * (10_000 - bps) / 10_000m,
            0,
            MidpointRounding.AwayFromZero);
    }

    /// <summary>
    /// Whole rupees, as the storefront DTO reports it. Checkout rounds the same
    /// way so a card showing ₹1,23,456 never charges ₹1,23,455.
    /// </summary>
    public static long RoundToRupees(long minor) =>
        (long)Math.Round(minor / 100m, MidpointRounding.AwayFromZero) * 100L;
}

/// <summary>Newest-first snapshot of <c>catalog.gold_rates</c>.</summary>
public sealed class LiveRateBook
{
    private readonly Dictionary<(string Metal, string Purity), long> _exact = new();
    private readonly Dictionary<string, long> _byMetal = new();

    public static LiveRateBook From(IEnumerable<GoldRate> rows)
    {
        var book = new LiveRateBook();
        foreach (var row in rows) // caller passes newest EffectiveAt first
        {
            var metal = NormalizeMetal(row.Metal);
            if (metal.Length == 0 || row.RatePerGramMinor <= 0) continue;
            var purity = row.Karat.Trim().ToLowerInvariant();
            book._exact.TryAdd((metal, purity), row.RatePerGramMinor);
            book._byMetal.TryAdd(metal, row.RatePerGramMinor);
        }
        return book;
    }

    public long? For(string metal, string purity)
    {
        var m = NormalizeMetal(metal);
        if (m.Length == 0) return null;
        if (TryLookup(m, purity, out var rate)) return rate;
        // Diamond jewellery is priced off the gold it is set in.
        if (m == "diamond") return TryLookup("gold", purity, out var gold) ? gold : null;
        return null;
    }

    private bool TryLookup(string metal, string purity, out long rate)
    {
        if (_exact.TryGetValue((metal, purity.Trim().ToLowerInvariant()), out rate)) return true;
        return _byMetal.TryGetValue(metal, out rate);
    }

    /// <summary>Product <c>metal</c> is free text ("GOLD", "Rose Gold") while rates are keyed on three families.</summary>
    public static string NormalizeMetal(string? metal)
    {
        var m = (metal ?? "").Trim().ToLowerInvariant();
        if (m.Contains("platinum")) return "platinum";
        if (m.Contains("silver")) return "silver";
        if (m.Contains("gold")) return "gold";
        if (m.Contains("diamond")) return "diamond";
        return m;
    }
}
