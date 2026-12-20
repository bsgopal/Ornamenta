import 'dart:math' as math;

import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/cms.dart';
import '../../core/store/commerce_store.dart';
import '../config/providers/business_config_provider.dart';
import '../../widgets/jewellery_collage_hero.dart';
import '../../widgets/product_card.dart';
import '../../widgets/storefront_image_clip.dart';
import '../shell/site_footer.dart';
import 'airborne_storefront_showcase.dart';
import 'home_sections.dart';
import 'home_tokens.dart';
import 'templates/home_template_registry.dart';

/// One slot in the ordered home stack (§6.1): a stable id for keys/reordering
/// plus the builder that draws the section.
class HomeSection {
  const HomeSection(this.id, this.build);

  /// Stable identifier, e.g. `hero` — used as the widget key and the unit of
  /// reordering.
  final String id;
  final WidgetBuilder build;
}

/// The home page as an ordered list of sections (§6.1 / §16.2), so sections
/// can be reordered or hidden without redesigning the page.
class HomeLayout {
  const HomeLayout(this.sections);

  final List<HomeSection> sections;

  /// Five-Act editorial narrative (`P2`):
  /// Act 1 Stage (`hero`), Act 2 Discover (`categories` -> `collections` -> `occasion` -> `gifts`),
  /// Act 3 Product (`newArrivals` -> `bestsellers` -> `trending` -> `metal` -> `price` -> `deals`),
  /// Act 4 Story (`bridal` -> `completeLook` -> `details` -> `services` -> `about` -> `express`),
  /// Act 5 Retain (`recentlyViewed` -> `social` -> `footer`).
  factory HomeLayout.standard() => HomeLayout([
    const HomeSection('airborneShowcase', _airborneShowcase),
    const HomeSection('hero', _hero),
    const HomeSection('categories', _categories),
    const HomeSection('collections', _collections),
    const HomeSection('occasion', _occasion),
    const HomeSection('gifts', _gifts),
    const HomeSection('newArrivals', _newArrivals),
    const HomeSection('bestsellers', _bestsellers),
    const HomeSection('trending', _trending),
    const HomeSection('metal', _metal),
    const HomeSection('price', _price),
    const HomeSection('deals', _deals),
    const HomeSection('bridal', _bridal),
    const HomeSection('completeLook', _completeLook),
    const HomeSection('details', _details),
    const HomeSection('services', _services),
    const HomeSection('about', _about),
    const HomeSection('express', _express),
    const HomeSection('recentlyViewed', _recentlyViewed),
    const HomeSection('social', _social),
    const HomeSection('footer', _footer),
  ]);

  /// Returns a copy with the listed ids moved to the front, in that order.
  /// Ids omitted from [order] keep their original relative order behind them,
  /// and unknown ids are ignored — so a caller can nudge one section without
  /// restating the whole stack.
  HomeLayout reorder(List<String> order) {
    final byId = {for (final section in sections) section.id: section};
    final reordered = <HomeSection>[];
    for (final id in order) {
      final section = byId.remove(id);
      if (section != null) reordered.add(section);
    }
    reordered.addAll(sections.where((section) => byId.containsKey(section.id)));
    return HomeLayout(reordered);
  }
}

Widget _airborneShowcase(BuildContext context) =>
    const AirborneStorefrontShowcase();
Widget _hero(BuildContext context) => const HeroBanner();
Widget _express(BuildContext context) => const ExpressStrip();
Widget _categories(BuildContext context) => const ShopByCategory();

/// The editorial "Made to be noticed" collage — now a first-class section so
/// the Home Builder can reorder or hide it like every other block.
Widget _details(BuildContext context) => const _DetailsSection();

class _DetailsSection extends StatelessWidget {
  const _DetailsSection();

  @override
  Widget build(BuildContext context) {
    final products =
        [
          ...context.select((CommerceStore s) => s.homeProductsFor('details')),
        ]..sort((a, b) {
          final rating = b.rating.compareTo(a.rating);
          return rating != 0 ? rating : b.reviewCount.compareTo(a.reviewCount);
        });
    if (products.isEmpty) return const SizedBox.shrink();
    // The editorial collage needs three distinct picks; skipping ten on a
    // small demo catalogue left two (the hero collapsed to nothing).
    final source = products.length > 8 ? products.sublist(4) : products;
    return JewelleryCollageHero(products: source);
  }
}

Widget _metal(BuildContext context) => const ShopByMetal();
Widget _collections(BuildContext context) => const CollectionsRail();
Widget _bestsellers(BuildContext context) => const BestsellersRail();
Widget _newArrivals(BuildContext context) => const NewArrivalsRail();
Widget _trending(BuildContext context) => const TrendingRail();
Widget _deals(BuildContext context) => const WholesaleDealsRail();
Widget _completeLook(BuildContext context) => const CompleteLookRail();
Widget _recentlyViewed(BuildContext context) => const RecentlyViewedRail();
Widget _occasion(BuildContext context) => const ShopByOccasion();
Widget _price(BuildContext context) => const PriceBands();
Widget _bridal(BuildContext context) => const BridalBanner();
Widget _services(BuildContext context) => const ServicesStrip();
Widget _gifts(BuildContext context) => const GiftSplit();
Widget _social(BuildContext context) => const SocialStrip();
Widget _about(BuildContext context) => const AboutCollection();
Widget _footer(BuildContext context) => const SiteFooter();

/// The customer-facing stack: the owner's saved order and visibility edits
/// (SPEC-18) layered over the §6.1 standard layout, so a Home Builder change
/// lands with no restart. Sections the standard stack no longer knows are
/// dropped; ones added after the save are appended.
HomeLayout resolveHomeLayout(CommerceStore store) {
  final standard = HomeLayout.standard();
  if (!store.hasHomeEdits) return standard;
  final byId = {for (final section in standard.sections) section.id: section};
  final hidden = store.homeSectionHidden;
  final seen = <String>{};
  final ordered = <HomeSection>[];

  for (final id in store.homeSectionOrder) {
    if (hidden.contains(id) || !seen.add(id)) continue;
    final builtIn = byId[id];
    if (builtIn != null) {
      ordered.add(_withOwnerContent(builtIn, store));
    } else {
      final custom = store.homeSectionContentFor(id);
      if (custom != null) ordered.add(_customTemplateSection(custom));
    }
  }
  for (final section in standard.sections) {
    if (!seen.add(section.id) || hidden.contains(section.id)) continue;
    ordered.add(_withOwnerContent(section, store));
  }
  for (final content in store.homeSectionContents) {
    if (!seen.add(content.sectionId) || hidden.contains(content.sectionId)) {
      continue;
    }
    ordered.add(_customTemplateSection(content));
  }
  return HomeLayout(ordered);
}

HomeSection _customTemplateSection(HomeSectionContent initialContent) {
  return HomeSection(initialContent.sectionId, (context) {
    final store = context.watch<CommerceStore>();
    final config = context.watch<BusinessConfigProvider>().config;
    final content = store.homeSectionContentFor(initialContent.sectionId) ?? initialContent;
    final products = store.homeProductsFor(content.sectionId);
    return HomeTemplateRegistry.render(
      context,
      content: content,
      products: products,
      primaryColor: config.primaryColor,
      accentColor: config.accentColor,
      currencySymbol: config.currencySymbol,
      showPrices: config.rules.showPrices,
      fallbackBuilder: (_) => _HomeSectionBanner(content: content),
    );
  });
}

HomeSection _withOwnerContent(HomeSection section, CommerceStore store) {
  final content = store.homeSectionContentFor(section.id);
  if (content == null) return section;
  if (content.templateId.isNotEmpty) {
    return HomeSection(section.id, (context) {
      final liveStore = context.watch<CommerceStore>();
      final config = context.watch<BusinessConfigProvider>().config;
      final liveContent =
          liveStore.homeSectionContentFor(section.id) ?? content;
      final products = liveStore.homeProductsFor(section.id);
      return HomeTemplateRegistry.render(
        context,
        content: liveContent,
        products: products,
        primaryColor: config.primaryColor,
        accentColor: config.accentColor,
        currencySymbol: config.currencySymbol,
        showPrices: config.rules.showPrices,
        fallbackBuilder: section.build,
      );
    });
  }
  if (content.displayMode == 'default') {
    return HomeSection(section.id, (context) {
      final isMobile = Responsive.isMobile(context);
      if (!content.isVisibleForDevice(isMobile: isMobile)) {
        return const SizedBox.shrink();
      }
      if (content.cardStyle == 'box_collage' &&
          content.customItems.isNotEmpty) {
        return buildConfiguredCustomBox(context, content) ??
            section.build(context);
      }
      return section.build(context);
    });
  }

  return HomeSection(section.id, (context) {
    final isMobile = Responsive.isMobile(context);
    if (!content.isVisibleForDevice(isMobile: isMobile)) {
      return const SizedBox.shrink();
    }
    return switch (content.displayMode) {
      'banner' => _HomeSectionBanner(content: content),
      'products' => _HomeSectionProducts(content: content),
      'promotion' => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          section.build(context),
          SizedBox(height: HomeThemeScope.of(context).stackGap),
          _HomeSectionBanner(content: content),
        ],
      ),
      _ => section.build(context),
    };
  });
}

class _HomeSectionBanner extends StatelessWidget {
  const _HomeSectionBanner({required this.content});

  final HomeSectionContent content;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final linkedProduct = store.homeProductsFor(content.sectionId).firstOrNull;
    final route = content.route.trim().isNotEmpty
        ? content.route.trim()
        : linkedProduct == null
        ? ''
        : '/product/${linkedProduct.id}';

    final customBox = buildConfiguredCustomBox(
      context,
      content,
      fallbackCta: content.cta,
      fallbackRoute: route.isEmpty ? '/catalogue' : route,
    );
    if (customBox != null) return customBox;

    // Every picture the owner attached — not just the single legacy slot.
    final images = content.allImageUrls;
    final colors = Theme.of(context).colorScheme;

    // Several pictures → show all of them. The single-image hero below still
    // handles the one-picture case exactly as it always did.
    if (images.length > 1) return _gallery(context, images, route);

    final imageUrl = images.firstOrNull;
    final hasImage = imageUrl != null;
    final foreground = hasImage ? Colors.white : colors.onSurface;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(
            content.imageWidth.toDouble(),
            constraints.maxWidth,
          );
          return Center(
            child: SizedBox(
              width: width,
              height: content.imageHeight.toDouble(),
              child: StorefrontImageClip(
                shape: content.imageShape,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (hasImage)
                      ProductImageTile(
                        url: imageUrl,
                        fit: content.imageFit == 'contain'
                            ? BoxFit.contain
                            : BoxFit.cover,
                      )
                    else
                      ColoredBox(color: colors.surfaceContainerHighest),
                    if (hasImage)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppPalette.ink.withValues(alpha: 0.72),
                              AppPalette.ink.withValues(alpha: 0.06),
                            ],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (content.sectionName.trim().isNotEmpty)
                            Text(
                              content.sectionName.toUpperCase(),
                              style: TextStyle(
                                color: foreground.withValues(alpha: 0.82),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          if (content.title.trim().isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              content.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: foreground,
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                          if (content.body.trim().isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              content.body,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: foreground, fontSize: 14),
                            ),
                          ],
                          if (content.cta.trim().isNotEmpty &&
                              route.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.md),
                            FilledButton.tonal(
                              onPressed: () =>
                                  GoRouter.maybeOf(context)?.go(route),
                              child: Text(content.cta),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Responsive grid of every attached image, with the owner's copy in a
  /// gradient band above it so no text ever sits unreadably over a seam.
  Widget _gallery(BuildContext context, List<String> images, String route) {
    final colors = Theme.of(context).colorScheme;
    final hasCopy =
        content.sectionName.trim().isNotEmpty ||
        content.title.trim().isNotEmpty ||
        content.body.trim().isNotEmpty ||
        (content.cta.trim().isNotEmpty && route.isNotEmpty);
    final ratio = content.imageHeight > 0
        ? content.imageWidth / content.imageHeight
        : 2.4;

    final tokens = HomeThemeScope.of(context, override: content.tokensOverride);
    final padX = content.gutter ?? Responsive.pageInset(context);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: content.maxWidth ?? tokens.maxContentWidth,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: padX),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final screenW = MediaQuery.sizeOf(context).width;
              final width = math.min(
                content.imageWidth.toDouble(),
                constraints.maxWidth,
              );
              final columns = screenW < Responsive.mobileMax
                  ? 1
                  : screenW < Responsive.tabletMax
                  ? 2
                  : 4;
              return Center(
                child: SizedBox(
                  width: width,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (hasCopy) ...[
                        _galleryHeader(context, colors, route),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      GridView.count(
                        crossAxisCount: columns,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: AppSpacing.sm,
                        mainAxisSpacing: AppSpacing.sm,
                        childAspectRatio: ratio,
                        children: [
                          for (final url in images)
                            StorefrontImageClip(
                              shape: content.imageShape,
                              child: ProductImageTile(
                                url: url,
                                fit: content.imageFit == 'contain'
                                    ? BoxFit.contain
                                    : BoxFit.cover,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _galleryHeader(
    BuildContext context,
    ColorScheme colors,
    String route,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppPalette.ink.withValues(alpha: 0.72),
            AppPalette.ink.withValues(alpha: 0.06),
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: AppRadius.allMd,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (content.sectionName.trim().isNotEmpty)
              Text(
                content.sectionName.toUpperCase(),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            if (content.title.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                content.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            if (content.body.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                content.body,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ],
            if (content.cta.trim().isNotEmpty && route.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              FilledButton.tonal(
                onPressed: () => GoRouter.maybeOf(context)?.go(route),
                child: Text(content.cta),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HomeSectionProducts extends StatelessWidget {
  const _HomeSectionProducts({required this.content});

  final HomeSectionContent content;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final config = context.watch<BusinessConfigProvider>().config;
    final tokens = HomeThemeScope.of(context, override: content.tokensOverride);
    final products = store.homeProductsFor(content.sectionId);
    if (products.isEmpty && content.hideWhenEmpty) return const SizedBox.shrink();

    final cardWidth = switch (content.productFrameSize) {
      'compact' => 200.0,
      'large' => 280.0,
      _ => 240.0,
    };
    final sectionName = content.sectionName.trim();
    final title = content.title.trim();
    final padX = content.gutter ?? Responsive.pageInset(context);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: content.maxWidth ?? tokens.maxContentWidth,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (sectionName.isNotEmpty ||
                content.eyebrow.trim().isNotEmpty ||
                content.cta.trim().isNotEmpty)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: padX),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (content.eyebrow.trim().isNotEmpty) ...[
                      Text(
                        content.eyebrow.trim().toUpperCase(),
                        style: tokens.eyebrowStyle(),
                      ),
                      const SizedBox(height: 4),
                    ],
                    SectionHeader(
                      title: sectionName.isEmpty ? content.sectionId : sectionName,
                      padding: EdgeInsets.zero,
                      trailing:
                          content.cta.trim().isEmpty || content.route.trim().isEmpty
                          ? null
                          : _HomeGhostActionLink(
                              label: content.cta.trim(),
                              onTap: () =>
                                  GoRouter.maybeOf(context)?.go(content.route.trim()),
                            ),
                    ),
                  ],
                ),
              ),
            if (title.isNotEmpty)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: padX),
                child: Text(title, style: AppTypography.subtitle),
              ),
            if (content.body.trim().isNotEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  padX,
                  AppSpacing.xs,
                  padX,
                  AppSpacing.sm,
                ),
                child: Text(
                  content.body,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            if (products.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: padX, vertical: AppSpacing.md),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: tokens.band,
                    borderRadius: BorderRadius.circular(tokens.radiusMd),
                    border: Border.all(color: tokens.hairline),
                  ),
                  child: Text(
                    'Curating pieces for this collection.',
                    style: tokens.bodyStyle(color: tokens.inkMuted),
                  ),
                ),
              )
            else
              SizedBox(
                height: ProductCard.totalHeightFor(cardWidth),
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: padX),
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    final product = products[index];
                    return SizedBox(
                      width: cardWidth,
                      child: Padding(
                        padding: EdgeInsets.only(right: tokens.itemGap),
                        child: ProductCard(
                          product: product,
                          primaryColor: config.primaryColor,
                          accentColor: config.accentColor,
                          currency: config.currencySymbol,
                          showPrice: config.rules.showPrices,
                          imageFrameEffect: content.productFrameEffect,
                          onTap: () => GoRouter.maybeOf(
                            context,
                          )?.go('/product/${product.id}'),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HomeGhostActionLink extends StatefulWidget {
  const _HomeGhostActionLink({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  State<_HomeGhostActionLink> createState() => _HomeGhostActionLinkState();
}

class _HomeGhostActionLinkState extends State<_HomeGhostActionLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = HomeThemeScope.of(context);
    final color = _hovered ? tokens.accent : tokens.inkMuted;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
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
                style: AppTypography.buttonUppercase.copyWith(color: color),
              ),
              const SizedBox(width: 4),
              Icon(Icons.arrow_forward_rounded, size: 15, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
