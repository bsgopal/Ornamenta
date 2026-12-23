import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../core/design_tokens.dart';
import 'product_video_player.dart';

/// A dot indicator that reads well on top of photography.
class CarouselDots extends StatelessWidget {
  final int count;
  final int activeIndex;
  final Color activeColor;
  final Color inactiveColor;

  const CarouselDots({
    super.key,
    required this.count,
    required this.activeIndex,
    this.activeColor = Colors.white,
    this.inactiveColor = const Color(0x99FFFFFF),
  });

  @override
  Widget build(BuildContext context) {
    if (count <= 1) return const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(count, (i) {
        final active = i == activeIndex;
        return AnimatedContainer(
          duration: AppDurations.normal,
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          height: 6,
          width: active ? 18 : 6,
          decoration: BoxDecoration(
            color: active ? activeColor : inactiveColor,
            borderRadius: AppRadius.allPill,
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
          ),
        );
      }),
    );
  }
}

/// Image with a branded placeholder shown while loading and when the network
/// image is unavailable, so cards never render as empty grey boxes.
class ProductImageTile extends StatelessWidget {
  final String url;
  final IconData placeholderIcon;
  final Color placeholderColor;
  final Color placeholderAccent;
  final BoxFit fit;
  final AlignmentGeometry alignment;
  final int? decodeWidth;

  const ProductImageTile({
    super.key,
    required this.url,
    this.placeholderIcon = Icons.image_outlined,
    this.placeholderColor = AppPalette.surfaceMuted,
    this.placeholderAccent = AppPalette.textHint,
    // Layout frames paint edge-to-edge: the box aspect owns the crop.
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.decodeWidth,
  });

  static const int _maxCacheEntries = 96;
  static final Map<int, Uint8List> _base64Cache = <int, Uint8List>{};
  static final RegExp _whitespaceRe = RegExp(r'\s+');

  static int _urlHashKey(String url) => Object.hash(url.length, url.hashCode);

  static Uint8List? _decodeBase64Cached(String url, bool isDataUrl) {
    final key = _urlHashKey(url);
    final hit = _base64Cache.remove(key);
    if (hit != null) {
      _base64Cache[key] = hit;
      return hit;
    }
    final raw = isDataUrl ? url.split(',').last : url;
    final clean = raw.contains(' ') || raw.contains('\n') || raw.contains('\r')
        ? raw.replaceAll(_whitespaceRe, '')
        : raw;
    final bytes = base64Decode(clean);
    if (_base64Cache.length >= _maxCacheEntries) {
      _base64Cache.remove(_base64Cache.keys.first);
    }
    _base64Cache[key] = bytes;
    return bytes;
  }

  static bool _isVideoUrl(String value) {
    final lower = value.trim().toLowerCase();
    if (lower.startsWith('data:video/')) return true;
    final clean = lower.split('?').first.split('#').first;
    return clean.endsWith('.mp4') ||
        clean.endsWith('.webm') ||
        clean.endsWith('.mov') ||
        clean.endsWith('.m4v') ||
        clean.endsWith('.avi');
  }

  static bool _prefersBrowserImageElement(String value) {
    final lower = value.trim().toLowerCase();
    if (lower.startsWith('data:image/svg') ||
        lower.startsWith('data:image/avif')) {
      return true;
    }
    final clean = lower.split('?').first.split('#').first;
    return clean.endsWith('.svg') || clean.endsWith('.avif');
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = _Placeholder(
      icon: placeholderIcon,
      color: placeholderColor,
      accent: placeholderAccent,
    );

    if (url.isEmpty) return placeholder;

    if (_isVideoUrl(url)) {
      return SizedBox.expand(
        child: ProductVideoPlayer(url: url, ambientLoop: true),
      );
    }

    if (kIsWeb && _prefersBrowserImageElement(url)) {
      final webImg = buildPlatformWebImage(url: url, fit: fit);
      if (webImg != null) return SizedBox.expand(child: webImg);
    }

    // First-class Base64 data URL and raw byte string decoding (cached in memory):
    final isDataUrl = url.startsWith('data:image');
    final isRawBase64 =
        !isDataUrl &&
        !url.startsWith('http') &&
        !url.startsWith('assets/') &&
        url.length > 256;
    if (isDataUrl || isRawBase64) {
      try {
        final bytes = _decodeBase64Cached(url, isDataUrl);
        if (bytes == null || bytes.isEmpty) return placeholder;
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final effectiveWidth = (width.isFinite && width > 0)
                ? width
                : 280.0;
            final cacheWidth =
                decodeWidth?.clamp(120, 2048).toInt() ??
                (effectiveWidth * 1.5).round().clamp(120, 640);
            return Image.memory(
              bytes,
              fit: fit,
              alignment: alignment,
              cacheWidth: cacheWidth,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => placeholder,
            );
          },
        );
      } catch (_) {
        return placeholder;
      }
    }

    final isRemote =
        url.startsWith('https://') ||
        url.startsWith('http://') ||
        url.startsWith('/api/');
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        if (width == 0 || height == 0) {
          return const SizedBox.shrink();
        }
        final finiteW = width.isFinite ? width : null;
        final finiteH = height.isFinite ? height : null;
        // Clamp thumbnail decode size cleanly for both sharp hero banners and fast grid tiles.
        final effectiveWidth = (width.isFinite && width > 0) ? width : 360.0;
        final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.5;
        final cacheWidth =
            decodeWidth?.clamp(120, 2048).toInt() ??
            (effectiveWidth * dpr).round().clamp(180, 1280);
        if (isRemote) {
          return Image.network(
            url,
            width: finiteW,
            height: finiteH,
            fit: fit,
            alignment: alignment,
            cacheWidth: cacheWidth,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) =>
                (kIsWeb ? buildPlatformWebImage(url: url, fit: fit) : null) ??
                placeholder,
            loadingBuilder: (context, child, progress) =>
                progress == null ? child : placeholder,
          );
        }
        return Image.asset(
          url,
          width: finiteW,
          height: finiteH,
          fit: fit,
          alignment: alignment,
          cacheWidth: cacheWidth,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => placeholder,
        );
      },
    );
  }
}

class _Placeholder extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color accent;

  const _Placeholder({
    required this.icon,
    required this.color,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, Colors.white, 0.55)!],
        ),
      ),
      child: Center(
        child: Icon(icon, size: 34, color: accent.withValues(alpha: 0.5)),
      ),
    );
  }
}

/// Horizontally auto-advancing, manually swipeable product image carousel.
///
/// Mirrors the behaviour shoppers expect from Myntra/Ajio product cards and
/// detail pages: several angles of the same product, a dot indicator, swipe to
/// browse, and a tap to zoom.
class ProductImageCarousel extends StatefulWidget {
  final List<String> images;
  final IconData placeholderIcon;
  final Color placeholderColor;
  final Color placeholderAccent;

  /// Auto-advance only applies when there is more than one image.
  final bool autoSlide;
  final Duration interval;
  final bool showDots;
  final bool showCounter;
  final BoxFit fit;
  final BorderRadius borderRadius;
  final VoidCallback? onImageTap;
  final VoidCallback? onZoomRequested;

  /// Reports the visible image, so an external thumbnail rail can follow a
  /// direct swipe.
  final ValueChanged<int>? onPageChanged;

  const ProductImageCarousel({
    super.key,
    required this.images,
    this.placeholderIcon = Icons.image_outlined,
    this.placeholderColor = AppPalette.surfaceMuted,
    this.placeholderAccent = AppPalette.textHint,
    this.autoSlide = true,
    this.interval = AppDurations.carousel,
    this.showDots = true,
    this.showCounter = false,
    // Frames own their aspect; the photo fills them edge-to-edge so no
    // letterbox bars of empty background show in any layout.
    this.fit = BoxFit.cover,
    this.borderRadius = BorderRadius.zero,
    this.onImageTap,
    this.onZoomRequested,
    this.onPageChanged,
  });

  @override
  State<ProductImageCarousel> createState() => ProductImageCarouselState();
}

class ProductImageCarouselState extends State<ProductImageCarousel> {
  late final PageController _controller;
  Timer? _timer;
  int _index = 0;
  bool _dragging = false;
  bool _userInteracted = false;

  int get _count => widget.images.length;
  bool get _isMulti => _count > 1;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
    if (widget.autoSlide && _isMulti) _start();
  }

  @override
  void didUpdateWidget(covariant ProductImageCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.images.length != oldWidget.images.length) {
      _controller.jumpToPage(0);
      _index = 0;
    }
    if (widget.autoSlide != oldWidget.autoSlide || _count <= 1) {
      _start();
    }
  }

  @override
  void dispose() {
    _stop();
    _controller.dispose();
    super.dispose();
  }

  void _start() {
    _stop();
    if (widget.autoSlide && _isMulti && !_userInteracted) {
      _timer = Timer.periodic(widget.interval, (_) => _advance());
    }
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  void _pauseForInteraction() {
    _userInteracted = true;
    _stop();
  }

  void _advance() {
    if (!mounted || !_controller.hasClients) return;
    // A tick that lands mid-transition would restart the animation before it
    // can commit, leaving the carousel stuck on the same image.
    if (_controller.position.isScrollingNotifier.value) return;
    if (!_isMostlyVisible()) {
      // Start a fresh dwell period after an off-screen interval so a gallery
      // never advances immediately as a shopper scrolls it into view.
      _start();
      return;
    }

    final next = _index + 1;
    if (next >= _count) {
      _controller.jumpToPage(0);
    } else {
      _controller.nextPage(
        duration: AppDurations.slow,
        curve: Curves.easeInOutCubic,
      );
    }
  }

  bool _isMostlyVisible() {
    final object = context.findRenderObject();
    if (object is! RenderBox || !object.hasSize) return false;
    var visible = object.localToGlobal(Offset.zero) & object.size;
    visible = visible.intersect(Offset.zero & MediaQuery.sizeOf(context));
    if (visible.isEmpty) return false;
    context.visitAncestorElements((element) {
      final ancestor = element.findRenderObject();
      if (ancestor is RenderAbstractViewport &&
          ancestor is RenderBox &&
          (ancestor as RenderBox).hasSize) {
        final viewport = ancestor as RenderBox;
        visible = visible.intersect(
          viewport.localToGlobal(Offset.zero) & viewport.size,
        );
      }
      return !visible.isEmpty;
    });
    return !visible.isEmpty &&
        visible.width * visible.height >=
            object.size.width * object.size.height * .5;
  }

  /// Jumps to a specific image, e.g. from a thumbnail rail.
  void goTo(int index) {
    if (index < 0 || index >= _count) return;
    _pauseForInteraction();
    _controller.animateToPage(
      index,
      duration: AppDurations.normal,
      curve: Curves.easeOut,
    );
  }

  int get currentIndex => _index;

  @override
  Widget build(BuildContext context) {
    if (_count == 0) {
      return ProductImageTile(
        url: '',
        placeholderIcon: widget.placeholderIcon,
        placeholderColor: widget.placeholderColor,
        placeholderAccent: widget.placeholderAccent,
      );
    }

    final showNavigationArrows = MediaQuery.sizeOf(context).width >= 600;
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xFFF8F5EF)),
          NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollStartNotification &&
                  notification.dragDetails != null) {
                // Pause auto-advance while the shopper is browsing manually.
                _dragging = true;
                _pauseForInteraction();
              } else if (notification is ScrollEndNotification) {
                if (_dragging) _dragging = false;
                if (!_userInteracted) _start();
              }
              return false;
            },

            child: PageView.builder(
              controller: _controller,
              itemCount: _count,
              onPageChanged: (i) {
                if (mounted) setState(() => _index = i);
                widget.onPageChanged?.call(i);
              },
              itemBuilder: (context, i) {
                final image = ProductImageTile(
                  url: widget.images[i],
                  placeholderIcon: widget.placeholderIcon,
                  placeholderColor: widget.placeholderColor,
                  placeholderAccent: widget.placeholderAccent,
                  fit: widget.fit,
                );
                if (widget.onImageTap == null) return image;
                return MouseRegion(
                  cursor: SystemMouseCursors.zoomIn,
                  child: GestureDetector(
                    onTap: () {
                      _pauseForInteraction();
                      widget.onImageTap!();
                    },
                    child: image,
                  ),
                );
              },
            ),
          ),
          if (showNavigationArrows && _isMulti && _index > 0)
            Positioned(
              left: AppSpacing.sm,
              top: 0,
              bottom: 0,
              child: Center(
                child: _GalleryArrow(
                  icon: Icons.chevron_left,
                  tooltip: 'Previous product image',
                  onPressed: () => goTo(_index - 1),
                ),
              ),
            ),
          if (showNavigationArrows && _isMulti && _index < _count - 1)
            Positioned(
              right: AppSpacing.sm,
              top: 0,
              bottom: 0,
              child: Center(
                child: _GalleryArrow(
                  icon: Icons.chevron_right,
                  tooltip: 'Next product image',
                  onPressed: () => goTo(_index + 1),
                ),
              ),
            ),
          if (widget.showDots && _isMulti)
            Positioned(
              left: 0,
              right: 0,
              bottom: AppSpacing.sm,
              child: Center(
                child: CarouselDots(count: _count, activeIndex: _index),
              ),
            ),
          if (widget.showCounter && _isMulti)
            Positioned(
              right: AppSpacing.sm,
              bottom: AppSpacing.sm,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: .52),
                  borderRadius: AppRadius.allPill,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  child: Text(
                    '${_index + 1} / $_count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          if (widget.onZoomRequested != null)
            Positioned(
              top: AppSpacing.sm,
              right: AppSpacing.sm,
              child: Material(
                color: Colors.white.withValues(alpha: .94),
                shape: const CircleBorder(),
                child: IconButton(
                  onPressed: () {
                    _pauseForInteraction();
                    widget.onZoomRequested!();
                  },
                  tooltip: 'Zoom product image',
                  icon: const Icon(Icons.zoom_in, size: 20),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 38,
                    height: 38,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GalleryArrow extends StatelessWidget {
  const _GalleryArrow({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: .94),
    shape: const CircleBorder(),
    elevation: 2,
    child: IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, size: 27),
      constraints: const BoxConstraints.tightFor(width: 42, height: 42),
      padding: EdgeInsets.zero,
    ),
  );
}

/// Vertical thumbnail rail for a product detail page. Tapping a thumbnail
/// moves the main carousel to that image.
class ProductThumbnailRail extends StatelessWidget {
  final List<String> images;
  final int activeIndex;
  final IconData placeholderIcon;
  final Color placeholderAccent;
  final ValueChanged<int> onSelected;
  final double itemExtent;

  const ProductThumbnailRail({
    super.key,
    required this.images,
    required this.activeIndex,
    required this.onSelected,
    this.placeholderIcon = Icons.image_outlined,
    this.placeholderAccent = AppPalette.textHint,
    this.itemExtent = 64,
  });

  @override
  Widget build(BuildContext context) {
    if (images.length <= 1) return const SizedBox.shrink();

    return SizedBox(
      height: itemExtent,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
        itemCount: images.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, i) {
          final selected = i == activeIndex;
          return GestureDetector(
            onTap: () => onSelected(i),
            child: AnimatedContainer(
              duration: AppDurations.fast,
              height: itemExtent,
              width: itemExtent,
              decoration: BoxDecoration(
                borderRadius: AppRadius.allSm,
                border: Border.all(
                  color: selected
                      ? Theme.of(context).colorScheme.primary
                      : AppPalette.border,
                  width: selected ? 2 : 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: AppRadius.allXs,
                child: ProductImageTile(
                  url: images[i],
                  placeholderIcon: placeholderIcon,
                  placeholderAccent: placeholderAccent,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Full-screen pinch/pan viewer, the way Myntra and Amazon zoom product shots.
void showImageViewer(
  BuildContext context, {
  required String url,
  List<String>? images,
  int initialIndex = 0,
  IconData placeholderIcon = Icons.image_outlined,
  Color placeholderAccent = AppPalette.textHint,
}) {
  Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black87,
      pageBuilder: (_, animation, _) => FadeTransition(
        opacity: animation,
        child: _ImageViewer(
          url: url,
          images: images?.isNotEmpty == true ? images! : [url],
          initialIndex: initialIndex,
          placeholderIcon: placeholderIcon,
          placeholderAccent: placeholderAccent,
        ),
      ),
    ),
  );
}

class _ImageViewer extends StatefulWidget {
  final String url;
  final List<String> images;
  final int initialIndex;
  final IconData placeholderIcon;
  final Color placeholderAccent;

  const _ImageViewer({
    required this.url,
    required this.images,
    required this.initialIndex,
    required this.placeholderIcon,
    required this.placeholderAccent,
  });

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  late final PageController _pageController = PageController(
    initialPage: widget.initialIndex,
  );
  final Map<int, TransformationController> _transformations = {};
  Offset _lastDoubleTap = Offset.zero;
  late int _index = widget.initialIndex;
  bool _isZoomed = false;

  TransformationController _transformationFor(int index) =>
      _transformations.putIfAbsent(index, TransformationController.new);

  TransformationController get _activeTransformation =>
      _transformationFor(_index);

  @override
  void dispose() {
    for (final controller in _transformations.values) {
      controller.dispose();
    }
    _pageController.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    final transformationController = _activeTransformation;
    final currentScale = transformationController.value.getMaxScaleOnAxis();
    if (currentScale > 1.05) {
      transformationController.value = Matrix4.identity();
      setState(() => _isZoomed = false);
      return;
    }

    const scale = 2.4;
    transformationController.value = Matrix4.identity()
      ..translateByDouble(
        _lastDoubleTap.dx * (1 - scale),
        _lastDoubleTap.dy * (1 - scale),
        0.0,
        1.0,
      )
      ..scaleByDouble(scale, scale, scale, 1.0);
    setState(() => _isZoomed = true);
  }

  void _zoomFromWheel(PointerSignalEvent event, Offset localPosition) {
    if (event is! PointerScrollEvent) return;
    final transformationController = _activeTransformation;
    final currentScale = transformationController.value.getMaxScaleOnAxis();
    final nextScale = (currentScale * (event.scrollDelta.dy < 0 ? 1.18 : 0.85))
        .clamp(1.0, 4.0);
    if (nextScale == currentScale) return;
    transformationController.value = Matrix4.identity()
      ..translateByDouble(
        localPosition.dx * (1 - nextScale),
        localPosition.dy * (1 - nextScale),
        0.0,
        1.0,
      )
      ..scaleByDouble(nextScale, nextScale, nextScale, 1.0);
    setState(() => _isZoomed = nextScale > 1.02);
  }

  void _goTo(int index) {
    if (index < 0 || index >= widget.images.length) return;
    _pageController.animateToPage(
      index,
      duration: AppDurations.normal,
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= 600;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) => Listener(
                onPointerSignal: (event) {
                  final renderObject = context.findRenderObject();
                  final localPosition =
                      event is PointerScrollEvent && renderObject is RenderBox
                      ? renderObject.globalToLocal(event.position)
                      : Offset(
                          constraints.maxWidth / 2,
                          constraints.maxHeight / 2,
                        );
                  _zoomFromWheel(event, localPosition);
                },
                child: PageView.builder(
                  controller: _pageController,
                  // Keep horizontal image paging from winning the gesture
                  // arena while the current image is enlarged.
                  physics: _isZoomed
                      ? const NeverScrollableScrollPhysics()
                      : const PageScrollPhysics(),
                  itemCount: widget.images.length,
                  onPageChanged: (index) {
                    _transformationFor(index).value = Matrix4.identity();
                    setState(() {
                      _index = index;
                      _isZoomed = false;
                    });
                  },
                  itemBuilder: (context, index) => GestureDetector(
                    onDoubleTapDown: (details) =>
                        _lastDoubleTap = details.localPosition,
                    onDoubleTap: _toggleZoom,
                    child: InteractiveViewer(
                      transformationController: _transformationFor(index),
                      minScale: 1,
                      maxScale: 4,
                      onInteractionUpdate: (details) {
                        final zoomed =
                            _transformationFor(
                              index,
                            ).value.getMaxScaleOnAxis() >
                            1.02;
                        if (zoomed != _isZoomed) {
                          setState(() => _isZoomed = zoomed);
                        }
                      },
                      panEnabled: true,
                      scaleEnabled: true,
                      child: ProductImageTile(
                        url: widget.images[index],
                        placeholderIcon: widget.placeholderIcon,
                        placeholderColor: const Color(0xFF1F2937),
                        placeholderAccent: Colors.white70,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (isDesktop && _index > 0)
            Positioned(
              left: AppSpacing.md,
              top: 0,
              bottom: 0,
              child: Center(
                child: _GalleryArrow(
                  icon: Icons.chevron_left,
                  tooltip: 'Previous product image',
                  onPressed: () => _goTo(_index - 1),
                ),
              ),
            ),
          if (isDesktop && _index < widget.images.length - 1)
            Positioned(
              right: AppSpacing.md,
              top: 0,
              bottom: 0,
              child: Center(
                child: _GalleryArrow(
                  icon: Icons.chevron_right,
                  tooltip: 'Next product image',
                  onPressed: () => _goTo(_index + 1),
                ),
              ),
            ),
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + AppSpacing.lg,
            left: AppSpacing.md,
            right: AppSpacing.md,
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: .55),
                  borderRadius: AppRadius.allPill,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Text(
                    isDesktop
                        ? 'Double-click or scroll to zoom'
                        : 'Double-tap or pinch to zoom',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ),
            ),
          ),
          if (widget.images.length > 1)
            Positioned(
              top: MediaQuery.of(context).padding.top + AppSpacing.sm,
              left: AppSpacing.md,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: .55),
                  borderRadius: AppRadius.allPill,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Text(
                    '${_index + 1} / ${widget.images.length}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
          Positioned(
            top: MediaQuery.of(context).padding.top + AppSpacing.sm,
            right: AppSpacing.md,
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                height: 36,
                width: 36,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, color: Colors.white, size: 20),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Amazon-style hover zoom gallery for the Product Detail Page.
///
/// Features:
/// - 2.6x optical zoom when the mouse moves over the lead image, focused on cursor position.
/// - Floating badge: "🔎 Roll over image to zoom in" (idle) / "🔍 2.6x Ultra-HD Zoom (Move cursor to inspect)" (hovering).
/// - Instant thumbnail selection rail underneath with 24K Gold active highlight border.
/// - Full-screen viewer trigger on tap or on explicit zoom button.
class ProductHoverZoomGallery extends StatefulWidget {
  final List<String> images;
  final List<String> videos;
  final int initialIndex;
  final IconData placeholderIcon;
  final Color placeholderColor;
  final Color placeholderAccent;
  final double height;
  final ValueChanged<int>? onImageChanged;

  const ProductHoverZoomGallery({
    super.key,
    required this.images,
    this.videos = const [],
    this.initialIndex = 0,
    this.placeholderIcon = Icons.diamond_outlined,
    this.placeholderColor = AppPalette.surfaceMuted,
    this.placeholderAccent = AppPalette.textHint,
    this.height = 460,
    this.onImageChanged,
  });

  @override
  State<ProductHoverZoomGallery> createState() =>
      ProductHoverZoomGalleryState();
}

class ProductHoverZoomGalleryState extends State<ProductHoverZoomGallery> {
  late int _activeIndex = widget.initialIndex;
  final GlobalKey _viewportKey = GlobalKey();
  final ValueNotifier<bool> _isHovering = ValueNotifier<bool>(false);
  final ValueNotifier<Offset> _cursorFraction = ValueNotifier<Offset>(
    const Offset(0.5, 0.5),
  );
  OverlayEntry? _zoomOverlay;

  static const double _zoomFactor = 2.6;

  int get _totalItems => widget.images.length + widget.videos.length;
  bool get _isVideoActive =>
      _activeIndex >= widget.images.length &&
      (_activeIndex - widget.images.length) < widget.videos.length;

  @override
  void deactivate() {
    _removeZoomOverlay();
    super.deactivate();
  }

  @override
  void dispose() {
    _removeZoomOverlay();
    _isHovering.dispose();
    _cursorFraction.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ProductHoverZoomGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialIndex != oldWidget.initialIndex &&
        widget.initialIndex < _totalItems) {
      _activeIndex = widget.initialIndex;
    }
    if (_activeIndex >= _totalItems && _totalItems > 0) {
      _activeIndex = 0;
    }
    _removeZoomOverlay();
  }

  void _updateHoverPosition(Offset localPosition) {
    final renderObject = _viewportKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    final size = renderObject.size;
    if (size.width <= 0 || size.height <= 0) return;
    final u = (localPosition.dx / size.width).clamp(0.0, 1.0);
    final v = (localPosition.dy / size.height).clamp(0.0, 1.0);
    _cursorFraction.value = Offset(u, v);
  }

  void _showZoomOverlay(String activeImageUrl) {
    if (_zoomOverlay != null || activeImageUrl.isEmpty || _isVideoActive) {
      return;
    }
    final renderObject = _viewportKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    final overlayState = Overlay.maybeOf(context, rootOverlay: true);
    if (overlayState == null) return;

    final media = MediaQuery.sizeOf(context);
    final boxOrigin = renderObject.localToGlobal(Offset.zero);
    final boxSize = renderObject.size;
    final availableRight = media.width - (boxOrigin.dx + boxSize.width + 20);
    if (availableRight < 260) return;

    final popupWidth = math.min(460.0, availableRight - 16);
    final popupHeight = math.min(
      math.max(boxSize.height, 360.0),
      media.height - 32,
    );
    final left = boxOrigin.dx + boxSize.width + 18;
    final top = boxOrigin.dy
        .clamp(16.0, math.max(16.0, media.height - popupHeight - 16))
        .toDouble();

    _zoomOverlay = OverlayEntry(
      builder: (_) => Positioned(
        left: left,
        top: top,
        width: popupWidth,
        height: popupHeight,
        child: IgnorePointer(
          child: Material(
            color: Colors.transparent,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.94, end: 1.0),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              builder: (context, scale, child) => Transform.scale(
                scale: scale,
                alignment: Alignment.centerLeft,
                child: child,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFFAF9F6),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFD4AF37),
                    width: 1.4,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x28000000),
                      blurRadius: 24,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ValueListenableBuilder<Offset>(
                        valueListenable: _cursorFraction,
                        child: ProductImageTile(
                          url: activeImageUrl,
                          fit: BoxFit.contain,
                          decodeWidth: 1600,
                          placeholderIcon: widget.placeholderIcon,
                          placeholderColor: widget.placeholderColor,
                          placeholderAccent: widget.placeholderAccent,
                        ),
                        builder: (context, frac, child) {
                          return Transform.scale(
                            scale: _zoomFactor,
                            alignment: Alignment(
                              frac.dx * 2 - 1,
                              frac.dy * 2 - 1,
                            ),
                            child: child,
                          );
                        },
                      ),
                      Positioned(
                        top: 10,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: const Color(0xFFD5BE98)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.zoom_in_rounded,
                                size: 14,
                                color: Color(0xFF08524F),
                              ),
                              SizedBox(width: 4),
                              Text(
                                '2.6× High-Detail Focus',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF08524F),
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
            ),
          ),
        ),
      ),
    );
    overlayState.insert(_zoomOverlay!);
  }

  void _removeZoomOverlay() {
    _zoomOverlay?.remove();
    _zoomOverlay = null;
  }

  void goTo(int index) {
    if (index >= 0 && index < _totalItems) {
      _removeZoomOverlay();
      _isHovering.value = false;
      _cursorFraction.value = const Offset(0.5, 0.5);
      setState(() {
        _activeIndex = index;
      });
      widget.onImageChanged?.call(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final videos = widget.videos;
    final activeImageUrl =
        (!_isVideoActive && images.isNotEmpty && _activeIndex < images.length)
        ? images[_activeIndex]
        : '';
    final activeVideoUrl = _isVideoActive
        ? videos[_activeIndex - images.length]
        : '';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Lead Viewport with Amazon-style hover zoom
        LayoutBuilder(
          builder: (context, constraints) {
            final leadHeight = widget.height;
            final leadImageChild = RepaintBoundary(
              child: ProductImageTile(
                url: activeImageUrl,
                fit: BoxFit.contain,
                decodeWidth: 1600,
                placeholderIcon: widget.placeholderIcon,
                placeholderColor: widget.placeholderColor,
                placeholderAccent: widget.placeholderAccent,
              ),
            );
            return Container(
              key: _viewportKey,
              height: leadHeight,
              decoration: BoxDecoration(
                color: const Color(0xFFFAF9F6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2D6C0), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_isVideoActive)
                      ProductVideoPlayer(
                        url: activeVideoUrl,
                        height: leadHeight,
                      )
                    else
                      // Interactive Hover Lens + Right-side Popup Magnifier
                      MouseRegion(
                        cursor: SystemMouseCursors.zoomIn,
                        onEnter: (event) {
                          _updateHoverPosition(event.localPosition);
                          _isHovering.value = true;
                          _showZoomOverlay(activeImageUrl);
                        },
                        onHover: (event) {
                          _updateHoverPosition(event.localPosition);
                          if (_zoomOverlay == null) {
                            _showZoomOverlay(activeImageUrl);
                          }
                        },
                        onExit: (_) {
                          _isHovering.value = false;
                          _cursorFraction.value = const Offset(0.5, 0.5);
                          _removeZoomOverlay();
                        },
                        child: GestureDetector(
                          onTap: () {
                            _removeZoomOverlay();
                            showImageViewer(
                              context,
                              url: activeImageUrl,
                              images: images,
                              initialIndex: _activeIndex,
                              placeholderIcon: widget.placeholderIcon,
                            );
                          },
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              leadImageChild,
                              ValueListenableBuilder<bool>(
                                valueListenable: _isHovering,
                                builder: (context, hovering, _) {
                                  if (!hovering) {
                                    return const SizedBox.shrink();
                                  }
                                  return LayoutBuilder(
                                    builder: (context, boxConstraints) {
                                      final boxW = boxConstraints.maxWidth;
                                      final boxH = boxConstraints.maxHeight;
                                      final lensW = boxW / _zoomFactor;
                                      final lensH = boxH / _zoomFactor;
                                      return ValueListenableBuilder<Offset>(
                                        valueListenable: _cursorFraction,
                                        builder: (context, frac, _) {
                                          final left = (frac.dx * boxW -
                                                  lensW / 2)
                                              .clamp(
                                                0.0,
                                                math.max(0.0, boxW - lensW),
                                              )
                                              .toDouble();
                                          final top = (frac.dy * boxH -
                                                  lensH / 2)
                                              .clamp(
                                                0.0,
                                                math.max(0.0, boxH - lensH),
                                              )
                                              .toDouble();
                                          return Stack(
                                            children: [
                                              Positioned(
                                                left: left,
                                                top: top,
                                                width: lensW,
                                                height: lensH,
                                                child: Container(
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0x22FFF8E7,
                                                    ),
                                                    border: Border.all(
                                                      color: const Color(
                                                        0xFFD4AF37,
                                                      ),
                                                      width: 1.5,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          );
                                        },
                                      );
                                    },
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Left / Right Navigation chevrons (if multiple media items)
                    if (_totalItems > 1)
                      ValueListenableBuilder<bool>(
                        valueListenable: _isHovering,
                        builder: (context, hovering, _) {
                          if (hovering) return const SizedBox.shrink();
                          return Stack(
                            children: [
                              if (_activeIndex > 0)
                                Positioned(
                                  left: 12,
                                  top: 0,
                                  bottom: 0,
                                  child: Center(
                                    child: _GalleryArrow(
                                      icon: Icons.chevron_left,
                                      tooltip: 'Previous slide',
                                      onPressed: () => goTo(_activeIndex - 1),
                                    ),
                                  ),
                                ),
                              if (_activeIndex < _totalItems - 1)
                                Positioned(
                                  right: 12,
                                  top: 0,
                                  bottom: 0,
                                  child: Center(
                                    child: _GalleryArrow(
                                      icon: Icons.chevron_right,
                                      tooltip: 'Next slide',
                                      onPressed: () => goTo(_activeIndex + 1),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),

                    // Top Right: Fullscreen Expansion Button (for images)
                    if (!_isVideoActive)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Material(
                          color: Colors.white.withValues(alpha: 0.92),
                          shape: const CircleBorder(),
                          elevation: 2,
                          child: IconButton(
                            icon: const Icon(
                              Icons.fullscreen,
                              size: 22,
                              color: Color(0xFF08524F),
                            ),
                            tooltip: 'View Full Screen',
                            onPressed: () {
                              showImageViewer(
                                context,
                                url: activeImageUrl,
                                images: images,
                                initialIndex: _activeIndex,
                                placeholderIcon: widget.placeholderIcon,
                              );
                            },
                          ),
                        ),
                      ),

                    // Bottom Floating Badge for hover zoom
                    if (!_isVideoActive)
                      Positioned(
                        bottom: 12,
                        left: 14,
                        right: 14,
                        child: Center(
                          child: IgnorePointer(
                            child: ValueListenableBuilder<bool>(
                              valueListenable: _isHovering,
                              builder: (context, hovering, _) {
                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: hovering
                                        ? const Color(
                                            0xFF08524F,
                                          ).withValues(alpha: 0.9)
                                        : Colors.black.withValues(alpha: 0.6),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: hovering
                                          ? const Color(0xFFD4AF37)
                                          : Colors.white24,
                                      width: 1,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Colors.black26,
                                        blurRadius: 6,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        hovering
                                            ? Icons.zoom_in
                                            : Icons.touch_app_outlined,
                                        size: 14,
                                        color: hovering
                                            ? const Color(0xFFF3E5AB)
                                            : Colors.white,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          hovering
                                              ? '2.6x Ultra-HD Zoom • Move cursor to inspect'
                                              : 'Roll over image to zoom in',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: hovering
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                            color: hovering
                                                ? const Color(0xFFF3E5AB)
                                                : Colors.white,
                                            letterSpacing: 0.2,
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
                      ),
                  ],
                ),
              ),
            );
          },
        ),

        // Thumbnail selector strip (photos + videos)
        if (_totalItems > 1) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 72,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _totalItems,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final isSelected = index == _activeIndex;
                final isVideo = index >= images.length;
                return InkWell(
                  onTap: () => goTo(index),
                  borderRadius: BorderRadius.circular(8),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 72,
                    height: 72,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: isVideo ? const Color(0xFF0F172A) : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFFD4AF37)
                            : const Color(0xFFE2E8F0),
                        width: isSelected ? 2.2 : 1.0,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: const Color(
                                  0xFFD4AF37,
                                ).withValues(alpha: 0.35),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: isVideo
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.play_circle_fill,
                                  color: Color(0xFFD4AF37),
                                  size: 26,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'VIDEO ${index - images.length + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            )
                          : ProductImageTile(
                              url: images[index],
                              fit: BoxFit.cover,
                              placeholderIcon: widget.placeholderIcon,
                              placeholderColor: widget.placeholderColor,
                              placeholderAccent: widget.placeholderAccent,
                            ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
