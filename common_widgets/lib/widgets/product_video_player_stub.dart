import 'package:flutter/material.dart';

/// Non-web / test fallback placeholder for product demo videos.
Widget buildPlatformVideoPlayer({
  required String url,
  double height = 420,
  bool ambientLoop = false,
}) {
  return Container(
    height: height,
    color: const Color(0xFF0F172A),
    alignment: Alignment.center,
    padding: const EdgeInsets.all(20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.play_circle_filled_rounded,
          size: 56,
          color: Color(0xFFD4AF37),
        ),
        const SizedBox(height: 12),
        const Text(
          '360° Jewellery Showcase Video',
          style: TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          url.startsWith('data:') ? 'Embedded binary MP4/WebM video' : url,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    ),
  );
}

/// Non-web fallback renders null (callers use normal Flutter `Image`).
Widget? buildPlatformWebImage({
  required String url,
  BoxFit fit = BoxFit.cover,
}) => null;
