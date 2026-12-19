import 'package:ecommerce_app/core/demo_catalog.dart';
import 'package:ecommerce_app/core/models/erp_models.dart';
import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/orders/screens/erp_order_detail_screen.dart';
import 'package:ecommerce_app/features/orders/screens/orders_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_dashboard_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('OrdersScreen renders KPIs, filter tabs and payments ledger', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final config = BusinessConfigProvider();
    await config.load();

    final auth = AuthProvider();
    await tester.runAsync(() async {
      auth.signInAsDemo(UserRole.customer);
      await auth.flush();
    });

    final store = CommerceStore()
      ..seedProducts(DemoCatalog.build(config.config.categories));
    final erp = ErpStore();
    erp.customerOrders.add(
      ErpCustomerOrderModel(
        id: 'erp-ord-1',
        orderNumber: 'ORD-B2B-9001',
        customerId: 'cust-1',
        customerName: 'Asha Jewels',
        orderKind: 'custom_order',
        rateMode: 'fixed_rate',
        lockedRatePerGram: 7150,
        status: 'confirmed',
        paymentStatus: 'partial',
        subtotal: 95000,
        tax: 2850,
        total: 97850,
        paidAmount: 40000,
        balanceDue: 57850,
        placedAt: DateTime(2026, 12, 1),
        expectedDeliveryDate: DateTime(2026, 12, 15),
        deliveryStatus: 'partial',
        deliveredQuantity: 1,
        totalQuantity: 2,
        payments: [
          CustomerPaymentLogModel(
            id: 'pay-1',
            orderId: 'erp-ord-1',
            orderNumber: 'ORD-B2B-9001',
            amount: 40000,
            remainingDue: 57850,
            paymentType: 'Advance',
            paymentMode: 'UPI',
            referenceNo: 'UPI-998877',
            receiptNo: 'RCP-261201-101',
            collectedByName: 'Showroom Desk',
            paidAt: DateTime(2026, 12, 1, 14, 30),
          ),
        ],
      ),
    );
    erp.myPayments.addAll(erp.customerOrders.first.payments);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<ErpStore>.value(value: erp),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: const OrdersScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('My Orders, Tracking & Payments'), findsOneWidget);
    expect(find.text('ORD-B2B-9001'), findsOneWidget);
    expect(find.text('Track & Payment Details'), findsOneWidget);

    await tester.ensureVisible(find.text('Payments Ledger (1)'));
    await tester.tap(find.text('Payments Ledger (1)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('RCP-261201-101 • ORD-B2B-9001'), findsOneWidget);
    expect(find.text('Due ₹57850'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ErpOrderCustomerDetailScreen renders tracking and receipts', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final config = BusinessConfigProvider();
    await config.load();

    final erp = ErpStore();
    erp.customerOrders.add(
      ErpCustomerOrderModel(
        id: 'erp-ord-2',
        orderNumber: 'ORD-RES-442',
        customerId: 'cust-1',
        customerName: 'Asha Jewels',
        orderKind: 'reservation',
        rateMode: 'fixed_rate',
        lockedRatePerGram: 14500,
        status: 'packed',
        paymentStatus: 'partial',
        subtotal: 120000,
        tax: 3600,
        total: 123600,
        paidAmount: 60000,
        balanceDue: 63600,
        placedAt: DateTime(2026, 12, 2),
        deliveryStatus: 'partial',
        deliveredQuantity: 1,
        totalQuantity: 2,
        items: const [
          ErpOrderItemModel(
            id: 'item-1',
            productId: 'prod-1',
            sku: 'GLD-NCK-0005',
            name: 'Antique Choker Necklace',
            quantity: 2,
            unitPrice: 60000,
            lineNet: 120000,
            tax: 3600,
            metal: 'Gold',
            purity: '22K',
            netWeightGrams: 18.5,
            grossWeightGrams: 19.2,
            deliveredQuantity: 1,
          ),
        ],
        payments: [
          CustomerPaymentLogModel(
            id: 'pay-2',
            orderId: 'erp-ord-2',
            orderNumber: 'ORD-RES-442',
            amount: 60000,
            remainingDue: 63600,
            paymentType: 'Advance',
            paymentMode: 'RTGS',
            referenceNo: 'HDFC8821',
            receiptNo: 'RCP-261202-204',
            paidAt: DateTime(2026, 12, 2, 11, 0),
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<ErpStore>.value(value: erp),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: const ErpOrderCustomerDetailScreen(orderId: 'erp-ord-2'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Live Delivery & Fulfillment Tracking'), findsOneWidget);
    expect(find.text('Payment & Settlement Ledger'), findsOneWidget);
    expect(find.text('Antique Choker Necklace'), findsOneWidget);
    expect(find.text('RCP-261202-204'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Owner shell & Dashboard Overview use Dashboard branding', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final config = BusinessConfigProvider();
    await config.load();
    final auth = AuthProvider()..signInAsDemo(UserRole.owner);
    final store = CommerceStore()
      ..seedProducts(DemoCatalog.build(config.config.categories));
    final erp = ErpStore();

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<ErpStore>.value(value: erp),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: const OwnerShell(
            currentLocation: '/owner',
            child: OwnerDashboardScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ENTERPRISE DASHBOARD'), findsOneWidget);
    expect(find.text('Leave dashboard'), findsOneWidget);
    expect(find.textContaining('DASHBOARD OVERVIEW'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
