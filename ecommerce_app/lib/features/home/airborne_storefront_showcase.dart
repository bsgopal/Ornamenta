import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../constants/api_constants.dart';
import '../../core/pricing.dart';
import '../../core/product.dart';
import '../../core/store/commerce_store.dart';
import '../../widgets/editorial_motion.dart';
import '../config/providers/business_config_provider.dart';

/// Authentic Airborne-inspired editorial Storefront section built directly
/// from live published `CommerceStore` stocks (Desktop 4-col, Tablet 3-col,
/// Mobile 2-col) with Obsidian `#140F0B`, Warm Bone `#F4F2EE`, Warm Ivory
/// `#EFECE5`, Champagne Gold `#B08D57`, and login-page-style bottom fades.
class AirborneStorefrontShowcase extends StatefulWidget {
  const AirborneStorefrontShowcase({super.key});

  @override
  State<AirborneStorefrontShowcase> createState() =>
      _AirborneStorefrontShowcaseState();
}

class _AirborneStorefrontShowcaseState
    extends State<AirborneStorefrontShowcase> {
  String _selectedMetal = 'ALL';

  bool _matchesFilter(Product p, String filter) {
    if (filter == 'ALL') return true;
    final m = p.metal.toLowerCase();
    return switch (filter) {
      'GOLD' => m.contains('gold'),
      'SILVER' => m.contains('silver'),
      'PLATINUM' => m.contains('platinum'),
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final config = context.watch<BusinessConfigProvider>().config;
    final allProducts = store.shopProducts.where((p) => p.isPublished).toList();
    final filtered =
        allProducts.where((p) => _matchesFilter(p, _selectedMetal)).toList();
    final showcaseItems = filtered.take(8).toList();
    final featured = showcaseItems.isNotEmpty ? showcaseItems.first : null;

    final goldCount = allProducts.where((p) => _matchesFilter(p, 'GOLD')).length;
    final silverCount =
        allProducts.where((p) => _matchesFilter(p, 'SILVER')).length;
    final platinumCount =
        allProducts.where((p) => _matchesFilter(p, 'PLATINUM')).length;

    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < 640;
    final cols = width >= 1180 ? 4 : (width >= 760 ? 3 : 2);
    final hPad = isMobile ? 12.0 : 28.0;

    return ColoredBox(
      color: AppPalette.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Editorial Obsidian Hero Band
          Container(
            color: const Color(0xFF140F0B),
            padding: EdgeInsets.fromLTRB(
              hPad,
              isMobile ? 28 : 44,
              hPad,
              isMobile ? 24 : 36,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFFB08D57),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'FINE JEWELLERY · LIVE INR PRICING · BIS HALLMARKED',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFFB08D57),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.6,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text.rich(
                  TextSpan(
                    style: TextStyle(
                      fontFamily: 'PlayfairDisplay',
                      color: const Color(0xFFF4F2EE),
                      fontSize: isMobile ? 34 : 56,
                      height: 1.0,
                      letterSpacing: -0.8,
                      fontWeight: FontWeight.w700,
                    ),
                    children: const [
                      TextSpan(text: 'CRAFTED IN '),
                      TextSpan(
                        text: 'Gold',
                        style: TextStyle(
                          fontStyle: FontStyle.italic,
                          color: Color(0xFFB08D57),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: const Text(
                    'Timeless heirloom designs valued live from today’s bullion rate — crisp specs, verified hallmarking, instant wholesale & retail booking.',
                    style: TextStyle(
                      color: Color(0xFFC9C2B6),
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    EditorialSplitButton(
                      label: 'SHOP COLLECTION',
                      trailing: '${allProducts.length}',
                      background: const Color(0xFFF4F2EE),
                      foreground: const Color(0xFF140F0B),
                      height: 40,
                      onPressed: () => context.go('/catalogue'),
                    ),
                    OutlinedButton(
                      onPressed: () => context.go('/custom-orders'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFF4F2EE),
                        side: const BorderSide(color: Color(0xFF5C4736)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(2),
                        ),
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child: const Text(
                        'BESPOKE STUDIO →',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 2. "SHOP THE DROP" Header + Segmented Count Filter Tabs
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, 28, hPad, 14),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                Text(
                  'SHOP THE DROP',
                  style: TextStyle(
                    fontFamily: 'PlayfairDisplay',
                    fontSize: isMobile ? 22 : 28,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF140F0B),
                    letterSpacing: -0.3,
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _SegmentedTab(
                        label: 'ALL',
                        count: allProducts.length,
                        active: _selectedMetal == 'ALL',
                        onTap: () => setState(() => _selectedMetal = 'ALL'),
                      ),
                      _SegmentedTab(
                        label: 'GOLD',
                        count: goldCount,
                        active: _selectedMetal == 'GOLD',
                        onTap: () => setState(() => _selectedMetal = 'GOLD'),
                      ),
                      _SegmentedTab(
                        label: 'SILVER',
                        count: silverCount,
                        active: _selectedMetal == 'SILVER',
                        onTap: () => setState(() => _selectedMetal = 'SILVER'),
                      ),
                      _SegmentedTab(
                        label: 'PLATINUM',
                        count: platinumCount,
                        active: _selectedMetal == 'PLATINUM',
                        onTap: () =>
                            setState(() => _selectedMetal = 'PLATINUM'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 3. Airborne Crisp Bone-Well Grid (4-col desktop / 2-col mobile)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              child: showcaseItems.isEmpty
                  ? Container(
                      key: ValueKey('empty-$_selectedMetal'),
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFECE5),
                        border: Border.all(color: const Color(0xFFE0DCD2)),
                      ),
                      child: const Text(
                        'No published pieces match this metal yet.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppPalette.textSecondary,
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      key: ValueKey('grid-$_selectedMetal-${showcaseItems.length}'),
                      builder: (context, constraints) {
                        const gap = 14.0;
                        final cardW =
                            (constraints.maxWidth - gap * (cols - 1)) / cols;
                        return Wrap(
                          spacing: gap,
                          runSpacing: 22,
                          children: [
                            for (var i = 0; i < showcaseItems.length; i++)
                              SizedBox(
                                width: cardW,
                                child: EditorialFadeReveal(
                                  delay: Duration(milliseconds: i * 45),
                                  child: _AirborneDropCard(
                                    product: showcaseItems[i],
                                    currencySymbol: config.currencySymbol,
                                    onTap: () => context.go(
                                      '/product/${showcaseItems[i].id}',
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
            ),
          ),

          // 4. FIG. 01 Featured Editorial Split
          if (featured != null)
            Padding(
              padding: EdgeInsets.fromLTRB(hPad, 34, hPad, 24),
              child: _FeaturedEditorialBlock(
                product: featured,
                currencySymbol: config.currencySymbol,
                isMobile: isMobile,
                onTap: () => context.go('/product/${featured.id}'),
              ),
            ),

          const Divider(height: 1, color: Color(0xFFE0DCD2)),
        ],
      ),
    );
  }
}

class _SegmentedTab extends StatelessWidget {
  const _SegmentedTab({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF140F0B) : Colors.transparent,
          border: Border.all(
            color: active ? const Color(0xFF140F0B) : const Color(0xFFE0DCD2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: active ? Colors.white : const Color(0xFF140F0B),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: active
                    ? const Color(0xFFB08D57)
                    : AppPalette.textHint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AirborneDropCard extends StatefulWidget {
  const _AirborneDropCard({
    required this.product,
    required this.currencySymbol,
    required this.onTap,
  });

  final Product product;
  final String currencySymbol;
  final VoidCallback onTap;

  @override
  State<_AirborneDropCard> createState() => _AirborneDropCardState();
}

class _AirborneDropCardState extends State<_AirborneDropCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final imgUrl =
        p.images.isNotEmpty ? ApiConstants.resolveMediaUrl(p.images.first) : '';
    final priceText = p.price > 0
        ? Pricing.money(p.price, currencySymbol: widget.currencySymbol)
        : 'Live Rate';
    final badgeText = p.badges.isNotEmpty
        ? p.badges.first.toUpperCase()
        : (p.purity.isNotEmpty ? p.purity.toUpperCase() : 'NEW');

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: const Color(0xFFEFECE5),
                border: Border.all(
                  color: _hovered
                      ? const Color(0xFF140F0B)
                      : const Color(0xFFE0DCD2),
                ),
              ),
              child: AspectRatio(
                aspectRatio: 0.92,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (imgUrl.isNotEmpty)
                      AnimatedScale(
                        scale: _hovered ? 1.04 : 1.0,
                        duration: const Duration(milliseconds: 360),
                        curve: Curves.easeOutCubic,
                        child: Image.network(
                          imgUrl,
                          cacheWidth: 480,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(
                              Icons.diamond_outlined,
                              color: AppPalette.textHint,
                              size: 28,
                            ),
                          ),
                        ),
                      )
                    else
                      const Center(
                        child: Icon(
                          Icons.diamond_outlined,
                          color: AppPalette.textHint,
                          size: 28,
                        ),
                      ),
                    // Top subtle vignette fade for clean badge legibility
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 64,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                const Color(0xFF140F0B).withValues(alpha: 0.16),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Silky multi-stop feathered bottom fade into the bone canvas
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: const [0.36, 0.58, 0.76, 0.90, 1.0],
                              colors: [
                                Colors.transparent,
                                const Color(0xFFF4F2EE).withValues(alpha: 0.18),
                                const Color(0xFFF4F2EE).withValues(alpha: 0.60),
                                const Color(0xFFF4F2EE).withValues(alpha: 0.90),
                                const Color(0xFFF4F2EE),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 10,
                      top: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Text(
                          badgeText,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: Color(0xFF140F0B),
                          ),
                        ),
                      ),
                    ),
                    if (p.purity.isNotEmpty)
                      Positioned(
                        right: 10,
                        top: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF140F0B).withValues(alpha: 0.86),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Text(
                            p.purity.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: Color(0xFFB08D57),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: 10,
                      right: 10,
                      bottom: 10,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: _hovered
                              ? const Color(0xFF140F0B)
                              : const Color(0xFFF4F2EE).withValues(alpha: 0.58),
                          border: Border.all(
                            color: _hovered
                                ? const Color(0xFF140F0B)
                                : const Color(0xFF140F0B).withValues(alpha: 0.28),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'QUICK VIEW',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.9,
                                color: _hovered
                                    ? Colors.white
                                    : const Color(0xFF140F0B),
                              ),
                            ),
                            Text(
                              '→',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _hovered
                                    ? const Color(0xFFB08D57)
                                    : const Color(0xFF140F0B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF140F0B),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  priceText,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF140F0B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${p.metal}${p.purity.isNotEmpty ? ' · ${p.purity}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppPalette.textSecondary,
                    ),
                  ),
                ),
                if (p.rating > 0)
                  Text(
                    '★ ${p.rating.toStringAsFixed(1)}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppPalette.textSecondary,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FeaturedEditorialBlock extends StatelessWidget {
  const _FeaturedEditorialBlock({
    required this.product,
    required this.currencySymbol,
    required this.isMobile,
    required this.onTap,
  });

  final Product product;
  final String currencySymbol;
  final bool isMobile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final imgUrl =
        p.images.isNotEmpty ? ApiConstants.resolveMediaUrl(p.images.first) : '';
    final priceText = p.price > 0
        ? Pricing.money(p.price, currencySymbol: currencySymbol)
        : 'Live Rate';

    final imagePanel = Container(
      color: const Color(0xFFEFECE5),
      child: AspectRatio(
        aspectRatio: isMobile ? 1.2 : 1.35,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imgUrl.isNotEmpty)
              Image.network(
                imgUrl,
                cacheWidth: 900,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Center(
                  child: Icon(Icons.diamond_outlined, size: 42),
                ),
              ),
            const Positioned.fill(
              child: EditorialFadeOverlay(
                fadeColor: Color(0xFFEFECE5),
                startStop: 0.62,
                midStop: 0.90,
              ),
            ),
          ],
        ),
      ),
    );

    final specRows = <(String, String)>[
      ('METAL', p.metal.isEmpty ? '—' : p.metal),
      ('PURITY', p.purity.isEmpty ? '—' : p.purity),
      if ((p.specs['Net Weight'] ?? '').isNotEmpty)
        ('NET WEIGHT', p.specs['Net Weight']!),
      if ((p.specs['Gross Weight'] ?? '').isNotEmpty)
        ('GROSS WEIGHT', p.specs['Gross Weight']!),
      if ((p.specs['HUID'] ?? '').isNotEmpty) ('HUID', p.specs['HUID']!),
      ('LIVE VALUE', priceText),
    ];

    final captionPanel = Padding(
      padding: EdgeInsets.all(isMobile ? 18 : 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'FIG. 01 · ${p.purity.toUpperCase()} ${p.metal.toUpperCase()}'.trim(),
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
              color: Color(0xFF7C5E32),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            p.name,
            style: TextStyle(
              fontFamily: 'PlayfairDisplay',
              fontSize: isMobile ? 22 : 28,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF140F0B),
              height: 1.15,
            ),
          ),
          const SizedBox(height: 14),
          for (final s in specRows)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Color(0xFFE0DCD2)),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    s.$1,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.0,
                      color: AppPalette.textHint,
                    ),
                  ),
                  Text(
                    s.$2,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF140F0B),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 18),
          EditorialSplitButton(
            label: 'VIEW PIECE',
            trailing: priceText,
            onPressed: onTap,
          ),
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE0DCD2)),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [imagePanel, captionPanel],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 6, child: imagePanel),
                Expanded(flex: 5, child: captionPanel),
              ],
            ),
    );
  }
}
