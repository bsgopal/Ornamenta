import 'dart:math' as math;

import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/cms.dart';
import '../../../core/navigation/nav_helpers.dart';
import '../../../core/product.dart';
import '../../../widgets/editorial_showcase_box.dart';
import '../../../widgets/jewellery_collage_hero.dart';
import '../../../widgets/product_card.dart';
import '../../../widgets/storefront_image_clip.dart';
import '../home_tokens.dart';
import '../widgets/editorial_reveal.dart';

/// Pure-function registry of the 12 editorial storefront layout templates (`R1`).
///
/// Every renderer consumes an already-resolved [products] list and
/// [ResolvedHomeTokens] — zero `shopProducts` scans, zero hardcoded hex colors,
/// zero hardcoded copy (`R3`, `R7`, `R8`).
class HomeTemplateRegistry {
  const HomeTemplateRegistry._();

  static Widget render(
    BuildContext context, {
    required HomeSectionContent content,
    required List<Product> products,
    required Color primaryColor,
    required Color accentColor,
    required String currencySymbol,
    required bool showPrices,
    WidgetBuilder? fallbackBuilder,
  }) {
    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < Responsive.mobileMax;
    if (!content.isVisibleForDevice(isMobile: isMobile)) {
      return const SizedBox.shrink();
    }

    final tokens = HomeThemeScope.of(context, override: content.tokensOverride);
    final child = switch (content.templateId) {
      'full_bleed_hero' => _FullBleedHeroTemplate(
        content: content,
        tokens: tokens,
        isMobile: isMobile,
        primaryColor: primaryColor,
      ),
      'editorial_split' => _EditorialSplitTemplate(
        content: content,
        tokens: tokens,
        isMobile: isMobile,
        primaryColor: primaryColor,
      ),
      'bento_asymmetric' => _BentoAsymmetricTemplate(
        content: content,
        tokens: tokens,
        isMobile: isMobile,
        products: products,
      ),
      'mosaic_staggered' => _MosaicStaggeredTemplate(
        content: content,
        tokens: tokens,
        isMobile: isMobile,
        products: products,
      ),
      'lookbook_story' => _LookbookStoryTemplate(
        content: content,
        tokens: tokens,
        isMobile: isMobile,
      ),
      'category_circles' => _CategoryCirclesTemplate(
        content: content,
        tokens: tokens,
        isMobile: isMobile,
      ),
      'product_rail' => _ProductRailTemplate(
        content: content,
        tokens: tokens,
        products: products,
        primaryColor: primaryColor,
        accentColor: accentColor,
        currencySymbol: currencySymbol,
        showPrices: showPrices,
      ),
      'product_grid' => _ProductGridTemplate(
        content: content,
        tokens: tokens,
        products: products,
        primaryColor: primaryColor,
        accentColor: accentColor,
        currencySymbol: currencySymbol,
        showPrices: showPrices,
      ),
      'campaign_band' => _CampaignBandTemplate(
        content: content,
        tokens: tokens,
        isMobile: isMobile,
        primaryColor: primaryColor,
      ),
      'trio_showcase' => _TrioShowcaseTemplate(
        content: content,
        tokens: tokens,
        isMobile: isMobile,
      ),
      'split_gallery' => _SplitGalleryTemplate(
        content: content,
        tokens: tokens,
        isMobile: isMobile,
      ),
      'collage_hero' => JewelleryCollageHero(products: products),
      _ => fallbackBuilder?.call(context) ?? const SizedBox.shrink(),
    };

    return _SectionSurfaceWrapper(
      content: content,
      tokens: tokens,
      isMobile: isMobile,
      child: EditorialReveal(
        mode: content.reveal,
        durationMs: tokens.revealDurationMs,
        child: child,
      ),
    );
  }
}

class _SectionSurfaceWrapper extends StatelessWidget {
  const _SectionSurfaceWrapper({
    required this.content,
    required this.tokens,
    required this.isMobile,
    required this.child,
  });

  final HomeSectionContent content;
  final ResolvedHomeTokens tokens;
  final bool isMobile;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bgColor = switch (content.background) {
      'ground' => tokens.ground,
      'band' => tokens.band,
      'accent' => tokens.accentSoft,
      'image_blur' => tokens.band.withValues(alpha: 0.72),
      _ => Colors.transparent,
    };
    final padY = content.padY ?? (isMobile ? tokens.sectionPadY * 0.65 : tokens.sectionPadY * 0.45);
    final padX = content.templateId == 'full_bleed_hero' ? 0.0 : tokens.sectionPadX;
    final maxW = content.maxWidth ?? tokens.maxContentWidth;

    return Container(
      width: double.infinity,
      color: bgColor,
      padding: EdgeInsets.symmetric(vertical: padY),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxW),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: padX),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _SectionHeaderBlock extends StatelessWidget {
  const _SectionHeaderBlock({
    required this.content,
    required this.tokens,
    this.inverted = false,
  });

  final HomeSectionContent content;
  final ResolvedHomeTokens tokens;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    final eyebrow = content.sectionName.trim();
    final heading = content.title.trim();
    final subhead = content.body.trim();
    final cta = content.layout.showCta ? content.cta.trim() : '';
    final route = content.route.trim();
    if (eyebrow.isEmpty && heading.isEmpty && subhead.isEmpty && cta.isEmpty) {
      return const SizedBox.shrink();
    }
    final isCentered = content.alignment == 'center';
    final align = isCentered ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    final textAlign = isCentered ? TextAlign.center : TextAlign.start;
    final primaryInk = inverted ? AppPalette.surface : tokens.ink;
    final mutedInk = inverted ? AppPalette.surface.withValues(alpha: 0.8) : tokens.inkMuted;

    return Column(
      crossAxisAlignment: align,
      children: [
        Row(
          mainAxisAlignment: isCentered
              ? MainAxisAlignment.center
              : MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Flexible(
              child: Column(
                crossAxisAlignment: align,
                children: [
                  if (eyebrow.isNotEmpty)
                    Text(
                      eyebrow.toUpperCase(),
                      textAlign: textAlign,
                      style: tokens.eyebrowStyle(color: inverted ? tokens.accentSoft : tokens.accent),
                    ),
                  if (heading.isNotEmpty) ...[
                    SizedBox(height: tokens.stackGap * 0.35),
                    Text(
                      heading,
                      textAlign: textAlign,
                      style: tokens.displayStyle(size: 26, color: primaryInk),
                    ),
                  ],
                ],
              ),
            ),
            if (cta.isNotEmpty && route.isNotEmpty && !isCentered)
              TextButton.icon(
                onPressed: () => navTo(context, route),
                iconAlignment: IconAlignment.end,
                icon: Icon(Icons.arrow_forward_rounded, size: 16, color: primaryInk),
                label: Text(
                  cta,
                  style: tokens.bodyStyle(size: 13, weight: FontWeight.w600, color: primaryInk),
                ),
              ),
          ],
        ),
        if (subhead.isNotEmpty) ...[
          SizedBox(height: tokens.stackGap * 0.4),
          Text(
            subhead,
            textAlign: textAlign,
            style: tokens.bodyStyle(size: 14, color: mutedInk, height: 1.5),
          ),
        ],
        if (cta.isNotEmpty && route.isNotEmpty && isCentered) ...[
          SizedBox(height: tokens.stackGap * 0.65),
          OutlinedButton(
            onPressed: () => navTo(context, route),
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryInk,
              side: BorderSide(color: inverted ? AppPalette.surface : tokens.accent),
              shape: const StadiumBorder(),
            ),
            child: Text(cta),
          ),
        ],
        SizedBox(height: tokens.stackGap),
      ],
    );
  }
}

class _TileFrame extends StatefulWidget {
  const _TileFrame({
    required this.tokens,
    required this.placement,
    required this.spec,
    required this.shape,
    required this.fitMode,
    required this.tileWidth,
    this.title = '',
    this.subtitle = '',
    this.badge = '',
    this.cta = '',
    this.route = '',
    this.onTap,
  });

  final ResolvedHomeTokens tokens;
  final MediaPlacement placement;
  final HomeLayoutSpec spec;
  final String shape;
  final String fitMode;
  final double tileWidth;
  final String title;
  final String subtitle;
  final String badge;
  final String cta;
  final String route;
  final VoidCallback? onTap;

  @override
  State<_TileFrame> createState() => _TileFrameState();
}

class _TileFrameState extends State<_TileFrame> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final spec = widget.spec;
    final radius = spec.radiusPx ?? tokens.radiusMd;
    final isContain = widget.fitMode == 'contain';
    final url = widget.placement.urlForWidth(widget.tileWidth);
    final focal = widget.placement.hasUrl &&
            (widget.placement.focalX != 0.5 || widget.placement.focalY != 0.5)
        ? widget.placement.alignment
        : spec.focalAlignment;
    final scrimAlpha = (spec.scrimStrength / 100.0).clamp(0.0, 0.92);
    final overlayText = spec.textPosition == 'overlay';
    final textAlign = switch (spec.textAlign) {
      'center' => TextAlign.center,
      'right' => TextAlign.right,
      _ => TextAlign.left,
    };
    final crossAlign = switch (spec.textAlign) {
      'center' => CrossAxisAlignment.center,
      'right' => CrossAxisAlignment.end,
      _ => CrossAxisAlignment.start,
    };
    final ratio = aspectRatioValueFor(spec.aspectRatio);

    final imageSurface = StorefrontImageClip(
      shape: widget.shape,
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tokens.band,
          border: Border.all(
            color: _hovered ? tokens.accent : tokens.hairline,
            width: tokens.hairlineWidth,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (url.trim().isNotEmpty)
              EditorialKenBurns(
                enabled: spec.kenBurns,
                child: ProductImageTile(
                  url: url,
                  fit: isContain ? BoxFit.contain : BoxFit.cover,
                  alignment: focal,
                ),
              )
            else
              Center(
                child: Icon(
                  Icons.diamond_outlined,
                  size: 36,
                  color: tokens.accent.withValues(alpha: 0.5),
                ),
              ),
            if (overlayText && scrimAlpha > 0)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: _scrimGradient(spec.scrimDirection, scrimAlpha, tokens),
                ),
              ),
            if (spec.showBadge && widget.badge.trim().isNotEmpty)
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: tokens.surface.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(tokens.radiusLg),
                    border: Border.all(color: tokens.hairline),
                  ),
                  child: Text(
                    widget.badge.trim(),
                    style: tokens.bodyStyle(
                      size: 10,
                      weight: FontWeight.w700,
                      color: tokens.ink,
                    ),
                  ),
                ),
              ),
            if (overlayText &&
                (widget.title.trim().isNotEmpty ||
                    widget.subtitle.trim().isNotEmpty ||
                    (spec.showCta && widget.cta.trim().isNotEmpty)))
              Align(
                alignment: spec.textAlign == 'center'
                    ? Alignment.bottomCenter
                    : Alignment.bottomLeft,
                child: Padding(
                  padding: EdgeInsets.all(tokens.stackGap),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: crossAlign,
                    children: [
                      if (widget.title.trim().isNotEmpty)
                        Text(
                          widget.title.trim(),
                          textAlign: textAlign,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tokens.displayStyle(
                            size: 19,
                            color: AppPalette.surface,
                          ),
                        ),
                      if (widget.subtitle.trim().isNotEmpty) ...[
                        SizedBox(height: tokens.stackGap * 0.25),
                        Text(
                          widget.subtitle.trim(),
                          textAlign: textAlign,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tokens.bodyStyle(
                            size: 12.5,
                            color: AppPalette.surface.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                      if (spec.showCta && widget.cta.trim().isNotEmpty) ...[
                        SizedBox(height: tokens.stackGap * 0.55),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: tokens.surface,
                            borderRadius: BorderRadius.circular(tokens.radiusLg),
                          ),
                          child: Text(
                            widget.cta.trim(),
                            style: tokens.bodyStyle(
                              size: 11.5,
                              weight: FontWeight.w700,
                              color: tokens.ink,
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
    );

    final framedImage = ratio != null
        ? AspectRatio(aspectRatio: ratio, child: imageSurface)
        : imageSurface;

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: crossAlign,
      children: [
        Expanded(child: framedImage),
        if (!overlayText &&
            (widget.title.trim().isNotEmpty ||
                widget.subtitle.trim().isNotEmpty ||
                (spec.showCta && widget.cta.trim().isNotEmpty))) ...[
          SizedBox(height: tokens.stackGap * 0.55),
          if (widget.title.trim().isNotEmpty)
            Text(
              widget.title.trim(),
              textAlign: textAlign,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.displayStyle(size: 17, color: tokens.ink),
            ),
          if (widget.subtitle.trim().isNotEmpty)
            Text(
              widget.subtitle.trim(),
              textAlign: textAlign,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.bodyStyle(size: 12.5, color: tokens.inkMuted),
            ),
          if (spec.showCta && widget.cta.trim().isNotEmpty) ...[
            SizedBox(height: tokens.stackGap * 0.3),
            Text(
              widget.cta.trim(),
              style: tokens.eyebrowStyle(size: 11, color: tokens.accent),
            ),
          ],
        ],
      ],
    );

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered && widget.onTap != null ? tokens.hoverScale : 1.0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(radius),
            onTap: widget.onTap,
            child: body,
          ),
        ),
      ),
    );
  }

  LinearGradient _scrimGradient(
    String direction,
    double strength,
    ResolvedHomeTokens tokens,
  ) {
    final dark = AppPalette.ink.withValues(alpha: strength);
    final soft = AppPalette.ink.withValues(alpha: strength * 0.15);
    return switch (direction) {
      'top' => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [dark, soft, Colors.transparent],
      ),
      'left' => LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [dark, soft, Colors.transparent],
      ),
      'radial' => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [soft, dark],
      ),
      _ => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, soft, dark],
      ),
    };
  }
}

List<({MediaPlacement placement, HomeCustomItem item})> _resolveSlotEntries(
  HomeSectionContent content, {
  required bool isMobile,
}) {
  if (content.customItems.isNotEmpty) {
    return [
      for (final item in content.customItems)
        (
          placement: item.resolvedMedia(isMobile: isMobile),
          item: item,
        ),
    ];
  }
  final urls = content.allImageUrls;
  return [
    for (var i = 0; i < urls.length; i++)
      (
        placement: MediaPlacement(url: urls[i]),
        item: HomeCustomItem(
          label: i == 0 ? content.title : '',
          subtitle: i == 0 ? content.body : '',
          route: content.route.isNotEmpty
              ? content.route
              : HomeSectionDefaults.catalogueRoute,
          imageUrl: urls[i],
          shape: content.imageShape,
          imageFit: content.imageFit,
          cta: content.cta,
        ),
      ),
  ];
}

// 1. full_bleed_hero
class _FullBleedHeroTemplate extends StatelessWidget {
  const _FullBleedHeroTemplate({
    required this.content,
    required this.tokens,
    required this.isMobile,
    required this.primaryColor,
  });

  final HomeSectionContent content;
  final ResolvedHomeTokens tokens;
  final bool isMobile;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    final media = content.resolvedPrimaryMedia(isMobile: isMobile);
    final spec = content.layout;
    final aspect = aspectRatioValueFor(spec.aspectRatio);
    final height = isMobile ? 340.0 : content.imageHeight.toDouble().clamp(260.0, 680.0);
    final palette = tokens.bannerPalette(
      content.themeFormat,
      primaryColor: primaryColor,
    );
    final route = content.route.trim();

    final frame = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: palette.colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (media.hasUrl)
            EditorialKenBurns(
              enabled: spec.kenBurns,
              child: ProductImageTile(
                url: media.urlForWidth(isMobile ? 600 : 1440),
                fit: content.imageFit == 'contain' ? BoxFit.contain : BoxFit.cover,
                alignment: media.alignment,
              ),
            ),
          if (media.hasUrl && spec.scrimStrength > 0)
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    AppPalette.ink.withValues(alpha: (spec.scrimStrength / 100.0).clamp(0.1, 0.88)),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.all(isMobile ? tokens.sectionPadX : tokens.sectionPadY * 0.75),
            child: Align(
              alignment: spec.textAlign == 'center'
                  ? Alignment.center
                  : Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: spec.textAlign == 'center'
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.start,
                  children: [
                    if (content.sectionName.trim().isNotEmpty)
                      Text(
                        content.sectionName.trim().toUpperCase(),
                        style: tokens.eyebrowStyle(
                          color: media.hasUrl || palette.isDark
                              ? AppPalette.surface.withValues(alpha: 0.9)
                              : tokens.accent,
                        ),
                      ),
                    if (content.title.trim().isNotEmpty) ...[
                      SizedBox(height: tokens.stackGap * 0.4),
                      Text(
                        content.title.trim(),
                        textAlign: spec.textAlign == 'center'
                            ? TextAlign.center
                            : TextAlign.start,
                        style: tokens.displayStyle(
                          size: isMobile ? 28 : 40,
                          color: media.hasUrl || palette.isDark
                              ? AppPalette.surface
                              : palette.textColor,
                          height: 1.15,
                        ),
                      ),
                    ],
                    if (content.body.trim().isNotEmpty) ...[
                      SizedBox(height: tokens.stackGap * 0.5),
                      Text(
                        content.body.trim(),
                        textAlign: spec.textAlign == 'center'
                            ? TextAlign.center
                            : TextAlign.start,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.bodyStyle(
                          size: 15,
                          color: (media.hasUrl || palette.isDark
                                  ? AppPalette.surface
                                  : palette.textColor)
                              .withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                    if (spec.showCta &&
                        content.cta.trim().isNotEmpty &&
                        route.isNotEmpty) ...[
                      SizedBox(height: tokens.stackGap),
                      FilledButton(
                        onPressed: () => navTo(context, route),
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.buttonBg,
                          foregroundColor: palette.buttonFg,
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                        ),
                        child: Text(content.cta.trim()),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (aspect != null) {
      return AspectRatio(aspectRatio: aspect, child: frame);
    }
    return SizedBox(width: double.infinity, height: height, child: frame);
  }
}

// 2. editorial_split
class _EditorialSplitTemplate extends StatelessWidget {
  const _EditorialSplitTemplate({
    required this.content,
    required this.tokens,
    required this.isMobile,
    required this.primaryColor,
  });

  final HomeSectionContent content;
  final ResolvedHomeTokens tokens;
  final bool isMobile;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    final media = content.resolvedPrimaryMedia(isMobile: isMobile);
    final gap = content.gutter ?? tokens.gutter;
    final imageFirst = content.alignment != 'justify';
    final route = content.route.trim();

    final imagePane = ClipRRect(
      borderRadius: BorderRadius.circular(content.layout.radiusPx ?? tokens.radiusLg),
      child: AspectRatio(
        aspectRatio: aspectRatioValueFor(content.layout.aspectRatio) ?? 4 / 5,
        child: Container(
          color: tokens.band,
          child: media.hasUrl
              ? ProductImageTile(
                  url: media.urlForWidth(isMobile ? 480 : 760),
                  fit: content.imageFit == 'contain' ? BoxFit.contain : BoxFit.cover,
                  alignment: media.alignment,
                )
              : Center(child: Icon(Icons.diamond_outlined, size: 44, color: tokens.accent)),
        ),
      ),
    );

    final copyPane = Padding(
      padding: EdgeInsets.symmetric(vertical: tokens.stackGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (content.sectionName.trim().isNotEmpty)
            Text(
              content.sectionName.trim().toUpperCase(),
              style: tokens.eyebrowStyle(color: tokens.accent),
            ),
          if (content.title.trim().isNotEmpty) ...[
            SizedBox(height: tokens.stackGap * 0.5),
            Text(
              content.title.trim(),
              style: tokens.displayStyle(size: isMobile ? 24 : 34, height: 1.2),
            ),
          ],
          if (content.body.trim().isNotEmpty) ...[
            SizedBox(height: tokens.stackGap * 0.75),
            Text(
              content.body.trim(),
              style: tokens.bodyStyle(size: 15, color: tokens.inkMuted, height: 1.6),
            ),
          ],
          if (content.layout.showCta &&
              content.cta.trim().isNotEmpty &&
              route.isNotEmpty) ...[
            SizedBox(height: tokens.stackGap),
            FilledButton(
              onPressed: () => navTo(context, route),
              style: FilledButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: AppPalette.surface,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
              ),
              child: Text(content.cta.trim()),
            ),
          ],
        ],
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          imagePane,
          SizedBox(height: gap),
          copyPane,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(flex: 55, child: imageFirst ? imagePane : copyPane),
        SizedBox(width: gap * 1.5),
        Expanded(flex: 45, child: imageFirst ? copyPane : imagePane),
      ],
    );
  }
}

// 3. bento_asymmetric
class _BentoAsymmetricTemplate extends StatelessWidget {
  const _BentoAsymmetricTemplate({
    required this.content,
    required this.tokens,
    required this.isMobile,
    required this.products,
  });

  final HomeSectionContent content;
  final ResolvedHomeTokens tokens;
  final bool isMobile;
  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    final entries = _resolveSlotEntries(content, isMobile: isMobile);
    if (entries.isEmpty && products.isEmpty) return const SizedBox.shrink();
    final items = entries.isNotEmpty
        ? entries
        : [
            for (final p in products.take(4))
              (
                placement: MediaPlacement(url: p.images.firstOrNull ?? ''),
                item: HomeCustomItem(
                  label: p.name,
                  route: '/product/${p.id}',
                  imageUrl: p.images.firstOrNull ?? '',
                  cta: content.cta.isNotEmpty ? content.cta : HomeSectionDefaults.shopNow,
                ),
              ),
          ];

    final gap = content.layout.gapPx ?? content.gutter ?? tokens.gutter;
    final weights = content.layout.spanWeights;
    final leftFlex = weights.isNotEmpty ? (weights[0] * 10).round().clamp(10, 40) : 20;
    final rightFlex = weights.length > 1 ? (weights[1] * 10).round().clamp(5, 30) : 10;

    Widget buildEntry(int i, double tileWidth) => _TileFrame(
      tokens: tokens,
      placement: items[i].placement,
      spec: content.layout,
      shape: items[i].item.shape,
      fitMode: items[i].item.imageFit,
      tileWidth: tileWidth,
      title: items[i].item.label,
      subtitle: items[i].item.subtitle,
      badge: items[i].item.badge,
      cta: items[i].item.cta.isNotEmpty ? items[i].item.cta : content.cta,
      route: items[i].item.route,
      onTap: items[i].item.route.isNotEmpty ? () => navTo(context, items[i].item.route) : null,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeaderBlock(content: content, tokens: tokens),
        if (isMobile || items.length == 1) ...[
          SizedBox(height: 260, child: buildEntry(0, 380)),
          if (items.length > 1) ...[
            SizedBox(height: gap),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: gap,
              mainAxisSpacing: gap,
              childAspectRatio: aspectRatioValueFor(content.layout.aspectRatio) ?? 0.9,
              children: [
                for (var i = 1; i < math.min(items.length, 5); i++)
                  buildEntry(i, 200),
              ],
            ),
          ],
        ] else
          SizedBox(
            height: content.imageHeight.toDouble().clamp(360.0, 620.0),
            child: Row(
              children: [
                Expanded(flex: leftFlex, child: buildEntry(0, 760)),
                SizedBox(width: gap),
                Expanded(
                  flex: rightFlex,
                  child: Column(
                    children: [
                      Expanded(child: buildEntry(1, 380)),
                      if (items.length >= 3) ...[
                        SizedBox(height: gap),
                        Expanded(
                          child: items.length >= 4
                              ? Row(
                                  children: [
                                    Expanded(child: buildEntry(2, 220)),
                                    SizedBox(width: gap),
                                    Expanded(child: buildEntry(3, 220)),
                                  ],
                                )
                              : buildEntry(2, 380),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// 4. mosaic_staggered
class _MosaicStaggeredTemplate extends StatelessWidget {
  const _MosaicStaggeredTemplate({
    required this.content,
    required this.tokens,
    required this.isMobile,
    required this.products,
  });

  final HomeSectionContent content;
  final ResolvedHomeTokens tokens;
  final bool isMobile;
  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    final entries = _resolveSlotEntries(content, isMobile: isMobile);
    if (entries.isEmpty && products.isEmpty) return const SizedBox.shrink();
    final showcaseItems = [
      for (final e in entries)
        EditorialShowcaseItem(
          title: e.item.label,
          subtitle: e.item.subtitle,
          cta: e.item.cta.isNotEmpty ? e.item.cta : content.cta,
          route: e.item.route,
          imageUrl: e.placement.url,
          shape: e.item.shape,
          imageFit: e.item.imageFit,
          widthWeight: e.item.widthWeight,
          badge: e.item.badge,
          onTap: e.item.route.isNotEmpty ? () => navTo(context, e.item.route) : null,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeaderBlock(content: content, tokens: tokens),
        MultiShapeDesignerBox(
          items: showcaseItems,
          arrangement: content.boxArrangement == 'equal_row'
              ? 'staggered_collage'
              : content.boxArrangement,
          themeFormat: content.themeFormat,
          maxWidth: content.maxWidth ?? tokens.maxContentWidth,
          desktopHeight: content.imageHeight.toDouble().clamp(340.0, 620.0),
        ),
      ],
    );
  }
}

// 5. lookbook_story
class _LookbookStoryTemplate extends StatelessWidget {
  const _LookbookStoryTemplate({
    required this.content,
    required this.tokens,
    required this.isMobile,
  });

  final HomeSectionContent content;
  final ResolvedHomeTokens tokens;
  final bool isMobile;

  @override
  Widget build(BuildContext context) {
    final entries = _resolveSlotEntries(content, isMobile: isMobile);
    if (entries.isEmpty) return const SizedBox.shrink();
    final gap = content.layout.gapPx ?? tokens.gutter;
    final cardW = isMobile ? 250.0 : 320.0;
    final cardH = isMobile ? 340.0 : 440.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeaderBlock(content: content, tokens: tokens),
        SizedBox(
          height: cardH,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: entries.length,
            separatorBuilder: (_, _) => SizedBox(width: gap),
            itemBuilder: (context, index) {
              final e = entries[index];
              final numBadge = e.item.badge.trim().isNotEmpty
                  ? e.item.badge
                  : '0${index + 1}';
              return SizedBox(
                width: cardW,
                child: _TileFrame(
                  tokens: tokens,
                  placement: e.placement,
                  spec: content.layout.copyWith(aspectRatio: '3:4'),
                  shape: e.item.shape,
                  fitMode: e.item.imageFit,
                  tileWidth: cardW,
                  title: e.item.label,
                  subtitle: e.item.subtitle,
                  badge: numBadge,
                  cta: e.item.cta.isNotEmpty ? e.item.cta : content.cta,
                  route: e.item.route,
                  onTap: e.item.route.isNotEmpty
                      ? () => navTo(context, e.item.route)
                      : null,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// 6. category_circles
class _CategoryCirclesTemplate extends StatelessWidget {
  const _CategoryCirclesTemplate({
    required this.content,
    required this.tokens,
    required this.isMobile,
  });

  final HomeSectionContent content;
  final ResolvedHomeTokens tokens;
  final bool isMobile;

  @override
  Widget build(BuildContext context) {
    final entries = _resolveSlotEntries(content, isMobile: isMobile);
    if (entries.isEmpty) return const SizedBox.shrink();
    final gap = content.layout.gapPx ?? tokens.gutter;
    final diameter = isMobile ? 96.0 : 128.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeaderBlock(content: content, tokens: tokens),
        SizedBox(
          height: diameter + 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: entries.length,
            separatorBuilder: (_, _) => SizedBox(width: gap),
            itemBuilder: (context, index) {
              final e = entries[index];
              return InkWell(
                borderRadius: BorderRadius.circular(tokens.radiusLg),
                onTap: e.item.route.isNotEmpty
                    ? () => navTo(context, e.item.route)
                    : null,
                child: SizedBox(
                  width: diameter + 12,
                  child: Column(
                    children: [
                      Container(
                        width: diameter,
                        height: diameter,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: tokens.band,
                          border: Border.all(
                            color: tokens.hairline,
                            width: tokens.hairlineWidth,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: tokens.ink.withValues(alpha: 0.06 * tokens.cardShadow),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: e.placement.hasUrl
                              ? ProductImageTile(
                                  url: e.placement.urlForWidth(diameter),
                                  fit: e.item.imageFit == 'contain'
                                      ? BoxFit.contain
                                      : BoxFit.cover,
                                  alignment: e.placement.alignment,
                                )
                              : Icon(
                                  Icons.diamond_outlined,
                                  color: tokens.accent,
                                  size: 32,
                                ),
                        ),
                      ),
                      SizedBox(height: tokens.stackGap * 0.45),
                      Text(
                        e.item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: tokens.bodyStyle(
                          size: 13,
                          weight: FontWeight.w600,
                          color: tokens.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// 7. product_rail
class _ProductRailTemplate extends StatelessWidget {
  const _ProductRailTemplate({
    required this.content,
    required this.tokens,
    required this.products,
    required this.primaryColor,
    required this.accentColor,
    required this.currencySymbol,
    required this.showPrices,
  });

  final HomeSectionContent content;
  final ResolvedHomeTokens tokens;
  final List<Product> products;
  final Color primaryColor;
  final Color accentColor;
  final String currencySymbol;
  final bool showPrices;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) return const SizedBox.shrink();
    final cardWidth = switch (content.productFrameSize) {
      'compact' => 200.0,
      'large' => 280.0,
      _ => 240.0,
    };
    final gap = content.layout.gapPx ?? tokens.gutter * 0.6;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeaderBlock(content: content, tokens: tokens),
        SizedBox(
          height: ProductCard.totalHeightFor(cardWidth),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: products.length,
            separatorBuilder: (_, _) => SizedBox(width: gap),
            itemBuilder: (context, index) {
              final product = products[index];
              return SizedBox(
                width: cardWidth,
                child: ProductCard(
                  product: product,
                  primaryColor: primaryColor,
                  accentColor: accentColor,
                  currency: currencySymbol,
                  showPrice: showPrices,
                  imageFrameEffect: content.productFrameEffect,
                  onTap: () => GoRouter.maybeOf(context)?.go('/product/${product.id}'),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// 8. product_grid
class _ProductGridTemplate extends StatelessWidget {
  const _ProductGridTemplate({
    required this.content,
    required this.tokens,
    required this.products,
    required this.primaryColor,
    required this.accentColor,
    required this.currencySymbol,
    required this.showPrices,
  });

  final HomeSectionContent content;
  final ResolvedHomeTokens tokens;
  final List<Product> products;
  final Color primaryColor;
  final Color accentColor;
  final String currencySymbol;
  final bool showPrices;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) return const SizedBox.shrink();
    final gap = content.layout.gapPx ?? tokens.gutter;
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < Responsive.mobileMax;
        final cols = isMobile
            ? content.mobileColumns.clamp(1, 2)
            : content.desktopColumns.clamp(2, 5);
        final cardWidth = (constraints.maxWidth - gap * (cols - 1)) / cols;
        final cardHeight = ProductCard.totalHeightFor(cardWidth);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionHeaderBlock(content: content, tokens: tokens),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: products.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: gap,
                mainAxisSpacing: gap,
                childAspectRatio: cardWidth / cardHeight,
              ),
              itemBuilder: (context, index) {
                final product = products[index];
                return ProductCard(
                  product: product,
                  primaryColor: primaryColor,
                  accentColor: accentColor,
                  currency: currencySymbol,
                  showPrice: showPrices,
                  imageFrameEffect: content.productFrameEffect,
                  onTap: () => GoRouter.maybeOf(context)?.go('/product/${product.id}'),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

// 9. campaign_band
class _CampaignBandTemplate extends StatelessWidget {
  const _CampaignBandTemplate({
    required this.content,
    required this.tokens,
    required this.isMobile,
    required this.primaryColor,
  });

  final HomeSectionContent content;
  final ResolvedHomeTokens tokens;
  final bool isMobile;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    final media = content.resolvedPrimaryMedia(isMobile: isMobile);
    final palette = tokens.bannerPalette(
      content.themeFormat == 'default' ? 'maroon' : content.themeFormat,
      primaryColor: primaryColor,
    );
    final route = content.route.trim();

    return Container(
      padding: EdgeInsets.all(isMobile ? tokens.sectionPadX : tokens.sectionPadY * 0.6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: palette.colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(tokens.radiusLg),
      ),
      child: Flex(
        direction: isMobile ? Axis.vertical : Axis.horizontal,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: isMobile ? 0 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (content.sectionName.trim().isNotEmpty)
                  Text(
                    content.sectionName.trim().toUpperCase(),
                    style: tokens.eyebrowStyle(color: palette.buttonBg),
                  ),
                if (content.title.trim().isNotEmpty) ...[
                  SizedBox(height: tokens.stackGap * 0.4),
                  Text(
                    content.title.trim(),
                    style: tokens.displayStyle(
                      size: isMobile ? 24 : 32,
                      color: palette.textColor,
                    ),
                  ),
                ],
                if (content.body.trim().isNotEmpty) ...[
                  SizedBox(height: tokens.stackGap * 0.5),
                  Text(
                    content.body.trim(),
                    style: tokens.bodyStyle(
                      size: 14,
                      color: palette.textColor.withValues(alpha: 0.85),
                    ),
                  ),
                ],
                if (content.layout.showCta &&
                    content.cta.trim().isNotEmpty &&
                    route.isNotEmpty) ...[
                  SizedBox(height: tokens.stackGap),
                  FilledButton(
                    onPressed: () => navTo(context, route),
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.buttonBg,
                      foregroundColor: palette.buttonFg,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(content.cta.trim()),
                  ),
                ],
              ],
            ),
          ),
          if (media.hasUrl) ...[
            SizedBox(width: isMobile ? 0 : tokens.gutter, height: isMobile ? tokens.stackGap : 0),
            Expanded(
              flex: isMobile ? 0 : 1,
              child: AspectRatio(
                aspectRatio: aspectRatioValueFor(content.layout.aspectRatio) ?? 16 / 10,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(tokens.radiusMd),
                  child: ProductImageTile(
                    url: media.urlForWidth(isMobile ? 480 : 680),
                    fit: content.imageFit == 'contain' ? BoxFit.contain : BoxFit.cover,
                    alignment: media.alignment,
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

// 10. trio_showcase
class _TrioShowcaseTemplate extends StatelessWidget {
  const _TrioShowcaseTemplate({
    required this.content,
    required this.tokens,
    required this.isMobile,
  });

  final HomeSectionContent content;
  final ResolvedHomeTokens tokens;
  final bool isMobile;

  @override
  Widget build(BuildContext context) {
    final entries = _resolveSlotEntries(content, isMobile: isMobile).take(3).toList();
    if (entries.isEmpty) return const SizedBox.shrink();
    final gap = content.layout.gapPx ?? tokens.gutter;
    final spec = content.layout.copyWith(
      aspectRatio: content.layout.aspectRatio == 'free' ? '4:5' : content.layout.aspectRatio,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeaderBlock(content: content, tokens: tokens),
        if (isMobile)
          Column(
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                SizedBox(
                  height: 360,
                  child: _TileFrame(
                    tokens: tokens,
                    placement: entries[i].placement,
                    spec: spec,
                    shape: entries[i].item.shape,
                    fitMode: entries[i].item.imageFit,
                    tileWidth: 380,
                    title: entries[i].item.label,
                    subtitle: entries[i].item.subtitle,
                    badge: entries[i].item.badge,
                    cta: entries[i].item.cta,
                    route: entries[i].item.route,
                    onTap: entries[i].item.route.isNotEmpty
                        ? () => navTo(context, entries[i].item.route)
                        : null,
                  ),
                ),
                if (i < entries.length - 1) SizedBox(height: gap),
              ],
            ],
          )
        else
          SizedBox(
            height: 440,
            child: Row(
              children: [
                for (var i = 0; i < entries.length; i++) ...[
                  Expanded(
                    child: _TileFrame(
                      tokens: tokens,
                      placement: entries[i].placement,
                      spec: spec,
                      shape: entries[i].item.shape,
                      fitMode: entries[i].item.imageFit,
                      tileWidth: 420,
                      title: entries[i].item.label,
                      subtitle: entries[i].item.subtitle,
                      badge: entries[i].item.badge,
                      cta: entries[i].item.cta,
                      route: entries[i].item.route,
                      onTap: entries[i].item.route.isNotEmpty
                          ? () => navTo(context, entries[i].item.route)
                          : null,
                    ),
                  ),
                  if (i < entries.length - 1) SizedBox(width: gap),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

// 11. split_gallery
class _SplitGalleryTemplate extends StatelessWidget {
  const _SplitGalleryTemplate({
    required this.content,
    required this.tokens,
    required this.isMobile,
  });

  final HomeSectionContent content;
  final ResolvedHomeTokens tokens;
  final bool isMobile;

  @override
  Widget build(BuildContext context) {
    final entries = _resolveSlotEntries(content, isMobile: isMobile).take(2).toList();
    if (entries.isEmpty) return const SizedBox.shrink();
    final gap = content.layout.gapPx ?? tokens.gutter;
    final spec = content.layout.copyWith(
      aspectRatio: content.layout.aspectRatio == 'free' ? '4:5' : content.layout.aspectRatio,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _SectionHeaderBlock(content: content, tokens: tokens),
        if (isMobile || entries.length == 1)
          Column(
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                SizedBox(
                  height: 320,
                  child: _TileFrame(
                    tokens: tokens,
                    placement: entries[i].placement,
                    spec: spec,
                    shape: entries[i].item.shape,
                    fitMode: entries[i].item.imageFit,
                    tileWidth: 380,
                    title: entries[i].item.label,
                    subtitle: entries[i].item.subtitle,
                    cta: entries[i].item.cta,
                    route: entries[i].item.route,
                    onTap: entries[i].item.route.isNotEmpty
                        ? () => navTo(context, entries[i].item.route)
                        : null,
                  ),
                ),
                if (i < entries.length - 1) SizedBox(height: gap),
              ],
            ],
          )
        else
          SizedBox(
            height: 460,
            child: Row(
              children: [
                for (var i = 0; i < entries.length; i++) ...[
                  Expanded(
                    child: _TileFrame(
                      tokens: tokens,
                      placement: entries[i].placement,
                      spec: spec,
                      shape: entries[i].item.shape,
                      fitMode: entries[i].item.imageFit,
                      tileWidth: 640,
                      title: entries[i].item.label,
                      subtitle: entries[i].item.subtitle,
                      cta: entries[i].item.cta,
                      route: entries[i].item.route,
                      onTap: entries[i].item.route.isNotEmpty
                          ? () => navTo(context, entries[i].item.route)
                          : null,
                    ),
                  ),
                  if (i < entries.length - 1) SizedBox(width: gap),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
