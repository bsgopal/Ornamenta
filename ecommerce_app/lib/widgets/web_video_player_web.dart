import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

/// Inline HTML5 video player for inspecting customer/workshop video attachments
/// with native play, pause, seek, volume, and fullscreen controls on Web.
class EmbeddedVideoPlayer extends StatefulWidget {
  const EmbeddedVideoPlayer({
    super.key,
    required this.url,
    this.autoplay = false,
  });

  final String url;
  final bool autoplay;

  @override
  State<EmbeddedVideoPlayer> createState() => _EmbeddedVideoPlayerState();
}

class _EmbeddedVideoPlayerState extends State<EmbeddedVideoPlayer> {
  static int _viewCounter = 0;
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewCounter += 1;
    _viewType = 'ornamenta-video-${_viewCounter}-${widget.url.hashCode}';
    final src = widget.url;
    final autoplay = widget.autoplay;
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final el = web.document.createElement('video') as web.HTMLVideoElement;
      el.src = src;
      el.controls = true;
      el.playsInline = true;
      el.autoplay = autoplay;
      el.preload = 'metadata';
      el.style
        ..width = '100%'
        ..height = '100%'
        ..objectFit = 'contain'
        ..backgroundColor = '#14110F'
        ..borderRadius = '8px';
      return el;
    });
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}
