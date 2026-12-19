import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ecommerce_app/core/models/erp_models.dart';
import 'package:ecommerce_app/core/models/masters.dart';
import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/services/realtime_service.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/owner/screens/owner_product_form_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_products_screen.dart';
import 'package:ecommerce_app/utils/token_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Widget> wrapWithProviders({
    required Widget child,
    required CommerceStore store,
    required ErpStore erp,
    required AuthProvider auth,
  }) async {
    final cfg = BusinessConfigProvider();
    await cfg.load();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<BusinessConfigProvider>.value(value: cfg),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<CommerceStore>.value(value: store),
        ChangeNotifierProvider<ErpStore>.value(value: erp),
      ],
      child: MaterialApp(home: child),
    );
  }

  group('Stock publish card dialog, super-admin delete, batch table & edit prefill', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await TokenManager.clearToken();
    });

    testWidgets('delete stock button is visible ONLY for super admin (admin role), hidden for seller_owner', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = CommerceStore(
        realtime: RealtimeService.instance,
        seedDemoData: false,
      );
      final erp = ErpStore();
      erp.stockRows.add(
        ErpStockRowModel(
          id: 'p-1',
          sku: 'GLD-NCK-0001',
          name: 'Solitaire Necklace',
          metal: 'GOLD',
          purity: '22K',
          isPublished: false,
          stockStatus: 'available',
          createdAt: DateTime(2026, 12, 5),
        ),
      );
      final auth = AuthProvider()..signInAsDemo(UserRole.owner);

      await TokenManager.saveToken('tok-owner', role: 'seller_owner');
      await tester.pumpWidget(
        await wrapWithProviders(
          child: const OwnerProductsScreen(),
          store: store,
          erp: erp,
          auth: auth,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Delete Stock (Super Admin)'), findsNothing);

      await TokenManager.saveToken('tok-admin', role: 'admin');
      await tester.pumpWidget(
        await wrapWithProviders(
          child: const OwnerProductsScreen(),
          store: store,
          erp: erp,
          auth: auth,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Delete Stock (Super Admin)'), findsOneWidget);

      // Clicking UNPUBLISHED chip opens card content selector dialog
      await tester.tap(find.text('UNPUBLISHED'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Publish 1 Stock Item'), findsOneWidget);
      expect(find.text('Brand Name'), findsOneWidget);
      expect(find.text('Stone / Gem Details'), findsOneWidget);
    });

    testWidgets('Add Stock shows batch stock table with Added By user name & allows closed batch selection; Edit prefills saved row', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await TokenManager.saveToken('tok-admin', role: 'admin');
      final store = CommerceStore(
        realtime: RealtimeService.instance,
        seedDemoData: false,
      );
      store.saveMetal(MetalMasterEntry(id: 'm1', name: 'GOLD', shortCode: 'GLD', purityKarat: '22K'));
      store.savePurity(PurityMasterEntry(id: 'p1', metalId: 'm1', name: '22K', karat: '22K', fineness: 916, hallmarkStandard: 'BIS 916'));
      store.saveItemMaster(ItemMasterEntry(id: 'i1', name: 'Necklace', shortCode: 'NCK', metalName: 'GOLD', purityKarat: '22K'));

      final erp = ErpStore();
      erp.batches.addAll([
        StockBatchSessionModel(
          id: 'b-open',
          batchNumber: 'BAT-261205-001',
          batchLabel: '',
          sourceMode: 'normal',
          status: 'open',
          floorName: 'Stock Floor',
          createdByName: 'Super Admin',
          startedAt: DateTime(2026, 12, 5),
          itemCount: 1,
        ),
        StockBatchSessionModel(
          id: 'b-closed',
          batchNumber: 'BAT-261204-001',
          batchLabel: '',
          sourceMode: 'normal',
          status: 'closed',
          floorName: 'Stock Floor',
          createdByName: 'Super Admin',
          startedAt: DateTime(2026, 12, 4),
          closedAt: DateTime(2026, 12, 4),
          itemCount: 2,
        ),
      ]);
      erp.activeBatch = erp.batches.first;
      erp.stockRows.add(
        ErpStockRowModel(
          id: 'row-1',
          sku: 'GLD-NCK-0005',
          name: 'Solitare Necklace',
          metal: 'GOLD',
          purity: '22K',
          itemName: 'Necklace',
          designName: 'Solitare',
          brandName: 'Antique',
          floorName: 'Stock Floor',
          hsnCode: '7113',
          batchNumber: 'BAT-261205-001',
          createdByName: 'Ramesh Verma',
          grossWeightGrams: 101.25,
          netWeightGrams: 99.25,
          price: 2823663,
          mrp: 3000000,
          isPublished: false,
          stockStatus: 'available',
          createdAt: DateTime(2026, 12, 5),
        ),
      );
      final auth = AuthProvider()..signInAsDemo(UserRole.owner);

      await tester.pumpWidget(
        await wrapWithProviders(
          child: const OwnerProductFormScreen(productId: null),
          store: store,
          erp: erp,
          auth: auth,
        ),
      );
      await tester.pumpAndSettle();

      // Batch stock table displays rows belonging to the active batch along with Added By user name
      expect(find.textContaining('Batch Stock Entries'), findsOneWidget);
      expect(find.text('GLD-NCK-0005'), findsOneWidget);
      expect(find.text('Ramesh Verma'), findsOneWidget);
      expect(find.text('SELECT / RE-OPEN BATCH'), findsOneWidget);

      // Edit Stock prefills cached row fields cleanly even when Design ("Solitare") & HSN ("7113") aren't in master list
      await tester.pumpWidget(
        await wrapWithProviders(
          child: const OwnerProductFormScreen(productId: 'row-1'),
          store: store,
          erp: erp,
          auth: auth,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Edit Stock SKU'), findsOneWidget);
      expect(find.text('Solitare Necklace'), findsWidgets);
      expect(find.text('GLD-NCK-0005'), findsWidgets);
      expect(find.text('Solitare (saved)'), findsOneWidget);
      expect(find.text('7113 (saved)'), findsOneWidget);
      final discountField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Discount (%)',
      );
      expect(tester.widget<TextField>(discountField).controller?.text, '6');
    });
  });
}
