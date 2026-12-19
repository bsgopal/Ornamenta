import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ecommerce_app/core/models/notification.dart';
import 'package:ecommerce_app/core/product.dart';
import 'package:ecommerce_app/core/services/realtime_service.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/utils/token_manager.dart';

Product _makeProduct(String id, {String category = 'Rings', bool inStock = true}) {
  return Product(
    id: id,
    name: 'Piece $id',
    brand: 'Ornamenta',
    category: category,
    sku: 'SKU-$id',
    price: 50000,
    mrp: 55000,
    rating: 4.5,
    reviewCount: 12,
    images: ['https://example.com/$id.jpg'],
    icon: Icons.diamond_outlined,
    inStock: inStock,
    stock: inStock ? 5 : 0,
    createdAt: DateTime(2026, 12, 1),
  );
}

String _makeJwt({required String role, required String sub}) {
  String encode(Map<String, dynamic> map) =>
      base64Url.encode(utf8.encode(jsonEncode(map))).replaceAll('=', '');
  return '${encode({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${encode({'role': role, 'sub': sub, 'exp': 4102444800})}.sig';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CommerceStore memoization & batching', () {
    test('caches computed lists between notifications and invalidates on change', () {
      final store = CommerceStore(
        realtime: RealtimeService.instance,
        seedDemoData: true,
      );
      store.seedProducts([
        _makeProduct('p1', category: 'Rings'),
        _makeProduct('p2', category: 'Necklaces', inStock: false),
      ]);

      final shop1 = store.shopProducts;
      final shop2 = store.shopProducts;
      expect(identical(shop1, shop2), isTrue);
      expect(shop1.map((p) => p.id).toList(), ['p1']);

      final all1 = store.allProducts;
      final all2 = store.allProducts;
      expect(identical(all1, all2), isTrue);
      expect(all1.length, 2);

      store.toggleWishlist('p1');
      final wish1 = store.wishlistProducts;
      final wish2 = store.wishlistProducts;
      expect(identical(wish1, wish2), isTrue);
      expect(wish1.map((p) => p.id).toList(), ['p1']);

      store.seedProducts([
        _makeProduct('p1', category: 'Rings'),
        _makeProduct('p3', category: 'Necklaces'),
      ]);
      final shop3 = store.shopProducts;
      expect(identical(shop1, shop3), isFalse);
      expect(shop3.length, 2);
    });

    test('hasNotificationId and pushNotificationOnce deduplicate cleanly', () {
      final store = CommerceStore(
        realtime: RealtimeService.instance,
        seedDemoData: true,
      );
      final n = AppNotification(
        id: 'overdue-wo-1',
        type: NotificationType.orderStatus,
        title: 'Overdue',
        body: 'Due date passed',
        audienceId: 'owner',
        route: '/owner/workshop',
        createdAt: DateTime(2026, 12, 9),
      );
      expect(store.pushNotificationOnce(n, persist: false), isTrue);
      expect(store.hasNotificationId('overdue-wo-1'), isTrue);
      expect(store.pushNotificationOnce(n, persist: false), isFalse);
    });
  });

  group('ErpStore loadAllOwnerData notification coalescing', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await TokenManager.clearToken();
    });

    tearDown(() async {
      await TokenManager.clearToken();
    });

    test('loadAllOwnerData emits only 2 notifications (start + finish) across 16 fetches', () async {
      await TokenManager.saveToken(
        _makeJwt(role: 'Admin', sub: 'owner-1'),
        expiresInSeconds: 3600,
        role: 'Admin',
      );
      final mockClient = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/company/settings')) {
          return http.Response(jsonEncode({'companyName': 'Test'}), 200);
        }
        if (path.endsWith('/settings/sku-batch')) {
          return http.Response(jsonEncode({'skuPrefix': 'ORN'}), 200);
        }
        return http.Response('[]', 200);
      });
      final erp = ErpStore(client: mockClient);
      var notifyCount = 0;
      erp.addListener(() => notifyCount++);

      await erp.loadAllOwnerData();

      expect(erp.isLoading, isFalse);
      expect(notifyCount, 2);
    });
  });
}
