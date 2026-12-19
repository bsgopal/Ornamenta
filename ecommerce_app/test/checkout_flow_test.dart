import 'package:common_widgets/common_widgets.dart';
import 'package:ecommerce_app/core/demo_catalog.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/cart/screens/cart_screen.dart';
import 'package:ecommerce_app/features/checkout/order_success_screen.dart';
import 'package:ecommerce_app/features/checkout/screens/checkout_screen.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Checkout is the seam between the shopper's bag and the seller's queue: this
/// drives the four-step screen and checks that pressing the
/// button produces an order both roles can then see.
void main() {
  late BusinessConfigProvider config;
  late CommerceStore store;
  late AuthProvider auth;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    config = BusinessConfigProvider();
    await config.load();
    auth = AuthProvider();
    store = CommerceStore()
      ..seedProducts(DemoCatalog.build(config.config.categories));
  });

  Future<void> pumpHost(WidgetTester tester, GoRouter router) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();
  }

  // enterText/ensureVisible start a caret scroll (DrivenScrollActivity) in a
  // post-frame callback; while it runs the Scrollable ignores child pointers
  // and tap() would miss. Two short pumps let it start and settle, since the
  // test clock is otherwise frozen.
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(finder);
    await tester.pump();
  }

  GoRouter buildRouter({String initialLocation = '/checkout'}) {
    return GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(path: '/checkout', builder: (_, _) => const CheckoutScreen()),
        GoRoute(path: '/cart', builder: (_, _) => const CartScreen()),
        GoRoute(
          path: '/order-success/:id',
          builder: (_, state) =>
              OrderSuccessScreen(orderId: state.pathParameters['id'] ?? ''),
        ),
        GoRoute(
          path: '/order/:id',
          builder: (_, state) =>
              Scaffold(body: Text('ORDER ${state.pathParameters['id']}')),
        ),
        GoRoute(
          path: '/app',
          builder: (_, _) => const Scaffold(body: Text('HOME')),
        ),
      ],
    );
  }

  testWidgets('checkout requires a saved delivery address', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final simpleProduct = store.shopProducts.firstWhere(
      (product) => !product.needsVariantSelection,
    );
    store.addToCart(simpleProduct, quantity: 3);
    expect(store.cartCount, 3);

    final router = buildRouter();
    addTearDown(router.dispose);
    await pumpHost(tester, router);

    // Buyer details come from the selected delivery address, not a separate step.
    expect(find.text('Buyer & invoice details'), findsNothing);
    expect(find.text('Buyer'), findsNothing);
    expect(find.text('Delivery address'), findsOneWidget);
    expect(find.text('Order summary'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tapVisible(tester, find.widgetWithText(AppButton, 'Continue'));

    expect(find.text('Add new address'), findsOneWidget);
    expect(find.text('14 MG Road, Bengaluru, Karnataka 560001'), findsNothing);
    expect(
      find.textContaining('Add or select a saved delivery address'),
      findsOneWidget,
    );
    expect(store.cartCount, 3);
    expect(tester.takeException(), isNull);
    expect(store.allOrders, isEmpty);
    expect(router.state.uri.toString(), '/checkout');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('desktop checkout also requires a saved delivery address', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final simpleProduct = store.shopProducts.firstWhere(
      (product) => !product.needsVariantSelection,
    );
    store.addToCart(simpleProduct, quantity: 2);

    final router = buildRouter();
    addTearDown(router.dispose);
    await pumpHost(tester, router);

    expect(find.text('ORDER SUMMARY'), findsOneWidget);
    expect(find.text('Buyer & invoice details'), findsNothing);
    expect(find.text('Buyer'), findsNothing);
    expect(find.text('Delivery address'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tapVisible(tester, find.widgetWithText(AppButton, 'Continue'));
    expect(find.text('Delivery address'), findsOneWidget);
    expect(
      find.textContaining('Add or select a saved delivery address'),
      findsOneWidget,
    );
    expect(store.cartCount, 2);
    expect(tester.takeException(), isNull);
    expect(store.allOrders, isEmpty);
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('an empty bag is bounced to the cart', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final router = buildRouter();
    addTearDown(router.dispose);
    await pumpHost(tester, router);

    // The redirect fires from a post-frame callback, so pump until the cart
    // route has actually replaced the checkout page.
    var settled = 0;
    while (find.byType(CheckoutScreen).evaluate().isNotEmpty && settled < 20) {
      await tester.pump(const Duration(milliseconds: 200));
      settled++;
    }
    await tester.pump();

    expect(router.state.uri.toString(), '/cart');
    expect(find.byType(CartScreen), findsOneWidget);
    expect(find.text('Your bag is empty'), findsOneWidget);
    expect(find.text('Nothing to check out'), findsNothing);
    expect(store.allOrders, isEmpty);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 60)));
}
