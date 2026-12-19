import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../constants/api_constants.dart';
import '../utils/token_manager.dart';
import 'net/authed_client.dart';

/// Database-backed preferences for the signed-in user.
///
/// Local storage is reserved for the auto-login session only, so every other
/// preference — theme, typography, business type, brand colours, recent
/// searches and the cookie consent flag — round-trips through
/// `platform.user_prefs` (`GET/PUT /api/v1/me/prefs`).
///
/// A small in-memory copy is kept so the UI still has an answer before the
/// first round-trip completes, and so an offline / signed-out start degrades
/// to session-scoped values instead of failing.
class UserPrefsStore extends ChangeNotifier {
  UserPrefsStore._();

  static final UserPrefsStore instance = UserPrefsStore._();

  static final http.Client _client = AuthedClient();

  Map<String, Object?> _prefs = <String, Object?>{};
  bool _loaded = false;
  Future<void> _chain = Future<void>.value();

  /// Keys changed on this device but not yet confirmed by the database.
  /// While any remain, a server read must not overwrite them.
  final Set<String> _localKeys = <String>{};

  /// Last load/save failure, or null when preferences are safely in
  /// `platform.user_prefs`. Surfaced so a dropped preference is never silent.
  String? lastError;

  bool get hasError => lastError != null;

  void _fail(String message) {
    lastError = message;
    debugPrint('User prefs: $message');
    notifyListeners();
  }

  void _ok() {
    if (lastError == null) return;
    lastError = null;
    notifyListeners();
  }

  /// True once a database read has succeeded for this session.
  bool get isLoaded => _loaded;

  /// Loads preferences once; later calls are served from the loaded snapshot.
  Future<Map<String, Object?>> load() async {
    if (_loaded) return _prefs;
    return reload();
  }

  /// Always re-reads from the database. Call this after a session appears —
  /// a cold start has no token yet, so the first [load] finds nothing.
  Future<Map<String, Object?>> reload() async {
    if (!_hasSession) return _prefs;
    // Edits made before the session existed are still queued locally; push
    // them now that the request can be authenticated instead of letting the
    // read below roll them back.
    if (_localKeys.isNotEmpty) await _flush();
    try {
      final res = await _client.get(_uri).timeout(ApiConstants.timeout);
      if (res.statusCode == 200) {
        final body = jsonDecode(utf8.decode(res.bodyBytes));
        final raw = body is Map ? body['prefs'] : null;
        if (raw is String && raw.isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            final incoming = decoded.cast<String, Object?>();
            if (_localKeys.isEmpty) {
              _prefs = incoming;
            } else {
              // A write is still outstanding: keep everything changed on this
              // device and only take remote keys nobody has touched here.
              for (final entry in incoming.entries) {
                if (!_localKeys.contains(entry.key)) {
                  _prefs[entry.key] = entry.value;
                }
              }
            }
          }
        }
        _loaded = true;
        _ok();
      } else {
        _fail('Preferences load failed (HTTP ${res.statusCode})');
      }
    } catch (e) {
      _fail('Preferences load failed: $e');
    }
    return _prefs;
  }

  void applyRealtimePrefs(Map<String, Object?> incoming) {
    for (final entry in incoming.entries) {
      if (!_localKeys.contains(entry.key)) _prefs[entry.key] = entry.value;
    }
    _loaded = true;
    _ok();
    notifyListeners();
  }

  Object? operator [](String key) => _prefs[key];

  String? string(String key) {
    final value = _prefs[key];
    return value is String ? value : null;
  }

  double? number(String key) {
    final value = _prefs[key];
    return value is num ? value.toDouble() : null;
  }

  bool? boolean(String key) {
    final value = _prefs[key];
    return value is bool ? value : null;
  }

  List<String> stringList(String key) {
    final value = _prefs[key];
    if (value is! List) return const <String>[];
    return [
      for (final item in value)
        if (item is String) item,
    ];
  }

  /// Merges [values] into the snapshot and persists the whole map.
  ///
  /// The snapshot is updated first so the UI never waits on (or loses) a
  /// choice because the write failed; the keys stay marked local until the
  /// database confirms them, so a later read cannot roll them back.
  Future<void> setAll(Map<String, Object?> values) async {
    if (values.isEmpty) return;
    _prefs.addAll(values);
    _localKeys.addAll(values.keys);
    _chain = _chain.then((_) => _flush());
    await _chain;
  }

  /// Drops every stored preference from memory (tests reset between cases).
  void resetMemory() {
    _prefs = <String, Object?>{};
    _loaded = false;
    _localKeys.clear();
    lastError = null;
  }

  Uri get _uri => Uri.parse('${ApiConstants.baseUrl}/api/v1/me/prefs');

  bool get _hasSession =>
      (TokenManager.getToken() ?? '').isNotEmpty ||
      (TokenManager.getRefreshToken() ?? '').isNotEmpty;

  Future<void> _flush() async {
    if (!_hasSession) return;
    // Snapshot the keys first: anything added while the request is in flight
    // stays marked local and is sent by the next flush.
    final sentKeys = Set<String>.of(_localKeys);
    final payload = jsonEncode({'prefs': _prefs});
    try {
      final res = await _client
          .put(
            _uri,
            headers: const {'Content-Type': 'application/json'},
            body: payload,
          )
          .timeout(ApiConstants.timeout);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        _fail('Unable to save display preferences right now. Please try again.');
      } else {
        _localKeys.removeAll(sentKeys);
        _ok();
      }
    } catch (_) {
      _fail('Unable to save display preferences right now. Please try again.');
    }
  }
}
