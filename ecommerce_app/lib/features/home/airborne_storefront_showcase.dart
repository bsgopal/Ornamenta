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

/// Finalized luxury fine-jewellery Storefront layout matching the uploaded
/// GEMORA showcase: Tiffany Teal/Aqua hero, circular "Explore by Style" row,
/// 2-column Ice Mint split banners, asymmetric "Featured Products" grid with
/// crisp white cards & wishlist/bag actions, metal filter row, and 4-icon
/// "The Ornamenta Experience" service strip.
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

    final heroProduct = allProducts.isNotEmpty ? allProducts.first : null;
    final styleItems = <Product>[];
    final seenFamilies = <String>{};
    for (final p in allProducts) {
      final fam = p.family.trim().isNotEmpty ? p.family.trim() : p.category.trim();
      if (fam.isNotEmpty && seenFamilies.add(fam.toLowerCase())) {
        styleItems.add(p);
      }
      if (styleItems.length >= 6) break;
    }

    final featuredLeft = allProducts.length > 1 ? allProducts[1] : heroProduct;
    final featuredGrid = filtered.take(4).toList();
    final catalogGrid = filtered.take(8).toList();

    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < 680;
    final hPad = isMobile ? 14.0 : 32.0;

    return ColoredBox(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. GEMORA Teal-to-Aqua Hero Banner
          _GemoraHero(
            product: heroProduct,
            totalCount: allProducts.length,
            isMobile: isMobile,
            hPad: hPad,
            onShopTap: () => context.go('/catalogue'),
            onStoryTap: () => context.go('/custom-orders'),
          ),

          // 2. "Explore by Style" Circular Category Row
          if (styleItems.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(hPad, isMobile ? 28 : 42, hPad, 8),
              child: Column(
                children: [
                  Text(
                    'Explore by Style',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'PlayfairDisplay',
                      fontSize: isMobile ? 22 : 28,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF141A1A),
                    ),
                  ),
                  const SizedBox(height: 22),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < styleItems.length; i++) ...[
                          _StyleCircleTile(
                            label: styleItems[i].family.isNotEmpty
                                ? styleItems[i].family
                                : styleItems[i].category,
                            imageUrl: styleItems[i].images.isNotEmpty
                                ? ApiConstants.resolveMediaUrl(
                                    styleItems[i].images.first,
                                  )
                                : '',
                            onTap: () => context.go('/catalogue'),
                          ),
                          if (i != styleItems.length - 1)
                            SizedBox(width: isMobile ? 16 : 28),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // 3. 2-Column Ice Mint Split Collection Banners
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, isMobile ? 26 : 36, hPad, 8),
            child: isMobile
                ? Column(
                    children: [
                      _MintSplitBanner(
                        title: 'Floral Diamond',
                        subtitle: 'Elegance inspired by nature',
                        cta: 'Shop Collection',
                        imageUrl: allProducts.length > 2 &&
                                allProducts[2].images.isNotEmpty
                            ? ApiConstants.resolveMediaUrl(
                                allProducts[2].images.first,
                              )
                            : '',
                        background: const Color(0xFFF3F6F6),
                        onTap: () => context.go('/catalogue'),
                      ),
                      const SizedBox(height: 12),
                      _MintSplitBanner(
                        title: 'Engagement & Bridal',
                        subtitle: 'Celebrate timeless love',
                        cta: 'Shop Now',
                        imageUrl: allProducts.length > 3 &&
                                allProducts[3].images.isNotEmpty
                            ? ApiConstants.resolveMediaUrl(
                                allProducts[3].images.first,
                              )
                            : '',
                        background: const Color(0xFFE6F4F3),
                        onTap: () => context.go('/catalogue'),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: _MintSplitBanner(
                          title: 'Floral Diamond',
                          subtitle: 'Elegance inspired by nature',
                          cta: 'Shop Collection',
                          imageUrl: allProducts.length > 2 &&
                                  allProducts[2].images.isNotEmpty
                              ? ApiConstants.resolveMediaUrl(
                                  allProducts[2].images.first,
                                )
                              : '',
                          background: const Color(0xFFF3F6F6),
                          onTap: () => context.go('/catalogue'),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _MintSplitBanner(
                          title: 'Engagement & Bridal',
                          subtitle: 'Celebrate timeless love',
                          cta: 'Shop Now',
                          imageUrl: allProducts.length > 3 &&
                                  allProducts[3].images.isNotEmpty
                              ? ApiConstants.resolveMediaUrl(
                                  allProducts[3].images.first,
                                )
                              : '',
                          background: const Color(0xFFE6F4F3),
                          onTap: () => context.go('/catalogue'),
                        ),
                      ),
                    ],
                  ),
          ),

          // 4. "Featured Products" Asymmetric Split Grid
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, isMobile ? 28 : 40, hPad, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Featured Products',
                            style: TextStyle(
                              fontFamily: 'PlayfairDisplay',
                              fontSize: isMobile ? 21 : 26,
                              fontStyle: FontStyle.italic,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF141A1A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Our most-loved designs, valued live from today’s rate.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF526160),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'View catalogue',
                      onPressed: () => context.go('/catalogue'),
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFF141A1A),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.chevron_right_rounded, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (featuredGrid.isNotEmpty)
                  isMobile
                      ? Column(
                          children: [
                            if (featuredLeft != null) ...[
                              _LifestyleHighlightBox(
                                product: featuredLeft,
                                currencySymbol: config.currencySymbol,
                                onTap: () =>
                                    context.go('/product/${featuredLeft.id}'),
                              ),
                              const SizedBox(height: 14),
                            ],
                            _GemoraCardGrid(
                              items: featuredGrid,
                              cols: 2,
                              currencySymbol: config.currencySymbol,
                              onTap: (p) => context.go('/product/${p.id}'),
                            ),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (featuredLeft != null)
                              Expanded(
                                flex: 5,
                                child: _LifestyleHighlightBox(
                                  product: featuredLeft,
                                  currencySymbol: config.currencySymbol,
                                  height: 506,
                                  onTap: () =>
                                      context.go('/product/${featuredLeft.id}'),
                                ),
                              ),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 6,
                              child: _GemoraCardGrid(
                                items: featuredGrid,
                                cols: 2,
                                currencySymbol: config.currencySymbol,
                                onTap: (p) => context.go('/product/${p.id}'),
                              ),
                            ),
                          ],
                        ),
              ],
            ),
          ),

          // 5. Most Loved Pieces + Filter Tabs
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, isMobile ? 26 : 36, hPad, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    Text(
                      'Most Loved Pieces',
                      style: TextStyle(
                        fontFamily: 'PlayfairDisplay',
                        fontSize: isMobile ? 20 : 25,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF141A1A),
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final tab in const [
                            ('ALL', 'All'),
                            ('GOLD', 'Gold'),
                            ('SILVER', 'Silver'),
                            ('PLATINUM', 'Platinum'),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _AquaFilterPill(
                                label: tab.$2,
                                active: _selectedMetal == tab.$1,
                                onTap: () =>
                                    setState(() => _selectedMetal = tab.$1),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  child: _GemoraCardGrid(
                    key: ValueKey('catalog-$_selectedMetal-${catalogGrid.length}'),
                    items: catalogGrid,
                    cols: width >= 1180 ? 4 : (width >= 760 ? 3 : 2),
                    currencySymbol: config.currencySymbol,
                    onTap: (p) => context.go('/product/${p.id}'),
                  ),
                ),
              ],
            ),
          ),

          // 6. "The Ornamenta Experience" 4-Icon Strip
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, isMobile ? 28 : 42, hPad, 34),
            child: Column(
              children: [
                Text(
                  'The Ornamenta Experience',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'PlayfairDisplay',
                    fontSize: isMobile ? 20 : 25,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF141A1A),
                  ),
                ),
                const SizedBox(height: 22),
                LayoutBuilder(
                  builder: (_, constraints) {
                    final cols = constraints.maxWidth >= 760 ? 4 : 2;
                    final w = (constraints.maxWidth - (cols - 1) * 16) / cols;
                    final perks = const [
                      (
                        Icons.event_available_outlined,
                        'Book An Appointment',
                        'Private in-store or live video consultation',
                        'BOOK NOW',
                        '/custom-orders',
                      ),
                      (
                        Icons.local_shipping_outlined,
                        'Insured Shipping',
                        'Safe, insured delivery with lifetime buyback',
                        'EXPLORE',
                        '/catalogue',
                      ),
                      (
                        Icons.support_agent_outlined,
                        'At Your Service',
                        'Dedicated jewellery specialists for your orders',
                        'CONTACT US',
                        '/custom-orders',
                      ),
                      (
                        Icons.card_giftcard_outlined,
                        'Signature Gift Box',
                        'Every purchase arrives in luxury packaging',
                        'SHOP NOW',
                        '/catalogue',
                      ),
                    ];
                    return Wrap(
                      spacing: 16,
                      runSpacing: 20,
                      children: [
                        for (final p in perks)
                          SizedBox(
                            width: w,
                            child: Column(
                              children: [
                                Icon(
                                  p.$1,
                                  size: 28,
                                  color: const Color(0xFF1B7D78),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  p.$2,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFamily: 'PlayfairDisplay',
                                    fontSize: 13.5,
                                    fontStyle: FontStyle.italic,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF141A1A),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  p.$3,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF526160),
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                InkWell(
                                  onTap: () => context.go(p.$5),
                                  child: Text(
                                    p.$4,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.9,
                                      color: Color(0xFF141A1A),
                                      decoration: TextDecoration.underline,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: Color(0xFFDDE7E6)),
        ],
      ),
    );
  }
}

class _GemoraHero extends StatelessWidget {
  const _GemoraHero({
    required this.product,
    required this.totalCount,
    required this.isMobile,
    required this.hPad,
    required this.onShopTap,
    required this.onStoryTap,
  });

  final Product? product;
  final int totalCount;
  final bool isMobile;
  final double hPad;
  final VoidCallback onShopTap;
  final VoidCallback onStoryTap;

  @override
  Widget build(BuildContext context) {
    final imgUrl = (product != null && product!.images.isNotEmpty)
        ? ApiConstants.resolveMediaUrl(product!.images.first)
        : '';

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Jewels that Whisper\nYour Story.',
          style: TextStyle(
            fontFamily: 'PlayfairDisplay',
            color: Colors.white,
            fontSize: isMobile ? 30 : 46,
            height: 1.08,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Minimal & Memorable',
          style: TextStyle(
            fontFamily: 'PlayfairDisplay',
            fontStyle: FontStyle.italic,
            color: const Color(0xFFE6F4F3),
            fontSize: isMobile ? 22 : 30,
            fontWeight: FontWeight.w400,
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: onShopTap,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.22),
                foregroundColor: Colors.white,
                side: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
                shape: const StadiumBorder(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              ),
              icon: const Icon(Icons.arrow_forward_rounded, size: 16),
              label: Text(
                'Shop Collection ($totalCount)',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            FilledButton(
              onPressed: onStoryTap,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF0D5C58),
                shape: const StadiumBorder(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              ),
              child: const Text(
                'Custom Studio',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.verified_rounded, color: Colors.white, size: 16),
              SizedBox(width: 8),
              Text(
                'BIS Hallmarked · Live Bullion Rates · 4.9/5',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final heroImage = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: isMobile ? 1.35 : 1.1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imgUrl.isNotEmpty)
              Image.network(
                imgUrl,
                cacheWidth: 900,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: const Color(0xFF0D5C58),
                  child: const Icon(
                    Icons.diamond_outlined,
                    size: 48,
                    color: Colors.white54,
                  ),
                ),
              )
            else
              Container(
                color: const Color(0xFF0D5C58),
                child: const Icon(
                  Icons.diamond_outlined,
                  size: 48,
                  color: Colors.white54,
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    const Color(0xFF0D5C58).withValues(alpha: 0.35),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF0D5C58), Color(0xFF2B918B), Color(0xFF72C6C0)],
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        hPad,
        isMobile ? 24 : 38,
        hPad,
        isMobile ? 24 : 38,
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [copy, const SizedBox(height: 18), heroImage],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 6, child: copy),
                const SizedBox(width: 28),
                Expanded(flex: 5, child: heroImage),
              ],
            ),
    );
  }
}

class _StyleCircleTile extends StatelessWidget {
  const _StyleCircleTile({
    required this.label,
    required this.imageUrl,
    required this.onTap,
  });

  final String label;
  final String imageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 84,
            height: 84,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F6F6),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFDDE7E6)),
            ),
            child: ClipOval(
              child: imageUrl.isNotEmpty
                  ? Image.network(
                      imageUrl,
                      cacheWidth: 200,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.diamond_outlined,
                        color: Color(0xFF1B7D78),
                      ),
                    )
                  : const Icon(
                      Icons.diamond_outlined,
                      color: Color(0xFF1B7D78),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 92,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF141A1A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MintSplitBanner extends StatelessWidget {
  const _MintSplitBanner({
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.imageUrl,
    required this.background,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String cta;
  final String imageUrl;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 170,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFDDE7E6)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            Expanded(
              flex: 6,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'PlayfairDisplay',
                        fontSize: 20,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF141A1A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF526160),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0xFFDDE7E6)),
                      ),
                      child: Text(
                        '↗ $cta',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF141A1A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (imageUrl.isNotEmpty)
              Expanded(
                flex: 5,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      imageUrl,
                      cacheWidth: 480,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          stops: const [0.0, 0.35],
                          colors: [background, Colors.transparent],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LifestyleHighlightBox extends StatelessWidget {
  const _LifestyleHighlightBox({
    required this.product,
    required this.currencySymbol,
    required this.onTap,
    this.height = 300,
  });

  final Product product;
  final String currencySymbol;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final imgUrl = product.images.isNotEmpty
        ? ApiConstants.resolveMediaUrl(product.images.first)
        : '';
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFFEAF5F4),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imgUrl.isNotEmpty)
              Image.network(
                imgUrl,
                cacheWidth: 900,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Icon(Icons.diamond_outlined),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.55, 1.0],
                    colors: [
                      Colors.transparent,
                      const Color(0xFF0D5C58).withValues(alpha: 0.72),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'PlayfairDisplay',
                            color: Colors.white,
                            fontSize: 20,
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          product.price > 0
                              ? Pricing.money(
                                  product.price,
                                  currencySymbol: currencySymbol,
                                )
                              : 'Live Rate',
                          style: const TextStyle(
                            color: Color(0xFFE6F4F3),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'View →',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0D5C58),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AquaFilterPill extends StatelessWidget {
  const _AquaFilterPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF1B7D78) : const Color(0xFFF3F6F6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? const Color(0xFF1B7D78) : const Color(0xFFDDE7E6),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : const Color(0xFF141A1A),
          ),
        ),
      ),
    );
  }
}

class _GemoraCardGrid extends StatelessWidget {
  const _GemoraCardGrid({
    super.key,
    required this.items,
    required this.cols,
    required this.currencySymbol,
    required this.onTap,
  });

  final List<Product> items;
  final int cols;
  final String currencySymbol;
  final ValueChanged<Product> onTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 36),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFF3F6F6),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Text(
          'No pieces match this filter yet.',
          style: TextStyle(fontSize: 12.5, color: Color(0xFF526160)),
        ),
      );
    }
    return LayoutBuilder(
      builder: (_, constraints) {
        const gap = 14.0;
        final w = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: 16,
          children: [
            for (var i = 0; i < items.length; i++)
              SizedBox(
                width: w,
                child: EditorialFadeReveal(
                  delay: Duration(milliseconds: i * 40),
                  child: _GemoraProductCard(
                    product: items[i],
                    currencySymbol: currencySymbol,
                    onTap: () => onTap(items[i]),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _GemoraProductCard extends StatefulWidget {
  const _GemoraProductCard({
    required this.product,
    required this.currencySymbol,
    required this.onTap,
  });

  final Product product;
  final String currencySymbol;
  final VoidCallback onTap;

  @override
  State<_GemoraProductCard> createState() => _GemoraProductCardState();
}

class _GemoraProductCardState extends State<_GemoraProductCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final imgUrl =
        p.images.isNotEmpty ? ApiConstants.resolveMediaUrl(p.images.first) : '';
    final priceText = p.price > 0
        ? Pricing.money(p.price, currencySymbol: widget.currencySymbol)
        : 'Live Rate';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              decoration: BoxDecoration(
                color: const Color(0xFFF6F9F9),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _hovered
                      ? const Color(0xFF1B7D78)
                      : const Color(0xFFE3ECEB),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: AspectRatio(
                aspectRatio: 1.0,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (imgUrl.isNotEmpty)
                      AnimatedScale(
                        scale: _hovered ? 1.05 : 1.0,
                        duration: const Duration(milliseconds: 340),
                        curve: Curves.easeOutCubic,
                        child: Image.network(
                          imgUrl,
                          cacheWidth: 460,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.diamond_outlined,
                            color: Color(0xFF1B7D78),
                          ),
                        ),
                      ),
                    const Positioned.fill(
                      child: EditorialFadeOverlay(
                        fadeColor: Colors.white,
                        startStop: 0.65,
                        midStop: 0.90,
                      ),
                    ),
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          p.purity.isNotEmpty
                              ? p.purity.toUpperCase()
                              : 'NEW',
                          style: const TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0D5C58),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.favorite_border_rounded,
                          size: 14,
                          color: Color(0xFF526160),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF141A1A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'From $priceText',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1B7D78),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: _hovered
                        ? const Color(0xFF1B7D78)
                        : const Color(0xFFE6F4F3),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(
                    Icons.shopping_bag_outlined,
                    size: 15,
                    color: _hovered ? Colors.white : const Color(0xFF0D5C58),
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
