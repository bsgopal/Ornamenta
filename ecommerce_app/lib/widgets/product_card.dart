import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'editorial_motion.dart';

import '../core/models/erp_models.dart';
import '../core/product.dart';
import '../core/pricing.dart';
import '../core/store/erp_store.dart';

/// A restrained rating mark that suits a jewellery product tile.
class RatingChip extends StatelessWidget {
  final double rating;
  final int reviewCount;
  final bool compact;

  const RatingChip({
    super.key,
    required this.rating,
    this.reviewCount = 0,
    this.compact = true,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
          decoration: BoxDecoration(
            color: AppPalette.surfaceMuted,
            border: Border.all(color: AppPalette.border),
            borderRadius: AppRadius.allSm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.star_rounded,
                size: 10,
                color: AppPalette.goldDark,
              ),
              const SizedBox(width: 1.5),
              Text(
                rating.toStringAsFixed(1),
                style: const TextStyle(
                  color: AppPalette.textPrimary,
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
        if (!compact && reviewCount > 0) ...[
          const SizedBox(width: AppSpacing.xs),
          Text(
            '($reviewCount)',
            style: AppTypography.caption.copyWith(
              fontSize: 9.5,
              color: AppPalette.textHint,
            ),
          ),
        ],
      ],
    );
  }
}

/// Small pill used for Bestseller / New In / discount, as on Ajio and Myntra.
class ProductBadge extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;

  const ProductBadge({
    super.key,
    required this.label,
    this.background = AppPalette.gold,
    this.foreground = AppPalette.onGold,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.allXs,
      ),
      child: Text(
        label.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: foreground,
          fontSize: 8,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          height: 1.1,
        ),
      ),
    );
  }
}

/// Wishlist heart that toggles in place.
///
/// §11.5: the icon-only control carries a semantics label and a 44×44 hit
/// area (the visible disc stays small); the toggle ticks haptically (§16.4).
class WishlistButton extends StatelessWidget {
  final bool liked;
  final VoidCallback? onTap;
  final Color activeColor;

  const WishlistButton({
    super.key,
    required this.liked,
    this.onTap,
    this.activeColor = AppPalette.error,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: liked ? 'Remove from wishlist' : 'Add to wishlist',
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap?.call();
        },
        customBorder: const CircleBorder(),
        child: SizedBox(
          height: 44,
          width: 44,
          child: Center(
            child: Material(
              color: Colors.white.withValues(alpha: 0.94),
              shape: const CircleBorder(),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  liked ? Icons.favorite : Icons.favorite_border,
                  size: 16,
                  color: liked ? activeColor : AppPalette.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Jewellery tile with a clear product photograph, restrained details and price.
class ProductCard extends StatefulWidget {
  final Product product;
  final VoidCallback? onTap;
  final VoidCallback? onWishlist;

  /// When set the heart is driven entirely by the caller (the shared store),
  /// so a save made here shows up on the wishlist screen and the detail page.
  /// Leave it null for a standalone card that keeps its own state.
  final bool? liked;
  final Color primaryColor;
  final Color accentColor;

  /// Currency symbol from the business config, so every price respects it.
  final String currency;
  final String? badgeOverride;

  /// Cards are compact inside dense grids; set false for a roomier rail.
  /// The card keeps only identity + price + rating — SKU, MOQ, bulk tiers,
  /// stock and added-date lines live on the detail page so the photograph
  /// owns as much of the tile as possible.
  final bool showRating;

  /// Mirrors the business rule. When false the card shows a "Contact for
  /// Price" prompt instead of any figures.
  final bool showPrice;

  /// Starts the product photo carousel after its normal interval. Used on the
  /// Home rails so shoppers can preview the available product views in place.
  final bool autoSlideImages;

  final VoidCallback? onQuickAdd;

  /// Tanishq-style flush tile for the full-bleed catalogue grid: no border,
  /// radius or inset — the photograph runs edge to edge and owns the cell.
  final bool flush;

  /// Optional storefront card visibility configuration (set by owner when publishing).
  final StorefrontCardDisplayConfig? cardDisplay;
  final String imageFrameEffect;

  const ProductCard({
    super.key,
    required this.product,
    required this.primaryColor,
    required this.accentColor,
    this.currency = '₹',
    this.badgeOverride,
    this.onTap,
    this.onWishlist,
    this.liked,
    this.showRating = true,
    this.showPrice = true,
    this.autoSlideImages = false,
    this.onQuickAdd,
    this.flush = false,
    this.cardDisplay,
    this.imageFrameEffect = 'none',
  });

  /// Height reserved for everything below the photograph.
  ///
  /// Every grid and every rail must derive its cell height from this single
  /// number. When each call site guessed its own value the tiles came out at
  /// different heights — and the compact home rail reserved only 172px where
  /// the content needs ~196px, so the tile painted overflow stripes across
  /// the photograph and looked broken.
  static double bodyHeightFor(double cardWidth) =>
      cardWidth < 205 ? 180.0 : 175.0;

  /// Full tile height: square photograph plus [bodyHeightFor].
  ///
  /// Use this for `SizedBox.height` on rails and for the grid's
  /// `childAspectRatio` so the grid and the rails agree exactly.
  static double totalHeightFor(double cardWidth) =>
      cardWidth + bodyHeightFor(cardWidth);

  @override
  State<ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<ProductCard> {
  final _carouselKey = GlobalKey<ProductImageCarouselState>();
  bool _liked = false;
  bool _hovered = false;

  void _zoomCurrentImage() {
    final images = widget.product.images;
    if (images.isEmpty) return;
    final index = _carouselKey.currentState?.currentIndex ?? 0;
    showImageViewer(
      context,
      url: images[index.clamp(0, images.length - 1).toInt()],
      images: images,
      initialIndex: index.clamp(0, images.length - 1).toInt(),
      placeholderIcon: widget.product.icon,
    );
  }

  /// Photograph, badges, wishlist and stock veil — shared by the flush grid
  /// cell and the bordered/rail card.
  Widget _imageWell() {
    final p = widget.product;
    final liked = widget.liked ?? _liked;
    final leadImage = p.images.isNotEmpty ? p.images.first : '';
    final clipRadius = widget.flush
        ? BorderRadius.zero
        : const BorderRadius.vertical(top: Radius.circular(AppRadius.lg));

    Widget imageContent;
    if (widget.autoSlideImages && p.hasMultipleImages) {
      imageContent = ProductImageCarousel(
        key: _carouselKey,
        images: p.images,
        placeholderIcon: p.icon,
        placeholderColor: widget.accentColor,
        placeholderAccent: widget.primaryColor,
        fit: BoxFit.cover,
        autoSlide: true,
        showDots: false,
        showCounter: false,
        borderRadius: clipRadius,
      );
    } else {
      imageContent = ProductImageTile(
        url: leadImage,
        fit: BoxFit.cover,
        placeholderIcon: p.icon,
        placeholderColor: Colors.transparent,
        placeholderAccent: widget.primaryColor,
      );
    }

    return ClipRRect(
      borderRadius: clipRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedScale(
            scale: _hovered ? 1.04 : 1.0,
            duration: const Duration(milliseconds: 360),
            curve: Curves.easeOutCubic,
            child: imageContent,
          ),
          // Login-page-style low-opacity bottom fade blending image into card caption.
          const Positioned.fill(
            child: EditorialFadeOverlay(
              fadeColor: Colors.white,
              startStop: 0.56,
              midStop: 0.86,
            ),
          ),
          if (widget.badgeOverride != null ||
              p.badges.isNotEmpty ||
              (p.hasDiscount && widget.showPrice))
            Positioned(
              left: 8,
              top: 8,
              child: ProductBadge(
                label:
                    widget.badgeOverride ??
                    (p.badges.isNotEmpty ? p.badges.first : 'Sale'),
                background: Colors.white.withValues(alpha: 0.94),
                foreground: const Color(0xFF0D5C58),
              ),
            ),
          if (p.hasDiscount && widget.showPrice)
            Positioned(
              left: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFBF0F2).withValues(alpha: 0.95),
                  borderRadius: AppRadius.allXs,
                  border: Border.all(color: const Color(0xFFE7C5CE)),
                ),
                child: Text(
                  '${p.discountPercent}% OFF',
                  maxLines: 1,
                  style: const TextStyle(
                    color: Color(0xFF8C3B4F),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ),
          if (p.purity.trim().isNotEmpty && p.isAvailable)
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: const Color(0xFFD6BE96),
                  ),
                ),
                child: Text(
                  p.purity.toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFF6E4E2E),
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ),
          Positioned(
            right: 4,
            top: 4,
            child: WishlistButton(
              liked: liked,
              onTap: () {
                if (widget.liked == null) {
                  setState(() => _liked = !_liked);
                }
                widget.onWishlist?.call();
              },
            ),
          ),
          if (!p.isAvailable)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.white.withValues(alpha: 0.72),
                child: Center(
                  child: ProductBadge(
                    label: p.inStock ? 'Below minimum order' : 'Out of stock',
                    background: AppPalette.textPrimary,
                    foreground: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  MapEntry<String, String>? _findSpec(
    Product product,
    RegExp pattern, {
    RegExp? exclude,
  }) {
    for (final entry in product.specs.entries) {
      final key = entry.key.trim();
      final value = entry.value.trim();
      if (value.isEmpty || !pattern.hasMatch(key)) continue;
      if (exclude?.hasMatch(key) ?? false) continue;
      return MapEntry(key, value);
    }
    return null;
  }

  String? _goldSummary(Product product, StorefrontCardDisplayConfig cfg) {
    final purity = _findSpec(product, RegExp(r'purity', caseSensitive: false));
    final metal = _findSpec(product, RegExp(r'metal', caseSensitive: false));
    final netWt = _findSpec(
      product,
      RegExp(r'net\s*gold\s*weight|net\s*weight', caseSensitive: false),
    );
    final grossWt = _findSpec(
      product,
      RegExp(r'gross\s*weight', caseSensitive: false),
    );
    final purityValue = purity?.value ?? product.purity.trim();
    final metalValue = metal?.value ?? product.metal.trim();
    final composition = <String>[
      if (cfg.showMetalPurity && purityValue.isNotEmpty) purityValue,
      if (cfg.showMetalPurity &&
          metalValue.isNotEmpty &&
          !purityValue.toLowerCase().contains(metalValue.toLowerCase()))
        metalValue,
      if (cfg.showMetalPurity &&
          metalValue.isEmpty &&
          purityValue.isNotEmpty &&
          purity?.key.toLowerCase().contains('gold') == true)
        'Gold',
    ].join(' ');
    final parts = <String>[
      if (composition.isNotEmpty) composition,
      if (cfg.showNetWeight && netWt != null) 'Net ${netWt.value}',
      if (cfg.showGrossWeight && grossWt != null) 'Gross ${grossWt.value}',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  String? _stoneSummary(Product product) {
    final explicit = product.specs['Stone Details']?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;

    final stoneTerms = RegExp(
      r'stone|diamond|gem|pearl|ruby|emerald|sapphire',
      caseSensitive: false,
    );
    final excludedTerms = RegExp(
      r'value|charge|amount|cost|price|huid|karigar|workshop',
      caseSensitive: false,
    );
    final type = _findSpec(
      product,
      stoneTerms,
      exclude: RegExp(
        r'weight|value|charge|amount|cost|price|huid|karigar|workshop|clarity|colou?r|cut|grade|shape|carat',
        caseSensitive: false,
      ),
    );
    final quality = _findSpec(
      product,
      RegExp(r'clarity|colou?r|cut|grade|shape', caseSensitive: false),
      exclude: excludedTerms,
    );
    final weight = _findSpec(
      product,
      RegExp(
        r'(stone|diamond|gem|pearl|ruby|emerald|sapphire).{0,30}weight|weight.{0,30}(stone|diamond|gem|pearl|ruby|emerald|sapphire)',
        caseSensitive: false,
      ),
      exclude: RegExp(
        r'value|charge|amount|cost|price|huid|karigar|workshop',
        caseSensitive: false,
      ),
    );
    final parts = <String>[
      if (type != null && stoneTerms.hasMatch(type.key)) type.value,
      if (quality != null)
        '${quality.key.replaceFirst(stoneTerms, '').trim()} ${quality.value}'
            .trim(),
      if (weight != null && stoneTerms.hasMatch(weight.key))
        '${weight.key.toLowerCase().contains('diamond') ? 'Diamond' : 'Stone'} ${weight.value}',
    ];
    if (parts.isEmpty) return null;
    return parts.join(' · ');
  }

  Widget _detailLine({required IconData icon, required String text}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          Icon(icon, size: 11, color: AppPalette.goldDark),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF443731),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final erp = context.watch<ErpStore?>();
    final cfg =
        widget.cardDisplay ??
        erp?.companySettings.cardDisplayConfig ??
        const StorefrontCardDisplayConfig();
    final cardRadius = widget.flush
        ? BorderRadius.zero
        : BorderRadius.circular(14);
    final topRadius = widget.flush
        ? BorderRadius.zero
        : const BorderRadius.vertical(top: Radius.circular(13));
    final goldSummary = _goldSummary(p, cfg);
    final stoneSummary = cfg.showStones ? _stoneSummary(p) : null;
    final designLabel = (p.specs['Design'] ?? p.style).trim().isNotEmpty
        ? (p.specs['Design'] ?? p.style).trim()
        : p.category.trim();
    final waSpec = cfg.showWastage ? p.specs['Wastage %'] : null;
    final mcSpec = cfg.showMakingCharge ? p.specs['Making Charge'] : null;
    final extraTags = <String>[
      if (cfg.showSku && p.sku.trim().isNotEmpty) 'SKU ${p.sku.trim()}',
      if (waSpec != null && waSpec.trim().isNotEmpty) 'WA $waSpec',
      if (mcSpec != null && mcSpec.trim().isNotEmpty) 'MC $mcSpec',
    ];

    return RepaintBoundary(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedScale(
          scale: _hovered ? 1.03 : 1.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: Material(
            color: Colors.transparent,
            borderRadius: cardRadius,
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: cardRadius,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: cardRadius,
                  border: Border.all(
                    color: _hovered
                        ? const Color(0xFFB69150)
                        : const Color(0xFFDDE7E6),
                    width: 1.1,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0D7D5B34),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AspectRatio(
                      aspectRatio: 1,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: topRadius,
                          border: widget.imageFrameEffect == 'border'
                              ? Border.all(
                                  color: const Color(0xFFD8C9AF),
                                  width: 2,
                                )
                              : const Border(
                                  bottom: BorderSide(color: Color(0xFFF0EAE0)),
                                ),
                          boxShadow: widget.imageFrameEffect == 'shadow'
                              ? [
                                  BoxShadow(
                                    color: const Color(
                                      0xFF0D5C58,
                                    ).withValues(alpha: 0.12),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : const [],
                        ),
                        child: _imageWell(),
                      ),
                    ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if ((cfg.showBrand && p.brand.trim().isNotEmpty) ||
                          (cfg.showDesign && designLabel.isNotEmpty))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Row(
                            children: [
                              if (cfg.showBrand && p.brand.trim().isNotEmpty)
                                Expanded(
                                  child: Text(
                                    p.brand.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                      color: Color(0xFF8C6D2E),
                                    ),
                                  ),
                                ),
                              if (cfg.showDesign && designLabel.isNotEmpty)
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF7F2E8),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      designLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF5A3B1B),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      Text(
                        p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F090D),
                          height: 1.18,
                        ),
                      ),
                      if (goldSummary != null ||
                          stoneSummary != null ||
                          extraTags.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF4FAF9),
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(color: const Color(0xFFEDE2CE)),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (goldSummary != null)
                                _detailLine(
                                  icon: Icons.workspace_premium_outlined,
                                  text: goldSummary,
                                ),
                              if (stoneSummary != null)
                                _detailLine(
                                  icon: Icons.diamond_outlined,
                                  text: stoneSummary,
                                ),
                              if (extraTags.isNotEmpty)
                                Text(
                                  extraTags.join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF0D5C58),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const Spacer(),
                      Row(
                        children: [
                          if (widget.showPrice && cfg.showPrice)
                            Expanded(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        Pricing.money(
                                          p.price,
                                          currencySymbol: widget.currency,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.price.copyWith(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: const Color(0xFF230B10),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (p.hasDiscount) ...[
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        Pricing.money(
                                          p.mrp,
                                          currencySymbol: widget.currency,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.priceStrike
                                            .copyWith(
                                              fontSize: 9.5,
                                              color: AppPalette.textHint,
                                            ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            )
                          else if (!widget.showPrice)
                            Expanded(
                              child: Text(
                                'Contact for Price',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.caption.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: widget.primaryColor,
                                ),
                              ),
                            )
                          else
                            const Spacer(),
                          if (widget.showRating && cfg.showRating) ...[
                            const SizedBox(width: 5),
                            RatingChip(
                              rating: p.rating,
                              reviewCount: p.reviewCount,
                              compact: true,
                            ),
                          ],
                        ],
                      ),
                      if (widget.onQuickAdd != null && cfg.showQuickAdd) ...[
                        const SizedBox(height: 6),
                        SizedBox(
                          width: double.infinity,
                          height: 30,
                          child: FilledButton.icon(
                            onPressed: p.isAvailable ? widget.onQuickAdd : null,
                            icon: Icon(
                              p.needsVariantSelection
                                  ? Icons.tune
                                  : Icons.shopping_bag_outlined,
                              size: 12,
                            ),
                            label: Text(
                              p.needsVariantSelection
                                  ? 'Choose options'
                                  : 'Quick add',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: _hovered
                                  ? const Color(0xFFF3E5C8)
                                  : const Color(0xFFFAF3E4),
                              foregroundColor: const Color(0xFF6E4E2E),
                              disabledBackgroundColor: AppPalette.surfaceMuted,
                              disabledForegroundColor: AppPalette.textMuted,
                              side: const BorderSide(
                                color: Color(0xFFD2B47A),
                                width: 1.0,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              visualDensity: VisualDensity.compact,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    ),
    ),
    );
  }
}
