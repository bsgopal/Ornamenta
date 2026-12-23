import 'dart:async';
import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';

import 'web_video_player.dart';

/// Unified media item used by square product cards and homepage banners.
@immutable
class ProductMediaItem {
  const ProductMediaItem({
    required this.url,
    this.mediaType = 'image',
    this.posterUrl,
    this.durationSeconds,
    this.isCover = false,
    this.alt = '',
  });

  final String url;
  final String mediaType; // 'image' | 'video'
  final String? posterUrl;
  final int? durationSeconds;
  final bool isCover;
  final String alt;

  bool get isVideo => mediaType == 'video';
}

/// Enforces max 2 active muted/looped product card videos at once to keep
/// scrolling smooth (60fps) on low-end Android phones and slow networks.
class ProductVideoPool {
  ProductVideoPool._();

  static const int maxActive = 2;
  static final List<String> _activeIds = [];
  static final StreamController<void> _changes = StreamController.broadcast();

  static Stream<void> get changes => _changes.stream;

  static bool isActive(String id) => _activeIds.contains(id);

  static void requestPlay(String id) {
    if (_activeIds.contains(id)) return;
    while (_activeIds.length >= maxActive) {
      _activeIds.removeAt(0);
    }
    _activeIds.add(id);
    _changes.add(null);
  }

  static void release(String id) {
    if (_activeIds.remove(id)) {
      _changes.add(null);
    }
  }
}

/// Square (1:1) rich media renderer for product cards:
/// - `carousel` (default): swipeable PageView with GEMORA teal dot indicators
/// - `collage`: 1 large left image + 2 stacked right thumbnails
/// - Desktop hover advances to next image or previews video
/// - Respects reduced motion (`MediaQuery.disableAnimations`)
class ProductCardMedia extends StatefulWidget {
  const ProductCardMedia({
    super.key,
    required this.productId,
    required this.images,
    this.videos = const [],
    this.layout = 'carousel',
    this.aspectRatio = 1.0,
    this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  final String productId;
  final List<String> images;
  final List<String> videos;
  final String layout; // 'carousel' | 'collage'
  final double aspectRatio;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;

  @override
  State<ProductCardMedia> createState() => _ProductCardMediaState();
}

class _ProductCardMediaState extends State<ProductCardMedia> {
  final PageController _pageController = PageController();
  int _index = 0;
  bool _hovered = false;
  StreamSubscription<void>? _poolSub;

  List<ProductMediaItem> get _items {
    final out = <ProductMediaItem>[
      for (var i = 0; i < widget.images.length; i++)
        ProductMediaItem(
          url: widget.images[i],
          mediaType: 'image',
          isCover: i == 0,
        ),
      for (final v in widget.videos)
        ProductMediaItem(
          url: v,
          mediaType: 'video',
          posterUrl: widget.images.isNotEmpty ? widget.images.first : null,
        ),
    ];
    return out;
  }

  String get _poolId => 'card_${widget.productId}';

  @override
  void initState() {
    super.initState();
    _poolSub = ProductVideoPool.changes.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _poolSub?.cancel();
    ProductVideoPool.release(_poolId);
    _pageController.dispose();
    super.dispose();
  }

  void _onHoverChange(bool hovering) {
    final items = _items;
    if (items.length <= 1) return;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    setState(() => _hovered = hovering);

    if (hovering) {
      if (items.any((m) => m.isVideo)) {
        ProductVideoPool.requestPlay(_poolId);
      }
      final next = 1;
      if (_pageController.hasClients) {
        if (reducedMotion) {
          _pageController.jumpToPage(next);
        } else {
          _pageController.animateToPage(
            next,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
          );
        }
      }
    } else {
      ProductVideoPool.release(_poolId);
      if (_pageController.hasClients) {
        if (reducedMotion) {
          _pageController.jumpToPage(0);
        } else {
          _pageController.animateToPage(
            0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          );
        }
      }
    }
  }

  Widget _buildImage(String url, {BoxFit fit = BoxFit.cover}) {
    return ProductImageTile(
      url: url,
      fit: fit,
      placeholderIcon: Icons.diamond_outlined,
      placeholderColor: AppPalette.tealWash,
      placeholderAccent: AppPalette.tealDeep,
    );
  }

  Widget _buildSlide(ProductMediaItem item) {
    if (item.isVideo) {
      final playing = ProductVideoPool.isActive(_poolId);
      return Stack(
        fit: StackFit.expand,
        children: [
          if (item.posterUrl != null && item.posterUrl!.isNotEmpty)
            _buildImage(item.posterUrl!)
          else
            const ColoredBox(color: AppPalette.tealWash),
          if (playing) EmbeddedVideoPlayer(url: item.url, autoplay: true),
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xCC0A1615),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.play_arrow_rounded, size: 12, color: Colors.white),
                  SizedBox(width: 2),
                  Text(
                    'VIDEO',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return _buildImage(item.url);
  }

  Widget _buildCollage(List<ProductMediaItem> items) {
    final main = items[0];
    final rightTop = items.length > 1 ? items[1] : main;
    final rightBottom = items.length > 2 ? items[2] : rightTop;

    return Row(
      children: [
        Expanded(flex: 65, child: _buildSlide(main)),
        const SizedBox(width: 2),
        Expanded(
          flex: 35,
          child: Column(
            children: [
              Expanded(child: _buildSlide(rightTop)),
              const SizedBox(height: 2),
              Expanded(child: _buildSlide(rightBottom)),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return AspectRatio(
      aspectRatio: widget.aspectRatio,
      child: MouseRegion(
        onEnter: (_) => _onHoverChange(true),
        onExit: (_) => _onHoverChange(false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: ClipRRect(
            borderRadius: widget.borderRadius,
            child: Container(
              color: AppPalette.tealWash,
              child: items.isEmpty
                  ? const Center(
                      child: Icon(
                        Icons.diamond_outlined,
                        size: 32,
                        color: AppPalette.textHint,
                      ),
                    )
                  : widget.layout == 'collage' && items.length >= 2
                  ? _buildCollage(items)
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        PageView.builder(
                          controller: _pageController,
                          itemCount: items.length,
                          onPageChanged: (i) {
                            setState(() => _index = i);
                            if (items[i].isVideo) {
                              ProductVideoPool.requestPlay(_poolId);
                            } else if (!_hovered) {
                              ProductVideoPool.release(_poolId);
                            }
                          },
                          itemBuilder: (_, i) => _buildSlide(items[i]),
                        ),
                        if (items.length > 1)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 8,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                items.length.clamp(0, 8),
                                (i) {
                                  final active = i == _index;
                                  return AnimatedContainer(
                                    duration: MediaQuery.disableAnimationsOf(context)
                                        ? Duration.zero
                                        : const Duration(milliseconds: 220),
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 2.5,
                                    ),
                                    width: active ? 16 : 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: active
                                          ? AppPalette.tealPrimary
                                          : const Color(0xB3FFFFFF),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: const Color(0x330A1615),
                                        width: 0.5,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
