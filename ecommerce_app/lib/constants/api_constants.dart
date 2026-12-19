import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'desktop_server_config_stub.dart'
    if (dart.library.io) 'desktop_server_config_io.dart'
    as desktop_config;

class ApiConstants {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String _prefsKey = 'api_server_base_url_override';
  static const String baseUrlDebug = 'http://10.0.2.2:5080';
  static const String baseUrlDesktop = 'http://127.0.0.1:5080';

  static String? _runtimeBaseUrl;

  /// Loads an optional runtime API URL override (e.g. from `server_config.json`
  /// beside the desktop `.exe` or saved in preferences). Safe in tests.
  static Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = _normalizeUrl(prefs.getString(_prefsKey));
      if (saved != null) {
        _runtimeBaseUrl = saved;
        return;
      }
    } catch (_) {}

    final fromFile = _normalizeUrl(
      await desktop_config.loadDesktopServerConfigUrl(),
    );
    if (fromFile != null) {
      _runtimeBaseUrl = fromFile;
    }
  }

  static Future<void> setRuntimeBaseUrl(String? url) async {
    final normalized = _normalizeUrl(url);
    _runtimeBaseUrl = normalized;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (normalized == null) {
        await prefs.remove(_prefsKey);
      } else {
        await prefs.setString(_prefsKey, normalized);
      }
    } catch (_) {}
  }

  static String? get runtimeBaseUrl => _runtimeBaseUrl;

  static String? _normalizeUrl(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      return null;
    }
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  /// Resolves the backend origin dynamically on Web from the browser's current
  /// host, on Windows/macOS/Linux Desktop to `127.0.0.1:5080` (or
  /// `server_config.json` / `--dart-define=API_BASE_URL=...`), and on Android
  /// emulators to `10.0.2.2:5080`.
  static String get baseUrl {
    if (_runtimeBaseUrl != null && _runtimeBaseUrl!.isNotEmpty) {
      return _runtimeBaseUrl!;
    }
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host.isNotEmpty && Uri.base.scheme.startsWith('http')) {
        final scheme = Uri.base.scheme == 'https' ? 'https' : 'http';
        return '$scheme://$host:5080';
      }
      return 'http://127.0.0.1:5080';
    }
    if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux) {
      return baseUrlDesktop;
    }
    return baseUrlDebug;
  }

  static String resolveMediaUrl(String value) {
    final raw = value.trim();
    if (raw.isEmpty ||
        raw.startsWith('data:') ||
        raw.startsWith('blob:') ||
        raw.startsWith('assets/')) {
      return raw;
    }

    final uri = Uri.tryParse(raw);
    final path = uri?.path ?? raw;
    if (!(path.startsWith('/api/images/') ||
        path.startsWith('/api/v1/media/') ||
        path.startsWith('/media/'))) {
      return raw;
    }

    final base = Uri.parse(baseUrl);
    if (uri == null || !uri.hasScheme) {
      if (raw.startsWith('/')) {
        return base
            .replace(
              path: path,
              query: uri?.hasQuery == true ? uri!.query : null,
              fragment: uri?.hasFragment == true ? uri!.fragment : null,
            )
            .toString();
      }
      return base.resolve(raw).toString();
    }

    return base
        .replace(
          path: uri.path,
          query: uri.hasQuery ? uri.query : null,
          fragment: uri.hasFragment ? uri.fragment : null,
        )
        .toString();
  }

  static const Duration timeout = Duration(seconds: 30);
}
