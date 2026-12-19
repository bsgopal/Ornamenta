import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../constants/api_constants.dart';
import '../services/backend_session_service.dart';
import '../utils/token_manager.dart';
import 'catalog_repository.dart';
import 'net/authed_client.dart';

/// [CatalogRepository] backed by Postgres through
/// `GET/PUT /api/v1/owner/cms`.
///
/// This replaces the browser-local `cms.v1` blob. Every owner-console record
/// (customers, loyalty ledger, kaarigars, kaarigar orders, staff, viewings,
/// orders, notifications, collections, coupons, hero slides, navigation and
/// metal rates) now lives in a single `platform.cms_state` row per tenant, so
/// a refresh — or a completely different device — reloads exactly what was
/// saved.
///
/// The only thing still kept in local storage is the auth session (auto
/// login), which is handled by `TokenManager` / `AuthProvider`.
class BackendCatalogRepository implements CatalogRepository {
  BackendCatalogRepository();

  static final http.Client _client = AuthedClient();

  Uri get _uri => Uri.parse('${ApiConstants.baseUrl}/api/v1/owner/cms');

  static bool get _canAccessOwnerCms {
    final role = (TokenManager.getRole() ?? '').trim().toLowerCase();
    return role == 'owner' ||
        role == 'seller_owner' ||
        role == 'admin' ||
        role == 'seller_staff';
  }

  @override
  Future<Map<String, Object?>?> read() async {
    // No session yet (cold start, signed out) or non-owner role → skip the
    // owner-only CMS endpoint so Customer/Kaarigar sessions never spam 403s.
    if (!_canAccessOwnerCms) return null;
    final token = await BackendSessionService.ensureFreshToken();
    if (token == null || token.isEmpty) return null;

    try {
      final res = await _client.get(_uri).timeout(ApiConstants.timeout);
      if (res.statusCode != 200) {
        debugPrint('CMS load failed: HTTP ${res.statusCode}');
        return null;
      }
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      if (body is! Map) return null;
      final payload = body['payload'];
      if (payload is! String || payload.isEmpty) return null;
      final decoded = jsonDecode(payload);
      if (decoded is Map) return decoded.cast<String, Object?>();
      return null;
    } catch (e) {
      debugPrint('CMS load failed: $e');
      return null;
    }
  }

  @override
  Future<void> write(Map<String, Object?> payload) async {
    if (!_canAccessOwnerCms) return;
    final token = await BackendSessionService.ensureFreshToken();
    if (token == null || token.isEmpty) {
      throw StateError('No backend session — CMS state was not saved.');
    }

    final res = await _client
        .put(
          _uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'payload': payload}),
        )
        .timeout(ApiConstants.timeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw http.ClientException(
        'CMS save failed (HTTP ${res.statusCode}).',
        _uri,
      );
    }
  }

  @override
  Future<void> clear() async => write(const <String, Object?>{});
}
