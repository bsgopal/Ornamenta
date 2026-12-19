import 'dart:convert';

import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/kaarigar/screens/kaarigar_portal_screen.dart';
import 'package:ecommerce_app/features/kaarigar/screens/kaarigar_workbench_screen.dart';
import 'package:ecommerce_app/features/shell/app_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  MockClient buildMockClient({
    bool showPayments = true,
    void Function(String method, String path, Map<String, dynamic> body)?
        onMutation,
  }) {
    final now = DateTime.now().toUtc();
    final yesterday = now.subtract(const Duration(days: 2));
    final nextWeek = now.add(const Duration(days: 5));

    return MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/v1/kaarigar/me') {
        return http.Response(
          jsonEncode({
            'id': 'k-1',
            'userId': 'u-1',
            'name': 'Ramesh Verma',
            'phone': '+919999000011',
            'workshopName': 'Verma Temple Atelier',
            'specialty': 'Kundan & Filigree',
            'wastageAllowancePct': 2.0,
            'ratePerGram': 650.0,
            'pendingDues': 1850.0,
            'isActive': true,
            'visibility': {
              'orders': true,
              'payments': showPayments,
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
          jsonEncode([
            {
              'id': 'wo-1',
              'orderNumber': 'WO-2026-101',
              'customerName': 'Meera Jewels',
              'kaarigarId': 'k-1',
              'kaarigarName': 'Ramesh Verma',
              'status': 'issued',
              'metal': 'Gold',
              'purity': '22K',
              'hsnCode': '7113',
              'issuedWeightGrams': 20.0,
              'consumedWeightGrams': 0.0,
              'returnedWeightGrams': 0.0,
              'issuedAt': now.toIso8601String(),
              'dueDate': nextWeek.toIso8601String(),
              'notes': 'Temple necklace casting lot',
              'materials': [
                {
                  'id': 'm-1',
                  'kind': 'metal_bar',
                  'materialName': '22K Bar',
                  'purity': '22K',
                  'qtyCount': 1,
                  'weightGrams': 20.0,
                },
              ],
            },
            {
              'id': 'wo-2',
              'orderNumber': 'WO-2026-102',
              'customerName': 'Aarav Boutique',
              'kaarigarId': 'k-1',
              'kaarigarName': 'Ramesh Verma',
              'status': 'in_progress',
              'metal': 'Gold',
              'purity': '18K',
              'hsnCode': '7113',
              'issuedWeightGrams': 15.0,
              'consumedWeightGrams': 2.5,
              'returnedWeightGrams': 0.0,
              'issuedAt': yesterday.toIso8601String(),
              'dueDate': yesterday.toIso8601String(),
              'notes': 'Solitaire ring setting',
            },
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (path == '/api/v1/kaarigar/my-consumption-logs') {
        return http.Response(
          jsonEncode([
            {
              'id': 'cons-1',
              'workshopOrderId': 'wo-2',
              'workshopOrderNumber': 'WO-2026-102',
              'customerName': 'Aarav Boutique',
              'kaarigarId': 'k-1',
              'kaarigarName': 'Ramesh Verma',
              'consumedAt': now.toIso8601String(),
              'consumptionType': 'partial',
              'itemName': 'Solitaire Ring Shank',
              'metal': 'Gold',
              'purity': '18K',
              'grossWeightGrams': 3.0,
              'tareWeight1Grams': 0.3,
              'tareWeight2Grams': 0.2,
              'netWeightGrams': 2.5,
              'wastagePercent': 1.2,
              'labourPayable': 1625.0,
              'metalReturnedGrams': 0.0,
            },
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (path == '/api/v1/kaarigar/my-payments') {
        return http.Response(
          jsonEncode([
            {
              'id': 'pay-1',
              'kaarigarId': 'k-1',
              'kaarigarName': 'Ramesh Verma',
              'workshopOrderId': 'wo-2',
              'workshopOrderNumber': 'WO-2026-102',
              'amount': 2500.0,
              'paymentStatus': 'paid',
              'paymentMode': 'upi',
              'referenceNo': 'UTR-889911',
              'paidAt': now.toIso8601String(),
              'notes': 'Advance bench settlement',
            },
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (path.startsWith('/api/v1/kaarigar/my-orders/') &&
          path.endsWith('/status')) {
        final decoded = request.body.isNotEmpty
            ? jsonDecode(request.body) as Map<String, dynamic>
            : <String, dynamic>{};
        onMutation?.call(request.method, path, decoded);
        return http.Response(
          jsonEncode({
            'id': 'wo-2',
            'orderNumber': 'WO-2026-102',
            'customerName': 'Aarav Boutique',
            'kaarigarId': 'k-1',
            'kaarigarName': 'Ramesh Verma',
            'status': decoded['status'] ?? 'delivered',
            'metal': 'Gold',
            'purity': '18K',
            'issuedWeightGrams': 15.0,
            'consumedWeightGrams': 2.5,
            'returnedWeightGrams': 0.0,
            'issuedAt': yesterday.toIso8601String(),
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{}', 200);
    });
  }

  Future<void> pumpWorkbench(
    WidgetTester tester, {
    required ErpStore erp,
    Size viewport = const Size(320, 700),
    Widget screen = const KaarigarWorkbenchScreen(),
  }) async {
    SharedPreferences.setMockInitialValues({});
    final config = BusinessConfigProvider();
    await config.load();

    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1.0;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>(create: (_) => CommerceStore()),
          ChangeNotifierProvider<ErpStore>.value(value: erp),
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder activeTabScrollable() => find
      .descendant(
        of: find.byType(RefreshIndicator),
        matching: find.byType(Scrollable),
      )
      .first;

  testWidgets('renders all 3 tabs cleanly at 320px mobile and 1280px desktop without overflow',
      (tester) async {
    addTearDown(() => tester.view.resetPhysicalSize());

    for (final viewport in [const Size(320, 700), const Size(1280, 900)]) {
      final erp = ErpStore(client: buildMockClient());
      await pumpWorkbench(
        tester,
        erp: erp,
        viewport: viewport,
        screen: KaarigarPortalScreen(key: ValueKey(viewport.width)),
      );
      expect(tester.takeException(), isNull);

      Future<void> scrollTo(Finder target) async {
        for (var i = 0; i < 6 && target.evaluate().isEmpty; i++) {
          await tester.drag(find.byType(ListView).first, const Offset(0, -220));
          await tester.pumpAndSettle();
        }
      }

      await scrollTo(find.text('WO-2026-101'));
      expect(find.text('WO-2026-101'), findsOneWidget);

      await scrollTo(find.text('WO-2026-102'));
      expect(find.text('WO-2026-102'), findsOneWidget);

      await tester.ensureVisible(find.text('Consumption & Returns'));
      await tester.tap(find.text('Consumption & Returns'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await scrollTo(find.text('Solitaire Ring Shank'));
      expect(find.text('Solitaire Ring Shank'), findsOneWidget);

      await tester.ensureVisible(find.text('Wages & Settlements'));
      await tester.tap(find.text('Wages & Settlements'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(DataTable), findsOneWidget);
      await tester.ensureVisible(find.textContaining('UTR-889911'));
      expect(find.textContaining('UTR-889911'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });

  testWidgets('filters overdue lots, calculates live Net Weight, and completes order via self-service endpoint',
      (tester) async {
    addTearDown(() => tester.view.resetPhysicalSize());
    String? lastMethod;
    String? lastPath;
    Map<String, dynamic>? lastBody;

    final erp = ErpStore(
      client: buildMockClient(
        onMutation: (method, path, body) {
          lastMethod = method;
          lastPath = path;
          lastBody = body;
        },
      ),
    );

    await pumpWorkbench(tester, erp: erp, viewport: const Size(420, 820));

    // Overdue chip filters out wo-1 and keeps wo-2 in the DataTable
    await tester.drag(find.byType(ListView).first, const Offset(0, -250));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Overdue (1)'));
    await tester.tap(find.text('Overdue (1)'));
    await tester.pumpAndSettle();
    expect(find.byType(DataTable), findsOneWidget);
    expect(find.text('WO-2026-102'), findsOneWidget);
    expect(find.text('WO-2026-101'), findsNothing);
    expect(find.textContaining('Aarav Boutique'), findsNothing);
    expect(find.textContaining('Meera Jewels'), findsNothing);

    // Details dialog opens cleanly from the table row action (without customer names)
    await tester.ensureVisible(find.text('Details'));
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.text('Order Details · WO-2026-102'), findsOneWidget);
    expect(find.textContaining('Aarav Boutique'), findsNothing);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    // Record Consumption opens dialog cleanly without customer name
    await tester.ensureVisible(find.text('Record Consumption'));
    await tester.tap(find.text('Record Consumption'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Aarav Boutique'), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextField, 'Gross Wt (g) *'),
      '12.500',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Tare 1 (g)'),
      '1.200',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Tare 2 (g)'),
      '0.300',
    );
    await tester.pump();
    expect(find.text('Net Weight: 11.000 g'), findsOneWidget);

    await tester.ensureVisible(find.text('Cancel'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Mark Complete opens Handover dialog and sends PATCH /api/v1/kaarigar/my-orders/wo-2/status
    await tester.ensureVisible(find.text('Mark Complete'));
    await tester.tap(find.text('Mark Complete'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Mark Delivered'));
    await tester.tap(find.text('Mark Delivered'));
    await tester.pumpAndSettle();

    expect(lastMethod, 'PATCH');
    expect(lastPath, '/api/v1/kaarigar/my-orders/wo-2/status');
    expect(lastBody?['status'], 'delivered');
  });

  testWidgets('displays App Name without storefront sub-nav, and never falls back to hardcoded orders',
      (tester) async {
    addTearDown(() => tester.view.resetPhysicalSize());
    final emptyErp = ErpStore(
      client: MockClient((request) async {
        if (request.url.path == '/api/v1/kaarigar/me') {
          return http.Response(
            jsonEncode({
              'id': 'k-1',
              'userId': 'u-1',
              'name': 'Ramesh Verma',
              'phone': '+919999000011',
              'isActive': true,
              'visibility': {
                'orders': true,
                'payments': true,
                'designs': true,
                'delivery': true,
              },
            }),
            200,
          );
        }
        return http.Response('[]', 200);
      }),
    );

    SharedPreferences.setMockInitialValues({});
    final config = BusinessConfigProvider();
    await config.load();

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          // Even when CommerceStore has seeded demo data, Kaarigar must never show hardcoded orders.
          ChangeNotifierProvider<CommerceStore>(
            create: (_) => CommerceStore(seedDemoData: true),
          ),
          ChangeNotifierProvider<ErpStore>.value(value: emptyErp),
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: const KaarigarWorkbenchScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(AppHeader), findsOneWidget);
    expect(find.text(config.config.name.toUpperCase()), findsOneWidget);
    expect(find.text('Jewellery Catalogue'), findsNothing);
    expect(find.textContaining('KAR-2026-0001'), findsNothing);
    expect(find.text('No workshop orders assigned yet'), findsOneWidget);
  });

  testWidgets('hides wages tab and pending dues when visibility.payments is false',
      (tester) async {
    addTearDown(() => tester.view.resetPhysicalSize());
    final erp = ErpStore(client: buildMockClient(showPayments: false));
    await pumpWorkbench(tester, erp: erp, viewport: const Size(390, 844));

    expect(find.text('Pending Dues'), findsNothing);

    await tester.ensureVisible(find.text('Wages & Settlements'));
    await tester.tap(find.text('Wages & Settlements'));
    await tester.pumpAndSettle();
    expect(find.text('Wages & Settlements Restricted'), findsOneWidget);
    expect(find.textContaining('UTR-889911'), findsNothing);
  });
}
