import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Persists the backend JWT *and* everything needed to renew it, so a long
/// owner session survives the 15-minute access-token lifetime instead of
/// silently turning every `/api/v1/owner/...` call into a 401.
class TokenManager {
  static const String _tokenKey = 'auth_token';
  static const String _refreshKey = 'auth_refresh_token';
  static const String _expiryKey = 'auth_token_expires_at';
  static const String _roleKey = 'auth_backend_role';
  static const String _phoneKey = 'auth_backend_phone';
  static const String _nameKey = 'auth_backend_name';
  static const String _emailKey = 'auth_backend_email';

  static String? _storedToken;
  static String? _refreshToken;
  static DateTime? _expiresAt;
  static String? _role;
  static String? _phone;
  static String? _name;
  static String? _email;

  static Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _storedToken = prefs.getString(_tokenKey);
    _refreshToken = prefs.getString(_refreshKey);
    final expiry = prefs.getString(_expiryKey);
    _expiresAt = expiry == null ? null : DateTime.tryParse(expiry);
    if (_expiresAt == null && _storedToken != null) {
      _expiresAt = extractJwtExpiry(_storedToken!);
    }
    _role = prefs.getString(_roleKey);
    _phone = prefs.getString(_phoneKey);
    _name = prefs.getString(_nameKey);
    _email = prefs.getString(_emailKey);
  }

  /// Extracts the `exp` UTC timestamp from a standard 3-part JWT if present.
  static DateTime? extractJwtExpiry(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final normalized = base64Url.normalize(parts[1]);
      final decoded = jsonDecode(utf8.decode(base64Url.decode(normalized)));
      if (decoded is Map && decoded['exp'] is num) {
        final expSeconds = (decoded['exp'] as num).toInt();
        if (expSeconds > 0) {
          return DateTime.fromMillisecondsSinceEpoch(
            expSeconds * 1000,
            isUtc: true,
          ).toLocal();
        }
      }
    } catch (_) {}
    return null;
  }

  static String? getToken() => _storedToken;
  static String? getRefreshToken() => _refreshToken;
  static DateTime? getExpiresAt() =>
      _expiresAt ?? (_storedToken == null ? null : extractJwtExpiry(_storedToken!));
  static String? getRole() => _role;
  static String? getPhone() => _phone;
  static String? getName() => _name;
  static String? getEmail() => _email;

  /// True when the access token is missing or within [skew] of expiry.
  static bool isExpired({Duration skew = const Duration(seconds: 60)}) {
    final token = _storedToken;
    if (token == null || token.isEmpty) return true;
    final expiry = getExpiresAt();
    // Tokens from builds before expiry tracking (without JWT `exp`) are
    // treated as stale so the session is re-issued once with a refresh token.
    if (expiry == null) return true;
    return DateTime.now().isAfter(expiry.subtract(skew));
  }

  /// Stores the access token plus the refresh/identity metadata used to renew.
  static Future<void> saveToken(
    String token, {
    String? refreshToken,
    int? expiresInSeconds,
    String? role,
    String? phone,
    String? name,
    String? email,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    _storedToken = token;

    if (refreshToken != null && refreshToken.isNotEmpty) {
      await prefs.setString(_refreshKey, refreshToken);
      _refreshToken = refreshToken;
    }
    final resolvedExpiry = (expiresInSeconds != null && expiresInSeconds > 0)
        ? DateTime.now().add(Duration(seconds: expiresInSeconds))
        : extractJwtExpiry(token);
    if (resolvedExpiry != null) {
      await prefs.setString(_expiryKey, resolvedExpiry.toIso8601String());
      _expiresAt = resolvedExpiry;
    }
    if (role != null && role.isNotEmpty) {
      await prefs.setString(_roleKey, role);
      _role = role;
    }
    if (phone != null && phone.isNotEmpty) {
      await prefs.setString(_phoneKey, phone);
      _phone = phone;
    }
    if (name != null && name.isNotEmpty) {
      await prefs.setString(_nameKey, name);
      _name = name;
    }
    if (email != null && email.isNotEmpty) {
      await prefs.setString(_emailKey, email);
      _email = email;
    }
  }

  /// Saves a rotated refresh token without touching the access token.
  static Future<void> saveRefreshToken(String refreshToken) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_refreshKey, refreshToken);
    _refreshToken = refreshToken;
  }

  static Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_refreshKey);
    await prefs.remove(_expiryKey);
    await prefs.remove(_roleKey);
    await prefs.remove(_phoneKey);
    await prefs.remove(_nameKey);
    await prefs.remove(_emailKey);
    _storedToken = null;
    _refreshToken = null;
    _expiresAt = null;
    _role = null;
    _phone = null;
    _name = null;
    _email = null;
  }

  static Future<bool> hasToken() async =>
      _storedToken != null && _storedToken!.isNotEmpty;
}
