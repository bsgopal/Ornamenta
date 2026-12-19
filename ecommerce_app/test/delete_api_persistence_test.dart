import 'dart:convert';

import 'package:ecommerce_app/core/catalog_repository.dart';
import 'package:ecommerce_app/core/models/cms.dart';
import 'package:ecommerce_app/core/models/masters.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/services/backend_session_service.dart';
import 'package:ecommerce_app/utils/token_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubCatalogRepository implements CatalogRepository {
  bool shouldFailWrite = false;
  int writeCount = 0;
  Map<String, Object?>? saved;

  @override
  Future<void> clear() async => saved = {};

  @override
  Future<Map<String, Object?>?> read() async => saved;

  @override
  Future<void> write(Map<String, Object?> payload) async {
    writeCount += 1;
    if (shouldFailWrite) {
      throw StateError('Simulated CMS save failure');
    }
    saved = Map<String, Object?>.from(payload);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TokenManager.initialize();
    await TokenManager.saveToken(
      'valid-owner-token',
      refreshToken: 'valid-refresh',
      expiresInSeconds: 3600,
      role: 'seller_owner',
      phone: '+919999999999',
      name: 'Owner',
    );
    BackendSessionService.resetForTesting();
  });

  tearDown(() async {
    BackendSessionService.resetForTesting();
    await TokenManager.clearToken();
  });

  test('master delete sends HTTP DELETE even for non-UUID IDs and rolls back on failure', () async {
    final calls = <String>[];
    var failNextDelete = false;
    final mock = MockClient((req) async {
      calls.add('${req.method} ${req.url.path}');
      if (req.method == 'DELETE' && failNextDelete) {
        return http.Response('{"detail":"Cannot delete master in use"}', 409);
      }
      if (req.method == 'DELETE') {
        return http.Response('', 204);
      }
      if (req.url.path.endsWith('/api/v1/masters')) {
        return http.Response(
          jsonEncode({
            'purities': [
              {
                'id': 'pur-22k',
                'metalId': 'met-gold',
                'name': '22K Gold',
                'karat': '22K',
                'fineness': 916,
                'hallmarkStandard': 'BIS 916',
              },
            ],
            'metals': [],
            'shades': [],
            'locations': [],
            'stones': [],
            'sizes': [],
            'brands': [],
            'categories': [],
            'items': [],
            'designs': [],
            'hsnCodes': [],
          }),
          200,
        );
      }
      return http.Response('[]', 200);
    });

    await http.runWithClient(() async {
      final store = CommerceStore(seedDemoData: false);
      await store.savePurity(
        const PurityMasterEntry(
          id: 'pur-22k',
          metalId: 'met-gold',
          name: '22K Gold',
          karat: '22K',
          fineness: 916,
          hallmarkStandard: 'BIS 916',
        ),
      );
      calls.clear();

      failNextDelete = true;
      final failedOk = await store.deletePurity('pur-22k');
      expect(failedOk, isFalse);
      expect(calls, contains('DELETE /api/v1/owner/masters/purity/pur-22k'));
      expect(store.lastMasterSyncError, contains('Cannot delete master in use'));
      expect(store.purities.any((p) => p.id == 'pur-22k'), isTrue);

      calls.clear();
      failNextDelete = false;
      final ok = await store.deletePurity('pur-22k');
      expect(ok, isTrue);
      expect(calls, contains('DELETE /api/v1/owner/masters/purity/pur-22k'));
    }, () => mock);
  });

  test('removeCollection calls backend DELETE + persists CMS and rolls back on failure', () async {
    const colUuid = '11111111-1111-4111-8111-111111111111';
    final calls = <String>[];
    final repo = _StubCatalogRepository();
    final mock = MockClient((req) async {
      calls.add('${req.method} ${req.url.path}');
      if (req.method == 'DELETE') {
        return http.Response('', 204);
      }
      return http.Response('[]', 200);
    });

    await http.runWithClient(() async {
      final store = CommerceStore(seedDemoData: false, repository: repo);
      store.upsertCollection(
        const ShopCollection(
          id: colUuid,
          name: 'Bridal Edit',
          route: '/collection/bridal-edit',
        ),
      );
      await store.flushPersist();
      calls.clear();

      repo.shouldFailWrite = true;
      final failedOk = await store.removeCollection(colUuid);
      expect(failedOk, isFalse);
      expect(store.collections.any((c) => c.id == colUuid), isTrue);
      expect(calls, contains('DELETE /api/v1/owner/collections/$colUuid'));

      repo.shouldFailWrite = false;
      calls.clear();
      final ok = await store.removeCollection(colUuid);
      expect(ok, isTrue);
      expect(store.collections.any((c) => c.id == colUuid), isFalse);
      expect(calls, contains('DELETE /api/v1/owner/collections/$colUuid'));
    }, () => mock);
  });

  test('ErpStore deleteKaarigar, deleteWorkshopOrder, deleteDeliveryOption, and deleteGoldRate treat 204 NoContent as success', () async {
    final calls = <String>[];
    final mock = MockClient((req) async {
      calls.add('${req.method} ${req.url.path}');
      if (req.method == 'DELETE') {
        return http.Response('', 204);
      }
      return http.Response('[]', 200);
    });

    await http.runWithClient(() async {
      final erp = ErpStore();
      expect(await erp.deleteKaarigar('kar-1'), isTrue);
      expect(await erp.deleteWorkshopOrder('wo-1'), isTrue);
      expect(await erp.deleteDeliveryOption('del-1'), isTrue);
      expect(await erp.deleteGoldRate('gr-1'), isTrue);
      expect(calls, containsAll([
        'DELETE /api/v1/owner/workshop/kaarigars/kar-1',
        'DELETE /api/v1/owner/workshop/orders/wo-1',
        'DELETE /api/v1/owner/delivery-options/del-1',
        'DELETE /api/v1/owner/gold-rates/gr-1',
      ]));
    }, () => mock);
  });
}
