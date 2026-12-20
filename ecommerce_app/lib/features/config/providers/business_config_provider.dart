import 'package:flutter/material.dart';

import '../../../core/business_config.dart';
import '../../../core/services/screenshot_protection_service.dart';
import '../../../core/user_prefs_store.dart';

class BusinessConfigProvider extends ChangeNotifier {
  final ScreenshotProtectionService _screenshotService =
      ScreenshotProtectionService();

  static const String _kBusinessType = 'business_type';
  static const String _kPrimary = 'brand_primary';
  static const String _kSecondary = 'brand_secondary';
  static const String _kAccent = 'brand_accent';
  static const String _kJewelleryPaletteVersion = 'jewellery_palette_version';

  BusinessConfig _config = BusinessConfig.getConfig(BusinessType.jewellery);
  bool _loaded = false;

  BusinessConfig get config => _config;
  bool get isLoaded => _loaded;

  Future<void> load() async {
    try {
      await UserPrefsStore.instance.load();
      final store = UserPrefsStore.instance;
      final typeName = store.string(_kBusinessType);
      final type = _decodeType(typeName) ?? _config.type;
      final base = BusinessConfig.getConfig(type);
      final savedPrimary = store.number(_kPrimary)?.round();
      final savedSecondary = store.number(_kSecondary)?.round();
      final savedAccent = store.number(_kAccent)?.round();
      final migrateJewelleryPalette =
          type == BusinessType.jewellery &&
          (store.number(_kJewelleryPaletteVersion) ?? 0) < 3;

      _config = base.copyWith(
        primaryColor: migrateJewelleryPalette
            ? base.primaryColor
            : _decodeColor(savedPrimary) ?? base.primaryColor,
        secondaryColor: migrateJewelleryPalette
            ? base.secondaryColor
            : _decodeColor(savedSecondary) ?? base.secondaryColor,
        accentColor: migrateJewelleryPalette
            ? base.accentColor
            : _decodeColor(savedAccent) ?? base.accentColor,
      );
      if (migrateJewelleryPalette) {
        await UserPrefsStore.instance.setAll({
          _kJewelleryPaletteVersion: 3,
          _kPrimary: base.primaryColor.toARGB32(),
          _kSecondary: base.secondaryColor.toARGB32(),
          _kAccent: base.accentColor.toARGB32(),
        });
      }
    } catch (_) {
      _config = BusinessConfig.getConfig(BusinessType.jewellery);
    }
    _screenshotService.syncWithRule(_config.rules.allowScreenshots);
    _loaded = true;
    notifyListeners();
  }

  /// Re-reads from the database once a session exists (a cold start has no
  /// token yet, so the first [load] can only see session-local defaults).
  Future<void> reload() async {
    await load();
  }

  void applyRealtimePreferences() {
    final store = UserPrefsStore.instance;
    final type = _decodeType(store.string(_kBusinessType)) ?? _config.type;
    final base = BusinessConfig.getConfig(type);
    _config = base.copyWith(
      primaryColor:
          _decodeColor(store.number(_kPrimary)?.round()) ?? base.primaryColor,
      secondaryColor:
          _decodeColor(store.number(_kSecondary)?.round()) ??
          base.secondaryColor,
      accentColor:
          _decodeColor(store.number(_kAccent)?.round()) ?? base.accentColor,
    );
    _screenshotService.syncWithRule(_config.rules.allowScreenshots);
    _loaded = true;
    notifyListeners();
  }

  Future<void> _pendingWrite = Future<void>.value();

  /// Completes once every queued write has been flushed to the database.
  Future<void> flush() => _pendingWrite;

  /// Writes are queued so that rapid changes (e.g. dragging the colour picker)
  /// cannot interleave and persist a mix of old and new values.
  Future<void> _persist() {
    final snapshot = _config;
    _pendingWrite = _pendingWrite.then((_) {
      return UserPrefsStore.instance.setAll({
        _kBusinessType: snapshot.type.name,
        _kPrimary: snapshot.primaryColor.toARGB32(),
        _kSecondary: snapshot.secondaryColor.toARGB32(),
        _kAccent: snapshot.accentColor.toARGB32(),
      });
    });
    return _pendingWrite;
  }

  static BusinessType? _decodeType(String? name) {
    if (name == null) return null;
    for (final type in BusinessType.values) {
      if (type.name == name) return type;
    }
    return null;
  }

  static Color? _decodeColor(int? value) {
    if (value == null) return null;
    return Color(value);
  }

  void setBusinessType(BusinessType type) {
    _config = BusinessConfig.getConfig(type);
    _screenshotService.syncWithRule(_config.rules.allowScreenshots);
    _persist();
    notifyListeners();
  }

  void updateColors({
    Color? primaryColor,
    Color? secondaryColor,
    Color? accentColor,
  }) {
    _config = _config.copyWith(
      primaryColor: primaryColor,
      secondaryColor: secondaryColor,
      accentColor: accentColor,
    );
    _persist();
    notifyListeners();
  }

  void applyPalette(ColorPaletteOption palette) {
    updateColors(
      primaryColor: palette.primary,
      secondaryColor: palette.secondary,
      accentColor: palette.accent,
    );
  }

  void resetColors() {
    final base = _config.defaults;
    updateColors(
      primaryColor: base.primaryColor,
      secondaryColor: base.secondaryColor,
      accentColor: base.accentColor,
    );
  }

  void updateRules(BusinessRules rules) {
    _config = _config.copyWith(rules: rules);
    _screenshotService.syncWithRule(rules.allowScreenshots);
    _persist();
    notifyListeners();
  }

  void updateSingleRule(String ruleName, bool value) {
    final currentRules = _config.rules;
    BusinessRules newRules;

    switch (ruleName) {
      case 'allowScreenshots':
        newRules = currentRules.copyWith(allowScreenshots: value);
        break;
      case 'allowDownload':
        newRules = currentRules.copyWith(allowDownload: value);
        break;
      case 'allowShare':
        newRules = currentRules.copyWith(allowShare: value);
        break;
      case 'showWatermark':
        newRules = currentRules.copyWith(showWatermark: value);
        break;
      case 'showPrices':
        newRules = currentRules.copyWith(showPrices: value);
        break;
      case 'showContactInfo':
        newRules = currentRules.copyWith(showContactInfo: value);
        break;
      case 'allowPriceSharing':
        newRules = currentRules.copyWith(allowPriceSharing: value);
        break;
      case 'showMOQ':
        newRules = currentRules.copyWith(showMOQ: value);
        break;
      case 'coupons':
        newRules = currentRules.copyWith(coupons: value);
        break;
      case 'virtualTryOn':
        newRules = currentRules.copyWith(virtualTryOn: value);
        break;
      case 'showMetalRates':
        newRules = currentRules.copyWith(showMetalRates: value);
        break;
      default:
        return;
    }

    _config = _config.copyWith(rules: newRules);

    if (ruleName == 'allowScreenshots') {
      _screenshotService.syncWithRule(value);
    }

    _persist();
    notifyListeners();
  }
}
