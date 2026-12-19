import 'package:flutter/material.dart';

/// Fallback video preview tile on non-web/test environments.
class EmbeddedVideoPlayer extends StatelessWidget {
  const EmbeddedVideoPlayer({
    super.key,
    required this.url,
    this.autoplay = false,
  });

  final String url;
  final bool autoplay;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF1A1614),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.play_circle_outline_rounded,
            size: 48,
            color: Color(0xFFF3DFA2),
          ),
          const SizedBox(height: 8),
          Text(
            'Video Preview',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            url,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
