import 'dart:convert';

import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('kaarigar loads only their own profile and workshop orders', () async {
    final paths = <String>[];
    final client = MockClient((request) async {
      paths.add(request.url.path);
      if (request.url.path == '/api/v1/kaarigar/me') {
        return http.Response(
          jsonEncode({
            'id': 'K-1',
            'userId': '0b3482e6-f73a-4f4f-9f2b-28b26f0e2d79',
            'name': 'Maya',
            'phone': '9876543210',
            'isActive': true,
          }),
          200,
        );
      }
      if (request.url.path == '/api/v1/kaarigar/my-orders') {
        return http.Response(
          jsonEncode([
            {
              'id': 'WO-1',
              'orderNumber': 'WO-1001',
              'kaarigarId': 'K-1',
              'issuedAt': '2026-12-05T00:00:00Z',
            },
          ]),
          200,
        );
      }
      return http.Response('', 404);
    });
    final store = ErpStore(client: client);

    await Future.wait([
      store.fetchMyKaarigarProfile(),
      store.fetchMyWorkshopOrders(),
    ]);

    expect(
      paths,
      containsAll(['/api/v1/kaarigar/me', '/api/v1/kaarigar/my-orders']),
    );
    expect(paths, isNot(contains('/api/v1/owner/workshop/kaarigars')));
    expect(store.kaarigars.single.id, 'K-1');
    expect(store.workshopOrders.single.kaarigarId, 'K-1');

    store.dispose();
  });
}
