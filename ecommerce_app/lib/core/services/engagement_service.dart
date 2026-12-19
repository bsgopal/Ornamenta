import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../constants/api_constants.dart';
import '../models/notification.dart';
import '../net/authed_client.dart';
import '../product.dart';

class ProductRatingResult {
  const ProductRatingResult({
    required this.rating,
    required this.reviewCount,
    required this.version,
    this.histogram,
    this.review,
  });

  final double rating;
  final int reviewCount;
  final int version;
  final ProductRatingHistogram? histogram;
  final ProductReviewEntry? review;
}

class ProductReviewsSnapshot {
  const ProductReviewsSnapshot({
    required this.productId,
    required this.rating,
    required this.reviewCount,
    required this.histogram,
    required this.reviews,
  });

  final String productId;
  final double rating;
  final int reviewCount;
  final ProductRatingHistogram histogram;
  final List<ProductReviewEntry> reviews;

  factory ProductReviewsSnapshot.fromJson(Map<String, dynamic> json) {
    final pid = json['productId']?.toString() ?? '';
    final rawHistogram = json['histogram'];
    final histogram = rawHistogram is Map
        ? ProductRatingHistogram.fromJson(
            Map<String, Object?>.from(rawHistogram),
          )
        : const ProductRatingHistogram();
    final rawReviews = json['reviews'] as List? ?? const [];
    final reviews = rawReviews
        .whereType<Map>()
        .map(
          (entry) => ProductReviewEntry.fromJson(
            Map<String, Object?>.from(entry),
            fallbackProductId: pid,
          ),
        )
        .toList();
    return ProductReviewsSnapshot(
      productId: pid,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? reviews.length,
      histogram: histogram,
      reviews: reviews,
    );
  }
}

class EngagementService {
  EngagementService._();

  static final http.Client _client = AuthedClient();

  @visibleForTesting
  static Future<ProductRatingResult> Function({
    required String productId,
    required int rating,
    String? title,
    String? comment,
  })?
  submitProductRatingOverride;

  @visibleForTesting
  static Future<ProductReviewsSnapshot> Function(String productId)?
  fetchProductReviewsOverride;

  static Future<ProductReviewsSnapshot> fetchProductReviews(
    String productId,
  ) async {
    final override = fetchProductReviewsOverride;
    if (override != null) return override(productId);
    final response = await _client
        .get(
          Uri.parse(
            '${ApiConstants.baseUrl}/api/v1/engagement/products/$productId/reviews',
          ),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Reviews could not be loaded (HTTP ${response.statusCode}).',
      );
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return ProductReviewsSnapshot.fromJson(body);
  }

  static Future<ProductRatingResult> submitProductRating({
    required String productId,
    required int rating,
    String? title,
    String? comment,
  }) async {
    final override = submitProductRatingOverride;
    if (override != null) {
      return override(
        productId: productId,
        rating: rating,
        title: title,
        comment: comment,
      );
    }
    final payload = <String, dynamic>{
      'rating': rating,
      if (title != null) 'title': title,
      if (comment != null) 'comment': comment,
    };
    final response = await _client
        .post(
          Uri.parse(
            '${ApiConstants.baseUrl}/api/v1/engagement/products/$productId/rating',
          ),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Rating could not be saved (HTTP ${response.statusCode}).',
      );
    }

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final rawHistogram = body['histogram'];
    final rawReview = body['review'];
    return ProductRatingResult(
      rating: (body['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (body['reviewCount'] as num?)?.toInt() ?? 0,
      version: (body['version'] as num?)?.toInt() ?? 0,
      histogram: rawHistogram is Map
          ? ProductRatingHistogram.fromJson(
              Map<String, Object?>.from(rawHistogram),
            )
          : null,
      review: rawReview is Map
          ? ProductReviewEntry.fromJson(
              Map<String, Object?>.from(rawReview),
              fallbackProductId: productId,
            )
          : null,
    );
  }

  static Future<void> submitCustomerReport({
    required String message,
    required String screen,
    required int? rating,
  }) async {
    final response = await _client
        .post(
          Uri.parse(
            '${ApiConstants.baseUrl}/api/v1/engagement/problem-reports',
          ),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'category': 'customer_report',
            'screen': screen,
            'operation': 'Customer feedback',
            'message': message,
            'rating': rating,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Feedback could not be submitted (HTTP ${response.statusCode}).',
      );
    }
  }

  static Future<List<AppNotification>> loadOwnerNotifications() async {
    final response = await _client
        .get(
          Uri.parse('${ApiConstants.baseUrl}/api/v1/engagement/notifications'),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Notifications could not be loaded (HTTP ${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! List) {
      throw const FormatException('Unexpected notifications response.');
    }
    return decoded
        .whereType<Map>()
        .map(
          (item) => AppNotification.fromJson(Map<String, Object?>.from(item)),
        )
        .where((item) => item.id.isNotEmpty)
        .toList();
  }

  static Future<void> setOwnerNotificationRead(
    String id, {
    required bool isRead,
  }) async {
    final response = await _client
        .patch(
          Uri.parse(
            '${ApiConstants.baseUrl}/api/v1/engagement/notifications/$id',
          ),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'isRead': isRead}),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Notification state could not be saved (HTTP ${response.statusCode}).',
      );
    }
  }

  static Future<void> markAllOwnerNotificationsRead() async {
    final response = await _client
        .put(
          Uri.parse(
            '${ApiConstants.baseUrl}/api/v1/engagement/notifications/read',
          ),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Notification state could not be saved (HTTP ${response.statusCode}).',
      );
    }
  }

  static Future<void> clearOwnerNotifications() async {
    final response = await _client
        .delete(
          Uri.parse('${ApiConstants.baseUrl}/api/v1/engagement/notifications'),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Notifications could not be cleared (HTTP ${response.statusCode}).',
      );
    }
  }
}
