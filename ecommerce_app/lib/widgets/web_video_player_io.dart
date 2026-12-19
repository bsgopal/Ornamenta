import 'dart:io';

import 'package:flutter/material.dart';

/// Desktop / non-web video tile that lets Windows open MP4/WebM links in
/// the default OS player or browser when tapped.
class EmbeddedVideoPlayer extends StatelessWidget {
  const EmbeddedVideoPlayer({
    super.key,
    required this.url,
    this.autoplay = false,
  });

  final String url;
  final bool autoplay;

  Future<void> _openExternally() async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      return;
    }
    try {
      if (Platform.isWindows) {
        await Process.start('cmd', ['/c', 'start', '', uri.toString()]);
      } else if (Platform.isMacOS) {
        await Process.start('open', [uri.toString()]);
      } else if (Platform.isLinux) {
        await Process.start('xdg-open', [uri.toString()]);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: _openExternally,
      child: Container(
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
            const Text(
              'Open Video',
              style: TextStyle(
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
      ),
    );
  }
}
