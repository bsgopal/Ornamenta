import 'package:flutter/material.dart';

import 'product_video_player_stub.dart'
    if (dart.library.js_interop) 'product_video_player_web.dart' as impl;

/// Cross-platform product video widget backed by HTML5 `<video>` on Web and a
/// compact card preview on VM tests / non-web targets.
class ProductVideoPlayer extends StatelessWidget {
  final String url;
  final double height;
  final bool ambientLoop;

  const ProductVideoPlayer({
    super.key,
    required this.url,
    this.height = 420,
    this.ambientLoop = false,
  });

  @override
  Widget build(BuildContext context) => impl.buildPlatformVideoPlayer(
    url: url,
    height: height,
    ambientLoop: ambientLoop,
  );
}

/// Optional browser `<img>` view for AVIF/SVG/GIF formats where browser native
/// image rendering is preferred over bitmap decoding. Returns `null` off web.
Widget? buildPlatformWebImage({
  required String url,
  BoxFit fit = BoxFit.cover,
}) => impl.buildPlatformWebImage(url: url, fit: fit);
