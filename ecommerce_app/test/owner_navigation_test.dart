import 'package:ecommerce_app/core/demo_catalog.dart';
import 'package:ecommerce_app/core/models/erp_models.dart';
import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/router/app_router.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/owner/screens/owner_categories_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_collections_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_coupons_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_customers_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_dashboard_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_gold_rate_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_home_builder_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_order_detail_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_product_form_screen.dart';
import 'package:ecommerce_app/features/main_screen.dart';
import 'package:ecommerce_app/features/shell/bottom_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ecommerce_app/utils/token_manager.dart';

/// The seller console's paths, walked end to end rather than only rendered:
/// the quick action opens the form, the tabs move between branches, a listing
/// opens its edit screen, an order opens its detail, and the wide sidebar
/// reaches settings and the sign-out confirmation — every option navigates.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<({GoRouter router, ErpStore erp, String productName, String orderId})>
  pumpOwner(
    WidgetTester tester, {
    required Size viewport,
    UserRole role = UserRole.owner,
    bool? storefrontViewPermission,
    String? backendRole,
  }) async {
    SharedPreferences.setMockInitialValues({});
    if (backendRole != null) {
      await TokenManager.saveToken('test-token', role: backendRole);
      addTearDown(TokenManager.clearToken);
    }
    final config = BusinessConfigProvider();
    await config.load();
    final auth = AuthProvider()..signInAsDemo(role);
    final ownerId = auth.user!.id;

    final store = CommerceStore()
      ..seedProducts(DemoCatalog.build(config.config.categories));
    final erp = ErpStore();
    if (storefrontViewPermission != null) {
      erp.currentStaffProfile = StaffPermissionProfileModel(
        userId: ownerId,
        userName: auth.user!.name,
        phone: auth.user!.phone,
        permissions: {
          'storefront': {'view': storefrontViewPermission},
        },
      );
    }
    final listing = store.shopProducts.first.copyWith(
      ownerId: ownerId,
      stock: 8,
      createdAt: DateTime(2026, 9, 25),
    );
    store.publishProduct(listing);
    store.addToCart(listing, quantity: 2);
    final order = store.placeOrder(
      customerId: 'cust-1',
      customerName: 'Asha Patel',
      deliveryAddress: '14 MG Road, Bengaluru, Karnataka 560001',
      paymentMethod: 'Cash on Delivery',
    );

    final router = buildAppRouter(auth: auth, erpStore: erp);
    addTearDown(router.dispose);
    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
          ChangeNotifierProvider<ErpStore>.value(value: erp),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp.router(
          theme: config.config.getTheme(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    router.go('/owner');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    return (
      router: router,
      erp: erp,
      productName: listing.name,
      orderId: order?.id ?? '',
    );
  }

  Future<void> tapTab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('the mobile console walks dashboard, form, lists and detail', (
    tester,
  ) async {
    final seeded = await pumpOwner(tester, viewport: const Size(320, 568));
    final productName = seeded.productName;
    final orderId = seeded.orderId;
    expect(find.text('Shop studio'), findsOneWidget);
    expect(find.text('Quick actions'), findsOneWidget);

    // Dashboard quick action opens the new-listing form.
    await tester.ensureVisible(find.text('Add product').first);
    await tester.pump();
    await tester.tap(find.text('Add product').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(OwnerProductFormScreen), findsOneWidget);
    expect(find.text('New product'), findsOneWidget);

    // Re-tapping the active branch tab resets it to the products list.
    await tapTab(tester, 'Products');
    expect(find.text('Products'), findsWidgets);
    expect(find.text(productName), findsOneWidget);

    // The seeded listing opens its edit form.
    await tester.ensureVisible(find.text(productName));
    await tester.tap(find.text(productName));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(OwnerProductFormScreen), findsOneWidget);
    expect(find.text('Edit product'), findsOneWidget);

    // The orders branch shows the seeded order; its row opens the detail.
    await tapTab(tester, 'Orders');
    expect(find.text('Asha Patel'), findsWidgets);
    await tester.ensureVisible(find.text('Details'));
    await tester.tap(find.text('Details'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(OwnerOrderDetailScreen), findsOneWidget);
    expect(find.text(orderId), findsWidgets);

    // And back to the dashboard through the first tab.
    await tapTab(tester, 'Dashboard');
    expect(find.text('Shop studio'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the wide sidebar reaches settings and sign out', (tester) async {
    await pumpOwner(tester, viewport: const Size(1024, 1366));
    expect(find.text('Shop studio'), findsOneWidget);
    expect(find.text('WORKSPACE'), findsOneWidget);
    expect(
      find.byType(NavigationBar),
      findsNothing,
      reason: 'the sidebar replaces the bar at >= 600',
    );

    await tester.tap(find.text('Shop settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Your account'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.text('Your account'),
      findsNothing,
      reason: 'system back should leave the pushed profile',
    );
    expect(find.text('Shop studio'), findsOneWidget);

    await tester.tap(
      find.ancestor(
        of: find.text('Leave dashboard'),
        matching: find.byType(InkWell),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Sign out?'), findsOneWidget);
    await tester.tap(find.text('Stay signed in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Sign out?'), findsNothing);
    expect(find.text('Shop studio'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the mobile More sheet reaches every storefront screen', (
    tester,
  ) async {
    await pumpOwner(tester, viewport: const Size(390, 844));

    const screens = <(String, Type)>[
      ('Categories & Menu', OwnerCategoriesScreen),
      ('Collections', OwnerCollectionsScreen),
      ('Home Builder', OwnerHomeBuilderScreen),
      ('Coupons', OwnerCouponsScreen),
      ('Gold rate', OwnerGoldRateScreen),
      ('Customers', OwnerCustomersScreen),
    ];

    for (final (label, type) in screens) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('More'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text(label));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(type), findsOneWidget, reason: label);
      expect(tester.takeException(), isNull, reason: label);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(type), findsNothing, reason: '$label should pop');
      expect(find.text('Shop studio'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Storefront opens the interactive customer experience', (
    tester,
  ) async {
    final seeded = await pumpOwner(tester, viewport: const Size(320, 568));

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Storefront'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(seeded.router.routeInformationProvider.value.uri.path, '/app');
    expect(find.byType(MainScreen), findsOneWidget);
    expect(find.byType(BottomBar), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(
      find.descendant(of: find.byType(BottomBar), matching: find.text('Cart')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(seeded.router.routeInformationProvider.value.uri.path, '/cart');
    await tester.tap(find.byTooltip('Back to main screen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(seeded.router.routeInformationProvider.value.uri.path, '/owner');
    expect(find.byType(OwnerDashboardScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('customer accounts do not see the seller return action', (
    tester,
  ) async {
    final seeded = await pumpOwner(
      tester,
      viewport: const Size(390, 844),
      role: UserRole.customer,
    );

    expect(seeded.router.routeInformationProvider.value.uri.path, '/app');
    expect(find.byType(MainScreen), findsOneWidget);
    expect(find.byTooltip('Back to main screen'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'staff without storefront permission cannot open customer routes',
    (tester) async {
      final seeded = await pumpOwner(
        tester,
        viewport: const Size(390, 844),
        storefrontViewPermission: false,
        backendRole: 'seller_staff',
      );

      expect(find.text('Storefront'), findsNothing);
      seeded.router.go('/app');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(seeded.router.routeInformationProvider.value.uri.path, '/owner');
      expect(find.byType(OwnerDashboardScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('revoking storefront permission redirects an active staff user', (
    tester,
  ) async {
    final seeded = await pumpOwner(
      tester,
      viewport: const Size(390, 844),
      storefrontViewPermission: true,
    );

    seeded.router.go('/app');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(seeded.router.routeInformationProvider.value.uri.path, '/app');

    seeded.erp.currentStaffProfile!.permissions['storefront']!['view'] = false;
    seeded.erp.notifyListeners();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(seeded.router.routeInformationProvider.value.uri.path, '/owner');
    expect(find.byType(OwnerDashboardScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('store admin retains storefront access despite staff profile', (
    tester,
  ) async {
    final seeded = await pumpOwner(
      tester,
      viewport: const Size(390, 844),
      storefrontViewPermission: false,
      backendRole: 'seller_owner',
    );

    seeded.router.go('/app');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(seeded.router.routeInformationProvider.value.uri.path, '/app');
    expect(find.byType(MainScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop storefront header links back to the seller dashboard', (
    tester,
  ) async {
    final seeded = await pumpOwner(tester, viewport: const Size(1440, 900));

    await tester.tap(find.text('Storefront').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(seeded.router.routeInformationProvider.value.uri.path, '/app');
    expect(find.text('Back to main screen'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'entering storefront');
    await tester.tap(find.text('Back to main screen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(seeded.router.routeInformationProvider.value.uri.path, '/owner');
    expect(find.byType(OwnerDashboardScreen), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'returning to dashboard');
  });
}
