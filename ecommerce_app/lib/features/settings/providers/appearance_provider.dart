import 'package:flutter/material.dart';

import '../../../core/user_prefs_store.dart';

/// User-facing appearance preferences (theme mode, typography scale and the
/// premium serif headings). Stored per user in the database so a chosen look
/// follows the account to any device — local storage only keeps the
/// auto-login session.
class AppearanceProvider extends ChangeNotifier {
  static const String _kThemeMode = 'appearance_theme_mode';
  static const String _kFontScale = 'appearance_font_scale';
  static const String _kPremiumHeadings = 'appearance_premium_headings';

  /// Supported typography sizes; the multiplier is applied to the system text
  /// scale and then bounded so the dense B2B layouts never clip.
  static const List<FontScaleOption> fontScaleOptions = [
    FontScaleOption(label: 'Compact', value: 0.9),
    FontScaleOption(label: 'Default', value: 1.0),
    FontScaleOption(label: 'Comfortable', value: 1.15),
    FontScaleOption(label: 'Large', value: 1.3),
  ];

  ThemeMode _themeMode = ThemeMode.light;
  double _fontScale = 1.0;
  bool _premiumHeadings = true;
  bool _loaded = false;

  ThemeMode get themeMode => _themeMode;
  double get fontScale => _fontScale;
  bool get premiumHeadings => _premiumHeadings;
  bool get isLoaded => _loaded;

  /// The serif family used for display/headline roles, or null to keep the
  /// sans-only look.
  String? get headingFont => _premiumHeadings ? 'PlayfairDisplay' : null;

  /// Effective text scale handed to [MediaQuery]: system scale × user choice,
  /// clamped to the safe 1.0–1.4 band (§10.73).
  double effectiveTextScale(double systemScale) =>
      (systemScale * _fontScale).clamp(1.0, 1.4);

  Future<void> load() async {
    try {
      await UserPrefsStore.instance.load();
      _apply();
    } catch (_) {
      _themeMode = ThemeMode.light;
      _fontScale = 1.0;
      _premiumHeadings = true;
    }
    _loaded = true;
    notifyListeners();
  }

  /// Re-reads from the database once a session exists — a cold start has no
  /// token yet, so the first [load] can only see the session-local defaults.
  Future<void> reload() async {
    try {
      await UserPrefsStore.instance.reload();
      _apply();
    } catch (_) {
      // Keep whatever is already applied.
    }
    _loaded = true;
    notifyListeners();
  }

  void applyRealtimePreferences() {
    _apply();
    _loaded = true;
    notifyListeners();
  }

  void _apply() {
    final store = UserPrefsStore.instance;
    _themeMode = _decodeMode(store.string(_kThemeMode)) ?? ThemeMode.light;
    _fontScale = store.number(_kFontScale) ?? 1.0;
    _premiumHeadings = store.boolean(_kPremiumHeadings) ?? true;
  }

  static ThemeMode? _decodeMode(String? name) {
    switch (name) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
        return ThemeMode.system;
    }
    return null;
  }

  Future<void> _persist() {
    return UserPrefsStore.instance.setAll({
      _kThemeMode: _themeMode.name,
      _kFontScale: _fontScale,
      _kPremiumHeadings: _premiumHeadings,
    });
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    _persist();
    notifyListeners();
  }

  void setFontScale(double value) {
    if (_fontScale == value) return;
    _fontScale = value;
    _persist();
    notifyListeners();
  }

  void setPremiumHeadings(bool value) {
    if (_premiumHeadings == value) return;
    _premiumHeadings = value;
    _persist();
    notifyListeners();
  }

  void reset() {
    _themeMode = ThemeMode.light;
    _fontScale = 1.0;
    _premiumHeadings = true;
    _persist();
    notifyListeners();
  }
}

class FontScaleOption {
  final String label;
  final double value;
  const FontScaleOption({required this.label, required this.value});
}
