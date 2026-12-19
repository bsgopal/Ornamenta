import 'package:ecommerce_app/core/models/erp_models.dart';
import 'package:ecommerce_app/core/models/masters.dart';
import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/owner/screens/owner_billing_history_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_billing_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_company_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_customers_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_gold_rate_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_invoices_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_kaarigars_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_masters_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_orders_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_product_form_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_products_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_reports_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_sales_returns_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_settings_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_shell.dart';
import 'package:ecommerce_app/features/owner/screens/owner_sku_settings_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_staff_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_workshop_consumption_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_workshop_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ERP Models & Zero-Fallback Behaviour', () {
    test('CompanySettingsModel defaults completely empty (zero fallbacks)', () {
      const empty = CompanySettingsModel();
      expect(empty.companyName, isEmpty);
      expect(empty.gstin, isEmpty);
      expect(empty.termsAndConditions, isEmpty);
      expect(empty.isEmpty, isTrue);
    });

    test('MetalMasterEntry requires no Au/Ag symbol and no fixed rate; ItemMasterEntry links cleanly', () {
      final met = MetalMasterEntry.fromJson({
        'id': 'met-1',
        'code': 'GLD',
        'name': 'Yellow Gold',
        'payload': {'shortCode': 'GLD', 'purityKarat': '22K', 'hsnCode': '7113'},
      });
      expect(met.name, 'Yellow Gold');
      expect(met.shortCode, 'GLD');
      expect(met.symbol, isEmpty);
      expect(met.currentRatePerGram, 0.0);

      final item = ItemMasterEntry.fromJson({
        'id': 'ite-1',
        'code': 'RNG',
        'name': 'Ring',
        'payload': {
          'shortCode': 'RNG',
          'metalName': 'Yellow Gold',
          'purityKarat': '22K',
          'hsnCode': '7113',
        },
      });
      expect(item.shortCode, 'RNG');
      expect(item.metalName, 'Yellow Gold');
      expect(item.purityKarat, '22K');
      expect(item.hsnCode, '7113');
    });

    test('ErpCustomerOrderModel parses Fixed vs Custom Rate and Due Days', () {
      final fixedOrder = ErpCustomerOrderModel.fromJson({
        'id': 'ord-1',
        'orderNumber': 'ORD-261203-1001',
        'customerId': 'cust-1',
        'customerName': 'Meera Jewels',
        'orderKind': 'reservation',
        'rateMode': 'fixed_rate',
        'lockedRatePerGram': 7850,
        'total': 85000,
        'paidAmount': 25000,
        'balanceDue': 60000,
        'dueDays': 9,
        'allItemsReceived': true,
        'placedAt': '2026-11-24T10:00:00Z',
      });
      expect(fixedOrder.rateMode, 'fixed_rate');
      expect(fixedOrder.lockedRatePerGram, 7850);
      expect(fixedOrder.balanceDue, 60000);
      expect(fixedOrder.dueDays, 9);
      expect(fixedOrder.allItemsReceived, isTrue);
    });
  });

  group('All 6 ERP Modules Render Cleanly at Desktop Viewport', () {
    testWidgets('All upgraded ERP screens render cleanly with empty DB state', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final config = BusinessConfigProvider();
      await config.load();
      final auth = AuthProvider()..signInAsDemo(UserRole.owner);
      final store = CommerceStore(seedDemoData: false);
      final erp = ErpStore();

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final screens = <String, Widget>{
        'MasterDataHub': const OwnerMastersScreen(),
        'StockInventory': const OwnerProductsScreen(),
        'AddStockStudio': const OwnerProductFormScreen(productId: null),
        'DailyRates': const OwnerGoldRateScreen(),
        'CustomerOrders': const OwnerOrdersScreen(),
        'Customers': const OwnerCustomersScreen(),
        'MainBillingPOS': const OwnerBillingScreen(),
        'SalesReturns': const OwnerSalesReturnsScreen(),
        'BillingHistory': const OwnerBillingHistoryScreen(),
        'WorkshopOrders': const OwnerWorkshopScreen(),
        'WorkshopConsumption': const OwnerWorkshopConsumptionScreen(),
        'Kaarigars': const OwnerKaarigarsScreen(),
        'Reports9Tabs': const OwnerReportsScreen(),
        'CompanyProfile': const OwnerCompanyScreen(),
        'SkuBatchSettings': const OwnerSkuSettingsScreen(),
        'StaffPermissions': const OwnerStaffScreen(),
        'UniversalInvoices': const OwnerInvoicesScreen(),
        'ShopSettings': const OwnerSettingsScreen(),
      };

      for (final entry in screens.entries) {
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
              ChangeNotifierProvider<CommerceStore>.value(value: store),
              ChangeNotifierProvider<ErpStore>.value(value: erp),
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ],
            child: MaterialApp(
              theme: config.config.getTheme(),
              home: entry.value,
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'Rendered ${entry.key} without error');
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    });

    testWidgets('OwnerShell displays persistent top header with logged-in person name across routes', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final config = BusinessConfigProvider();
      await config.load();
      final auth = AuthProvider()..signInAsDemo(UserRole.owner);
      final store = CommerceStore(seedDemoData: false);
      final erp = ErpStore();

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final route in ['/owner', '/owner/company', '/owner/settings']) {
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
              ChangeNotifierProvider<CommerceStore>.value(value: store),
              ChangeNotifierProvider<ErpStore>.value(value: erp),
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ],
            child: MaterialApp(
              theme: config.config.getTheme(),
              home: OwnerShell(
                currentLocation: route,
                child: const OwnerSettingsScreen(),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text(auth.user!.name), findsWidgets);
        expect(find.text('Shop settings'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    });
  });
}
