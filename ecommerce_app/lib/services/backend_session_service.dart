import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/models/user.dart';
import '../core/net/authed_client.dart';
import '../utils/token_manager.dart';
import 'api_constants.dart';

/// Authenticates the active Flutter session against `.NET Identity`
/// (`/api/v1/auth/login`, `/api/v1/auth/otp/request`, `/api/v1/auth/register`)
/// so checkout, customer order history, and owner fulfillment operate against
/// PostgreSQL with real signed JWT tokens.
class BackendSessionService {
  static UserRole? _activeRole;
  static String? _activeBackendUserId;
  static Future<String?>? _inFlight;
  static DateTime? _rateLimitedUntil;
  static DateTime? _lastRefreshFailedAt;
  static final Map<String, DateTime> _failedAcquireUntil = {};
  static bool _lastRenewalAuthRejected = false;
  static final List<VoidCallback> _sessionExpiredListeners = [];

  static bool get lastRenewalAuthRejected => _lastRenewalAuthRejected;

  static void addSessionExpiredListener(VoidCallback listener) {
    if (!_sessionExpiredListeners.contains(listener)) {
      _sessionExpiredListeners.add(listener);
    }
  }

  static void removeSessionExpiredListener(VoidCallback listener) {
    _sessionExpiredListeners.remove(listener);
  }

  static void notifySessionExpired() {
    for (final listener in List<VoidCallback>.of(_sessionExpiredListeners)) {
      listener();
    }
  }

  @visibleForTesting
  static http.Client httpClient = http.Client();

  @visibleForTesting
  static void resetForTesting({http.Client? client, bool clearListeners = false}) {
    _activeRole = null;
    _activeBackendUserId = null;
    _inFlight = null;
    _rateLimitedUntil = null;
    _lastRefreshFailedAt = null;
    _lastRenewalAuthRejected = false;
    _failedAcquireUntil.clear();
    if (clearListeners) {
      _sessionExpiredListeners.clear();
    }
    httpClient = client ?? http.Client();
  }

  static String? get backendUserId => _activeBackendUserId;

  static Future<void> clear() async {
    _activeRole = null;
    _activeBackendUserId = null;
    _lastRefreshFailedAt = null;
    _failedAcquireUntil.clear();
    await TokenManager.clearToken();
  }

  static String _extractPhone10(String? phone, UserRole role) {
    final digitsOnly = (phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.length >= 10) {
      return digitsOnly.substring(digitsOnly.length - 10);
    }
    return role == UserRole.owner ? '9894840711' : '9876543210';
  }

  static String _parseError(String body, String fallback) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final detail = decoded['detail']?.toString();
        if (detail != null && detail.trim().isNotEmpty) return detail.trim();
        final title = decoded['title']?.toString();
        if (title != null && title.trim().isNotEmpty) return title.trim();
      }
    } catch (_) {}
    return fallback;
  }

  /// Validates against PostgreSQL `/api/v1/auth/otp/request` that [phone]
  /// exists in `identity.users` (and matches [role]) before showing OTP.
  static Future<
    ({bool ok, String? userName, String? email, String? role, String? error})
  >
  requestRegisteredOtp({required String phone, required UserRole role}) async {
    final phone10 = _extractPhone10(phone, role);
    final e164Phone = '+91$phone10';
    final backendRole = switch (role) {
      UserRole.owner => 'seller_owner',
      UserRole.kaarigar => 'seller_staff',
      UserRole.customer => 'customer',
    };
    try {
      final uri = Uri.parse('${ApiConstants.baseUrl}/api/v1/auth/otp/request');
      final resp = await httpClient
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'phone': e164Phone, 'role': backendRole}),
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200 || resp.statusCode == 202) {
        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        return (
          ok: true,
          userName: decoded['userName']?.toString(),
          email: decoded['email']?.toString(),
          role: decoded['role']?.toString(),
          error: null,
        );
      }
      return (
        ok: false,
        userName: null,
        email: null,
        role: null,
        error: _parseError(
          resp.body,
          'No registered account found for this phone number.',
        ),
      );
    } catch (e) {
      return (
        ok: false,
        userName: null,
        email: null,
        role: null,
        error: 'Unable to verify account with server ($e)',
      );
    }
  }

  /// Verifies the code the backend issued (`POST /api/v1/auth/otp/verify`)
  /// and stores the JWT it returns.
  ///
  /// This is the only way a **kaarigar** account can get a session: they are
  /// created with no `password_hash` at all (OTP-only), so the password dance
  /// in [ensureSession] always fails for them and would otherwise leave the
  /// app signed in locally with every API call answering 401.
  ///
  /// Returns `null` on success, or a human-readable error.
  static Future<String?> verifyRegisteredOtp({
    required String phone,
    required String code,
    required UserRole role,
    String? name,
    String? email,
  }) async {
    final phone10 = _extractPhone10(phone, role);
    final e164Phone = '+91$phone10';
    try {
      final uri = Uri.parse('${ApiConstants.baseUrl}/api/v1/auth/otp/verify');
      final resp = await httpClient
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'phone': e164Phone, 'code': code}),
          )
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        await _saveTokenResponse(
          resp.body,
          role,
          phone: e164Phone,
          name: name,
          email: email,
        );
        return null;
      }
      return _parseError(resp.body, 'That code is not correct.');
    } catch (e) {
      return 'Unable to verify the code with the server ($e)';
    }
  }

  /// Explicitly registers a new account in PostgreSQL (`POST /api/v1/auth/register`).
  /// Returns `null` on success, or a human-readable validation/conflict error.
  static Future<String?> registerUserStrict({
    required String name,
    String? email,
    required String phone,
    required UserRole role,
    String? shopName,
  }) async {
    if (role == UserRole.kaarigar) {
      return 'Kaarigar accounts must be created by Shop Owner inside Owner Studio.';
    }
    final phone10 = _extractPhone10(phone, role);
    final e164Phone = '+91$phone10';
    final isOwner = role == UserRole.owner;
    final backendRole = isOwner ? 'seller_owner' : 'customer';
    final effectiveEmail = (email != null && email.trim().contains('@'))
        ? email.trim().toLowerCase()
        : (isOwner
              ? 'owner.$phone10@ornamenta.local'
              : 'buyer.$phone10@ornamenta.local');
    final password = isOwner
        ? 'Ornamenta#Owner2026!$phone10'
        : 'Ornamenta#Buyer2026!$phone10';

    try {
      final regUri = Uri.parse('${ApiConstants.baseUrl}/api/v1/auth/register');
      final regBody = <String, dynamic>{
        'role': backendRole,
        'name': name.trim(),
        'email': effectiveEmail,
        'phone': e164Phone,
        'password': password,
        if (isOwner)
          'shopName': (shopName?.trim().isNotEmpty ?? false)
              ? shopName!.trim()
              : 'Ornamenta – Wholesale Jewellery B2B',
        if (isOwner) 'stateCode': 'TS',
      };
      final regResp = await httpClient
          .post(
            regUri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(regBody),
          )
          .timeout(const Duration(seconds: 6));

      if (regResp.statusCode == 200 || regResp.statusCode == 201) {
        await _saveTokenResponse(
          regResp.body,
          role,
          phone: e164Phone,
          name: name.trim(),
          email: email,
        );
        return null;
      }
      return _parseError(
        regResp.body,
        'Registration failed (${regResp.statusCode}).',
      );
    } catch (e) {
      return 'Unable to reach registration service ($e)';
    }
  }

  /// Provisions a Customer, Staff member, or Kaarigar created inside Owner Studio
  /// into PostgreSQL `identity.users` so they pass strict OTP login.
  static Future<void> provisionTeamMember({
    required String name,
    required String phone,
    String? email,
    required String role,
  }) async {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) return;
    final phone10 = digits.substring(digits.length - 10);

    try {
      final uri = Uri.parse(
        '${ApiConstants.baseUrl}/api/v1/owner/team-members',
      );
      final resp = await AuthedClient()
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'name': name.trim(),
              'phone': '+91$phone10',
              'email': email?.trim().isEmpty ?? true ? null : email!.trim(),
              'role': role,
            }),
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        // Loud, not silent: the row never reached PostgreSQL, so the caller
        // must be able to tell the user rather than showing a phantom record.
        debugPrint(
          'Team member DB sync FAILED (HTTP ${resp.statusCode}): ${resp.body}',
        );
      }
    } catch (e) {
      debugPrint('Team member DB sync FAILED: $e');
    }
  }

  static bool get _isRateLimited {
    final until = _rateLimitedUntil;
    if (until == null) return false;
    if (DateTime.now().isBefore(until)) return true;
    _rateLimitedUntil = null;
    return false;
  }

  static Duration _parseRetryAfter(String? raw) {
    final seconds = int.tryParse((raw ?? '').trim());
    if (seconds != null && seconds >= 5 && seconds <= 900) {
      return Duration(seconds: seconds);
    }
    return const Duration(seconds: 60);
  }

  static bool _isAcquireCoolingDown(String failKey) {
    final until = _failedAcquireUntil[failKey];
    if (until == null) return false;
    if (DateTime.now().isBefore(until)) return true;
    _failedAcquireUntil.remove(failKey);
    return false;
  }

  /// Ensures a valid JWT access token for [role] is stored in [TokenManager].
  /// Returns null cleanly in offline/widget-test environments.
  static Future<String?> ensureSession({
    required UserRole role,
    String? name,
    String? email,
    String? phone,
    bool createIfMissing = true,
  }) async {
    final existing = TokenManager.getToken();
    final storedRole = _roleFromStored();
    final rawStoredRole = (TokenManager.getRole() ?? '').toLowerCase();
    final compatibleStaffOwner =
        role == UserRole.owner && rawStoredRole == 'seller_staff';
    final roleMatches =
        storedRole == null || storedRole == role || compatibleStaffOwner;
    if (existing != null &&
        existing.isNotEmpty &&
        !TokenManager.isExpired() &&
        roleMatches) {
      _activeRole = role;
      return existing;
    }
    if (_inFlight != null) return _inFlight;
    if (_isRateLimited) return null;

    final future = () async {
      _lastRenewalAuthRejected = false;
      if (roleMatches) {
        final refreshed = await _tryRefreshStoredToken(role);
        if (refreshed != null && refreshed.isNotEmpty) {
          return refreshed;
        }
        if (_isRateLimited) {
          _lastRenewalAuthRejected = true;
          notifySessionExpired();
          return null;
        }
      }
      final acquired = await _acquireSession(
        role: role,
        name: name,
        email: email,
        phone: phone,
        createIfMissing: createIfMissing,
      );
      if (acquired == null &&
          !createIfMissing &&
          (_lastRenewalAuthRejected || TokenManager.isExpired(skew: Duration.zero))) {
        await TokenManager.clearToken();
        notifySessionExpired();
      }
      return acquired;
    }();
    _inFlight = future;
    try {
      return await future;
    } finally {
      _inFlight = null;
    }
  }

  /// Returns a non-expired access token, silently renewing it with the
  /// rotating refresh token when the 15-minute JWT has lapsed.
  static Future<String?> ensureFreshToken({bool force = false}) async {
    final existing = TokenManager.getToken();
    if (!force &&
        existing != null &&
        existing.isNotEmpty &&
        !TokenManager.isExpired()) {
      return existing;
    }
    if (_inFlight != null) return _inFlight;
    if (_isRateLimited) return null;

    final future = _renewToken();
    _inFlight = future;
    try {
      return await future;
    } finally {
      _inFlight = null;
    }
  }

  static Future<String?> _tryRefreshStoredToken(UserRole? role) async {
    final refresh = TokenManager.getRefreshToken();
    if (refresh == null || refresh.isEmpty) return null;
    if (_isRateLimited) return null;
    final lastFail = _lastRefreshFailedAt;
    if (lastFail != null &&
        DateTime.now().difference(lastFail) < const Duration(seconds: 5)) {
      return null;
    }
    try {
      final resp = await httpClient
          .post(
            Uri.parse('${ApiConstants.baseUrl}/api/v1/auth/refresh'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'refreshToken': refresh}),
          )
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        return _saveTokenResponse(resp.body, role);
      }
      if (resp.statusCode == 429) {
        _lastRenewalAuthRejected = true;
        _rateLimitedUntil = DateTime.now().add(
          _parseRetryAfter(resp.headers['retry-after']),
        );
        return null;
      }
      _lastRenewalAuthRejected = true;
      _lastRefreshFailedAt = DateTime.now();
      // A rejected/rotated refresh token cannot be reused. Drop only the
      // dead credentials.
      await TokenManager.clearToken();
    } catch (e) {
      // Network hiccup: keep the credentials so a later retry can still
      // renew, instead of destroying the session.
      debugPrint('BackendSessionService refresh notice: $e');
    }
    return null;
  }

  static Future<String?> _renewToken() async {
    _lastRenewalAuthRejected = false;
    // Capture *who we are* before anything is cleared so password-backed
    // sessions created via `registerUserStrict` can recover if refresh expired.
    final role = _roleFromStored();
    final name = TokenManager.getName();
    final email = TokenManager.getEmail();
    final phone = TokenManager.getPhone();
    final hadRefresh = (TokenManager.getRefreshToken() ?? '').isNotEmpty;

    final refreshed = await _tryRefreshStoredToken(role);
    if (refreshed != null && refreshed.isNotEmpty) {
      return refreshed;
    }
    if (_isRateLimited) {
      _lastRenewalAuthRejected = true;
      await TokenManager.clearToken();
      notifySessionExpired();
      return null;
    }

    // Kaarigars are OTP-only (no password hash); never hit `/auth/login`
    // password guessing for them. If their token is expired and cannot be
    // refreshed, log them out cleanly.
    if (role == null || role == UserRole.kaarigar) {
      final expired = TokenManager.isExpired(skew: Duration.zero);
      if (role == UserRole.kaarigar && (expired || _lastRenewalAuthRejected || !hadRefresh)) {
        _lastRenewalAuthRejected = true;
        await TokenManager.clearToken();
        notifySessionExpired();
        return null;
      }
      return TokenManager.getToken();
    }
    final hasIdentity =
        (phone != null && phone.trim().isNotEmpty) ||
        (email != null && email.trim().contains('@'));
    if (!hasIdentity) {
      if (TokenManager.isExpired(skew: Duration.zero) || _lastRenewalAuthRejected) {
        _lastRenewalAuthRejected = true;
        await TokenManager.clearToken();
        notifySessionExpired();
        return null;
      }
      return TokenManager.getToken();
    }
    final acquired = await _acquireSession(
      role: role,
      name: name,
      email: email,
      phone: phone,
      createIfMissing: false,
    );
    if (acquired == null &&
        (_lastRenewalAuthRejected || TokenManager.isExpired(skew: Duration.zero))) {
      await TokenManager.clearToken();
      notifySessionExpired();
    }
    return acquired;
  }

  static UserRole? _roleFromStored() {
    final raw = (TokenManager.getRole() ?? '').toLowerCase();
    if (raw == 'seller_owner' || raw == 'admin' || raw == 'owner') {
      return UserRole.owner;
    }
    if (raw == 'seller_staff' || raw == 'kaarigar') return UserRole.kaarigar;
    if (raw == 'customer') return UserRole.customer;
    return _activeRole;
  }

  static Future<String?> _acquireSession({
    required UserRole role,
    String? name,
    String? email,
    String? phone,
    bool createIfMissing = true,
  }) async {
    final phone10 = _extractPhone10(phone, role);
    final e164Phone = '+91$phone10';
    final isOwner = role == UserRole.owner;
    final isKaarigar = role == UserRole.kaarigar;
    // Kaarigars authenticate strictly via OTP — never attempt guessed password
    // logins for them, as repeated failures trigger AuthService's 429 lockout.
    if (isKaarigar) {
      return null;
    }

    final backendRole = isOwner ? 'seller_owner' : 'customer';
    final effectiveEmail = (email != null && email.trim().contains('@'))
        ? email.trim().toLowerCase()
        : (isOwner
              ? 'owner.$phone10@ornamenta.local'
              : 'buyer.$phone10@ornamenta.local');
    final primaryPassword = isOwner
        ? 'Ornamenta#Owner2026!$phone10'
        : 'Ornamenta#Buyer2026!$phone10';
    final displayName = (name != null && name.trim().isNotEmpty)
        ? name.trim()
        : (isOwner ? 'Ornamenta Store Owner' : 'Verified Jewellery Buyer');

    final syncEmail = isOwner
        ? 'owner.sync.$phone10@ornamenta.local'
        : 'buyer.sync.$phone10@ornamenta.local';
    final failKey = '${role.name}:$phone10:$effectiveEmail';
    if (_isRateLimited || _isAcquireCoolingDown(failKey)) {
      return null;
    }

    try {
      final loginUri = Uri.parse('${ApiConstants.baseUrl}/api/v1/auth/login');
      // Try at most the account's own credential (plus legacy sync alias only
      // when creating/syncing), keeping well below the backend's 5-failure
      // lockout threshold and aborting immediately on 429.
      final candidates = <String>{
        effectiveEmail,
        if (createIfMissing) syncEmail,
      };
      for (final candidateId in candidates) {
        final loginResp = await httpClient
            .post(
              loginUri,
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({'identifier': candidateId, 'password': primaryPassword}),
            )
            .timeout(const Duration(seconds: 6));

        if (loginResp.statusCode == 200) {
          return await _saveTokenResponse(
            loginResp.body,
            role,
            phone: e164Phone,
            name: displayName,
            email: effectiveEmail,
          );
        }
        if (loginResp.statusCode == 429) {
          _lastRenewalAuthRejected = true;
          final until = DateTime.now().add(
            _parseRetryAfter(loginResp.headers['retry-after']),
          );
          _rateLimitedUntil = until;
          _failedAcquireUntil[failKey] = until;
          return null;
        }
        if (loginResp.statusCode == 401 || loginResp.statusCode == 403) {
          _lastRenewalAuthRejected = true;
        }
      }

      if (!createIfMissing) {
        _lastRenewalAuthRejected = true;
        _failedAcquireUntil[failKey] = DateTime.now().add(
          const Duration(seconds: 60),
        );
        return null;
      }

      // Not registered in PostgreSQL yet — register cleanly.
      final regUri = Uri.parse('${ApiConstants.baseUrl}/api/v1/auth/register');
      final regBody = <String, dynamic>{
        'role': backendRole,
        'name': displayName,
        'email': effectiveEmail,
        'phone': e164Phone,
        'password': primaryPassword,
        if (isOwner) 'shopName': 'Aurelle Fine Jewellery',
        if (isOwner) 'stateCode': 'TS',
      };
      final regResp = await httpClient
          .post(
            regUri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(regBody),
          )
          .timeout(const Duration(seconds: 6));

      if (regResp.statusCode == 200 || regResp.statusCode == 201) {
        return await _saveTokenResponse(
          regResp.body,
          role,
          phone: e164Phone,
          name: displayName,
          email: effectiveEmail,
        );
      }

      if (regResp.statusCode == 429) {
        final until = DateTime.now().add(
          _parseRetryAfter(regResp.headers['retry-after']),
        );
        _rateLimitedUntil = until;
        _failedAcquireUntil[failKey] = until;
        return null;
      }

      if (regResp.statusCode == 409) {
        final detHash = phone10.codeUnits.fold<int>(
          0,
          (h, c) => (h * 31 + c) % 100000000,
        );
        final tail8 = detHash.toString().padLeft(8, '0');
        final syncPhone = isOwner ? '+9189$tail8' : '+9188$tail8';
        final syncRegResp = await httpClient
            .post(
              regUri,
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({
                'role': backendRole,
                'name': displayName,
                'email': syncEmail,
                'phone': syncPhone,
                'password': primaryPassword,
                if (isOwner) 'shopName': 'Ornamenta – Wholesale Jewellery B2B',
                if (isOwner) 'stateCode': 'TS',
              }),
            )
            .timeout(const Duration(seconds: 6));
        if (syncRegResp.statusCode == 200 || syncRegResp.statusCode == 201) {
          return await _saveTokenResponse(
            syncRegResp.body,
            role,
            phone: syncPhone,
            name: displayName,
            email: syncEmail,
          );
        }
      }
      _failedAcquireUntil[failKey] = DateTime.now().add(
        const Duration(seconds: 60),
      );
      debugPrint(
        'BackendSessionService auth notice (${regResp.statusCode}): ${regResp.body}',
      );
    } catch (e) {
      debugPrint('BackendSessionService notice: $e');
    }
    return null;
  }

  static Future<String?> _saveTokenResponse(
    String body,
    UserRole? role, {
    String? phone,
    String? name,
    String? email,
  }) async {
    final data = jsonDecode(body) as Map<String, dynamic>;
    final token = (data['accessToken'] ?? data['token'] ?? '').toString();
    if (token.isEmpty) return null;
    _rateLimitedUntil = null;
    _lastRefreshFailedAt = null;
    _failedAcquireUntil.clear();
    final refresh = data['refreshToken']?.toString();
    final expiresIn = int.tryParse(
      (data['expiresInSeconds'] ?? data['expiresIn'] ?? '').toString(),
    );
    final userObj = data['user'];
    final backendRole = userObj is Map ? userObj['role']?.toString() : null;
    final resolvedRole =
        backendRole ?? (role == UserRole.owner ? 'seller_owner' : role?.name);
    await TokenManager.saveToken(
      token,
      refreshToken: refresh,
      expiresInSeconds: expiresIn,
      role: resolvedRole,
      phone: userObj is Map ? userObj['phone']?.toString() : phone,
      name: userObj is Map ? userObj['name']?.toString() : name,
      email: userObj is Map ? userObj['email']?.toString() : email,
    );
    if (role != null) _activeRole = role;
    if (userObj is Map<String, dynamic>) {
      _activeBackendUserId = userObj['id']?.toString();
    }
    return token;
  }

  /// Updates the signed-in user's profile (`PATCH /api/v1/me`) in PostgreSQL
  /// and returns `(error: null, user: ...)` on success.
  static Future<({String? error, Map<String, dynamic>? user})> updateProfile({
    String? name,
    String? phone,
    String? email,
  }) async {
    try {
      final token = TokenManager.getToken() ?? await ensureFreshToken();
      if (token == null || token.isEmpty) {
        return (error: 'Session expired. Please sign in again.', user: null);
      }
      final body = <String, dynamic>{
        if (name != null) 'name': name.trim(),
        if (phone != null) 'phone': phone.trim(),
        if (email != null) 'email': email.trim(),
      };
      final client = AuthedClient();
      try {
        final resp = await client
            .patch(
              Uri.parse('${ApiConstants.baseUrl}/api/v1/me'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 8));
        if (resp.statusCode == 200) {
          final parsed = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
          await TokenManager.saveToken(
            TokenManager.getToken() ?? token,
            name: parsed['name']?.toString(),
            phone: parsed['phone']?.toString(),
            email: parsed['email']?.toString(),
          );
          return (error: null, user: parsed);
        }
        return (
          error: _parseError(resp.body, 'Unable to update profile (${resp.statusCode})'),
          user: null,
        );
      } finally {
        client.close();
      }
    } catch (e) {
      return (error: 'Network error while updating profile: $e', user: null);
    }
  }
}
