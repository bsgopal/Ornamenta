import 'dart:convert';

import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/net/authed_client.dart';
import 'package:ecommerce_app/core/router/app_router.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/services/backend_session_service.dart';
import 'package:ecommerce_app/utils/token_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TokenManager.initialize();
    BackendSessionService.resetForTesting();
  });

  tearDown(() {
    BackendSessionService.resetForTesting();
  });

  test('kaarigar session never spams /auth/login password guesses', () async {
    final loginPaths = <String>[];
    BackendSessionService.resetForTesting(
      client: MockClient((req) async {
        loginPaths.add(req.url.path);
        return http.Response('{"detail":"unauthorized"}', 401);
      }),
    );

    final token = await BackendSessionService.ensureSession(
      role: UserRole.kaarigar,
      name: 'Master Kaarigar',
      phone: '9876543210',
      createIfMissing: false,
    );

    expect(token, isNull);
    expect(loginPaths, isEmpty);
  });

  test('ensureSession uses /auth/refresh before falling back to /auth/login', () async {
    final calls = <String>[];
    await TokenManager.saveToken(
      'stale-jwt',
      refreshToken: 'valid-refresh',
      // Negative/expired expiry omitted so isExpired() is true.
      role: 'seller_staff',
      phone: '+919876543210',
      name: 'Master Kaarigar',
    );
    BackendSessionService.resetForTesting(
      client: MockClient((req) async {
        calls.add(req.url.path);
        if (req.url.path.endsWith('/auth/refresh')) {
          return http.Response(
            jsonEncode({
              'accessToken': 'fresh-kaarigar-jwt',
              'refreshToken': 'rotated-refresh',
              'expiresInSeconds': 900,
              'user': {
                'id': 'user-1',
                'role': 'seller_staff',
                'name': 'Master Kaarigar',
                'phone': '+919876543210',
              },
            }),
            200,
          );
        }
        return http.Response('{"detail":"unexpected"}', 500);
      }),
    );

    final token = await BackendSessionService.ensureSession(
      role: UserRole.kaarigar,
      name: 'Master Kaarigar',
      phone: '9876543210',
      createIfMissing: false,
    );

    expect(token, equals('fresh-kaarigar-jwt'));
    expect(calls, equals(['/api/v1/auth/refresh']));
  });

  test('429 on /auth/login aborts immediately and honors cooldown', () async {
    var loginCount = 0;
    BackendSessionService.resetForTesting(
      client: MockClient((req) async {
        if (req.url.path.endsWith('/auth/login')) {
          loginCount += 1;
          return http.Response(
            '{"detail":"Too many failed attempts."}',
            429,
            headers: {'retry-after': '60'},
          );
        }
        return http.Response('{}', 404);
      }),
    );

    final first = await BackendSessionService.ensureSession(
      role: UserRole.owner,
      name: 'Shop Owner',
      email: 'owner@example.com',
      phone: '9894840711',
      createIfMissing: false,
    );
    final second = await BackendSessionService.ensureSession(
      role: UserRole.owner,
      name: 'Shop Owner',
      email: 'owner@example.com',
      phone: '9894840711',
      createIfMissing: false,
    );

    expect(first, isNull);
    expect(second, isNull);
    expect(loginCount, equals(1));
  });

  test('AuthedClient does not re-trigger /auth/login after cooldown on 401', () async {
    var loginCount = 0;
    await TokenManager.saveToken(
      'expired-jwt',
      role: 'seller_owner',
      phone: '+919894840711',
      email: 'owner@example.com',
    );
    BackendSessionService.resetForTesting(
      client: MockClient((req) async {
        if (req.url.path.endsWith('/auth/login')) {
          loginCount += 1;
          return http.Response('{"detail":"Invalid credentials"}', 401);
        }
        return http.Response('{}', 401);
      }),
    );

    final client = AuthedClient(
      MockClient((req) async => http.Response('{"detail":"unauthorized"}', 401)),
    );
    try {
      await Future.wait([
        client.get(Uri.parse('http://localhost:5080/api/v1/owner/company/settings')),
        client.get(Uri.parse('http://localhost:5080/api/v1/owner/workshop/orders')),
        client.get(Uri.parse('http://localhost:5080/api/v1/owner/workshop/kaarigars')),
        client.get(Uri.parse('http://localhost:5080/api/v1/owner/stock')),
      ]);
    } finally {
      client.close();
    }

    expect(loginCount, lessThanOrEqualTo(1));
  });

  test('TokenManager extracts JWT exp claim and detects expired tokens', () async {
    String jwtWithExp(int expSeconds) {
      final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}')).replaceAll('=', '');
      final payload = base64Url.encode(utf8.encode('{"sub":"u1","exp":$expSeconds}')).replaceAll('=', '');
      return '$header.$payload.sig';
    }

    final pastExp = (DateTime.now().subtract(const Duration(minutes: 5)).millisecondsSinceEpoch ~/ 1000);
    await TokenManager.saveToken(jwtWithExp(pastExp));
    expect(TokenManager.isExpired(skew: Duration.zero), isTrue);

    final futureExp = (DateTime.now().add(const Duration(minutes: 10)).millisecondsSinceEpoch ~/ 1000);
    await TokenManager.saveToken(jwtWithExp(futureExp));
    expect(TokenManager.isExpired(skew: Duration.zero), isFalse);
  });

  test('AuthedClient 401 expiry logs out customer, owner, and kaarigar and redirects protected routes to /login', () async {
    for (final role in UserRole.values) {
      SharedPreferences.setMockInitialValues({});
      await TokenManager.initialize();
      BackendSessionService.resetForTesting(
        clearListeners: true,
        client: MockClient((req) async => http.Response('{"detail":"expired"}', 401)),
      );

      final futureExp = (DateTime.now().add(const Duration(minutes: 10)).millisecondsSinceEpoch ~/ 1000);
      final header = base64Url.encode(utf8.encode('{"alg":"HS256"}')).replaceAll('=', '');
      final payload = base64Url.encode(utf8.encode('{"exp":$futureExp}')).replaceAll('=', '');
      await TokenManager.saveToken(
        '$header.$payload.sig',
        refreshToken: 'revoked-refresh',
        expiresInSeconds: 600,
        role: switch (role) {
          UserRole.owner => 'seller_owner',
          UserRole.kaarigar => 'seller_staff',
          UserRole.customer => 'customer',
        },
        phone: '+919876543210',
      );

      final auth = AuthProvider(requireBackendUserCheck: true);
      addTearDown(auth.dispose);
      auth.signInAsDemo(role);
      expect(auth.isSignedIn, isTrue);

      final client = AuthedClient(
        MockClient((req) async => http.Response('{"detail":"expired"}', 401)),
      );
      try {
        await client.get(Uri.parse('http://localhost:5080/api/v1/me'));
      } finally {
        client.close();
      }
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(auth.isSignedIn, isFalse);
      expect(auth.sessionExpiredMessage, isNotNull);
      expect(guardLocation(auth, role.homePath), equals('/login'));
      expect(guardLocation(auth, '/orders'), equals('/login'));
      expect(guardLocation(auth, '/profile'), equals('/login'));
      expect(guardLocation(auth, '/checkout'), equals('/login'));
      expect(guardLocation(auth, '/owner/masters'), equals('/login'));
      expect(guardLocation(auth, '/kaarigar/workbench'), equals('/login'));
    }
  });

  test('AuthProvider.restore auto-logs out when token is expired and cannot be refreshed', () async {
    SharedPreferences.setMockInitialValues({
      'auth_session_user': jsonEncode({
        'id': 'kar-9876543210',
        'name': 'Master Kaarigar',
        'email': '',
        'phone': '9876543210',
        'role': 'kaarigar',
      }),
      'auth_token': 'expired-jwt',
      'auth_refresh_token': 'revoked-refresh',
      'auth_token_expires_at': DateTime.now().subtract(const Duration(minutes: 5)).toIso8601String(),
      'auth_backend_role': 'seller_staff',
      'auth_backend_phone': '+919876543210',
    });
    await TokenManager.initialize();
    BackendSessionService.resetForTesting(
      clearListeners: true,
      client: MockClient((req) async => http.Response('{"detail":"invalid_refresh"}', 401)),
    );

    final auth = AuthProvider(requireBackendUserCheck: true);
    addTearDown(auth.dispose);
    await auth.restore();

    expect(auth.status, equals(AuthStatus.signedOut));
    expect(auth.isSignedIn, isFalse);
    expect(auth.sessionExpiredMessage, isNotNull);
    expect(guardLocation(auth, '/kaarigar/workbench'), equals('/login'));
  });
}
