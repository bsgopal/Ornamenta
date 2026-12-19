import 'dart:convert';

import 'package:ecommerce_app/core/models/erp_models.dart';
import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/owner/screens/owner_order_review_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ERP live WebSocket sync, delivery due alerts & double-conversion guard', () {
    test(
      'ErpStore and CommerceStore process order.created, erp.custom_order.created, and erp.delivery.due_alert live for Owner',
      () {
        final erp = ErpStore(
          client: MockClient((_) async => http.Response('[]', 200)),
        );
        final commerce = CommerceStore(seedDemoData: false);

        // 1. Live custom order created over WebSocket
        final customOrderEvent = {
          'type': 'erp.custom_order.created',
          'payload': {
            'customOrder': {
              'id': 'co-live-1',
              'customOrderNumber': 'CORD-261211-9001',
              'customerId': 'cust-1',
              'customerName': 'Arul',
              'customerPhone': '8667395753',
              'status': 'submitted',
              'expectedDeliveryDate': '2026-12-13T00:00:00Z',
              'revisedDeliveryDate': '2026-12-15T00:00:00Z',
              'items': [
                {
                  'id': 'coi-1',
                  'itemName': '22K GOLD Chain',
                  'metal': 'GOLD',
                  'purity': '22K',
                  'quantity': 1,
                },
              ],
            },
          },
        };
        erp.handleRealtimeEvent(customOrderEvent, isOwner: true);
        commerce.handleRealtimeEvent(
          customOrderEvent,
          isOwner: true,
          currentUserId: 'owner-1',
        );

        expect(erp.customOrders, hasLength(1));
        expect(erp.customOrders.first.customerName, 'Arul');
        expect(erp.customOrders.first.revisedDeliveryDate, isNotNull);
        expect(
          commerce.notificationsFor('owner-1', isOwner: true).any(
            (n) =>
                n.route == '/owner/order-review' &&
                n.body.contains('CORD-261211-9001'),
          ),
          isTrue,
        );

        // 2. Live online checkout order.created over WebSocket
        final orderEvent = {
          'type': 'order.created',
          'payload': {
            'orderId': 'ord-live-1',
            'orderNumber': 'ORD-2026-000101',
            'paymentStatus': 'pending',
            'order': {
              'id': 'ord-live-1',
              'orderNumber': 'ORD-2026-000101',
              'customerId': 'cust-2',
              'customerName': 'Meera Jewels',
              'status': 'placed',
              'paymentStatus': 'pending',
              'subtotal': 100000,
              'tax': 3000,
              'total': 103000,
              'items': [
                {
                  'id': 'oi-1',
                  'productId': 'p-1',
                  'name': '22K Bangle',
                  'sku': 'GLD-BNG-1',
                  'quantity': 2,
                  'unitPrice': 50000,
                  'lineTotal': 100000,
                },
              ],
            },
          },
        };
        erp.handleRealtimeEvent(orderEvent, isOwner: true);
        expect(erp.customerOrders, hasLength(1));
        expect(erp.customerOrders.first.orderNumber, 'ORD-2026-000101');
        expect(erp.customerOrders.first.customerName, 'Meera Jewels');

        // 3. Live near-due / overdue delivery alert over WebSocket
        final alertEvent = {
          'type': 'erp.delivery.due_alert',
          'payload': {
            'alerts': [
              {
                'id': 'alert-workshop-wo1-20261212',
                'kind': 'workshop',
                'orderId': 'wo-1',
                'orderNumber': 'WO-20261211-101',
                'partyName': 'Renic',
                'dueDate': '2026-12-12T00:00:00Z',
                'daysUntilDue': 1,
                'severity': 'due_soon',
                'title': 'Kaarigar delivery due soon · WO-20261211-101',
                'body': 'Renic · Arul · due in 1d',
                'route': '/owner/workshop',
              },
            ],
          },
        };
        erp.handleRealtimeEvent(alertEvent, isOwner: true);
        commerce.handleRealtimeEvent(
          alertEvent,
          isOwner: true,
          currentUserId: 'owner-1',
        );
        expect(erp.deliveryDueAlerts, hasLength(1));
        expect(
          commerce.notificationsFor('owner-1', isOwner: true).any(
            (n) =>
                n.route == '/owner/workshop' &&
                n.title.contains('WO-20261211-101'),
          ),
          isTrue,
        );
      },
    );

    test(
      'convertibleCustomOrders excludes already-converted custom orders and blocks double conversion',
      () async {
        var postCalls = 0;
        final erp = ErpStore(
          client: MockClient((request) async {
            postCalls += 1;
            return http.Response('{}', 200);
          }),
        );
        erp.customOrders.addAll([
          CustomOrderModel(
            id: 'co-open',
            customOrderNumber: 'CORD-OPEN',
            customerId: 'c1',
            customerName: 'Arul',
            customerPhone: '9999999999',
            status: CustomOrderStatus.approved,
            items: const [
              CustomOrderItem(id: 'i1', itemName: '22K GOLD Chain', quantity: 1),
            ],
          ),
          CustomOrderModel(
            id: 'co-done',
            customOrderNumber: 'CORD-DONE',
            customerId: 'c2',
            customerName: 'Kavya',
            customerPhone: '8888888888',
            status: CustomOrderStatus.convertedToShopOrder,
            assignedShopOrderId: 'wo-done',
            items: const [
              CustomOrderItem(id: 'i2', itemName: '18K Ring', quantity: 1),
            ],
          ),
        ]);

        expect(
          erp.convertibleCustomOrders.map((e) => e.id).toList(),
          equals(['co-open']),
        );

        final blocked = await erp.createWorkshopOrderFromCustomOrder(
          customOrderId: 'co-done',
          kaarigarId: 'K-1',
          kaarigarName: 'Renic',
        );
        expect(blocked, isNull);
        expect(postCalls, 0);
        expect(erp.lastError, contains('already converted'));
      },
    );
  });

  testWidgets(
    'OwnerOrderReviewScreen renders custom orders in DataTable with customer name and opens full Details Panel with media viewer',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final customOrderJson = [
        {
          'id': 'co-1',
          'customOrderNumber': 'CORD-261211-4931',
          'customerId': 'c-1',
          'customerName': 'Arul',
          'customerPhone': '8667395753',
          'status': 'submitted',
          'expectedDeliveryDate': '2026-12-18T00:00:00Z',
          'revisedDeliveryDate': '2026-12-20T00:00:00Z',
          'estimatedTotal': 250000,
          'createdAt': '2026-12-11T10:00:00Z',
          'items': [
            {
              'id': 'item-1',
              'itemName': '22K GOLD NECKLACE',
              'metal': 'GOLD',
              'purity': '22K',
              'category': 'Maalgoam Gold',
              'designReference': 'Design: Temple Nakshi',
              'grossWeightMinGrams': 85,
              'grossWeightMaxGrams': 95,
              'netWeightMinGrams': 80,
              'netWeightMaxGrams': 88,
              'stoneWeightGrams': 2.5,
              'stoneCount': 10,
              'stoneDetails': 'Polki Ruby',
              'designImagesJson': jsonEncode(['assets/demo_jewellery/ring_unsplash.jpg']),
              'designVideosJson': jsonEncode(['/api/images/demo-video.mp4']),
              'quantity': 5,
            },
          ],
        },
      ];

      final client = MockClient((request) async {
        final p = request.url.path;
        if (p.endsWith('/api/v1/owner/custom-orders')) {
          return http.Response(jsonEncode(customOrderJson), 200);
        }
        return http.Response('[]', 200);
      });

      final config = BusinessConfigProvider();
      await config.load();
      final erp = ErpStore(client: client);
      final auth = AuthProvider();
      await tester.runAsync(() async {
        auth.signInAsDemo(UserRole.owner);
        await auth.flush();
      });

      tester.view.physicalSize = const Size(1440, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
            ChangeNotifierProvider<ErpStore>.value(value: erp),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ],
          child: MaterialApp(
            theme: config.config.getTheme(),
            home: const OwnerOrderReviewScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DataTable), findsOneWidget);
      expect(find.text('Customer Name'), findsOneWidget);
      expect(find.text('Arul'), findsOneWidget);
      expect(find.text('CORD-261211-4931'), findsOneWidget);
      expect(find.text('Details'), findsOneWidget);

      await tester.ensureVisible(find.text('Details').first);
      await tester.tap(find.text('Details').first);
      await tester.pumpAndSettle();

      expect(
        find.text('CORD-261211-4931 · Arul'),
        findsOneWidget,
      );
      expect(find.text('Custom Jewellery Items (1)'), findsOneWidget);
      expect(find.text('22K GOLD NECKLACE'), findsOneWidget);
      expect(find.text('85–95 g'), findsOneWidget);
      expect(find.text('Play Video 1'), findsOneWidget);
      expect(find.text('Approve'), findsAtLeastNWidgets(1));
      expect(find.text('Create Shop Order'), findsAtLeastNWidgets(1));
    },
  );
}
