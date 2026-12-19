import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:common_widgets/common_widgets.dart';

import '../../core/business_config.dart';
import '../../core/models/cms.dart';
import '../../core/models/order.dart';
import '../../core/navigation/menu_data.dart';
import '../../core/navigation/nav_helpers.dart';
import '../../core/pricing.dart';
import '../../core/product.dart';
import '../../core/store/commerce_store.dart';
import '../../widgets/editorial_showcase_box.dart';
import '../../widgets/product_card.dart';
import '../../widgets/quick_add_sheet.dart';
import '../../widgets/storefront_image_clip.dart';
import '../config/providers/business_config_provider.dart';
import 'home_tokens.dart';
import 'widgets/editorial_reveal.dart';

/// Builds a `/catalogue` location carrying the filters a home tile promises,
/// so every call to action on the home screen lands on a real result set.
String catalogueLocation({
  String? category,
  int? min,
  int? max,
  String? metal,
}) {
  final params = <String, String>{};
  if (category != null && category.isNotEmpty) params['category'] = category;
  if (min != null) params['min'] = '$min';
  if (max != null) params['max'] = '$max';
  if (metal != null && metal.isNotEmpty) params['metal'] = metal;
  if (params.isEmpty) return '/catalogue';
  final query = params.entries
      .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
      .join('&');
  return '/catalogue?$query';
}

/// Key for every navigable home tile (Â§6 gate: each tile carries the route it
/// opens so the layout test can walk the stack and prove every one lands).
ValueKey<String> homeTileKey(String section, String label, String route) =>
    ValueKey('home-tile:$section|$label|$route');

/// The config-derived default hero slides (Â§6 hero), also the seed list the
/// Home Builder opens with before an owner takes over (SPEC-18).
List<HeroSlide> defaultHeroSlides(BusinessConfig config) {
  return <HeroSlide>[
    HeroSlide(
      title: 'Timeless Diamond & 22K Heritage Creations',
      subtitle:
          'Discover certified BIS hallmarked bridal sets, antique harams, and signature solitaire designs crafted for celebrations.',
      cta: 'Explore Bridal & Festive',
      location: '/catalogue?category=Bridal%20Sets',
      imageUrl: 'assets/demo_jewellery/bridal_necklace.jpg',
    ),
    HeroSlide(
      title: 'The Solitaire & Signature Ring Studio',
      subtitle:
          'IGI & GIA certified natural diamonds set in 18K/22K yellow, rose, and white gold — backed by 100% lifetime exchange.',
      cta: 'Shop Solitaires & Rings',
      location: '/catalogue?category=Rings',
      imageUrl: 'assets/demo_jewellery/gold_ring.jpg',
    ),
    if (config.rules.showPrices)
      HeroSlide(
        title: 'Bespoke Designs & Festival Deals',
        subtitle:
            'Create your own custom piece with Purity, Metal & Craft specs or shop best-selling engraved gold bangles.',
        cta: 'Create Custom Order',
        location: '/custom-orders',
        imageUrl: 'assets/demo_jewellery/gold_bangles.jpg',
      )
    else
      HeroSlide(
        title: 'Private Showroom & Enquiry Pricing',
        subtitle: 'Ask our boutique concierge for your curated trade quotation.',
        cta: 'Browse Full Catalogue',
        location: catalogueLocation(),
        imageUrl: 'assets/demo_jewellery/gold_bangles.jpg',
      ),
  ];
}

/// Unified section header (`P3`, `P5`, `P7`, `P12`, `P13`):
/// - Optional uppercase tracked eyebrow (`content.eyebrow`, empty renders nothing per R10)
/// - Unified single left-aligned serif heading (centered ONLY on editorial bands unless overridden)
/// - Ghost trailing action link with hover underline & forward arrow (no raw "View All" literals)
class _SectionLinkHeader extends StatelessWidget {
  const _SectionLinkHeader({
    required this.section,
    required this.title,
    this.actionLabel,
    this.route,
    this.subtitle,
  });

  final String section;
  final String title;
  final String? actionLabel;
  final String? route;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final tokens = HomeThemeScope.of(context);
    final content = store.homeSectionContentFor(section);
    final defaults = HomeSectionDefaults.sections[section];

    final sectionTitle = content?.sectionName.trim().isNotEmpty == true
        ? content!.sectionName.trim()
        : title;
    final eyebrow = content?.eyebrow.trim() ?? '';
    final sectionAction = content?.cta.trim().isNotEmpty == true
        ? content!.cta.trim()
        : (actionLabel ?? (defaults?.cta.isNotEmpty == true ? defaults!.cta : null));
    final sectionRoute = content?.route.trim().isNotEmpty == true
        ? content!.route.trim()
        : (route ?? defaults?.route);
    final subcopy = content?.title.trim().isNotEmpty == true
        ? content!.title.trim()
        : (subtitle?.trim() ?? '');

    final isEditorialBand = section == 'bridal' || section == 'social';
    final effectiveAlign = content?.headerAlign.isNotEmpty == true
        ? content!.headerAlign
        : (isEditorialBand ? 'center' : 'left');
    final centered = effectiveAlign == 'center';
    final padX = content?.gutter ?? Responsive.pageInset(context);

    final headerBody = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: content?.maxWidth ?? tokens.maxContentWidth,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: padX),
          child: Column(
            crossAxisAlignment:
                centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            children: [
              if (eyebrow.isNotEmpty) ...[
                Text(
                  eyebrow.toUpperCase(),
                  textAlign: centered ? TextAlign.center : TextAlign.left,
                  style: tokens.eyebrowStyle(),
                ),
                const SizedBox(height: 4),
              ],
              if (centered)
                Column(
                  children: [
                    Text(
                      sectionTitle,
                      textAlign: TextAlign.center,
                      style: tokens.displayStyle(
                        size: 26,
                        weight: FontWeight.w500,
                        color: tokens.ink,
                      ),
                    ),
                    if (sectionAction != null && sectionRoute != null) ...[
                      const SizedBox(height: 6),
                      _HomeSectionGhostAction(
                        key: homeTileKey(section, sectionAction, sectionRoute),
                        label: sectionAction,
                        onTap: () => navTo(context, sectionRoute),
                      ),
                    ],
                  ],
                )
              else
                SectionHeader(
                  title: sectionTitle,
                  padding: EdgeInsets.zero,
                  trailing: sectionAction == null || sectionRoute == null
                      ? null
                      : _HomeSectionGhostAction(
                          key: homeTileKey(section, sectionAction, sectionRoute),
                          label: sectionAction,
                          onTap: () => navTo(context, sectionRoute),
                        ),
                ),
              if (subcopy.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  subcopy,
                  textAlign: centered ? TextAlign.center : TextAlign.left,
                  style: tokens.bodyStyle(
                    size: 14,
                    color: tokens.inkMuted,
                    height: 1.45,
                  ),
                ),
              ],
              if (content?.body.trim().isNotEmpty == true) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  content!.body,
                  textAlign: centered ? TextAlign.center : TextAlign.left,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return EditorialReveal(
      mode: content?.reveal.isNotEmpty == true && content!.reveal != 'none'
          ? content.reveal
          : 'fade_rise',
      durationMs: tokens.revealDurationMs,
      child: headerBody,
    );
  }
}

class _HomeSectionGhostAction extends StatefulWidget {
  const _HomeSectionGhostAction({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  State<_HomeSectionGhostAction> createState() =>
      _HomeSectionGhostActionState();
}

class _HomeSectionGhostActionState extends State<_HomeSectionGhostAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = HomeThemeScope.of(context);
    final fg = _hovered ? tokens.accent : tokens.inkMuted;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(tokens.radiusSm),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: _hovered ? tokens.accent : tokens.hairline,
                  width: tokens.hairlineWidth,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.label.toUpperCase(),
                  style: AppTypography.buttonUppercase.copyWith(color: fg),
                ),
                const SizedBox(width: 4),
                Icon(Icons.arrow_forward_rounded, size: 15, color: fg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LuxuryHoverCard extends StatefulWidget {
  const _LuxuryHoverCard({
    super.key,
    required this.onTap,
    required this.gradientColors,
    required this.child,
  });

  final VoidCallback onTap;
  final List<Color> gradientColors;
  final Widget child;

  @override
  State<_LuxuryHoverCard> createState() => _LuxuryHoverCardState();
}

class _LuxuryHoverCardState extends State<_LuxuryHoverCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = HomeThemeScope.of(context);
    return RepaintBoundary(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedScale(
          scale: _hovered ? tokens.hoverScale : 1.0,
          duration: Duration(milliseconds: (tokens.revealDurationMs * 0.5).round()),
          curve: Curves.easeOutCubic,
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(tokens.radiusMd),
            child: InkWell(
              borderRadius: BorderRadius.circular(tokens.radiusMd),
              onTap: widget.onTap,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(tokens.radiusMd),
                  gradient: LinearGradient(
                    colors: widget.gradientColors,
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  border: Border.all(
                    color: _hovered
                        ? tokens.accent.withValues(alpha: 0.85)
                        : tokens.hairline,
                    width: tokens.hairlineWidth,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: tokens.ink.withValues(alpha: 0.07 * tokens.cardShadow),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LuxuryCenteredHeading extends StatelessWidget {
  const _LuxuryCenteredHeading({
    required this.title,
    this.subtitle,
    this.section = '',
    this.eyebrow = '',
  });

  final String title;
  final String? subtitle;
  final String section;
  final String eyebrow;

  @override
  Widget build(BuildContext context) {
    final store = section.isEmpty ? null : context.watch<CommerceStore>();
    final content = section.isEmpty ? null : store?.homeSectionContentFor(section);
    final tokens = HomeThemeScope.of(context, override: content?.tokensOverride);
    final effectiveEyebrow =
        content?.eyebrow.trim().isNotEmpty == true ? content!.eyebrow.trim() : eyebrow.trim();
    final isEditorialBand = section == 'bridal' || section == 'social';
    final effectiveAlign = content?.headerAlign.isNotEmpty == true
        ? content!.headerAlign
        : (isEditorialBand ? 'center' : 'left');
    final centered = effectiveAlign == 'center';
    final padX = content?.gutter ?? Responsive.pageInset(context);

    return EditorialReveal(
      mode: content?.reveal.isNotEmpty == true && content!.reveal != 'none'
          ? content.reveal
          : 'fade_rise',
      durationMs: tokens.revealDurationMs,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: content?.maxWidth ?? tokens.maxContentWidth,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: padX),
            child: Column(
              crossAxisAlignment: centered
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                if (effectiveEyebrow.isNotEmpty) ...[
                  Text(
                    effectiveEyebrow.toUpperCase(),
                    textAlign: centered ? TextAlign.center : TextAlign.left,
                    style: tokens.eyebrowStyle(),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  title,
                  textAlign: centered ? TextAlign.center : TextAlign.left,
                  style: tokens.displayStyle(
                    size: 24,
                    weight: FontWeight.w500,
                    color: tokens.ink,
                  ),
                ),
                if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                  SizedBox(height: tokens.stackGap * 0.5),
                  Text(
                    subtitle!.trim(),
                    textAlign: centered ? TextAlign.center : TextAlign.left,
                    style: tokens.bodyStyle(
                      size: 13.5,
                      color: tokens.inkMuted,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Swapping hero banners in the Kirtilals peek-carousel mould, built only from
/// the store's own configuration and routed to screens that exist.
class HeroCarousel extends StatefulWidget {
  final List<Product> products;

  const HeroCarousel({super.key, this.products = const []});

  @override
  State<HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<HeroCarousel> {
  PageController? _controller;
  double _viewportFraction = 0.86;
  Timer? _timer;
  int _page = 0;
  int _count = 0;
  bool _dragging = false;

  int _intervalMs = 5000;

  void _restartTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(milliseconds: _intervalMs.clamp(2000, 15000)), (_) {
      final controller = _controller;
      if (!mounted ||
          !TickerMode.of(context) ||
          controller == null ||
          !controller.hasClients ||
          _dragging ||
          _count <= 1) {
        return;
      }
      controller.animateToPage(
        (_page + 1) % _count,
        duration: AppDurations.slow,
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final targetInterval = HomeThemeScope.of(context).carouselIntervalMs;
    if (_intervalMs != targetInterval) {
      _intervalMs = targetInterval;
      _restartTimer();
    }
    final targetFraction = Responsive.isMobile(context) ? 0.94 : 0.84;
    if (_controller == null || (_viewportFraction - targetFraction).abs() > 0.01) {
      final prev = _controller;
      _viewportFraction = targetFraction;
      _controller = PageController(
        initialPage: _page,
        viewportFraction: _viewportFraction,
      );
      prev?.dispose();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  /// Owner-edited slides (SPEC-18) win over the config-derived defaults;
  /// disabled slides never reach the carousel.
  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final slides =
        (store.heroSlides ?? const <HeroSlide>[])
            .where((slide) => slide.enabled)
            .toList();
    _count = slides.length;
    if (slides.isEmpty) return const SizedBox.shrink();
    final mobile = Responsive.isMobile(context);
    final activeSlide = slides[_page.clamp(0, slides.length - 1)];
    final maxWidth = activeSlide.maxWidth.clamp(280, 1920).toDouble();
    final screenW = MediaQuery.sizeOf(context).width;
    final height = mobile
        ? math.max(
            (screenW * 0.56).clamp(205.0, 275.0),
            activeSlide.mobileHeight.toDouble().clamp(200.0, 320.0),
          )
        : activeSlide.desktopHeight.clamp(180, 640).toDouble();
    final showPromises = !store.homeSectionHidden.contains('heroPromises');
    final promisesConfig = store.homeSectionContentFor('heroPromises');
    final promiseItems = promisesConfig?.customItems.isNotEmpty == true
        ? promisesConfig!.customItems
        : const <HomeCustomItem>[
            HomeCustomItem(label: '100% Certified Diamonds'),
            HomeCustomItem(label: '100% Transparency'),
            HomeCustomItem(label: 'VVS Quality Assured'),
            HomeCustomItem(label: 'Free Insured Shipping'),
          ];
    final controller = _controller!;

    final carousel = SizedBox(
      width: double.infinity,
      height: height,
      child: Stack(
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollStartNotification &&
                  notification.dragDetails != null) {
                _dragging = true;
              } else if (notification is ScrollEndNotification) {
                _dragging = false;
              }
              return false;
            },
            child: PageView.builder(
              controller: controller,
              itemCount: slides.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, index) {
                final slide = slides[index];
                final linkedProduct = slide.productId.isEmpty
                    ? null
                    : widget.products
                          .where((product) => product.id == slide.productId)
                          .firstOrNull;
                final linkedCollection = slide.collectionId.isEmpty
                    ? null
                    : store.collectionById(slide.collectionId);
                final imageUrl = slide.imageUrl.isNotEmpty
                    ? slide.imageUrl
                    : linkedCollection?.imageUrl.isNotEmpty == true
                    ? linkedCollection!.imageUrl
                    : linkedProduct?.images.firstOrNull;
                final targetRoute =
                    linkedCollection?.route ??
                    (linkedProduct == null
                        ? slide.location
                        : '/product/${linkedProduct.id}');
                final themeStyle = _heroThemePalette(
                  BannerThemeFormat.fromName(slide.themeFormat),
                  config,
                );
                return Padding(
                  padding: EdgeInsets.symmetric(horizontal: mobile ? 4 : 8),
                  child: _HeroSlide(
                    key: homeTileKey('hero', slide.cta, targetRoute),
                    brandName: config.name,
                    title: slide.title,
                    subtitle: slide.subtitle,
                    cta: slide.cta,
                    icon: config.icon,
                    imageUrl: imageUrl,
                    imageShape: slide.imageShape,
                    imageFit: slide.imageFit,
                    gradient: LinearGradient(
                      colors: themeStyle.colors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    onPrimary: themeStyle.textColor,
                    primaryColor: themeStyle.buttonFg,
                    buttonColor: themeStyle.buttonBg,
                    lightSurface: switch (BannerThemeFormat.fromName(
                      slide.themeFormat,
                    )) {
                      BannerThemeFormat.ivory ||
                      BannerThemeFormat.pearl ||
                      BannerThemeFormat.rosePearl => true,
                      _ => false,
                    },
                    promises:
                        showPromises && !mobile ? promiseItems : const [],
                    onTap: () => navTo(context, targetRoute),
                  ),
                );
              },
            ),
          ),
          if (slides.length > 1 && !mobile) ...[
            Positioned(
              left: 20,
              top: 0,
              bottom: 0,
              child: Center(
                child: Material(
                  type: MaterialType.transparency,
                  child: IconButton.filled(
                    tooltip: 'Previous banner',
                    style: IconButton.styleFrom(
                      backgroundColor: HomeThemeScope.of(context).surface.withValues(alpha: 0.9),
                      foregroundColor: AppPalette.goldDark,
                    ),
                    onPressed: () {
                      final prev = (_page - 1 + slides.length) % slides.length;
                      controller.animateToPage(
                        prev,
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                      );
                    },
                    icon: const Icon(Icons.chevron_left),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 20,
              top: 0,
              bottom: 0,
              child: Center(
                child: Material(
                  type: MaterialType.transparency,
                  child: IconButton.filled(
                    tooltip: 'Next banner',
                    style: IconButton.styleFrom(
                      backgroundColor: HomeThemeScope.of(context).surface.withValues(alpha: 0.9),
                      foregroundColor: AppPalette.goldDark,
                    ),
                    onPressed: () {
                      final next = (_page + 1) % slides.length;
                      controller.animateToPage(
                        next,
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                      );
                    },
                    icon: const Icon(Icons.chevron_right),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
    final responsiveCarousel = LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : maxWidth;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxWidth < availableWidth ? maxWidth : availableWidth,
            ),
            child: carousel,
          ),
        );
      },
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        responsiveCarousel,
        if (slides.length > 1) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(slides.length, (i) {
              final active = i == _page;
              return GestureDetector(
                onTap: () => controller.animateToPage(
                  i,
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Transform.rotate(
                    angle: math.pi / 4,
                    child: AnimatedContainer(
                      duration: AppDurations.fast,
                      width: active ? 9 : 7,
                      height: active ? 9 : 7,
                      decoration: BoxDecoration(
                        color: active
                            ? AppPalette.goldDark
                            : Colors.transparent,
                        border: Border.all(
                          color: active
                              ? AppPalette.goldDark
                              : HomeThemeScope.of(context).hairline,
                          width: 1.4,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }
}

({
  List<Color> colors,
  Color textColor,
  Color buttonBg,
  Color buttonFg,
})
_heroThemePalette(
  BannerThemeFormat format,
  BusinessConfig config, [
  ResolvedHomeTokens? tokens,
]) {
  final p = (tokens ?? ResolvedHomeTokens.resolve(null)).bannerPalette(
    format.name,
    primaryColor: config.primaryColor,
  );
  return (
    colors: p.colors,
    textColor: p.textColor,
    buttonBg: p.buttonBg,
    buttonFg: p.buttonFg,
  );
}

class _HeroSlide extends StatelessWidget {
  final String brandName;
  final String title;
  final String subtitle;
  final String cta;
  final IconData icon;
  final String? imageUrl;
  final String imageShape;
  final String imageFit;
  final Gradient gradient;
  final Color onPrimary;
  final Color primaryColor;
  final Color buttonColor;
  final bool lightSurface;
  final List<HomeCustomItem> promises;
  final VoidCallback onTap;

  const _HeroSlide({
    super.key,
    required this.brandName,
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.icon,
    this.imageUrl,
    required this.imageShape,
    this.imageFit = 'cover',
    required this.gradient,
    required this.onPrimary,
    required this.primaryColor,
    this.buttonColor = Colors.white,
    this.lightSurface = false,
    this.promises = const [],
    required this.onTap,
  });

  static const _promiseIcons = [
    Icons.workspace_premium_outlined,
    Icons.diamond_outlined,
    Icons.verified_outlined,
    Icons.local_shipping_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    final isContain = imageFit == 'contain';
    final fit = isContain ? BoxFit.contain : BoxFit.cover;
    final mobile = Responsive.isMobile(context);

    final editorialBlock = Column(
      crossAxisAlignment:
          isContain && !mobile ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!mobile)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.rotate(
                angle: math.pi / 4,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: onPrimary.withValues(alpha: 0.85),
                      width: 1.3,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                brandName.toUpperCase(),
                style: TextStyle(
                  color: onPrimary.withValues(alpha: 0.9),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 3.0,
                ),
              ),
            ],
          ),
        if (!mobile) const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Text(
            title,
            textAlign:
                isContain && !mobile ? TextAlign.center : TextAlign.start,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.headline.copyWith(
              fontFamily: 'serif',
              color: onPrimary,
              fontSize: mobile ? 19 : 30,
              fontWeight: FontWeight.w500,
              height: 1.15,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Text(
            subtitle,
            textAlign:
                isContain && !mobile ? TextAlign.center : TextAlign.start,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.body.copyWith(
              color: onPrimary.withValues(alpha: 0.92),
              fontSize: mobile ? 12 : 14,
            ),
          ),
        ),
        if (promises.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: lightSurface
                  ? Colors.white.withValues(alpha: 0.72)
                  : Colors.black.withValues(alpha: 0.24),
              borderRadius: BorderRadius.circular(48),
              border: Border.all(color: onPrimary.withValues(alpha: 0.45)),
            ),
            child: Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (var i = 0; i < promises.take(4).length; i++) ...[
                  if (i > 0)
                    Container(
                      width: 1,
                      height: 20,
                      color: onPrimary.withValues(alpha: 0.28),
                    ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _promiseIcons[i % _promiseIcons.length],
                        size: 16,
                        color: onPrimary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        promises[i].label,
                        style: TextStyle(
                          color: onPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        FilledButton.icon(
          onPressed: onTap,
          icon: const Icon(Icons.arrow_forward, size: 15),
          label: Text(
            cta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          style: FilledButton.styleFrom(
            backgroundColor: buttonColor,
            foregroundColor: primaryColor,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            textStyle: AppTypography.label,
          ),
        ),
      ],
    );

    return StorefrontImageClip(
      shape: imageShape,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: isContain && imageUrl != null
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: mobile
                                ? const Alignment(0.45, -0.35)
                                : const Alignment(-0.55, -0.15),
                            radius: 0.85,
                            colors: [
                              Colors.white.withValues(alpha: 0.14),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                      if (mobile) ...[
                        Positioned(
                          right: 8,
                          top: 8,
                          bottom: 64,
                          width: MediaQuery.sizeOf(context).width * 0.44,
                          child: ProductImageTile(
                            url: imageUrl!,
                            fit: BoxFit.contain,
                            placeholderIcon: icon,
                            placeholderColor: Colors.transparent,
                            placeholderAccent: onPrimary,
                          ),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: lightSurface
                                  ? [
                                      HomeThemeScope.of(context).ground.withValues(alpha: 0.92),
                                      Colors.transparent,
                                    ]
                                  : [
                                      HomeThemeScope.of(context).ink.withValues(alpha: 0.85),
                                      Colors.transparent,
                                    ],
                              stops: const [0, 0.72],
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.bottomLeft,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                            child: editorialBlock,
                          ),
                        ),
                      ] else
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 36,
                            vertical: 20,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 4,
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: ProductImageTile(
                                    url: imageUrl!,
                                    fit: BoxFit.contain,
                                    placeholderIcon: icon,
                                    placeholderColor: Colors.transparent,
                                    placeholderAccent: onPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                flex: 6,
                                child: editorialBlock,
                              ),
                            ],
                          ),
                        ),
                    ],
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      if (imageUrl != null)
                        ProductImageTile(
                          url: imageUrl!,
                          fit: fit,
                          placeholderIcon: icon,
                          placeholderColor: primaryColor.withValues(alpha: 0.12),
                          placeholderAccent: primaryColor,
                        ),
                      if (imageUrl != null)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: mobile
                                  ? Alignment.bottomCenter
                                  : Alignment.centerLeft,
                              end: mobile
                                  ? Alignment.topCenter
                                  : Alignment.centerRight,
                              colors: lightSurface
                                  ? [
                                      HomeThemeScope.of(context).ground.withValues(alpha: 0.91),
                                      HomeThemeScope.of(context).ground.withValues(alpha: 0.72),
                                      HomeThemeScope.of(context).ground.withValues(alpha: 0.14),
                                    ]
                                  : [
                                      HomeThemeScope.of(context).ink.withValues(alpha: 0.84),
                                      HomeThemeScope.of(context).ink.withValues(alpha: 0.53),
                                      HomeThemeScope.of(context).ink.withValues(alpha: 0.12),
                                    ],
                              stops: const [0, 0.56, 1],
                            ),
                          ),
                        ),
                      Align(
                        alignment: mobile
                            ? Alignment.bottomLeft
                            : Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: mobile ? 18 : 42,
                            vertical: mobile ? 16 : 24,
                          ),
                          child: editorialBlock,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Customizable Express Delivery / Ready-to-Ship strip directly under the hero.
class ExpressStrip extends StatelessWidget {
  const ExpressStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final tokens = HomeThemeScope.of(context);
    final defaults = HomeSectionDefaults.sections['express']!;
    final content = store.homeSectionContentFor('express');
    final headline = content?.sectionName.trim().isNotEmpty == true
        ? content!.sectionName.trim()
        : (store.seedDemoData ? defaults.heading : '');
    final subhead = content?.title.trim().isNotEmpty == true
        ? content!.title.trim()
        : (store.seedDemoData ? defaults.title : '');
    final body = content?.body.trim().isNotEmpty == true
        ? content!.body.trim()
        : (store.seedDemoData ? defaults.body : '');
    final cta = content?.cta.trim().isNotEmpty == true
        ? content!.cta.trim()
        : (store.seedDemoData ? defaults.cta : '');
    final route = content?.route.trim().isNotEmpty == true
        ? content!.route.trim()
        : defaults.route;
    if (headline.isEmpty && subhead.isEmpty && body.isEmpty) {
      return const SizedBox.shrink();
    }
    final customImage = content?.allImageUrls.firstOrNull;
    final fit = content?.imageFit == 'contain' ? BoxFit.contain : BoxFit.cover;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: Responsive.isMobile(context)
            ? tokens.sectionPadX
            : Responsive.pageInset(context) + tokens.gutter,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
          child: Material(
            color: tokens.band,
            borderRadius: BorderRadius.circular(tokens.radiusMd),
            child: InkWell(
              onTap: () => navTo(context, route),
              borderRadius: BorderRadius.circular(tokens.radiusMd),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: tokens.gutter,
                  vertical: tokens.stackGap,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(tokens.radiusMd),
                  border: Border.all(
                    color: tokens.hairline,
                    width: tokens.hairlineWidth,
                  ),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: tokens.stackGap,
                  runSpacing: tokens.stackGap,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 4,
                          height: 30,
                          color: AppPalette.goldDark,
                        ),
                        SizedBox(width: tokens.stackGap),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                headline,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tokens.bodyStyle(
                                  size: 17,
                                  weight: FontWeight.w800,
                                  color: tokens.ink,
                                ),
                              ),
                              Text(
                                subhead,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: tokens.bodyStyle(
                                  size: 12.5,
                                  weight: FontWeight.w600,
                                  color: AppPalette.goldDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Text(
                      body,
                      style: tokens.bodyStyle(
                        size: 13,
                        color: tokens.inkMuted,
                      ),
                    ),
                    if (customImage != null && customImage.isNotEmpty)
                      SizedBox(
                        width: 56,
                        height: 44,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(tokens.radiusSm),
                          child: ProductImageTile(url: customImage, fit: fit),
                        ),
                      )
                    else if (cta.isNotEmpty)
                      FilledButton.icon(
                        onPressed: () => navTo(context, route),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppPalette.goldDark,
                          foregroundColor: tokens.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        icon: const Icon(Icons.bolt, size: 16),
                        label: Text(cta),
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

/// Horizontal product rail with smooth desktop scroll arrows.
class ProductRail extends StatefulWidget {
  final List<Product> products;
  final bool autoSlideImages;
  final bool compact;
  final String? badgeOverride;
  final Set<String>? bestsellerIds;
  final String frameSize;
  final String frameEffect;

  const ProductRail({
    super.key,
    required this.products,
    this.autoSlideImages = false,
    this.compact = false,
    this.badgeOverride,
    this.bestsellerIds,
    this.frameSize = 'standard',
    this.frameEffect = 'none',
  });

  @override
  State<ProductRail> createState() => _ProductRailState();
}

class _ProductRailState extends State<ProductRail> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollBy(double delta) {
    if (!_scroll.hasClients) return;
    final target = (_scroll.offset + delta).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    _scroll.animateTo(
      target,
      duration: AppDurations.normal,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.products.isEmpty) return const SizedBox.shrink();

    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final mobile = Responsive.isMobile(context);
    final baseWidth = widget.compact && mobile
        ? 164.0
        : Responsive.isDesktop(context)
        ? 272.0
        : Responsive.isTablet(context)
        ? 240.0
        : 210.0;
    final scale = switch (widget.frameSize) {
      'compact' => 0.85,
      'large' => 1.15,
      _ => 1.0,
    };
    final width = baseWidth * scale;

    return SizedBox(
      height: ProductCard.totalHeightFor(width),
      child: Stack(
        children: [
          ListView.separated(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: widget.products.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final product = widget.products[index];
              return SizedBox(
                width: width,
                child: ProductCard(
                  product: product,
                  primaryColor: config.primaryColor,
                  accentColor: config.accentColor,
                  currency: config.currencySymbol,
                  badgeOverride:
                      widget.badgeOverride ??
                      (widget.bestsellerIds?.contains(product.id) == true
                          ? 'Best seller'
                          : null),
                  showRating: !widget.compact,
                  showPrice: config.rules.showPrices,
                  autoSlideImages: widget.autoSlideImages,
                  imageFrameEffect: widget.frameEffect,
                  liked: store.isWishlisted(product.id),
                  onWishlist: () => store.toggleWishlist(product.id),
                  onTap: () => navTo(context, '/product/${product.id}'),
                  onQuickAdd: !product.isAvailable
                      ? null
                      : () => showQuickAddSheet(context, product, store),
                ),
              );
            },
          ),
          if (!mobile && widget.products.length > 3) ...[
            Positioned(
              left: 8,
              top: 0,
              bottom: 40,
              child: Center(
                child: Material(
                  color: HomeThemeScope.of(context).surface.withValues(alpha: 0.94),
                  shape: CircleBorder(
                    side: BorderSide(color: HomeThemeScope.of(context).hairline),
                  ),
                  elevation: 2,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _scrollBy(-(width + 8) * 2),
                    child: SizedBox(
                      width: 36,
                      height: 36,
                      child: Icon(
                        Icons.chevron_left,
                        color: AppPalette.goldDark,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 8,
              top: 0,
              bottom: 40,
              child: Center(
                child: Material(
                  color: HomeThemeScope.of(context).surface.withValues(alpha: 0.94),
                  shape: CircleBorder(
                    side: BorderSide(color: HomeThemeScope.of(context).hairline),
                  ),
                  elevation: 2,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _scrollBy((width + 8) * 2),
                    child: SizedBox(
                      width: 36,
                      height: 36,
                      child: Icon(
                        Icons.chevron_right,
                        color: AppPalette.goldDark,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Shared helper rendering a Home Builder 1–5 slot Multi-Shape Box when
/// `cardStyle == 'box_collage'` and custom slots exist.
Widget? buildConfiguredCustomBox(
  BuildContext context,
  HomeSectionContent? content, {
  String fallbackTitle = '',
  String? fallbackSubtitle,
  String fallbackCta = '',
  String fallbackRoute = '/catalogue',
}) {
  if (content == null ||
      content.cardStyle != 'box_collage' ||
      content.customItems.isEmpty) {
    return null;
  }
  final heading = content.sectionName.trim().isNotEmpty
      ? content.sectionName.trim()
      : fallbackTitle;
  final subtitle = content.title.trim().isNotEmpty
      ? content.title.trim()
      : fallbackSubtitle;
  final cta = content.cta.trim().isNotEmpty ? content.cta.trim() : fallbackCta;
  final route = content.route.trim().isNotEmpty
      ? content.route.trim()
      : fallbackRoute;

  final tokens = HomeThemeScope.of(context);
  return Container(
    color: tokens.band,
    padding: EdgeInsets.symmetric(vertical: tokens.stackGap),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (heading.isNotEmpty) ...[
          _LuxuryCenteredHeading(
            title: heading,
            subtitle: subtitle,
            section: content.sectionId,
          ),
          SizedBox(height: tokens.stackGap),
        ],
        Padding(
          padding: EdgeInsets.symmetric(horizontal: tokens.sectionPadX),
          child: MultiShapeDesignerBox(
            arrangement: content.boxArrangement,
            themeFormat: content.themeFormat,
            maxWidth: content.imageWidth.toDouble().clamp(320.0, 1440.0),
            desktopHeight: content.imageHeight.toDouble().clamp(240.0, 760.0),
            items: [
              for (final item in content.customItems.take(5))
                EditorialShowcaseItem(
                  title: item.label,
                  subtitle: item.subtitle,
                  cta: item.cta.isNotEmpty ? item.cta : HomeSectionDefaults.shopNow,
                  route: item.route,
                  imageUrl: item.imageUrl,
                  shape: item.shape,
                  imageFit: item.imageFit,
                  widthWeight: item.widthWeight,
                  badge: item.badge,
                  itemKey: homeTileKey(content.sectionId, item.label, item.route),
                  onTap: () => navTo(context, item.route),
                ),
            ],
          ),
        ),
        if (cta.isNotEmpty) ...[
          SizedBox(height: tokens.stackGap),
          OutlinedButton(
            onPressed: () => navTo(context, route),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppPalette.goldDark,
              side: BorderSide(color: tokens.hairline),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
            ),
            child: Text(
              cta,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
            ),
          ),
        ],
      ],
    ),
  );
}

/// "New Arrivals" / "Just In: The Latest Arrivals" rail, customizable in Home Builder.
/// Preserves all existing new arrival products & details while defaulting to
/// the clean editorial card UI format (switchable in Home Builder).
class NewArrivalsRail extends StatelessWidget {
  const NewArrivalsRail({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final content = store.homeSectionContentFor('newArrivals');
    final boxOverride = buildConfiguredCustomBox(
      context,
      content,
      fallbackTitle: 'New Arrivals',
      fallbackSubtitle:
          'Revel in finely crafted collections, sculpted with timeless grace',
      fallbackCta: HomeSectionDefaults.viewAllProducts,
      fallbackRoute: '/catalogue?sort=Newest',
    );
    if (boxOverride != null) return boxOverride;

    final curated = store.homeProductsFor('newArrivals');
    final hasExplicitIds = content?.productIds.isNotEmpty ?? false;
    final products =
        [
          ...(curated.isNotEmpty
              ? curated
              : (hasExplicitIds ? const <Product>[] : store.shopProducts)),
        ]..sort((a, b) {
          final aTime = a.createdAt;
          final bTime = b.createdAt;
          if (aTime == null && bTime == null) return 0;
          if (aTime == null) return 1;
          if (bTime == null) return -1;
          return bTime.compareTo(aTime);
        });
    final newest = products.take(10).toList();
    if (newest.isEmpty && (content?.customItems.isEmpty ?? true)) {
      return const SizedBox.shrink();
    }

    final heading = content?.sectionName.trim().isNotEmpty == true
        ? content!.sectionName.trim()
        : 'New Arrivals';
    final subhead = content?.title.trim().isNotEmpty == true
        ? content!.title.trim()
        : 'Revel in finely crafted collections, sculpted with timeless grace';
    final ctaLabel = content?.cta.trim().isNotEmpty == true
        ? content!.cta.trim()
        : HomeSectionDefaults.viewAllProducts;
    final route = content?.route.trim().isNotEmpty == true
        ? content!.route.trim()
        : '/catalogue?sort=Newest';
    final cardStyle = content?.cardStyle ?? 'default';
    final useDetailedCards = cardStyle == 'product_detail';
    final customSlots = content?.customItems ?? const <HomeCustomItem>[];

    final editorialItems = customSlots.isNotEmpty
        ? [
            for (final slot in customSlots)
              EditorialShowcaseItem(
                title: slot.label,
                subtitle: slot.subtitle,
                cta: slot.cta.isNotEmpty ? slot.cta : 'Shop Now',
                route: slot.route,
                imageUrl: slot.imageUrl,
                shape: slot.shape != 'rectangle'
                    ? slot.shape
                    : (content?.imageShape ?? 'rectangle'),
                imageFit: slot.imageFit != 'cover'
                    ? slot.imageFit
                    : (content?.imageFit ?? 'cover'),
                widthWeight: slot.widthWeight,
                badge: slot.badge,
                itemKey: homeTileKey('newArrivals', slot.label, slot.route),
                onTap: () => navTo(context, slot.route),
              ),
          ]
        : [
            for (final product in newest.take(
              (content?.desktopColumns ?? 4).clamp(2, 8),
            ))
              EditorialShowcaseItem(
                title: product.name,
                subtitle: (content?.showPriceOnEditorial ?? true)
                    ? '${Pricing.money(product.price)} · ${product.purity}'
                    : '',
                cta: 'Shop Now',
                route: '/product/${product.id}',
                imageUrl: product.images.firstOrNull,
                shape: content?.imageShape ?? 'rectangle',
                imageFit: content?.imageFit ?? 'cover',
                badge: 'New arrival',
                itemKey: homeTileKey(
                  'newArrivals',
                  product.name,
                  '/product/${product.id}',
                ),
                onTap: () => navTo(context, '/product/${product.id}'),
              ),
          ];

    final tokens = HomeThemeScope.of(context);
    return Container(
      color: tokens.band,
      padding: EdgeInsets.symmetric(vertical: tokens.stackGap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SectionLinkHeader(
            section: 'newArrivals',
            title: heading,
            actionLabel: ctaLabel,
            route: route,
            subtitle: subhead,
          ),
          SizedBox(height: tokens.stackGap),
          if (useDetailedCards && newest.isNotEmpty)
            ProductRail(
              products: newest,
              autoSlideImages: false,
              badgeOverride: 'New arrival',
              frameSize: content?.productFrameSize ?? 'standard',
              frameEffect: content?.productFrameEffect ?? 'none',
            )
          else
            EditorialShowcaseGrid(
              items: editorialItems,
              themeFormat: content?.themeFormat ?? 'default',
              desktopColumns: content?.desktopColumns ?? 4,
              mobileColumns: content?.mobileColumns ?? 2,
              maxWidth: (content?.imageWidth ?? 1360).toDouble().clamp(
                360.0,
                1600.0,
              ),
            ),
          SizedBox(height: tokens.stackGap),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [tokens.accent, AppPalette.goldDark],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(tokens.radiusLg),
              boxShadow: [
                BoxShadow(
                  color: AppPalette.goldDark.withValues(alpha: 0.14 * tokens.cardShadow),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: homeTileKey('newArrivals', ctaLabel, route),
                borderRadius: BorderRadius.circular(24),
                onTap: () => navTo(context, route),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 9,
                  ),
                  child: Text(
                    ctaLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ranks recent order activity first, then review volume, for a live trending
/// rail. Cancelled and returned orders do not contribute to the ranking.
class TrendingRail extends StatelessWidget {
  const TrendingRail({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    final recentSales = <String, int>{};
    for (final order in store.allOrders) {
      if (order.placedAt.isBefore(cutoff) ||
          order.status == OrderStatus.cancelled ||
          order.status == OrderStatus.returned) {
        continue;
      }
      for (final item in order.items) {
        recentSales.update(
          item.productId,
          (quantity) => quantity + item.quantity,
          ifAbsent: () => item.quantity,
        );
      }
    }
    final products = [...store.homeProductsFor('trending')]
      ..sort((a, b) {
        final sales = (recentSales[b.id] ?? 0).compareTo(
          recentSales[a.id] ?? 0,
        );
        if (sales != 0) return sales;
        // Homepage spec Â§1.03: with sales even, occasion-tagged designs
        // (wedding, festive, party) surface as the trending picks.
        final occasion = b.occasions.length.compareTo(a.occasions.length);
        if (occasion != 0) return occasion;
        final reviews = b.reviewCount.compareTo(a.reviewCount);
        return reviews != 0 ? reviews : b.rating.compareTo(a.rating);
      });
    final trending = products.take(10).toList();
    if (trending.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLinkHeader(
          section: 'trending',
          title: 'Trending Jewellery',
          route: '/catalogue',
        ),
        const SizedBox(height: AppSpacing.md),
        ProductRail(
          products: trending,
          badgeOverride: 'Trending now',
          frameSize:
              store.homeSectionContentFor('trending')?.productFrameSize ??
              'standard',
          frameEffect:
              store.homeSectionContentFor('trending')?.productFrameEffect ??
              'none',
        ),
      ],
    );
  }
}

/// Products a buyer has recently opened, surfaced again from shared store
/// history so returning retailers can get back to a design quickly.
class RecentlyViewedRail extends StatelessWidget {
  const RecentlyViewedRail({super.key});

  @override
  Widget build(BuildContext context) {
    final products = context.select<CommerceStore, List<Product>>(
      (s) => s.recentlyViewed,
    );
    if (products.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionLinkHeader(
          section: 'recentlyViewed',
          title: 'Recently Viewed',
          route: '/catalogue',
        ),
        const SizedBox(height: AppSpacing.md),
        ProductRail(products: products),
      ],
    );
  }
}

/// Price bands, mirroring Kirtilals' "Curated by Price". Only shown when the
/// business actually publishes prices.
class PriceBands extends StatelessWidget {
  const PriceBands({super.key});

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    if (!config.rules.showPrices) return const SizedBox.shrink();

    final store = context.watch<CommerceStore>();
    final content = store.homeSectionContentFor('price');
    final hasSectionName = (content?.sectionName.trim().isNotEmpty ?? false);
    // Gate on owner setup: if no price bands configured AND no sectionName,
    // render nothing.
    if (!hasSectionName) return const SizedBox.shrink();

    final symbol = config.currencySymbol;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLinkHeader(
          section: 'price',
          title: content?.sectionName.trim().isNotEmpty == true
              ? content!.sectionName.trim()
              : 'Wholesale Deals by Price',
        ),
      ],
    );
  }
}

/// Discounted, available listings collected in one wholesale offer rail.
class WholesaleDealsRail extends StatelessWidget {
  const WholesaleDealsRail({super.key});

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    if (!config.rules.showPrices) return const SizedBox.shrink();
    final store = context.watch<CommerceStore>();
    final products =
        store
            .homeProductsFor('deals')
            .where((product) => product.isAvailable && product.hasDiscount)
            .toList()
          ..sort((a, b) => b.discountPercent.compareTo(a.discountPercent));
    final deals = products.take(10).toList();
    if (deals.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLinkHeader(
          section: 'deals',
          title: 'Wholesale Deals',
          actionLabel: HomeSectionDefaults.sections['deals']!.cta,
          route: '/catalogue?sort=Discount',
        ),
        const SizedBox(height: AppSpacing.md),
        ProductRail(
          products: deals,
          badgeOverride: 'Wholesale deal',
          frameSize:
              store.homeSectionContentFor('deals')?.productFrameSize ??
              'standard',
          frameEffect:
              store.homeSectionContentFor('deals')?.productFrameEffect ??
              'none',
        ),
      ],
    );
  }
}

/// Hero band spanning the full page width, sourced straight from the live
/// store.
class HeroBanner extends StatelessWidget {
  const HeroBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final slideProductIds = (store.heroSlides ?? const <HeroSlide>[])
        .where((slide) => slide.enabled && slide.productId.isNotEmpty)
        .map((slide) => slide.productId)
        .toSet();
    final featuredById = <String, Product>{};
    for (final product in store.homeProductsFor('hero')) {
      featuredById[product.id] = product;
    }
    for (final product in store.shopProducts) {
      if (slideProductIds.contains(product.id)) {
        featuredById[product.id] = product;
      }
    }
    final featured = featuredById.values.toList()
      ..sort((a, b) {
        final rating = b.rating.compareTo(a.rating);
        return rating != 0 ? rating : b.reviewCount.compareTo(a.reviewCount);
      });
    return HeroCarousel(products: featured.take(10).toList());
  }
}

/// "Shop by Category": the store's own categories as the Â§6.1 circle rail.
class ShopByCategory extends StatelessWidget {
  const ShopByCategory({super.key});

  /// Live categories use only their own explicitly assigned image. Offline
  /// demo fixtures may use product photos and bundled jewellery artwork.
  String? _photoFor(
    CommerceStore store,
    String category, {
    required Map<String, String> dynamicPhotoByCategory,
    required Map<String, String> shopPhotoByCategory,
  }) {
    final normalizedCategory = category.trim().toLowerCase();
    if (!store.seedDemoData) {
      return dynamicPhotoByCategory[normalizedCategory];
    }

    final shopHit = shopPhotoByCategory[normalizedCategory];
    if (shopHit != null) return shopHit;

    for (final product in store.allProducts) {
      if (product.category.trim().toLowerCase() == normalizedCategory &&
          product.images.isNotEmpty) {
        return product.images.first;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final content = store.homeSectionContentFor('categories');
    final boxOverride = buildConfiguredCustomBox(
      context,
      content,
      fallbackTitle: 'Shop by Category',
      fallbackCta: HomeSectionDefaults.viewAll,
      fallbackRoute: '/catalogue',
    );
    if (boxOverride != null) return boxOverride;

    final customSlots = content?.customItems ?? const <HomeCustomItem>[];
    final shopProducts = store.shopProducts;
    final activeCategoryKeys = <String>{};
    final shopPhotoByCategory = <String, String>{};
    for (final product in shopProducts) {
      final key = product.category.trim().toLowerCase();
      if (key.isEmpty) continue;
      activeCategoryKeys.add(key);
      if (product.images.isNotEmpty) {
        shopPhotoByCategory.putIfAbsent(key, () => product.images.first);
      }
    }
    final dynamicPhotoByCategory = <String, String>{};
    if (!store.seedDemoData) {
      for (final item in store.dynamicCategories) {
        final image = item.imageUrl?.trim() ?? '';
        if (image.isEmpty) continue;
        final key = item.name.trim().toLowerCase();
        if (key.isNotEmpty) {
          dynamicPhotoByCategory.putIfAbsent(key, () => image);
        }
      }
    }
    final categories = store.seedDemoData
        ? config.categories
        : store.liveCategoryNames
              .where(
                (category) =>
                    activeCategoryKeys.contains(category.trim().toLowerCase()),
              )
              .toList();
    if (categories.isEmpty && customSlots.isEmpty) {
      // Diagnostic: log why the section is empty instead of silently
      // rendering nothing.
      debugPrint(
        '[home:categories] enabled but empty -> '
        'liveCategoryNames=${store.liveCategoryNames.length}, '
        'activeCategoryKeys=${activeCategoryKeys.length}, '
        'shopProducts=${shopProducts.length}, '
        'customItems=${customSlots.length}',
      );
      return const SizedBox.shrink();
    }

    final heading = content?.sectionName.trim().isNotEmpty == true
        ? content!.sectionName.trim()
        : 'Shop by Category';
    final subhead = content?.title.trim().isNotEmpty == true
        ? content!.title.trim()
        : null;
    final ctaLabel = content?.cta.trim().isNotEmpty == true
        ? content!.cta.trim()
        : HomeSectionDefaults.viewAll;
    final viewAllRoute = content?.route.trim().isNotEmpty == true
        ? content!.route.trim()
        : '/catalogue';

    final items = customSlots.isNotEmpty
        ? [
            for (final slot in customSlots)
              EditorialShowcaseItem(
                title: slot.label,
                subtitle: slot.subtitle,
                cta: slot.cta.isNotEmpty ? slot.cta : 'Shop Now',
                route: slot.route,
                imageUrl: slot.imageUrl.trim().isNotEmpty
                    ? slot.imageUrl
                    : _photoFor(
                        store,
                        slot.label,
                        dynamicPhotoByCategory: dynamicPhotoByCategory,
                        shopPhotoByCategory: shopPhotoByCategory,
                      ),
                shape: slot.shape != 'rectangle'
                    ? slot.shape
                    : (content?.imageShape ?? 'rectangle'),
                imageFit: slot.imageFit != 'cover'
                    ? slot.imageFit
                    : (content?.imageFit ?? 'cover'),
                widthWeight: slot.widthWeight,
                badge: slot.badge,
                fallbackIcon: StoreNav.categoryIcon(slot.label),
                itemKey: homeTileKey('categories', slot.label, slot.route),
                onTap: () => navTo(context, slot.route),
              ),
          ]
        : [
            for (final cat in categories)
              EditorialShowcaseItem(
                title: cat,
                cta: 'Shop Now',
                route: '/catalogue?category=${Uri.encodeQueryComponent(cat)}',
                imageUrl: _photoFor(
                  store,
                  cat,
                  dynamicPhotoByCategory: dynamicPhotoByCategory,
                  shopPhotoByCategory: shopPhotoByCategory,
                ),
                shape: content?.imageShape ?? 'rectangle',
                imageFit: content?.imageFit ?? 'cover',
                fallbackIcon: StoreNav.categoryIcon(cat),
                itemKey: homeTileKey(
                  'categories',
                  cat,
                  '/catalogue?category=${Uri.encodeQueryComponent(cat)}',
                ),
                onTap: () => navTo(
                  context,
                  '/catalogue?category=${Uri.encodeQueryComponent(cat)}',
                ),
              ),
          ];

    final tokens = HomeThemeScope.of(context);
    return Container(
      color: tokens.band,
      padding: EdgeInsets.symmetric(vertical: tokens.stackGap),
      child: Column(
        children: [
          _SectionLinkHeader(
            section: 'categories',
            title: heading,
            actionLabel: ctaLabel,
            route: viewAllRoute,
            subtitle: subhead,
          ),
          const SizedBox(height: 14),
          EditorialShowcaseCarousel(
            items: items,
            themeFormat: content?.themeFormat ?? 'default',
            desktopColumns: content?.desktopColumns ?? 4,
            mobileColumns: content?.mobileColumns ?? 2,
            maxWidth: (content?.imageWidth ?? 1360).toDouble().clamp(
              360.0,
              1600.0,
            ),
            autoScroll: true,
          ),
        ],
      ),
    );
  }
}

/// "Shop by Metal": three shade tiles landing on a metal-filtered listing.
class ShopByMetal extends StatelessWidget {
  const ShopByMetal({super.key});

  static const List<(String, Color)> metals = [
    ('Yellow Gold', AppPalette.metalYellow),
    ('White Gold', AppPalette.metalWhite),
    ('Rose Gold', AppPalette.metalRose),
  ];

  static bool hasAvailableMetal(List<Product> shopProducts) {
    for (final metal in metals) {
      if (shopProducts.any((product) => product.matchesMetal(metal.$1))) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final selectedProducts = store.homeProductsFor('metal');
    final content = store.homeSectionContentFor('metal');
    if (config.type != BusinessType.jewellery) return const SizedBox.shrink();
    final boxOverride = buildConfiguredCustomBox(
      context,
      content,
      fallbackTitle: 'Shop by Metal',
    );
    if (boxOverride != null) return boxOverride;

    final customSlots = content?.customItems ?? const <HomeCustomItem>[];
    final shopProducts = store.shopProducts;
    final availableMetals = [
      for (final metal in metals)
        if (shopProducts.any((product) => product.matchesMetal(metal.$1))) metal,
    ];
    if (availableMetals.isEmpty &&
        selectedProducts.isEmpty &&
        customSlots.isEmpty) {
      return const SizedBox.shrink();
    }

    final heading = content?.sectionName.trim().isNotEmpty == true
        ? content!.sectionName.trim()
        : 'Shop by Metal';

    if (customSlots.isNotEmpty &&
        customSlots.any((s) => s.imageUrl.trim().isNotEmpty)) {
      return Container(
        color: HomeThemeScope.of(context).band,
        padding: EdgeInsets.symmetric(vertical: HomeThemeScope.of(context).stackGap),
        child: Column(
          children: [
            _SectionLinkHeader(
              section: 'metal',
              title: heading,
            ),
            const SizedBox(height: 14),
            EditorialShowcaseGrid(
              items: [
                for (final slot in customSlots)
                  EditorialShowcaseItem(
                    title: slot.label,
                    subtitle: slot.subtitle,
                    cta: slot.cta.isNotEmpty ? slot.cta : 'Shop Now',
                    route: slot.route,
                    imageUrl: slot.imageUrl,
                    shape: slot.shape != 'rectangle'
                        ? slot.shape
                        : (content?.imageShape ?? 'rectangle'),
                    imageFit: slot.imageFit,
                    widthWeight: slot.widthWeight,
                    badge: slot.badge,
                    itemKey: homeTileKey('metal', slot.label, slot.route),
                    onTap: () => navTo(context, slot.route),
                  ),
              ],
              themeFormat: content?.themeFormat ?? 'default',
              desktopColumns: content?.desktopColumns ?? 3,
              mobileColumns: content?.mobileColumns ?? 2,
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLinkHeader(section: 'metal', title: heading),
        const SizedBox(height: AppSpacing.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (customSlots.isNotEmpty)
                for (final slot in customSlots)
                  Material(
                    color: Colors.transparent,
                    borderRadius: AppRadius.allPill,
                    child: InkWell(
                      key: homeTileKey('metal', slot.label, slot.route),
                      borderRadius: AppRadius.allPill,
                      onTap: () => navTo(context, slot.route),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: AppPalette.surface,
                          borderRadius: AppRadius.allPill,
                          border: Border.all(color: AppPalette.border),
                        ),
                        child: Text(
                          slot.label,
                          style: AppTypography.label.copyWith(
                            color: AppPalette.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  )
              else
                for (final (name, swatch) in availableMetals)
                  Material(
                    color: Colors.transparent,
                    borderRadius: AppRadius.allPill,
                    child: InkWell(
                      key: homeTileKey(
                        'metal',
                        name,
                        catalogueLocation(metal: name),
                      ),
                      borderRadius: AppRadius.allPill,
                      onTap: () => navTo(context, catalogueLocation(metal: name)),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: AppPalette.surface,
                          borderRadius: AppRadius.allPill,
                          border: Border.all(color: AppPalette.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                color: swatch,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppPalette.border),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              name,
                              style: AppTypography.label.copyWith(
                                color: AppPalette.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
        if (selectedProducts.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          ProductRail(
            products: selectedProducts,
            frameSize: content?.productFrameSize ?? 'standard',
            frameEffect: content?.productFrameEffect ?? 'none',
          ),
        ],
      ],
    );
  }
}

/// "Collections" rail built from the verified collection tiles (Â§4.2), so the
/// home page and the mega-menu cannot drift apart. Each tile is a photo card
/// (owner-set image, else a catalogue shot that matches the collection name),
/// with the label on a slim black bar â€” image first, minimal gutters.
class CollectionsRail extends StatelessWidget {
  const CollectionsRail({super.key});

  String? _photoFor(List<Product> products, ShopCollection tile) {
    if (tile.imageUrl.isNotEmpty) return tile.imageUrl;
    if (products.isEmpty) return null;
    final needle = '${tile.name} ${tile.route}'.toLowerCase();
    for (final product in products) {
      if (product.images.isNotEmpty &&
          needle.contains(product.category.toLowerCase())) {
        return product.images.first;
      }
    }
    final pick = products[tile.name.hashCode.abs() % products.length];
    return pick.images.isNotEmpty ? pick.images.first : null;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final content = store.homeSectionContentFor('collections');
    final boxOverride = buildConfiguredCustomBox(
      context,
      content,
      fallbackTitle: 'Our Trending Collections',
    );
    if (boxOverride != null) return boxOverride;

    final tiles = store.visibleCollections;
    final customSlots = content?.customItems ?? const <HomeCustomItem>[];
    if (tiles.isEmpty && customSlots.isEmpty) return const SizedBox.shrink();
    final shopProducts = customSlots.isEmpty ? store.shopProducts : const <Product>[];

    final heading = content?.sectionName.trim().isNotEmpty == true
        ? content!.sectionName.trim()
        : 'Our Trending Collections';
    final subhead = content?.title.trim().isNotEmpty == true
        ? content!.title.trim()
        : null;
    final ctaLabel = content?.cta.trim().isNotEmpty == true
        ? content!.cta.trim()
        : 'Shop Now';

    final items = customSlots.isNotEmpty
        ? [
            for (final slot in customSlots)
              EditorialShowcaseItem(
                title: slot.label,
                subtitle: slot.subtitle,
                cta: slot.cta.isNotEmpty ? slot.cta : ctaLabel,
                route: slot.route,
                imageUrl: slot.imageUrl,
                shape: slot.shape != 'rectangle'
                    ? slot.shape
                    : (content?.imageShape ?? 'rectangle'),
                imageFit: slot.imageFit != 'cover'
                    ? slot.imageFit
                    : (content?.imageFit ?? 'cover'),
                widthWeight: slot.widthWeight,
                badge: slot.badge,
                fallbackIcon: StoreNav.categoryIcon(slot.label),
                itemKey: homeTileKey('collections', slot.label, slot.route),
                onTap: () => navTo(context, slot.route),
              ),
          ]
        : [
            for (final tile in tiles)
              EditorialShowcaseItem(
                title: tile.name,
                cta: ctaLabel,
                route: tile.route,
                imageUrl: _photoFor(shopProducts, tile),
                shape: content?.imageShape ?? 'rectangle',
                imageFit: content?.imageFit ?? 'cover',
                fallbackIcon: StoreNav.categoryIcon(tile.name),
                itemKey: homeTileKey('collections', tile.name, tile.route),
                onTap: () => navTo(context, tile.route),
              ),
          ];

    final tokens = HomeThemeScope.of(context);
    return Container(
      color: tokens.band,
      padding: EdgeInsets.symmetric(vertical: tokens.stackGap),
      child: Column(
        children: [
          _SectionLinkHeader(
            section: 'collections',
            title: heading,
            actionLabel: ctaLabel,
            route: '/catalogue',
            subtitle: subhead,
          ),
          SizedBox(height: tokens.stackGap),
          EditorialShowcaseGrid(
            items: items,
            themeFormat: content?.themeFormat ?? 'default',
            desktopColumns: content?.desktopColumns ?? 4,
            mobileColumns: content?.mobileColumns ?? 2,
            maxWidth: (content?.imageWidth ?? 1360).toDouble().clamp(
              360.0,
              1600.0,
            ),
          ),
        ],
      ),
    );
  }
}

/// Matching-product recommendations (UI spec Â§1.06): necklace + earrings,
/// chain + pendant, bangle + ring, and complete sets â€” a retailer can buy the
/// pieces together. Each tile shows the piece with its wholesale price.
class CompleteLookRail extends StatelessWidget {
  const CompleteLookRail({super.key});

  /// Title -> the pair of category needles that make a look.
  static const List<(String, String, String)> pairings = [
    ('Necklace + Earrings', 'necklace', 'earring'),
    ('Chain + Pendant', 'chain', 'pendant'),
    ('Bangle + Ring', 'bangle', 'ring'),
    ('Complete Bridal Set', 'bridal', 'necklace'),
  ];

  static bool _matches(Product product, String needle) =>
      product.category.toLowerCase().contains(needle);

  static List<Product> _candidates(List<Product> products, String needle) {
    final candidates =
        products
            .where(
              (product) =>
                  _matches(product, needle) &&
                  product.images.isNotEmpty &&
                  product.isAvailable,
            )
            .toList()
          ..sort((a, b) => b.rating.compareTo(a.rating));
    return candidates;
  }

  static (Product, Product)? _bestPair(
    List<Product> products,
    String firstNeedle,
    String secondNeedle,
  ) {
    final first = _candidates(products, firstNeedle);
    final second = _candidates(products, secondNeedle);
    (Product, Product)? best;
    var bestScore = -1.0;
    for (final a in first) {
      for (final b in second) {
        if (a.id == b.id) continue;
        final sharesOccasion = a.occasions.any(
          (occasion) => b.occasions.any(
            (other) => other.toLowerCase() == occasion.toLowerCase(),
          ),
        );
        // Only recommend a set together when both pieces suit at least one
        // of the same occasions; missing seller metadata should not invent a
        // match.
        if (!sharesOccasion) continue;
        final score = a.rating + b.rating;
        if (score > bestScore) {
          best = (a, b);
          bestScore = score;
        }
      }
    }
    return best;
  }

  /// Resolves the curated look pairs without building widgets so rhythm spacing
  /// knows accurately whether this section collapses to `SizedBox.shrink()`.
  static List<({String title, List<Product> products})> looksFor(
    List<Product> products,
  ) {
    final looks = <({String title, List<Product> products})>[];
    final used = <String>{};
    for (final (title, first, second) in pairings) {
      final pair = _bestPair(products, first, second);
      if (pair == null) continue;
      final (a, b) = pair;
      // One shared piece (e.g. a bridal necklace) can complete two looks;
      // keep each piece in a single look so the rail stays varied.
      if (used.contains(a.id) || used.contains(b.id)) continue;
      used
        ..add(a.id)
        ..add(b.id);
      looks.add((title: title, products: [a, b]));
    }
    return looks;
  }

  @override
  Widget build(BuildContext context) {
    final products = context.watch<CommerceStore>().homeProductsFor(
      'completeLook',
    );
    final looks = looksFor(products);
    if (looks.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionLinkHeader(
          section: 'completeLook',
          title: 'Complete the Look',
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 196,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            itemCount: looks.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, index) {
              final look = looks[index];
              return Container(
                width: 300,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppPalette.surface,
                  borderRadius: AppRadius.allMd,
                  border: Border.all(color: AppPalette.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(look.title, style: AppTypography.label),
                    const SizedBox(height: AppSpacing.sm),
                    Expanded(
                      child: Row(
                        children: [
                          for (var i = 0; i < look.products.length; i++) ...[
                            if (i > 0) const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: _LookProduct(product: look.products[i]),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _LookProduct extends StatelessWidget {
  const _LookProduct({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => navTo(context, '/product/${product.id}'),
        borderRadius: AppRadius.allSm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: AppRadius.allSm,
                child: ProductImageTile(
                  url: product.images.first,
                  fit: BoxFit.cover,
                  placeholderIcon: product.icon,
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              product.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (config.rules.showPrices)
              Text(
                '${Pricing.money(product.price, currencySymbol: config.currencySymbol)} / unit',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(
                  fontSize: 10.5,
                  color: AppPalette.goldDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Bestsellers" rail: badge holders first, then the best rated pieces, with a
/// `View all` hop to the `/bestsellers` collection route.
class BestsellersRail extends StatelessWidget {
  const BestsellersRail({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final soldUnits = <String, int>{};
    for (final order in store.allOrders) {
      if (order.status == OrderStatus.cancelled ||
          order.status == OrderStatus.returned) {
        continue;
      }
      for (final item in order.items) {
        soldUnits.update(
          item.productId,
          (quantity) => quantity + item.quantity,
          ifAbsent: () => item.quantity,
        );
      }
    }
    final products = [...store.homeProductsFor('bestsellers')]
      ..sort((a, b) {
        final sales = (soldUnits[b.id] ?? 0).compareTo(soldUnits[a.id] ?? 0);
        if (sales != 0) return sales;
        final aBest = a.badges.contains('Bestseller') ? 1 : 0;
        final bBest = b.badges.contains('Bestseller') ? 1 : 0;
        if (aBest != bBest) return bBest - aBest;
        final rating = b.rating.compareTo(a.rating);
        return rating != 0 ? rating : b.reviewCount.compareTo(a.reviewCount);
      });
    final best = products.take(10).toList();
    if (best.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionLinkHeader(
          section: 'bestsellers',
          title: 'Bestsellers',
          route: '/bestsellers',
        ),
        const SizedBox(height: AppSpacing.md),
        ProductRail(
          products: best,
          frameSize:
              store.homeSectionContentFor('bestsellers')?.productFrameSize ??
              'standard',
          frameEffect:
              store.homeSectionContentFor('bestsellers')?.productFrameEffect ??
              'none',
          bestsellerIds: {
            for (final entry in soldUnits.entries)
              if (entry.value > 0) entry.key,
            // Merchandised bestsellers keep the badge even before real sales
            // data exists (UI spec Â§1.01).
            for (final product in products)
              if (product.badges.any(
                (badge) => badge.toLowerCase().contains('best'),
              ))
                product.id,
          },
        ),
      ],
    );
  }
}

/// "Shop by Occasion": the five verified wear facets (Â§4.2) as quick tiles.
class ShopByOccasion extends StatelessWidget {
  const ShopByOccasion({super.key});

  static const List<(String, IconData, String)> occasions = [
    ('Daily', Icons.wb_sunny_outlined, '/diamond-earring/daily-wear'),
    ('Casual', Icons.weekend_outlined, '/diamond-earring/casual-wear'),
    ('Office', Icons.business_center_outlined, '/diamond-earring/office-wear'),
    ('Party', Icons.celebration_outlined, '/diamond-earring/party-wear'),
    (
      'Festive & Bridal',
      Icons.favorite_outline,
      '/diamond-earring/festive-bridal-wear',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    if (config.type != BusinessType.jewellery) return const SizedBox.shrink();
    final store = context.watch<CommerceStore>();
    final content = store.homeSectionContentFor('occasion');
    final boxOverride = buildConfiguredCustomBox(
      context,
      content,
      fallbackTitle: 'Shop by Occasion',
    );
    if (boxOverride != null) return boxOverride;

    final customSlots = content?.customItems ?? const <HomeCustomItem>[];
    final heading = content?.sectionName.trim().isNotEmpty == true
        ? content!.sectionName.trim()
        : 'Shop by Occasion';

    if (customSlots.isNotEmpty &&
        customSlots.any((s) => s.imageUrl.trim().isNotEmpty)) {
      return Container(
        color: HomeThemeScope.of(context).band,
        padding: EdgeInsets.symmetric(vertical: HomeThemeScope.of(context).stackGap),
        child: Column(
          children: [
            _SectionLinkHeader(
              section: 'occasion',
              title: heading,
            ),
            const SizedBox(height: 14),
            EditorialShowcaseGrid(
              items: [
                for (final slot in customSlots)
                  EditorialShowcaseItem(
                    title: slot.label,
                    subtitle: slot.subtitle,
                    cta: slot.cta.isNotEmpty ? slot.cta : 'Shop Now',
                    route: slot.route,
                    imageUrl: slot.imageUrl,
                    shape: slot.shape != 'rectangle'
                        ? slot.shape
                        : (content?.imageShape ?? 'rectangle'),
                    imageFit: slot.imageFit,
                    widthWeight: slot.widthWeight,
                    badge: slot.badge,
                    itemKey: homeTileKey('occasion', slot.label, slot.route),
                    onTap: () => navTo(context, slot.route),
                  ),
              ],
              themeFormat: content?.themeFormat ?? 'default',
              desktopColumns: content?.desktopColumns ?? 4,
              mobileColumns: content?.mobileColumns ?? 2,
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLinkHeader(
          section: 'occasion',
          title: heading,
        ),
        const SizedBox(height: AppSpacing.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (customSlots.isNotEmpty)
                for (final slot in customSlots)
                  Material(
                    color: Colors.transparent,
                    borderRadius: AppRadius.allPill,
                    child: InkWell(
                      key: homeTileKey('occasion', slot.label, slot.route),
                      borderRadius: AppRadius.allPill,
                      onTap: () => navTo(context, slot.route),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: AppPalette.surface,
                          borderRadius: AppRadius.allPill,
                          border: Border.all(color: AppPalette.border),
                        ),
                        child: Text(
                          slot.label,
                          style: AppTypography.label.copyWith(
                            color: AppPalette.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  )
              else
                for (final (label, icon, route) in occasions)
                  Material(
                    color: Colors.transparent,
                    borderRadius: AppRadius.allPill,
                    child: InkWell(
                      key: homeTileKey('occasion', label, route),
                      borderRadius: AppRadius.allPill,
                      onTap: () => navTo(context, route),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: AppPalette.surface,
                          borderRadius: AppRadius.allPill,
                          border: Border.all(color: AppPalette.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, size: 15, color: config.primaryColor),
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.label.copyWith(
                                  color: AppPalette.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Bridal & Festive Collection": the full-width Bandhan editorial band plus a
/// rail of wedding/festive stock so the section sells product, not just mood
/// (homepage spec Â§1.04).
class BridalBanner extends StatelessWidget {
  const BridalBanner({super.key});

  /// Bridal, temple and matching-set stock, plus anything tagged for a
  /// wedding or festival (homepage spec Â§1.04).
  bool _isBridalOrFestive(Product product) {
    final category = product.category.toLowerCase();
    return category.contains('bridal') ||
        category.contains('temple') ||
        category.contains('set') ||
        product.occasions.any(
          (occasion) =>
              occasion.toLowerCase().contains('wedding') ||
              occasion.toLowerCase().contains('festive'),
        );
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    if (config.type != BusinessType.jewellery) return const SizedBox.shrink();

    final store = context.watch<CommerceStore>();
    final bridal =
        [...store.homeProductsFor('bridal')]
            .where(
              (product) => product.isAvailable && _isBridalOrFestive(product),
            )
            .toList()
          ..sort((a, b) => b.rating.compareTo(a.rating));
    final picks = bridal.take(10).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: homeTileKey('bridal', 'Bandhan', '/realbrides'),
              borderRadius: AppRadius.allLg,
              onTap: () => navTo(context, '/realbrides'),
              child: Ink(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      config.primaryColor,
                      Color.lerp(
                        config.primaryColor,
                        config.secondaryColor,
                        0.6,
                      )!,
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: AppRadius.allLg,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'BANDHAN',
                              style: AppTypography.eyebrow.copyWith(
                                color: AppPalette.goldLight,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'The bridal collection',
                              style: AppTypography.title.copyWith(
                                color: config.onPrimaryColor,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Temple sets, polki and kundan designs for the big day.',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(
                                color: config.onPrimaryColor.withValues(
                                  alpha: 0.88,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            // UI spec Â§5.28: a clear call-to-action button,
                            // never a plain text pill.
                            FilledButton.icon(
                              onPressed: () => navTo(context, '/realbrides'),
                              icon: const Icon(Icons.arrow_forward, size: 15),
                              label: const Text('EXPLORE BRIDAL'),
                              style: FilledButton.styleFrom(
                                backgroundColor: config.onPrimaryColor,
                                foregroundColor: config.primaryColor,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.sm,
                                ),
                                textStyle: AppTypography.label,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Icon(
                        Icons.favorite_outline,
                        size: 54,
                        color: config.onPrimaryColor.withValues(alpha: 0.35),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (picks.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          const _SectionLinkHeader(
            section: 'bridal',
            title: 'Bridal & Festive',
            route: '/catalogue',
          ),
          const SizedBox(height: AppSpacing.md),
          ProductRail(
            products: picks,
            badgeOverride: 'Bridal & festive',
            frameSize:
                store.homeSectionContentFor('bridal')?.productFrameSize ??
                'standard',
            frameEffect:
                store.homeSectionContentFor('bridal')?.productFrameEffect ??
                'none',
          ),
        ],
      ],
    );
  }
}

/// "For Everyone, For Every Style" ("Gifts / For Her / For Him"): customizable
/// segmented showcase of category cards backed by Home Builder or live store categories.
class GiftSplit extends StatefulWidget {
  const GiftSplit({super.key});

  @override
  State<GiftSplit> createState() => _GiftSplitState();
}

class _GiftSplitState extends State<GiftSplit> {
  String _selectedGroup = 'For Her';

  static const _herDefaults = <String>[
    'Earrings',
    'Pendants',
    'Necklaces',
    'Rings',
  ];
  static const _himDefaults = <String>[
    'Signet Ring',
    'Bangles & Bracelets',
    'Gold Coins & Bars',
    'Solitaire',
  ];

  String? _imageForCategory(
    String label, {
    required Map<String, String> dynamicPhotoByCategory,
    required List<Product> products,
  }) {
    final needle = label.trim().toLowerCase();
    final dynamicHit = dynamicPhotoByCategory[needle];
    if (dynamicHit != null) return dynamicHit;
    for (final product in products) {
      final pCat = product.category.toLowerCase();
      if ((pCat == needle || pCat.contains(needle) || needle.contains(pCat)) &&
          product.images.isNotEmpty) {
        return product.images.first;
      }
    }
    if (products.isNotEmpty) {
      final idx = label.hashCode.abs() % products.length;
      if (products[idx].images.isNotEmpty) {
        return products[idx].images.first;
      }
    }
    return null;
  }

  List<HomeCustomItem> _cardsFor(
    CommerceStore store,
    HomeSectionContent? content,
    String group,
  ) {
    final custom = content?.customItems
        .where(
          (i) =>
              (i.group.isEmpty && group == 'For Her') ||
              i.group.toLowerCase() == group.toLowerCase(),
        )
        .toList();
    if (custom != null && custom.isNotEmpty) return custom;
    if (!store.seedDemoData) return const [];

    final liveCats = store.liveCategoryNames;
    final lowerCats = [for (final c in liveCats) c.toLowerCase()];
    final products = store.shopProducts;
    final dynamicPhotoByCategory = <String, String>{};
    for (final cat in store.dynamicCategories) {
      final img = cat.imageUrl?.trim() ?? '';
      if (img.isEmpty) continue;
      final key = cat.name.trim().toLowerCase();
      if (key.isNotEmpty) dynamicPhotoByCategory.putIfAbsent(key, () => img);
    }

    final candidates = group == 'For Her' ? _herDefaults : _himDefaults;
    final picked = <HomeCustomItem>[];
    for (final name in candidates) {
      final lowerName = name.toLowerCase();
      var matchedCat = '';
      for (var i = 0; i < liveCats.length; i++) {
        final lowerCat = lowerCats[i];
        if (lowerCat == lowerName ||
            lowerCat.contains(lowerName) ||
            lowerName.contains(lowerCat)) {
          matchedCat = liveCats[i];
          break;
        }
      }
      final label = matchedCat.isNotEmpty ? matchedCat : name;
      picked.add(
        HomeCustomItem(
          label: label,
          route: '/catalogue?category=${Uri.encodeQueryComponent(label)}',
          imageUrl:
              _imageForCategory(
                label,
                dynamicPhotoByCategory: dynamicPhotoByCategory,
                products: products,
              ) ??
              '',
          group: group,
        ),
      );
    }
    return picked;
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    if (config.type != BusinessType.jewellery) return const SizedBox.shrink();
    final store = context.watch<CommerceStore>();
    final content = store.homeSectionContentFor('gifts');
    final herCards = _cardsFor(store, content, 'For Her');
    final himCards = _cardsFor(store, content, 'For Him');
    if (herCards.isEmpty && himCards.isEmpty) {
      return const SizedBox.shrink();
    }
    final activeGroup = (_selectedGroup == 'For Him' && himCards.isNotEmpty) ||
            herCards.isEmpty
        ? (himCards.isNotEmpty ? 'For Him' : 'For Her')
        : 'For Her';
    final cards = activeGroup == 'For Him' ? himCards : herCards;
    final heading = content?.sectionName.trim().isNotEmpty == true
        ? content!.sectionName.trim()
        : 'For Everyone, For Every Style';
    final subhead = content?.title.trim().isNotEmpty == true
        ? content!.title.trim()
        : null;
    final fit = content?.imageFit == 'contain' ? BoxFit.contain : BoxFit.cover;
    final isHer = activeGroup == 'For Her';

    final tokens = HomeThemeScope.of(context);
    Widget segmentPill(String label) {
      final active = activeGroup == label;
      return Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: () => setState(() => _selectedGroup = label),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: active
                  ? LinearGradient(
                      colors: [tokens.accent, AppPalette.goldDark],
                    )
                  : null,
              color: active ? null : Colors.transparent,
            ),
            child: Text(
              label,
              style: tokens.bodyStyle(
                color: active ? tokens.surface : tokens.ink,
                size: 13.5,
                weight: active ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    }

    Widget styleCard(HomeCustomItem item, int idx) {
      final backdropColors = isHer
          ? [tokens.ground, AppPalette.copperTint]
          : [tokens.band, tokens.accentSoft];
      final titleInk = tokens.ink;
      final cardFit = item.imageFit == 'contain' ? BoxFit.contain : fit;
      final cardShape = item.shape != 'rectangle'
          ? item.shape
          : (content?.imageShape ?? 'rectangle');

      final placement = item.media?.resolve(
        isMobile: Responsive.isMobile(context),
        fallbackUrl: item.imageUrl.trim(),
      );
      final mediaUrl = (placement != null && placement.hasUrl)
          ? placement.urlForWidth(800)
          : item.imageUrl.trim();
      final focalAlignment = placement != null
          ? Alignment(placement.focalX * 2 - 1, placement.focalY * 2 - 1)
          : Alignment.center;
      return StorefrontImageClip(
        shape: cardShape,
        borderRadius: tokens.radiusMd,
        child: _LuxuryHoverCard(
          key: homeTileKey('gifts', item.label, item.route),
          onTap: () => navTo(context, item.route),
          gradientColors: backdropColors,
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.25),
                    radius: 0.75,
                    colors: [
                      tokens.surface.withValues(alpha: 0.6),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              if (mediaUrl.isNotEmpty)
                Padding(
                  padding: cardFit == BoxFit.contain
                      ? const EdgeInsets.fromLTRB(16, 14, 16, 56)
                      : EdgeInsets.zero,
                  child: ProductImageTile(
                    url: mediaUrl,
                    fit: cardFit,
                    alignment: focalAlignment,
                    placeholderIcon: StoreNav.categoryIcon(item.label),
                    placeholderColor: Colors.transparent,
                    placeholderAccent: tokens.accent,
                  ),
                )
              else
                Center(
                  child: Icon(
                    StoreNav.categoryIcon(item.label),
                    size: 52,
                    color: tokens.accent,
                  ),
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      backdropColors[0].withValues(alpha: 0.35),
                      backdropColors[1].withValues(alpha: 0.95),
                    ],
                    stops: const [0.58, 0.78, 1.0],
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14, left: 10, right: 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.surface.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: tokens.hairline,
                      ),
                    ),
                    child: Text(
                      item.label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.displayStyle(
                        color: titleInk,
                        size: 16,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: tokens.sectionPadX),
      child: Column(
        children: [
          _SectionLinkHeader(
            section: 'gifts',
            title: heading,
            subtitle: subhead,
          ),
          SizedBox(height: tokens.stackGap),
          if (herCards.isNotEmpty && himCards.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: tokens.surface,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: tokens.hairline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  segmentPill('For Her'),
                  segmentPill('For Him'),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              if (cards.isEmpty) return const SizedBox.shrink();
              if (Responsive.isDesktop(context) ||
                  constraints.maxWidth >= Responsive.tabletMax * 0.76) {
                final items = cards.take(4).toList();
                const gap = 14.0;
                final cardW =
                    (constraints.maxWidth - (items.length - 1) * gap) /
                    items.length;
                final cardH = (cardW * 1.05).clamp(210.0, 290.0);
                return Row(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(width: gap),
                      SizedBox(
                        width: cardW,
                        height: cardH,
                        child: styleCard(items[i], i),
                      ),
                    ],
                  ],
                );
              }
              if (cards.length >= 3) {
                const gap = 10.0;
                final featuredH =
                    (constraints.maxWidth * 0.44).clamp(150.0, 220.0);
                final split = cards.skip(1).take(2).toList();
                final splitW = (constraints.maxWidth - gap) / 2;
                final splitH = (splitW * 0.88).clamp(145.0, 210.0);
                final remaining = cards.skip(3).toList();
                return Column(
                  children: [
                    SizedBox(
                      width: constraints.maxWidth,
                      height: featuredH,
                      child: styleCard(cards[0], 0),
                    ),
                    const SizedBox(height: gap),
                    Row(
                      children: [
                        for (var i = 0; i < split.length; i++) ...[
                          if (i > 0) const SizedBox(width: gap),
                          SizedBox(
                            width: splitW,
                            height: splitH,
                            child: styleCard(split[i], i + 1),
                          ),
                        ],
                      ],
                    ),
                    if (remaining.isNotEmpty) ...[
                      const SizedBox(height: gap),
                      Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (var i = 0; i < remaining.length; i++)
                            SizedBox(
                              width: splitW,
                              height: splitH,
                              child: styleCard(remaining[i], i + 3),
                            ),
                        ],
                      ),
                    ],
                  ],
                );
              }
              const gap = 10.0;
              final cardW = cards.length == 1
                  ? constraints.maxWidth
                  : (constraints.maxWidth - gap) / 2;
              final cardH = (cardW * 0.95).clamp(150.0, 220.0);
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (var i = 0; i < cards.length; i++)
                    SizedBox(
                      width: cardW,
                      height: cardH,
                      child: styleCard(cards[i], i),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Interactive Services Strip (`Bespoke Custom Studio`, `Virtual Try-On`, etc.),
/// customizable via Home Builder's `services` section customItems or defaults.
class ServicesStrip extends StatelessWidget {
  const ServicesStrip({super.key});

  static const _defaultServices = [
    (
      'Bespoke Custom Studio',
      'Upload inspiration photos/videos, select Purity, Metal & Craft specs.',
      '/custom-orders',
      Icons.design_services_outlined,
      'Start Custom Order',
    ),
    (
      'Virtual Try-On Suite',
      'Preview solitaire rings, earrings & necklaces live on your camera.',
      '/virtual-try-on',
      Icons.view_in_ar_outlined,
      'Try Live Now',
    ),
    (
      'Boutique & Video Concierge',
      'Book an in-store private viewing or connect live via showroom video.',
      '/tryinstore',
      Icons.storefront_outlined,
      'Book Appointment',
    ),
    (
      '24K Bullion & Gifting',
      'Hallmarked gold coins, bars and celebration jewellery vouchers.',
      '/catalogue?category=Gold%20Coins%20%26%20Bars',
      Icons.monetization_on_outlined,
      'Shop Bullion',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    if (config.type != BusinessType.jewellery) return const SizedBox.shrink();
    final store = context.watch<CommerceStore>();
    final content = store.homeSectionContentFor('services');
    final customCards = content?.customItems ?? const <HomeCustomItem>[];
    final items = customCards.isNotEmpty
        ? customCards
              .asMap()
              .entries
              .map(
                (e) => (
                  e.value.label,
                  e.value.subtitle.isNotEmpty
                      ? e.value.subtitle
                      : 'Custom curated boutique service',
                  e.value.route,
                  _defaultServices[e.key % _defaultServices.length].$4,
                  e.value.badge.isNotEmpty ? e.value.badge : 'Explore',
                ),
              )
              .toList()
        : _defaultServices;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionLinkHeader(
          section: 'services',
          title: 'Signature Boutique Experiences',
        ),
        const SizedBox(height: AppSpacing.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cols = Responsive.isDesktop(context)
                  ? 4
                  : (!Responsive.isMobile(context) ? 2 : 1);
              const spacing = AppSpacing.md;
              final cardWidth =
                  (constraints.maxWidth - (cols - 1) * spacing) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final (title, desc, route, icon, cta) in items)
                    SizedBox(
                      width: cardWidth,
                      child: Material(
                        color: AppPalette.surface,
                        borderRadius: AppRadius.allLg,
                        child: InkWell(
                          key: homeTileKey('services', title, route),
                          borderRadius: AppRadius.allLg,
                          onTap: () => navTo(context, route),
                          child: Container(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            decoration: BoxDecoration(
                              borderRadius: AppRadius.allLg,
                              border: Border.all(
                                color: AppPalette.gold.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: HomeThemeScope.of(context).accentSoft,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: HomeThemeScope.of(context).hairline,
                                    ),
                                  ),
                                  child: Icon(
                                    icon,
                                    size: 20,
                                    color: AppPalette.goldDark,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  title,
                                  style: AppTypography.subtitle.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: HomeThemeScope.of(context).ink,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  desc,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption.copyWith(
                                    color: AppPalette.textSecondary,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      cta,
                                      style: AppTypography.label.copyWith(
                                        color: config.primaryColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.arrow_forward,
                                      size: 14,
                                      color: config.primaryColor,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Optional social strip (Â§6.1 #13) â€” decorative by design: no outbound
/// launcher ships in the app, so the strip shows presence without dead taps.
class SocialStrip extends StatelessWidget {
  const SocialStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    const icons = [
      Icons.camera_alt_outlined,
      Icons.chat_bubble_outline,
      Icons.play_circle_outline,
      Icons.public,
    ];
    return Column(
      children: [
        const _SectionLinkHeader(section: 'social', title: 'In the spotlight'),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.sm,
          children: [
            for (final icon in icons)
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppPalette.surfaceMuted,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 20, color: config.primaryColor),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Tag us for a chance to be featured.',
          style: AppTypography.caption.copyWith(color: AppPalette.textHint),
        ),
      ],
    );
  }
}

/// SEO about block (Â§6.1 #14): H1 "Online Diamond Jewellery Store" plus the
/// five H3 category links, collapsed behind an accordion on compact widths.
class AboutCollection extends StatelessWidget {
  const AboutCollection({super.key});

  static const List<(String, String)> links = [
    ('Diamond Pendants', '/diamond-pendant'),
    ('Diamond Rings', '/diamond-ring'),
    ('Diamond Necklaces', '/diamond-necklace'),
    ('Diamond Earrings', '/diamond-earrings'),
    ('Diamond Bracelets', '/diamond-bracelet'),
  ];

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    if (config.type != BusinessType.jewellery) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Container(
        decoration: BoxDecoration(
          color: AppPalette.surfaceMuted,
          borderRadius: AppRadius.allMd,
        ),
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          title: Text(
            'Online Diamond Jewellery Store',
            style: AppTypography.subtitle,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Shop certified diamond jewellery online â€” designs in '
                    'hallmarked gold, crafted for everyday wear and shipped '
                    'with lifetime support.',
                    style: AppTypography.bodyMuted.copyWith(fontSize: 13.5),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (final (label, route) in links)
                    Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        key: homeTileKey('about', label, route),
                        onTap: () => navTo(context, route),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Icon(
                                Icons.chevron_right,
                                size: 16,
                                color: config.primaryColor,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  label,
                                  style: AppTypography.label.copyWith(
                                    color: AppPalette.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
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



