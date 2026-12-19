import 'dart:async';
import 'dart:math' as math;

import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../features/home/home_tokens.dart';
import 'storefront_image_clip.dart';

/// Resolved light/editorial card backdrop palette for a Home Builder
/// `themeFormat` key (`R3` token-driven).
List<List<Color>> themeEditorialPalettes(
  String themeFormat, {
  ResolvedHomeTokens? tokens,
}) => (tokens ?? ResolvedHomeTokens.resolve(null)).editorialPalettes(themeFormat);

/// One card or image slot rendered inside [EditorialShowcaseGrid] or
/// [MultiShapeDesignerBox].
class EditorialShowcaseItem {
  const EditorialShowcaseItem({
    required this.title,
    this.subtitle = '',
    this.cta = 'Shop Now',
    this.route = '/catalogue',
    this.imageUrl,
    this.shape = 'rectangle',
    this.imageFit = 'cover',
    this.widthWeight = 1.0,
    this.badge = '',
    this.fallbackIcon = Icons.diamond_outlined,
    this.itemKey,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final String cta;
  final String route;
  final String? imageUrl;
  final String shape;
  final String imageFit;
  final double widthWeight;
  final String badge;
  final IconData fallbackIcon;
  final Key? itemKey;
  final VoidCallback? onTap;
}

/// Reusable editorial card widget matching the "Our Trending Collections"
/// aesthetic: rounded imagery (supporting transparent cutouts cleanly), soft
/// bottom champagne/tonal gradient scrim, serif heading, and crisp white pill
/// CTA with light GPU hover scale and zero obstructing overlays.
class EditorialShowcaseCard extends StatefulWidget {
  const EditorialShowcaseCard({
    super.key,
    required this.item,
    required this.palette,
    this.compact = false,
    this.borderRadius = 16,
  });

  final EditorialShowcaseItem item;
  final List<Color> palette;
  final bool compact;
  final double borderRadius;

  @override
  State<EditorialShowcaseCard> createState() => _EditorialShowcaseCardState();
}

class _EditorialShowcaseCardState extends State<EditorialShowcaseCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final photo = item.imageUrl?.trim();
    final hasPhoto = photo != null && photo.isNotEmpty;
    final isContain = item.imageFit == 'contain';
    final hasOverlayCopy =
        item.title.trim().isNotEmpty ||
        item.cta.trim().isNotEmpty ||
        item.subtitle.trim().isNotEmpty;
    final palette = widget.palette;
    final shape = item.shape;

    final tokens = HomeThemeScope.of(context);
    final cardContent = MouseRegion(
      cursor: item.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered && item.onTap != null ? tokens.hoverScale : 1.0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: item.itemKey,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            onTap: item.onTap,
            child: StorefrontImageClip(
              shape: shape,
              borderRadius: widget.borderRadius,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: palette,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(
                    color: _hovered ? tokens.accent : tokens.hairline,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(0, -0.25),
                          radius: 0.78,
                          colors: [
                            tokens.surface.withValues(alpha: 0.24),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                    if (hasPhoto)
                      Padding(
                        padding: isContain
                            ? EdgeInsets.fromLTRB(
                                widget.compact ? 10 : 14,
                                widget.compact ? 10 : 14,
                                widget.compact ? 10 : 14,
                                hasOverlayCopy
                                    ? (widget.compact ? 64 : 84)
                                    : (widget.compact ? 10 : 14),
                              )
                            : EdgeInsets.zero,
                        child: ProductImageTile(
                          url: photo,
                          fit: isContain ? BoxFit.contain : BoxFit.cover,
                          placeholderIcon: item.fallbackIcon,
                          placeholderColor: Colors.transparent,
                          placeholderAccent: tokens.accentSoft,
                        ),
                      )
                    else
                      Center(
                        child: Icon(
                          item.fallbackIcon,
                          size: widget.compact ? 36 : 52,
                          color: tokens.accent.withValues(alpha: 0.6),
                        ),
                      ),
                    if (item.badge.trim().isNotEmpty)
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.surface.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(tokens.radiusLg),
                            border: Border.all(color: tokens.hairline),
                          ),
                          child: Text(
                            item.badge.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tokens.bodyStyle(
                              size: 10,
                              weight: FontWeight.w700,
                              color: AppPalette.goldDark,
                            ),
                          ),
                        ),
                      ),
                    if (hasOverlayCopy)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              palette[0].withValues(alpha: 0.30),
                              palette[1].withValues(alpha: 0.94),
                            ],
                            stops: const [0.46, 0.72, 1.0],
                          ),
                        ),
                      ),
                    if (hasOverlayCopy)
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            widget.compact ? 10 : 14,
                            8,
                            widget.compact ? 10 : 14,
                            widget.compact ? 12 : 16,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (item.title.trim().isNotEmpty)
                                Text(
                                  item.title.trim(),
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tokens.displayStyle(
                                    color: tokens.ink,
                                    size: widget.compact ? 15.5 : 20,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              if (item.subtitle.trim().isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  item.subtitle.trim(),
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tokens.bodyStyle(
                                    color: tokens.inkMuted,
                                    size: widget.compact ? 11 : 12,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              if (item.cta.trim().isNotEmpty) ...[
                                SizedBox(height: widget.compact ? 7 : 9),
                                Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: widget.compact ? 14 : 20,
                                    vertical: widget.compact ? 5 : 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: tokens.surface.withValues(alpha: 0.96),
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(color: tokens.hairline),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      item.cta.trim(),
                                      maxLines: 1,
                                      style: tokens.bodyStyle(
                                        color: AppPalette.goldDark,
                                        size: widget.compact ? 11 : 12,
                                        weight: FontWeight.w700,
                                      ),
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

    return RepaintBoundary(child: cardContent);
  }
}

/// Responsive editorial grid matching the uploaded "Our Trending Collections"
/// section layout on desktop, tablet, and mobile (`320px+`) without overflow.
class EditorialShowcaseGrid extends StatelessWidget {
  const EditorialShowcaseGrid({
    super.key,
    required this.items,
    this.themeFormat = 'default',
    this.desktopColumns = 4,
    this.mobileColumns = 2,
    this.maxWidth = 1360,
    this.cardAspectRatio = 1.24,
  });

  final List<EditorialShowcaseItem> items;
  final String themeFormat;
  final int desktopColumns;
  final int mobileColumns;
  final double maxWidth;
  final double cardAspectRatio;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final palettes = themeEditorialPalettes(themeFormat);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final availableWidth = constraints.maxWidth;
              final isDesktop = availableWidth >= 960;
              final isTablet = availableWidth >= 600 && !isDesktop;
              final cols = isDesktop
                  ? desktopColumns.clamp(1, math.max(1, items.length))
                  : (isTablet
                        ? math.min(3, desktopColumns).clamp(1, items.length)
                        : mobileColumns.clamp(1, math.min(2, items.length)));
              final gap = isDesktop ? 16.0 : 10.0;
              final hasWeightedDesktop =
                  isDesktop &&
                  items.length <= cols &&
                  items.any((e) => (e.widthWeight - 1.0).abs() > 0.05);

              if (hasWeightedDesktop) {
                final totalWeight = items.fold<double>(
                  0,
                  (sum, e) => sum + e.widthWeight.clamp(0.5, 4.0),
                );
                final usableWidth = availableWidth - (items.length - 1) * gap;
                final avgW = usableWidth / items.length;
                final rowH = (avgW * cardAspectRatio).clamp(210.0, 340.0);
                return Row(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) SizedBox(width: gap),
                      SizedBox(
                        width: math.max(
                          110.0,
                          usableWidth *
                              (items[i].widthWeight.clamp(0.5, 4.0) /
                                  totalWeight),
                        ),
                        height: rowH,
                        child: EditorialShowcaseCard(
                          item: items[i],
                          palette: palettes[i % palettes.length],
                        ),
                      ),
                    ],
                  ],
                );
              }

              final baseCardW = (availableWidth - (cols - 1) * gap) / cols;
              final cardH = isDesktop
                  ? (baseCardW * cardAspectRatio).clamp(220.0, 340.0)
                  : (baseCardW * (cols == 1 ? 0.72 : 1.15)).clamp(
                      158.0,
                      265.0,
                    );
              final compact = !isDesktop || cols >= 5;

              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (var i = 0; i < items.length; i++)
                    SizedBox(
                      width: math.max(80.0, baseCardW - 0.5),
                      height: cardH,
                      child: EditorialShowcaseCard(
                        item: items[i],
                        palette: palettes[i % palettes.length],
                        compact: compact,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Multi-image designer box container: places 1..5 mixed-shape, width-weighted
/// image slots inside one bounded frame on desktop & tablet, and cleanly
/// auto-reflows on mobile (`<600px`) with zero squished or broken frames.
class MultiShapeDesignerBox extends StatelessWidget {
  const MultiShapeDesignerBox({
    super.key,
    required this.items,
    this.arrangement = 'equal_row',
    this.themeFormat = 'default',
    this.maxWidth = 960,
    this.desktopHeight = 520,
    this.previewCompact = false,
  });

  final List<EditorialShowcaseItem> items;
  final String arrangement;
  final String themeFormat;
  final double maxWidth;
  final double desktopHeight;
  final bool previewCompact;

  @override
  Widget build(BuildContext context) {
    final tokens = HomeThemeScope.of(context);
    final slots = items.take(5).toList();
    if (slots.isEmpty) return const SizedBox.shrink();
    final palettes = themeEditorialPalettes(themeFormat, tokens: tokens);

    Widget buildSlot(int index, {bool compact = false}) => EditorialShowcaseCard(
      item: slots[index],
      palette: palettes[index % palettes.length],
      compact: compact,
      borderRadius: tokens.radiusMd,
    );

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Container(
          padding: EdgeInsets.all(previewCompact ? 8 : 14),
          decoration: BoxDecoration(
            color: tokens.band,
            borderRadius: BorderRadius.circular(tokens.radiusLg),
            border: Border.all(color: tokens.hairline),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final isMobile = width < 520;
              final gap = isMobile || previewCompact ? 8.0 : 12.0;

              if (slots.length == 1) {
                final h = isMobile
                    ? (width * 0.72).clamp(180.0, 320.0)
                    : desktopHeight.clamp(200.0, 620.0);
                return SizedBox(
                  width: width,
                  height: h,
                  child: buildSlot(0, compact: isMobile),
                );
              }

              // Mobile (<520px): clean reflow so 2..5 slots never crush.
              if (isMobile) {
                if (arrangement != 'equal_row' && slots.length >= 3) {
                  final heroH = (width * 0.56).clamp(150.0, 220.0);
                  final subSlots = slots.sublist(1);
                  final subCols = 2;
                  final subW = (width - gap) / subCols;
                  final subH = (subW * 1.05).clamp(130.0, 195.0);
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: width,
                        height: heroH,
                        child: buildSlot(0, compact: true),
                      ),
                      SizedBox(height: gap),
                      Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (var i = 0; i < subSlots.length; i++)
                            SizedBox(
                              width:
                                  subSlots.length == 3 && i == 2 ? width : subW,
                              height: subH,
                              child: buildSlot(i + 1, compact: true),
                            ),
                        ],
                      ),
                    ],
                  );
                }

                final cols = slots.length == 1 ? 1 : 2;
                final tileW = (width - (cols - 1) * gap) / cols;
                final tileH = (tileW * 1.12).clamp(140.0, 210.0);
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (var i = 0; i < slots.length; i++)
                      SizedBox(
                        width:
                            slots.length.isOdd && i == slots.length - 1
                                ? width
                                : tileW,
                        height: tileH,
                        child: buildSlot(i, compact: true),
                      ),
                  ],
                );
              }

              final boxH = previewCompact
                  ? (width * 0.56).clamp(180.0, 260.0)
                  : desktopHeight.clamp(240.0, 620.0);

              // Square Bento 4: 1 focal slot on left + 3 shaped slots on right
              if (arrangement == 'square_bento_4' && slots.length >= 4) {
                final heroFlex = (slots[0].widthWeight * 10).round().clamp(
                  8,
                  24,
                );
                return SizedBox(
                  height: boxH,
                  child: Row(
                    children: [
                      Expanded(
                        flex: heroFlex,
                        child: buildSlot(0, compact: previewCompact),
                      ),
                      SizedBox(width: gap),
                      Expanded(
                        flex: 12,
                        child: Column(
                          children: [
                            Expanded(
                              child: buildSlot(1, compact: true),
                            ),
                            SizedBox(height: gap),
                            Expanded(
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: (slots[2].widthWeight * 10)
                                        .round()
                                        .clamp(5, 20),
                                    child: buildSlot(2, compact: true),
                                  ),
                                  SizedBox(width: gap),
                                  Expanded(
                                    flex: (slots[3].widthWeight * 10)
                                        .round()
                                        .clamp(5, 20),
                                    child: buildSlot(3, compact: true),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }

              // Square Bento 5: 1 focal slot on left + 2x2 quad on right
              if (arrangement == 'square_bento_5' && slots.length >= 5) {
                final heroFlex = (slots[0].widthWeight * 10).round().clamp(
                  8,
                  22,
                );
                return SizedBox(
                  height: boxH,
                  child: Row(
                    children: [
                      Expanded(
                        flex: heroFlex,
                        child: buildSlot(0, compact: previewCompact),
                      ),
                      SizedBox(width: gap),
                      Expanded(
                        flex: 13,
                        child: Column(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Expanded(child: buildSlot(1, compact: true)),
                                  SizedBox(width: gap),
                                  Expanded(child: buildSlot(2, compact: true)),
                                ],
                              ),
                            ),
                            SizedBox(height: gap),
                            Expanded(
                              child: Row(
                                children: [
                                  Expanded(child: buildSlot(3, compact: true)),
                                  SizedBox(width: gap),
                                  Expanded(child: buildSlot(4, compact: true)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }

              // Staggered Collage or Equal Weighted Row inside single box
              return SizedBox(
                height: boxH,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < slots.length; i++) ...[
                      if (i > 0) SizedBox(width: gap),
                      Expanded(
                        flex: (slots[i].widthWeight * 10).round().clamp(5, 40),
                        child: arrangement == 'staggered_collage' && i.isOdd
                            ? Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: previewCompact ? 10 : 18,
                                ),
                                child: buildSlot(
                                  i,
                                  compact: previewCompact || slots.length >= 4,
                                ),
                              )
                            : buildSlot(
                                i,
                                compact: previewCompact || slots.length >= 4,
                              ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Single-row horizontal editorial card strip that auto-scrolls cleanly towards
/// the right, supports mouse/touch drag + left/right arrows, and auto-fits
/// responsive card widths from mobile (`320px+`) to desktop.
class EditorialShowcaseCarousel extends StatefulWidget {
  const EditorialShowcaseCarousel({
    super.key,
    required this.items,
    this.themeFormat = 'default',
    this.desktopColumns = 4,
    this.mobileColumns = 2,
    this.maxWidth = 1360,
    this.cardAspectRatio = 1.24,
    this.autoScroll = true,
    this.autoScrollInterval = const Duration(seconds: 3),
  });

  final List<EditorialShowcaseItem> items;
  final String themeFormat;
  final int desktopColumns;
  final int mobileColumns;
  final double maxWidth;
  final double cardAspectRatio;
  final bool autoScroll;
  final Duration autoScrollInterval;

  @override
  State<EditorialShowcaseCarousel> createState() =>
      _EditorialShowcaseCarouselState();
}

class _EditorialShowcaseCarouselState extends State<EditorialShowcaseCarousel> {
  final ScrollController _controller = ScrollController();
  Timer? _timer;
  bool _hovered = false;
  double _stepExtent = 260;

  @override
  void initState() {
    super.initState();
    _syncAutoScroll();
  }

  @override
  void didUpdateWidget(covariant EditorialShowcaseCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.autoScroll != widget.autoScroll ||
        oldWidget.items.length != widget.items.length ||
        oldWidget.autoScrollInterval != widget.autoScrollInterval) {
      _syncAutoScroll();
    }
  }

  void _syncAutoScroll() {
    _timer?.cancel();
    if (!widget.autoScroll || widget.items.length <= 1) return;
    _timer = Timer.periodic(widget.autoScrollInterval, (_) => _stepRight());
  }

  void _stepRight() {
    if (!mounted ||
        _hovered ||
        !_controller.hasClients ||
        !TickerMode.of(context)) {
      return;
    }
    final pos = _controller.position;
    if (!pos.hasContentDimensions || pos.maxScrollExtent <= 4) return;
    final nextOffset = pos.pixels + _stepExtent;
    if (nextOffset >= pos.maxScrollExtent - 4 &&
        pos.pixels >= pos.maxScrollExtent - 12) {
      _controller.animateTo(
        0,
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOutCubic,
      );
      return;
    }
    _controller.animateTo(
      nextOffset.clamp(0.0, pos.maxScrollExtent),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
    );
  }

  void _stepBy(double delta) {
    if (!_controller.hasClients) return;
    final pos = _controller.position;
    if (!pos.hasContentDimensions || pos.maxScrollExtent <= 2) return;
    final target = (pos.pixels + delta).clamp(0.0, pos.maxScrollExtent);
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    final palettes = themeEditorialPalettes(widget.themeFormat);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: widget.maxWidth),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final availableWidth = constraints.maxWidth;
              final isDesktop = availableWidth >= 960;
              final isTablet = availableWidth >= 600 && !isDesktop;
              final visibleSlots = isDesktop
                  ? widget.desktopColumns.clamp(1, 5).toDouble()
                  : (isTablet
                        ? math.min(3, widget.desktopColumns).toDouble()
                        : (widget.mobileColumns <= 1 ? 1.15 : 2.15));
              final gap = isDesktop ? 16.0 : 10.0;
              final rawCardW =
                  (availableWidth - (visibleSlots - 1) * gap) / visibleSlots;
              final cardW = math.max(132.0, rawCardW);
              final cardH = isDesktop
                  ? (cardW * widget.cardAspectRatio).clamp(220.0, 340.0)
                  : (cardW * 1.18).clamp(165.0, 260.0);
              final compact = !isDesktop || widget.desktopColumns >= 5;
              _stepExtent = cardW + gap;

              return MouseRegion(
                onEnter: (_) => setState(() => _hovered = true),
                onExit: (_) => setState(() => _hovered = false),
                child: SizedBox(
                  height: cardH,
                  child: Stack(
                    children: [
                      ScrollConfiguration(
                        behavior: ScrollConfiguration.of(context).copyWith(
                          dragDevices: const {
                            PointerDeviceKind.touch,
                            PointerDeviceKind.mouse,
                            PointerDeviceKind.trackpad,
                            PointerDeviceKind.stylus,
                          },
                        ),
                        child: ListView.separated(
                          controller: _controller,
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: widget.items.length,
                          separatorBuilder: (_, _) => SizedBox(width: gap),
                          itemBuilder: (context, i) => SizedBox(
                            width: cardW,
                            height: cardH,
                            child: EditorialShowcaseCard(
                              item: widget.items[i],
                              palette: palettes[i % palettes.length],
                              compact: compact,
                            ),
                          ),
                        ),
                      ),
                      if (isDesktop && widget.items.length > widget.desktopColumns) ...[
                        Positioned(
                          left: 6,
                          top: (cardH - 36) / 2,
                          child: _CarouselNavButton(
                            icon: Icons.chevron_left,
                            tooltip: 'Scroll left',
                            onTap: () => _stepBy(-(cardW + gap)),
                          ),
                        ),
                        Positioned(
                          right: 6,
                          top: (cardH - 36) / 2,
                          child: _CarouselNavButton(
                            icon: Icons.chevron_right,
                            tooltip: 'Scroll right',
                            onTap: () => _stepBy(cardW + gap),
                          ),
                        ),
                      ],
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
}

class _CarouselNavButton extends StatelessWidget {
  const _CarouselNavButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = HomeThemeScope.of(context);
    return Material(
      color: tokens.surface.withValues(alpha: 0.92),
      shape: CircleBorder(side: BorderSide(color: tokens.hairline)),
      elevation: 1,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(icon, size: 22, color: AppPalette.goldDark),
          ),
        ),
      ),
    );
  }
}
