import 'dart:async';

import 'package:flutter/material.dart';
import '../core/design_tokens.dart';
import 'product_image_carousel.dart';

const double _labelFontSize = 11;
const double _labelLineHeight = 1.25;
const int _labelMaxLines = 2;
const double _labelBlockHeight =
    _labelMaxLines * _labelFontSize * _labelLineHeight;

class CategoryCarouselItem {
  final String label;
  final String? emoji;
  final IconData? icon;

  /// When set the circle shows this photo instead of the glyph, so a category
  /// can be illustrated with a real product shot from the catalogue.
  final String? imageUrl;
  final VoidCallback? onTap;

  const CategoryCarouselItem({
    required this.label,
    this.emoji,
    this.icon,
    this.imageUrl,
    this.onTap,
  }) : assert(
         emoji != null || icon != null || imageUrl != null,
         'Provide emoji, icon or imageUrl',
       );
}

class CategoryCarousel extends StatefulWidget {
  final List<CategoryCarouselItem> items;
  final Color primaryColor;
  final Color? accentColor;
  /// Square-ish photo tile used by the storefront category rail. Kept large
  /// enough to make the jewellery recognizable on phones while the carousel
  /// still fits five categories across a typical handset.
  final double itemExtent;
  final double itemSpacing;
  final int? perPage;
  final bool autoSlide;
  final Duration interval;
  final bool showIndicator;
  final EdgeInsets padding;

  const CategoryCarousel({
    super.key,
    required this.items,
    required this.primaryColor,
    this.accentColor,
    this.itemExtent = 112,
    this.itemSpacing = 8,
    this.perPage,
    this.autoSlide = true,
    this.interval = AppDurations.carousel,
    this.showIndicator = true,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
  });

  @override
  State<CategoryCarousel> createState() => _CategoryCarouselState();
}

class _CategoryCarouselState extends State<CategoryCarousel> {
  /// Repetitions of the page cycle. The viewport starts mid-cycle so the
  /// rail scrolls forward and backward forever without ever showing a
  /// blank end page (page 0's content = cycle content).
  static const int _cycles = 1000;

  PageController? _controller;
  Timer? _timer;
  int _page = 0;
  int _pageCount = 1;
  int _total = 1;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoSlide) _startTimer();
  }

  @override
  void didUpdateWidget(CategoryCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.autoSlide != oldWidget.autoSlide) {
      if (widget.autoSlide) {
        _startTimer();
      } else {
        _stopTimer();
      }
    }
  }

  @override
  void dispose() {
    _stopTimer();
    _controller?.dispose();
    super.dispose();
  }

  void _startTimer() {
    _stopTimer();
    _timer = Timer.periodic(widget.interval, (_) => _advance());
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _advance() {
    if (!mounted || _dragging || _pageCount <= 1) return;
    final next = _page + 1;
    if (next >= _total) return;
    _controller!.animateToPage(
      next,
      duration: AppDurations.slow,
      curve: Curves.easeInOutCubic,
    );
  }

  void _onPageChanged(int index) {
    if (!mounted) return;
    setState(() => _page = index);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final usable = width - widget.padding.horizontal;
        final desktop = width >= 960;
        final targetExtent = desktop && widget.itemExtent < 185
            ? 200.0
            : widget.itemExtent;
        final spacing = desktop ? 14.0 : widget.itemSpacing;
        final maxPerPage = desktop ? 6 : 5;
        final resolved =
            widget.perPage ??
            ((usable + spacing) / (targetExtent + spacing))
                .floor()
                .clamp(3, maxPerPage);
        final perPage = resolved < 1
            ? 1
            : (resolved > widget.items.length ? widget.items.length : resolved);
        final tileWidth = (usable - (perPage - 1) * spacing) / perPage;
        final imageExtent = desktop
            ? tileWidth.clamp(120.0, 220.0)
            : tileWidth.clamp(0.0, targetExtent);
        _pageCount = (widget.items.length / perPage).ceil();
        _total = _pageCount * _cycles;
        _controller ??= PageController(
          viewportFraction: 1.0,
          initialPage: _total ~/ 2,
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: imageExtent + _labelBlockHeight + AppSpacing.sm,
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification is ScrollStartNotification &&
                      notification.dragDetails != null) {
                    _dragging = true;
                    _stopTimer();
                  } else if (notification is ScrollEndNotification) {
                    _dragging = false;
                    if (widget.autoSlide) _startTimer();
                  }
                  return false;
                },
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _total,
                  onPageChanged: _onPageChanged,
                  physics: const PageScrollPhysics(),
                  padEnds: false,
                  itemBuilder: (context, page) {
                    final start = page * perPage;
                    final slice = [
                      for (var i = 0; i < perPage; i++)
                        widget.items[(start + i) % widget.items.length],
                    ];
                    return Padding(
                      padding: widget.padding,
                      child: desktop
                          ? Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (var i = 0; i < perPage; i++) ...[
                                    if (i > 0) SizedBox(width: spacing),
                                    SizedBox(
                                      width: imageExtent,
                                      child: _CategoryTile(
                                        item: slice[i],
                                        height: imageExtent,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            )
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (var i = 0; i < perPage; i++)
                                  Expanded(
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        right: i == perPage - 1 ? 0 : spacing,
                                      ),
                                      child: _CategoryTile(
                                        item: slice[i],
                                        height: imageExtent,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    );
                  },
                ),
              ),
            ),
            if (widget.showIndicator && _pageCount > 1) ...[
              const SizedBox(height: AppSpacing.xs),
              _Indicator(
                count: _pageCount,
                active: _page % _pageCount,
                color: widget.primaryColor,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _CategoryTile extends StatefulWidget {
  final CategoryCarouselItem item;
  final double height;

  const _CategoryTile({required this.item, required this.height});

  @override
  State<_CategoryTile> createState() => _CategoryTileState();
}

class _CategoryTileState extends State<_CategoryTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final height = widget.height;
    return RepaintBoundary(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedScale(
          scale: _hovered ? 1.04 : 1.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: Semantics(
            button: true,
            label: 'Shop ${item.label}',
            child: GestureDetector(
              onTap: item.onTap,
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.topCenter,
                      child: Container(
                        width: height,
                        height: height,
                        decoration: const BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: AppRadius.allMd,
                        ),
                        clipBehavior: Clip.antiAlias,
                        alignment: Alignment.center,
                        child: item.imageUrl != null
                            ? ProductImageTile(
                                url: item.imageUrl!,
                                fit: BoxFit.cover,
                                placeholderIcon:
                                    item.icon ?? Icons.diamond_outlined,
                                placeholderColor: Colors.transparent,
                                placeholderAccent: const Color(0xFF0D5C58),
                              )
                            : item.icon != null
                            ? Icon(
                                item.icon,
                                size: height * 0.42,
                                color: AppPalette.textSecondary,
                              )
                            : Text(
                                item.emoji ?? '',
                                style: TextStyle(fontSize: height * 0.40),
                                textAlign: TextAlign.center,
                              ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        item.label,
                        textAlign: TextAlign.center,
                        maxLines: _labelMaxLines,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(
                          fontSize: _labelFontSize + 1,
                          fontWeight: FontWeight.w600,
                          color: _hovered
                              ? const Color(0xFF0D5C58)
                              : AppPalette.textPrimary,
                          height: _labelLineHeight,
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

class _Indicator extends StatelessWidget {
  final int count;
  final int active;
  final Color color;

  const _Indicator({
    required this.count,
    required this.active,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final isActive = i == active;
        return AnimatedContainer(
          duration: AppDurations.normal,
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          height: 6,
          width: isActive ? 18 : 6,
          decoration: BoxDecoration(
            color: isActive ? color : color.withValues(alpha: 0.22),
            borderRadius: AppRadius.allPill,
          ),
        );
      }),
    );
  }
}

class CategoryGrid extends StatelessWidget {
  final List<CategoryCarouselItem> items;
  final Color primaryColor;
  final Color? accentColor;
  final int crossAxisCount;
  final double itemExtent;
  final double spacing;
  final EdgeInsets padding;

  const CategoryGrid({
    super.key,
    required this.items,
    required this.primaryColor,
    this.accentColor,
    this.crossAxisCount = 4,
    this.itemExtent = 68,
    this.spacing = AppSpacing.lg,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: AppSpacing.sm,
        mainAxisSpacing: AppSpacing.lg,
        childAspectRatio: 0.70,
      ),
      itemBuilder: (context, index) =>
          _CategoryTile(item: items[index], height: itemExtent),
    );
  }
}
