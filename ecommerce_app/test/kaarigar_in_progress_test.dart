import 'dart:convert';

import 'package:ecommerce_app/core/models/erp_models.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/kaarigar/screens/kaarigar_workbench_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reproduces the owner-issued -> kaarigar-presses-Start flow and asserts the
/// lot is then *shown* as in production on the kaarigar bench queue.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, dynamic> orderJson(String status) => {
    'id': 'wo-1',
    'orderNumber': 'WO-20261207-784',
    'customerName': 'Meera Jewels',
    'kaarigarId': 'k-1',
    'kaarigarName': 'Renic',
    'status': status,
    'metal': 'Gold',
    'purity': '22K',
    'hsnCode': '7113',
    'issuedWeightGrams': 20.0,
    'consumedWeightGrams': 0.0,
    'returnedWeightGrams': 0.0,
    'issuedAt': DateTime.now().toUtc().toIso8601String(),
    'dueDate': DateTime.now().add(const Duration(days: 5)).toUtc().toIso8601String(),
    'notes': 'Temple necklace casting lot',
    'materials': const [],
  };

  MockClient buildMockClient({
    required String initialStatus,
    void Function(String path, Map<String, dynamic> body)? onStatusPatch,
  }) {
    return MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/v1/kaarigar/me') {
        return http.Response(
          jsonEncode({
            'id': 'k-1',
            'userId': 'u-1',
            'name': 'Renic',
            'phone': '+919361226043',
            'isActive': true,
            'visibility': {
              'orders': true,
              'payments': true,
              'designs': true,
              'delivery': true,
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (path == '/api/v1/kaarigar/my-orders') {
        return http.Response(
          jsonEncode([orderJson(initialStatus)]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (path.startsWith('/api/v1/kaarigar/my-orders/') &&
          path.endsWith('/status')) {
        final body =
            jsonDecode(request.body) as Map<String, dynamic>;
        onStatusPatch?.call(path, body);
        // Mirrors WorkshopEndpoints: the full DTO comes back, so the store
        // upserts rather than re-fetching.
        return http.Response(
          jsonEncode(orderJson((body['status'] ?? 'issued').toString())),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (path == '/api/v1/kaarigar/my-consumption-logs' ||
          path == '/api/v1/kaarigar/my-payments') {
        return http.Response('[]', 200, headers: {'content-type': 'application/json'});
      }
      return http.Response('{}', 200);
    });
  }

  Future<void> pumpBench(
    WidgetTester tester,
    ErpStore erp, {
    Size viewport = const Size(1280, 900),
  }) async {
    SharedPreferences.setMockInitialValues({});
    final config = BusinessConfigProvider();
    await config.load();

    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>(
            create: (_) => CommerceStore(),
          ),
          ChangeNotifierProvider<ErpStore>.value(value: erp),
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: const KaarigarWorkbenchScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'pressing Start moves the lot to In Progress and it is shown as in production',
    (tester) async {
      String? lastPath;
      Map<String, dynamic>? lastBody;
      final erp = ErpStore(
        client: buildMockClient(
          initialStatus: 'issued',
          onStatusPatch: (path, body) {
            lastPath = path;
            lastBody = body;
          },
        ),
      );

      await pumpBench(tester, erp);

      // Before starting: it is a new issued lot, nothing in production yet.
      expect(find.text('WO-20261207-784'), findsOneWidget);
      expect(find.text('New Issued (1)'), findsOneWidget);
      expect(find.text('In Production (0)'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);

      await tester.ensureVisible(find.text('Start'));
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Start Production'));
      await tester.tap(find.text('Start Production'));
      await tester.pumpAndSettle();

      expect(lastPath, '/api/v1/kaarigar/my-orders/wo-1/status');
      expect(lastBody?['status'], 'in_progress');

      // After starting: the lot must be surfaced as in production.
      expect(find.text('WO-20261207-784'), findsOneWidget);
      expect(find.text('In Progress'), findsOneWidget);
      expect(find.text('In Production (1)'), findsOneWidget);
      expect(find.text('New Issued (0)'), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('In Production chip alone filters to just the running lot',
      (tester) async {
    final erp = ErpStore(
      client: buildMockClient(initialStatus: 'in_progress'),
    );

    await pumpBench(tester, erp);

    expect(find.text('In Production (1)'), findsOneWidget);
    await tester.ensureVisible(find.text('In Production (1)'));
    await tester.tap(find.text('In Production (1)'));
    await tester.pumpAndSettle();

    expect(find.byType(DataTable), findsOneWidget);
    expect(find.text('WO-20261207-784'), findsOneWidget);
    expect(find.text('No workshop lots match this filter'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('updateWorkshopOrderStatus refuses empty orderId and WorkshopOrderModel accepts PascalCase keys', () async {
    var called = false;
    final erp = ErpStore(
      client: MockClient((request) async {
        called = true;
        return http.Response('{}', 200);
      }),
    );

    final ok = await erp.updateWorkshopOrderStatus(
      orderId: '',
      status: WorkshopOrderStatus.inProgress,
      asKaarigar: true,
    );
    expect(ok, isFalse);
    expect(called, isFalse);
    expect(erp.lastError, contains('Missing workshop order ID'));

    final parsed = WorkshopOrderModel.fromJson({
      'Id': 'wo-pascal-1',
      'OrderNumber': 'WO-999',
      'KaarigarId': 'k-1',
      'Status': 'issued',
      'IssuedAt': DateTime.now().toUtc().toIso8601String(),
    });
    expect(parsed.id, 'wo-pascal-1');
    expect(parsed.orderNumber, 'WO-999');
  });
}
