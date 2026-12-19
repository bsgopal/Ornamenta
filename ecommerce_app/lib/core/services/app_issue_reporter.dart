import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../constants/api_constants.dart';
import '../../services/backend_session_service.dart';

class AppIssueReporter {
  AppIssueReporter._();

  static final http.Client _client = http.Client();
  static final Map<String, DateTime> _lastReportAt = {};

  static Future<void> report({
    required String category,
    required String screen,
    required String operation,
    int? statusCode,
  }) async {
    if (category != 'customer_report' &&
        statusCode != null &&
        statusCode >= 400 &&
        statusCode < 500) {
      return;
    }

    final throttleKey = '$category|$screen|$operation|$statusCode';
    final now = DateTime.now();
    if (category != 'customer_report') {
      final last = _lastReportAt[throttleKey];
      if (last != null && now.difference(last) < const Duration(minutes: 5)) {
        return;
      }
      _lastReportAt[throttleKey] = now;
    }

    try {
      final token = await BackendSessionService.ensureFreshToken();
      if (token == null || token.isEmpty) {
        debugPrint(
          'Issue alert was not sent because there is no active session.',
        );
        return;
      }

      final response = await _client
          .post(
            Uri.parse(
              '${ApiConstants.baseUrl}/api/v1/engagement/problem-reports',
            ),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'category': category,
              'screen': screen,
              'operation': operation,
              'statusCode': statusCode,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          'Issue alert could not be recorded (HTTP ${response.statusCode}).',
        );
      }
    } catch (error) {
      debugPrint('Issue alert could not be sent: $error');
    }
  }
}
