import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/models/user.dart';
import '../../../services/backend_session_service.dart';
import '../../../utils/token_manager.dart';

/// Whether the stored session has been read back yet.
///
/// The router must not redirect while this is [restoring], otherwise a page
/// reload flings a signed-in owner to `/login` for a frame and back again.
enum AuthStatus { restoring, signedOut, signedIn }

/// Sign-in, registration and session handling for both roles.
///
/// This is deliberately transport-free: it validates what the user typed,
/// remembers who is signed in, and lets the router enforce the role's route
/// prefix. The OTP flow mirrors a real SMS backend (issue, then verify) so a
/// real gateway can be dropped in later without touching the UI.
class AuthProvider extends ChangeNotifier {
  AuthProvider({this.requireBackendUserCheck = false}) {
    BackendSessionService.addSessionExpiredListener(_handleBackendSessionExpired);
  }

  /// True in the live app so OTP login strictly validates that the user exists
  /// in PostgreSQL (`identity.users`) before issuing or verifying even mock OTP.
  final bool requireBackendUserCheck;

  static const String _kUser = 'auth_session_user';
  static const String _kPendingPhone = 'auth_pending_phone';

  /// Accepts any correctly-formed phone, so the demo never dead-ends behind a
  /// real SMS gateway that does not exist yet.
  static const String demoOtp = '123456';

  AuthStatus _status = AuthStatus.restoring;
  AppUser? _user;
  String? _pendingPhone;
  String? _pendingOtp;
  String? _pendingDisplayName;
  String? _pendingEmail;
  String? _sessionExpiredMessage;
  Timer? _expiryCheckTimer;
  bool _signingOut = false;

  Future<void> _pendingWrite = Future<void>.value();
  bool _disposed = false;

  // ------------------------------------------------------------------ state

  AuthStatus get status => _status;
  bool get isRestoring => _status == AuthStatus.restoring;
  bool get isSignedIn => _status == AuthStatus.signedIn;
  AppUser? get user => _user;
  UserRole? get role => _user?.role;
  String? get pendingPhone => _pendingPhone;
  String? get pendingOtp => _pendingOtp;
  String? get sessionExpiredMessage => _sessionExpiredMessage;

  void clearSessionExpiredMessage() {
    if (_sessionExpiredMessage == null) return;
    _sessionExpiredMessage = null;
    if (!_disposed) notifyListeners();
  }

  /// Where a signed-in user of the current role belongs.
  String get homePath => role?.homePath ?? '/login';

  @override
  void dispose() {
    _disposed = true;
    _expiryCheckTimer?.cancel();
    _expiryCheckTimer = null;
    BackendSessionService.removeSessionExpiredListener(
      _handleBackendSessionExpired,
    );
    super.dispose();
  }

  void _handleBackendSessionExpired() {
    if (_disposed || _signingOut || !requireBackendUserCheck || !isSignedIn) {
      return;
    }
    unawaited(
      signOut(reason: 'Your session expired. Please sign in again.'),
    );
  }

  void _scheduleExpiryCheck() {
    _expiryCheckTimer?.cancel();
    _expiryCheckTimer = null;
    if (_disposed || !requireBackendUserCheck || !isSignedIn) return;
    final expiresAt = TokenManager.getExpiresAt();
    final now = DateTime.now();
    Duration delay;
    if (expiresAt == null || !expiresAt.isAfter(now)) {
      delay = const Duration(seconds: 2);
    } else {
      final remaining = expiresAt.difference(now);
      delay = remaining < const Duration(seconds: 60)
          ? (remaining < const Duration(seconds: 2)
                ? const Duration(seconds: 2)
                : remaining + const Duration(seconds: 1))
          : const Duration(seconds: 60);
    }
    _expiryCheckTimer = Timer(delay, () {
      unawaited(_verifyActiveSessionOnTimer());
    });
  }

  Future<void> _verifyActiveSessionOnTimer() async {
    if (_disposed || !requireBackendUserCheck || !isSignedIn) return;
    if (!TokenManager.isExpired(skew: Duration.zero)) {
      _scheduleExpiryCheck();
      return;
    }
    final refreshed = await BackendSessionService.ensureFreshToken();
    if (_disposed || !isSignedIn) return;
    if ((refreshed == null || refreshed.isEmpty) &&
        (BackendSessionService.lastRenewalAuthRejected ||
            TokenManager.isExpired(skew: Duration.zero))) {
      await signOut(reason: 'Your session expired. Please sign in again.');
      return;
    }
    _scheduleExpiryCheck();
  }

  /// Completes once every queued write has reached disk, for tests.
  Future<void> flush() => _pendingWrite;

  // -------------------------------------------------------------- validation

  /// Normalises `+91 98765 43210` to `9876543210`.
  static String normalizePhone(String raw) => raw
      .replaceAll(RegExp(r'[^0-9]'), '')
      .replaceFirst(RegExp(r'^91(?=\d{10}$)'), '');

  // Validators take a nullable value so they can be handed straight to
  // `FormField.validator`, which passes null before anything is typed.
  static String? validatePhone(String? raw) {
    final digits = normalizePhone(raw ?? '');
    if (digits.isEmpty) return 'Enter your phone number';
    if (digits.length != 10) return 'Enter a valid 10-digit phone number';
    if (!RegExp(r'^[6-9]').hasMatch(digits)) {
      return 'Mobile numbers start with 6, 7, 8 or 9';
    }
    return null;
  }

  static String? validateName(String? raw) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) return 'Enter your name';
    if (value.length < 2) return 'Name looks too short';
    if (value.length > 60) return 'Name is too long';
    return null;
  }

  static String? validateShopName(String? raw) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) return 'Enter your shop name';
    if (value.length < 2) return 'Shop name looks too short';
    return null;
  }

  /// Email is optional, but it has to be right when supplied.
  static String? validateEmail(String? raw) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) return null;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  static String? validateOtp(String? raw) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) return 'Enter the 6-digit code';
    if (!RegExp(r'^\d{6}$').hasMatch(value)) return 'The code is 6 digits';
    return null;
  }

  // ----------------------------------------------------------------- sign in

  /// Starts the OTP flow. Returns an error message, or null on success.
  String? sendOtp(String phone) {
    final error = validatePhone(phone);
    if (error != null) return error;

    _pendingPhone = normalizePhone(phone);
    _pendingOtp = demoOtp;
    _pendingDisplayName = null;
    _pendingEmail = null;
    notifyListeners();
    return null;
  }

  /// Validates against PostgreSQL `/api/v1/auth/otp/request` that the phone
  /// is registered for [role] before enabling the OTP step or mock code.
  Future<String?> requestOtpFromBackend(
    String phone, {
    required UserRole role,
  }) async {
    final error = validatePhone(phone);
    if (error != null) return error;
    if (!requireBackendUserCheck) return sendOtp(phone);

    final normalized = normalizePhone(phone);
    final res = await BackendSessionService.requestRegisteredOtp(
      phone: normalized,
      role: role,
    );
    if (!res.ok) {
      _pendingPhone = null;
      _pendingOtp = null;
      _pendingDisplayName = null;
      _pendingEmail = null;
      notifyListeners();
      return res.error ?? 'No registered account found for this phone number.';
    }
    _pendingPhone = normalized;
    _pendingOtp = demoOtp;
    _pendingDisplayName = res.userName;
    _pendingEmail = res.email;
    notifyListeners();
    return null;
  }

  /// Verifies the code and signs the account in for [role].
  ///
  /// When [requireBackendUserCheck] is on the code is checked **server-side**
  /// against `/api/v1/auth/otp/verify`, which also mints the JWT. That matters
  /// most for kaarigars: they are stored with no password hash, so a purely
  /// local check would sign the app in while every API call still answered 401.
  Future<String?> verifyOtp(
    String phone,
    String otp, {
    UserRole role = UserRole.customer,
    String? kaarigarId,
    String? displayName,
  }) async {
    final phoneError = validatePhone(phone);
    if (phoneError != null) return phoneError;

    final otpError = validateOtp(otp);
    if (otpError != null) return otpError;

    final normalized = normalizePhone(phone);
    if (_pendingPhone != normalized) {
      return 'Request a new code for this number';
    }

    if (requireBackendUserCheck) {
      final error = await BackendSessionService.verifyRegisteredOtp(
        phone: normalized,
        code: otp.trim(),
        role: role,
        name: displayName ?? _pendingDisplayName,
        email: _pendingEmail,
      );
      if (error != null) return error;
    } else if (otp.trim() != _pendingOtp) {
      return 'That code is not correct';
    }

    final defaultName = switch (role) {
      UserRole.owner => _pendingDisplayName ?? 'Shop Owner',
      UserRole.kaarigar =>
        displayName ?? _pendingDisplayName ?? 'Master Kaarigar',
      UserRole.customer => _pendingDisplayName ?? 'Customer',
    };

    final user = AppUser(
      id: role == UserRole.kaarigar
          ? 'kar-$normalized'
          : 'u-$normalized',
      name: defaultName,
      email: _pendingEmail ?? '',
      phone: normalized,
      role: role,
      shopName: role == UserRole.owner
          ? 'Ornamenta – Wholesale Jewellery B2B'
          : null,
      kaarigarId: role == UserRole.kaarigar ? kaarigarId : null,
    );
    return _signIn(user);
  }

  /// Strict registration path that creates the user in PostgreSQL first when
  /// [requireBackendUserCheck] is enabled.
  Future<String?> registerStrict({
    required String name,
    String email = '',
    required String phone,
    required UserRole role,
    String? shopName,
    String address = '',
  }) async {
    final nameError = validateName(name);
    if (nameError != null) return nameError;

    final emailError = validateEmail(email);
    if (emailError != null) return emailError;

    final phoneError = validatePhone(phone);
    if (phoneError != null) return phoneError;

    if (role == UserRole.owner) {
      final shopError = validateShopName(shopName ?? '');
      if (shopError != null) return shopError;
    }

    if (requireBackendUserCheck) {
      final err = await BackendSessionService.registerUserStrict(
        name: name,
        email: email,
        phone: phone,
        role: role,
        shopName: shopName,
      );
      if (err != null) return err;
    }

    final normalized = normalizePhone(phone);
    final user = AppUser(
      id: 'u-$normalized',
      name: name.trim(),
      email: email.trim(),
      phone: normalized,
      role: role,
      shopName: role == UserRole.owner ? shopName?.trim() : null,
    );
    return _signIn(user);
  }

  /// Registers an account and signs it in immediately.
  String? register({
    required String name,
    String email = '',
    required String phone,
    required UserRole role,
    String? shopName,
    String address = '',
  }) {
    final nameError = validateName(name);
    if (nameError != null) return nameError;

    final emailError = validateEmail(email);
    if (emailError != null) return emailError;

    final phoneError = validatePhone(phone);
    if (phoneError != null) return phoneError;

    if (role == UserRole.owner) {
      final shopError = validateShopName(shopName ?? '');
      if (shopError != null) return shopError;
    }

    final normalized = normalizePhone(phone);
    final user = AppUser(
      id: 'u-$normalized',
      name: name.trim(),
      email: email.trim(),
      phone: normalized,
      role: role,
      shopName: role == UserRole.owner ? shopName?.trim() : null,
    );
    return _signIn(user);
  }

  /// Signs in without a password so the role switch can be demonstrated.
  String? signInAsDemo(
    UserRole role, {
    String? kaarigarId,
    String? kaarigarName,
  }) {
    final normalized = switch (role) {
      UserRole.owner => '9894840711',
      UserRole.kaarigar => '9876511223',
      UserRole.customer => '9876543210',
    };
    final name = switch (role) {
      UserRole.owner => 'Shop Owner',
      UserRole.kaarigar => kaarigarName ?? 'Mahesh Soni',
      UserRole.customer => 'Customer',
    };
    return _signIn(
      AppUser(
        id: role == UserRole.kaarigar
            ? 'kar-$normalized'
            : 'u-$normalized',
        name: name,
        email: '',
        phone: normalized,
        role: role,
        shopName: role == UserRole.owner
            ? 'Ornamenta – Wholesale Jewellery B2B'
            : null,
        kaarigarId: role == UserRole.kaarigar ? kaarigarId : null,
      ),
    );
  }

  /// Applies a signed-in session. Returns null so it can be handed back from
  /// the sign-in methods as their "error" result.
  String? _signIn(AppUser user) {
    _user = user;
    _pendingPhone = null;
    _pendingOtp = null;
    _pendingDisplayName = null;
    _pendingEmail = null;
    _sessionExpiredMessage = null;
    _status = AuthStatus.signedIn;
    _persist();
    _scheduleExpiryCheck();
    notifyListeners();
    unawaited(
      BackendSessionService.ensureSession(
        role: user.role,
        name: user.displayName,
        email: user.email,
        phone: user.phone,
        createIfMissing: !requireBackendUserCheck,
      ).then((token) {
        if (_disposed) return;
        if (token != null) {
          _scheduleExpiryCheck();
          notifyListeners();
        } else if (requireBackendUserCheck &&
            isSignedIn &&
            (BackendSessionService.lastRenewalAuthRejected ||
                TokenManager.isExpired(skew: Duration.zero))) {
          unawaited(
            signOut(reason: 'Your session expired. Please sign in again.'),
          );
        }
      }),
    );
    return null;
  }

  /// Updates the currently signed-in person's name/email in session state & cache.
  void updateUserDetails({required String name, String? email}) {
    final cur = _user;
    if (cur == null) return;
    _user = cur.copyWith(
      name: name.trim(),
      email: email != null ? email.trim() : cur.email,
    );
    _persist();
    notifyListeners();
  }

  void applyRealtimeProfile(Map<String, dynamic> profile) {
    final current = _user;
    if (current == null) return;
    _user = current.copyWith(
      name: profile['name'] is String ? profile['name'] as String : null,
      email: profile['email'] is String ? profile['email'] as String : null,
      phone: profile['phone'] is String ? profile['phone'] as String : null,
    );
    _persist();
    notifyListeners();
  }

  /// Updates the signed-in user's name, phone, and email via `PATCH /api/v1/me`.
  Future<String?> updateProfile({
    required String name,
    required String phone,
    required String email,
  }) async {
    final current = _user;
    if (current == null) return 'Please sign in first.';

    final nameError = validateName(name);
    if (nameError != null) return nameError;

    final digits = normalizePhone(phone);
    if (digits.isNotEmpty) {
      final phoneError = validatePhone(phone);
      if (phoneError != null) return phoneError;
    }

    final trimmedEmail = email.trim();
    if (trimmedEmail.isNotEmpty) {
      final emailError = validateEmail(trimmedEmail);
      if (emailError != null) return emailError;
    }

    var resolvedName = name.trim();
    var resolvedPhone = digits.isNotEmpty ? digits : current.phone;
    var resolvedEmail = trimmedEmail.toLowerCase();

    if (requireBackendUserCheck ||
        await BackendSessionService.ensureFreshToken() != null) {
      final result = await BackendSessionService.updateProfile(
        name: resolvedName,
        phone: resolvedPhone.isNotEmpty
            ? (resolvedPhone.startsWith('+') ? resolvedPhone : '+91$resolvedPhone')
            : null,
        email: trimmedEmail.isEmpty ? null : resolvedEmail,
      );
      if (result.error != null) {
        return result.error;
      }
      final updated = result.user;
      if (updated != null) {
        resolvedName = (updated['name']?.toString() ?? resolvedName).trim();
        resolvedPhone = normalizePhone(
          updated['phone']?.toString() ?? resolvedPhone,
        );
        resolvedEmail = (updated['email']?.toString() ?? resolvedEmail).trim();
      }
    }

    _user = current.copyWith(
      name: resolvedName,
      phone: resolvedPhone,
      email: resolvedEmail,
    );
    _persist();
    notifyListeners();
    return null;
  }

  /// Ends the session and returns to the sign-in screen.
  Future<void> signOut({String? reason}) async {
    if (_signingOut) return;
    if (_status == AuthStatus.signedOut && _user == null && reason == null) {
      return;
    }
    _signingOut = true;
    try {
      _expiryCheckTimer?.cancel();
      _expiryCheckTimer = null;
      _user = null;
      _pendingPhone = null;
      _pendingOtp = null;
      _pendingDisplayName = null;
      _pendingEmail = null;
      _sessionExpiredMessage = reason;
      _status = AuthStatus.signedOut;
      _forget();
      await BackendSessionService.clear();
      if (!_disposed) notifyListeners();
    } finally {
      _signingOut = false;
    }
  }

  // ------------------------------------------------------------ persistence

  /// Reads a stored session back, if there is one.
  Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kUser);
      if (raw != null && raw.isNotEmpty) {
        final json = jsonDecode(raw) as Map<String, Object?>;
        final restored = AppUser.fromJson(json);
        if (requireBackendUserCheck &&
            TokenManager.isExpired(skew: Duration.zero)) {
          final token = await BackendSessionService.ensureSession(
            role: restored.role,
            name: restored.displayName,
            email: restored.email,
            phone: restored.phone,
            createIfMissing: false,
          );
          if (token == null || token.isEmpty) {
            if (BackendSessionService.lastRenewalAuthRejected) {
              _user = null;
              _status = AuthStatus.signedOut;
              _sessionExpiredMessage =
                  'Your session expired. Please sign in again.';
              _forget();
              await BackendSessionService.clear();
            } else {
              // Transient network/timeout error: preserve persisted session so
              // auto-login survives brief offline or slow-startup hiccups.
              _user = restored;
              _status = AuthStatus.signedIn;
              _scheduleExpiryCheck();
            }
          } else {
            _user = restored;
            _status = AuthStatus.signedIn;
            _scheduleExpiryCheck();
          }
        } else {
          _user = restored;
          _status = AuthStatus.signedIn;
          _scheduleExpiryCheck();
          unawaited(
            BackendSessionService.ensureSession(
              role: restored.role,
              name: restored.displayName,
              email: restored.email,
              phone: restored.phone,
              createIfMissing: !requireBackendUserCheck,
            ).then((token) {
              if (_disposed) return;
              if (token != null) {
                _scheduleExpiryCheck();
                notifyListeners();
              } else if (requireBackendUserCheck &&
                  isSignedIn &&
                  (BackendSessionService.lastRenewalAuthRejected ||
                      TokenManager.isExpired(skew: Duration.zero))) {
                unawaited(
                  signOut(
                    reason: 'Your session expired. Please sign in again.',
                  ),
                );
              }
            }),
          );
        }
      } else {
        _status = AuthStatus.signedOut;
      }
      _pendingPhone = prefs.getString(_kPendingPhone);
    } catch (_) {
      _user = null;
      _status = AuthStatus.signedOut;
    }
    if (!_disposed) notifyListeners();
  }

  void _persist() {
    final snapshot = _user;
    final phone = _pendingPhone;
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        if (snapshot != null) {
          await prefs.setString(_kUser, jsonEncode(snapshot.toJson()));
        } else {
          await prefs.remove(_kUser);
        }
        if (phone != null) {
          await prefs.setString(_kPendingPhone, phone);
        } else {
          await prefs.remove(_kPendingPhone);
        }
      } catch (_) {}
    });
  }

  void _forget() {
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_kUser);
        await prefs.remove(_kPendingPhone);
      } catch (_) {}
    });
  }
}
