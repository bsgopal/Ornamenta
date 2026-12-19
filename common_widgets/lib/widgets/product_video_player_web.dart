import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

final Set<String> _registeredVideoViews = <String>{};

/// Renders a native HTML5 `<video>` element on Flutter Web so binary database
/// video streams and data URLs play smoothly with controls or ambient cover loop.
Widget buildPlatformVideoPlayer({
  required String url,
  double height = 420,
  bool ambientLoop = false,
}) {
  final viewType =
      'aurelle-video-${ambientLoop ? 'bg' : 'fg'}-${url.hashCode}';
  if (!_registeredVideoViews.contains(viewType)) {
    _registeredVideoViews.add(viewType);
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int _) {
      final video = web.HTMLVideoElement()
        ..src = url
        ..controls = !ambientLoop
        ..autoplay = ambientLoop
        ..loop = ambientLoop
        ..muted = ambientLoop
        ..playsInline = true
        ..preload = ambientLoop ? 'auto' : 'metadata'
        ..setAttribute('controlsList', 'nodownload')
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.objectFit = ambientLoop ? 'cover' : 'contain'
        ..style.pointerEvents = ambientLoop ? 'none' : 'auto'
        ..style.backgroundColor = '#0F172A';
      return video;
    });
  }

  return Container(
    height: height,
    color: const Color(0xFF0F172A),
    child: HtmlElementView(viewType: viewType),
  );
}

/// Renders an `<img>` element on Flutter Web so formats not decoded by Flutter
/// Skia bitmap decoders cleanly (such as `.avif` or `.svg` or animated `.gif`)
/// still render with full browser codec support.
Widget buildPlatformWebImage({
  required String url,
  BoxFit fit = BoxFit.cover,
}) {
  final objectFit = switch (fit) {
    BoxFit.contain => 'contain',
    BoxFit.fill => 'fill',
    BoxFit.fitWidth => 'cover',
    BoxFit.fitHeight => 'cover',
    _ => 'cover',
  };
  final viewType = 'aurelle-img-$objectFit-${url.hashCode}';
  if (!_registeredVideoViews.contains(viewType)) {
    _registeredVideoViews.add(viewType);
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int _) {
      final img = web.HTMLImageElement()
        ..src = url
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.objectFit = objectFit
        ..style.pointerEvents = 'none'
        ..style.display = 'block';
      return img;
    });
  }
  return HtmlElementView(viewType: viewType);
}
