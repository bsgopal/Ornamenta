import 'dart:convert';

import 'package:ecommerce_app/core/models/erp_models.dart';
import 'package:ecommerce_app/core/models/masters.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/kaarigar/screens/kaarigar_workbench_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_order_review_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  MockClient buildKaarigarClient() {
    final now = DateTime.now().toUtc();
    return MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/v1/kaarigar/me') {
        return http.Response(
          jsonEncode({
            'id': 'k-1',
            'userId': 'u-1',
            'name': 'Ramesh Verma',
            'phone': '+919999000011',
            'wastageAllowancePct': 2.0,
            'ratePerGram': 650.0,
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
      if (path == '/api/v1/kaarigar/my-orders') {
        return http.Response(
          jsonEncode([
            {
              'id': 'wo-issued-1',
              'orderNumber': 'WO-KAR1-20261211183000-AA1',
              'customerName': '',
              'kaarigarId': 'k-1',
              'kaarigarName': 'Ramesh Verma',
              'status': 'issued',
              'metal': 'GOLD',
              'purity': '22K',
              'hsnCode': '7113',
              'issuedWeightGrams': 50.0,
              'consumedWeightGrams': 0.0,
              'returnedWeightGrams': 0.0,
              'issuedAt': now.toIso8601String(),
              'dueDate': now.add(const Duration(days: 5)).toIso8601String(),
              'notes': 'Craft heirloom temple choker with granulation',
              'materials': [
                {
                  'id': 'm-1',
                  'kind': 'metal_bar',
                  'materialName': '22K Gold Biscuit',
                  'purity': '22K',
                  'qtyCount': 1,
                  'weightGrams': 50.0,
                },
              ],
              'images': ['https://example.com/temple-ref.gif'],
              'videos': ['https://example.com/temple-ref.mp4'],
            },
            {
              'id': 'wo-prod-2',
              'orderNumber': 'WO-KAR1-20261211183500-BB2',
              'customerName': '',
              'kaarigarId': 'k-1',
              'kaarigarName': 'Ramesh Verma',
              'status': 'in_progress',
              'metal': 'GOLD',
              'purity': '22K',
              'hsnCode': '7113',
              'issuedWeightGrams': 40.0,
              'consumedWeightGrams': 0.0,
              'returnedWeightGrams': 0.0,
              'issuedAt': now.toIso8601String(),
              'notes': 'Finish filigree locks carefully',
              'materials': [
                {
                  'id': 'm-2',
                  'kind': 'metal_bar',
                  'materialName': '22K Bar',
                  'purity': '22K',
                  'qtyCount': 1,
                  'weightGrams': 40.0,
                },
              ],
              'images': ['https://example.com/filigree.png'],
            },
          ]),
          200,
        );
      }
      if (path.startsWith('/api/v1/kaarigar/my-')) {
        return http.Response('[]', 200);
      }
      return http.Response('[]', 200);
    });
  }

  group('Kaarigar Accept, Consumption ComboBoxes, Return Proof & Direct Shop Order', () {
    testWidgets(
      'Kaarigar Accept dialog & Consume dialog show full order details, Master ComboBoxes, and enforce compulsory return proof upload below return fields',
      (tester) async {
        tester.view.physicalSize = const Size(2000, 1080);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        SharedPreferences.setMockInitialValues({});
        final config = BusinessConfigProvider();
        await config.load();
        final commerce = CommerceStore(seedDemoData: false);
        await tester.runAsync(() async {
          await Future.wait([
            commerce.saveItemMaster(
              const ItemMasterEntry(
                id: 'it-choker',
                name: 'Choker',
                shortCode: 'CHK',
                metalId: 'met-g',
                metalName: 'GOLD',
                purityKarat: '22K',
              ),
            ),
            commerce.saveCategoryMaster(
              const CategoryMasterEntry(
                id: 'cat-temple',
                name: 'Temple Heritage',
                shortCode: 'TMP',
                itemName: 'Choker',
              ),
            ),
            commerce.saveItemDesign(
              const ItemDesignMasterEntry(
                id: 'des-nakshi',
                name: 'Temple Nakshi',
                code: 'TNK',
                categoryName: 'Temple Heritage',
              ),
            ),
            commerce.saveStone(
              const StoneMasterEntry(
                id: 'st-ruby',
                stoneType: 'Ruby',
                clarity: 'AAA',
                colorGrade: 'Pigeon Blood',
                cutGrade: 'Cabochon',
                defaultCertAgency: 'IGI',
              ),
            ),
          ]);
        });

        final erp = ErpStore(client: buildKaarigarClient());
        await erp.fetchMyKaarigarProfile();
        await erp.fetchMyWorkshopOrders();
        final auth = AuthProvider();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: commerce),
              ChangeNotifierProvider.value(value: erp),
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: config),
            ],
            child: const MaterialApp(home: KaarigarWorkbenchScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Accept / Start Production shows ALL order details (materials, notes, media)
        final acceptBtn = find.text('Start').first;
        await tester.ensureVisible(acceptBtn);
        await tester.tap(acceptBtn);
        await tester.pumpAndSettle();

        expect(find.textContaining('22K Gold Biscuit'), findsAtLeastNWidgets(1));
        expect(
          find.textContaining('Craft heirloom temple choker with granulation'),
          findsAtLeastNWidgets(1),
        );
        expect(find.text('Video 1'), findsOneWidget);

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // 2. Record Consumption opens large 2-column dialog for first pinned In-Progress row (wo-prod-2)
        final consumeBtn = find.text('Record Consumption').first;
        await tester.ensureVisible(consumeBtn);
        await tester.tap(consumeBtn);
        await tester.pumpAndSettle();

        expect(find.textContaining('22K Bar'), findsAtLeastNWidgets(1));
        expect(
          find.textContaining('Finish filigree locks carefully'),
          findsAtLeastNWidgets(1),
        );
        expect(
          find.byKey(const ValueKey('kaarigar-consume-item-combo')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('kaarigar-consume-cat-combo')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('kaarigar-consume-design-combo')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('kaarigar-consume-hsn-combo')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('kaarigar-consume-stone-combo')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('return-proof-upload-box')),
          findsOneWidget,
        );

        // 3. Returning metal without uploading return proof triggers compulsory block
        final retField = find.widgetWithText(
          TextField,
          'Unused Metal Returned (g)',
        );
        await tester.enterText(retField, '5.0');
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Return Proof Upload Required * (Photos / Videos of Returned Metal/Stones)',
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            'Upload return proof below the return fields to continue.',
          ),
          findsOneWidget,
        );
        final saveBtn = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Save Partial Progress'),
        );
        expect(saveBtn.onPressed, isNull);
      },
    );

    testWidgets(
      'OwnerOrderReviewScreen provides 1-click Shop Order action on custom orders & custom customer orders',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        SharedPreferences.setMockInitialValues({});
        final config = BusinessConfigProvider();
        await config.load();
        final commerce = CommerceStore(seedDemoData: false);
        final erp = ErpStore(
          client: MockClient((req) async {
            if (req.url.path == '/api/v1/owner/custom-orders') {
              return http.Response(
                jsonEncode([
                  {
                    'id': 'cord-direct-1',
                    'customOrderNumber': 'CORD-C1-20261211180000-12AB',
                    'customerId': 'c-1',
                    'customerName': 'Arul',
                    'customerPhone': '8667395753',
                    'status': 'submitted',
                    'items': [
                      {
                        'id': 'ci-1',
                        'itemName': '22K GOLD Ring',
                        'metal': 'GOLD',
                        'purity': '22K',
                        'quantity': 1,
                      },
                    ],
                  },
                ]),
                200,
              );
            }
            if (req.url.path == '/api/v1/owner/customer-orders') {
              return http.Response(
                jsonEncode([
                  {
                    'id': 'ord-cust-1',
                    'orderNumber': 'ORD-2026-AB12CD',
                    'customerId': 'c-1',
                    'customerName': 'Arul',
                    'orderKind': 'custom_order',
                    'status': 'placed',
                    'placedAt': '2026-12-11T00:00:00Z',
                    'total': 55000,
                  },
                ]),
                200,
              );
            }
            return http.Response('[]', 200);
          }),
        );
        final auth = AuthProvider();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: commerce),
              ChangeNotifierProvider.value(value: erp),
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: config),
            ],
            child: const MaterialApp(home: OwnerOrderReviewScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Direct 'Shop Order' button on Custom Requests table
        expect(find.text('Shop Order'), findsOneWidget);

        // Switch to Pending Review tab -> Direct 'Shop Order' button on custom_order ERP row
        await tester.tap(find.textContaining('Pending Review').first);
        await tester.pumpAndSettle();
        expect(find.text('Shop Order'), findsOneWidget);
      },
    );
  });
}
