import 'dart:async';

import 'package:http/http.dart' as http;

import '../services/app_issue_reporter.dart';
import '../../utils/token_manager.dart';
import '../../services/backend_session_service.dart';

/// An [http.Client] that attaches the current backend JWT and, when the
/// server answers `401`, renews the session once (refresh token first, then a
/// clean login) and replays the request.
///
/// This is what stops a long-lived owner tab from dying with 401s after the
/// 15-minute access token expires.
class AuthedClient extends http.BaseClient {
  final http.Client _inner;

  AuthedClient([http.Client? inner]) : _inner = inner ?? http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    try {
      var token = await BackendSessionService.ensureFreshToken();
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      var response = await _inner.send(request);

      if (response.statusCode == 401 &&
          request is http.Request &&
          ((token != null && token.isNotEmpty) ||
              (TokenManager.getRefreshToken()?.isNotEmpty ?? false))) {
        final refreshed = await BackendSessionService.ensureFreshToken(
          force: true,
        );
        if (refreshed != null && refreshed.isNotEmpty && refreshed != token) {
          final retry = http.Request(request.method, request.url)
            ..headers.addAll(request.headers)
            ..bodyBytes = request.bodyBytes
            ..followRedirects = request.followRedirects
            ..maxRedirects = request.maxRedirects
            ..persistentConnection = request.persistentConnection;
          retry.headers['Authorization'] = 'Bearer $refreshed';
          response = await _inner.send(retry);
        }
        if (response.statusCode == 401) {
          await TokenManager.clearToken();
          BackendSessionService.notifySessionExpired();
        }
      } else if (response.statusCode == 401) {
        await TokenManager.clearToken();
        BackendSessionService.notifySessionExpired();
      }

      final isOwnerRole = switch ((TokenManager.getRole() ?? '')
          .toLowerCase()) {
        'owner' || 'seller_owner' || 'seller_staff' || 'admin' => true,
        _ => false,
      };
      final isReportableClientFailure =
          response.statusCode >= 400 &&
          response.statusCode < 500 &&
          response.statusCode != 401 &&
          response.statusCode != 404 &&
          response.statusCode != 429 &&
          (response.statusCode != 403 || isOwnerRole);
      if (response.statusCode >= 500 || isReportableClientFailure) {
        unawaited(
          AppIssueReporter.report(
            category: 'api_error',
            screen: 'API',
            operation: isOwnerRole
                ? 'Owner HTTP ${request.method}'
                : 'Customer HTTP ${request.method}',
            statusCode: response.statusCode,
          ),
        );
      }
      return response;
    } catch (error) {
      unawaited(
        AppIssueReporter.report(
          category: 'api_error',
          screen: 'API',
          operation: 'Network request',
        ),
      );
      rethrow;
    }
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}
