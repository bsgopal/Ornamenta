import 'package:ecommerce_app/core/demo_catalog.dart';
import 'package:ecommerce_app/core/models/cms.dart';
import 'package:ecommerce_app/core/models/erp_models.dart';
import 'package:ecommerce_app/core/models/notification.dart';
import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/product.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/home/home_layout.dart';
import 'package:ecommerce_app/features/home/home_sections.dart';
import 'package:ecommerce_app/features/owner/screens/owner_categories_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_collections_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_coupons_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_customers_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_dashboard_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_gold_rate_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_home_builder_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_order_detail_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_orders_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_product_form_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_products_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:common_widgets/common_widgets.dart';

/// Same viewport sweep for the seller console: the dashboard, inventory,
/// listing form and fulfilment queue all have to fit from a 320px phone up to
/// a tablet without a single overflow stripe.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const viewports = <String, Size>{
    'small phone 320x568': Size(320, 568),
    'phone 360x800': Size(360, 800),
    'mobile 390x844': Size(390, 844),
    'landscape 640x360': Size(640, 360),
    'tablet 768x1024': Size(768, 1024),
    'tablet 1024x1366': Size(1024, 1366),
    'desktop 1440x900': Size(1440, 900),
  };

  testWidgets('store-backed owner screens render cleanly at every viewport', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final config = BusinessConfigProvider();
    await config.load();

    final auth = AuthProvider();
    late String ownerId;
    await tester.runAsync(() async {
      auth.signInAsDemo(UserRole.owner);
      await auth.flush();
    });
    ownerId = auth.user?.id ?? '';

    final store = CommerceStore()
      ..seedProducts(DemoCatalog.build(config.config.categories));

    // One listing the signed-in seller owns, and one order against it, so the
    // inventory and fulfilment screens are not rendered empty.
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
    store.pushNotification(
      AppNotification(
        id: 'ntf-owner-render-1',
        type: NotificationType.orderPlaced,
        title: 'New order',
        body: 'Order ${order?.id ?? ''} needs packing',
        audienceId: ownerId,
        createdAt: DateTime(2026, 9, 26),
      ),
    );

    final screens = <String, Widget>{
      'OwnerDashboardScreen': const OwnerDashboardScreen(),
      'OwnerProductsScreen': const OwnerProductsScreen(),
      'OwnerProductFormScreen (new)': const OwnerProductFormScreen(
        productId: null,
      ),
      'OwnerProductFormScreen (edit)': OwnerProductFormScreen(
        productId: listing.id,
      ),
      'OwnerOrdersScreen': const OwnerOrdersScreen(),
      'OwnerOrderDetailScreen': OwnerOrderDetailScreen(
        orderId: order?.id ?? '',
      ),
      'OwnerCategoriesScreen': const OwnerCategoriesScreen(),
      'OwnerCollectionsScreen': const OwnerCollectionsScreen(),
      'OwnerHomeBuilderScreen': const OwnerHomeBuilderScreen(),
      'OwnerCouponsScreen': const OwnerCouponsScreen(),
      'OwnerGoldRateScreen': const OwnerGoldRateScreen(),
      'OwnerCustomersScreen': const OwnerCustomersScreen(),
    };

    final failures = <String>[];

    Future<void> render(String label, Widget child) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
            ChangeNotifierProvider<CommerceStore>.value(value: store),
            ChangeNotifierProvider<ErpStore>(create: (_) => ErpStore()),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ],
          child: MaterialApp(theme: config.config.getTheme(), home: child),
        ),
      );
      await tester.pump();

      final error = tester.takeException();
      if (error != null) failures.add('$label: $error');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }

    for (final viewport in viewports.entries) {
      tester.view.physicalSize = viewport.value;
      tester.view.devicePixelRatio = 1.0;

      for (final screen in screens.entries) {
        await render('${screen.key} @ ${viewport.key}', screen.value);
      }
    }

    // The zero-state artwork is its own layout, so render it too.
    final blank = CommerceStore();
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    for (final entry in {
      'OwnerDashboardScreen (empty)': const OwnerDashboardScreen(),
      'OwnerProductsScreen (empty)': const OwnerProductsScreen(),
      'OwnerOrdersScreen (empty)': const OwnerOrdersScreen(),
    }.entries) {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
            ChangeNotifierProvider<CommerceStore>.value(value: blank),
            ChangeNotifierProvider<ErpStore>(create: (_) => ErpStore()),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ],
          child: MaterialApp(
            theme: config.config.getTheme(),
            home: entry.value,
          ),
        ),
      );
      await tester.pump();
      final error = tester.takeException();
      if (error != null) failures.add('${entry.key}: $error');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();

    expect(failures, isEmpty, reason: failures.join('\n'));
  }, timeout: const Timeout(Duration(seconds: 180)));

  testWidgets('wide stock media panel has its own vertical scroll', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1280, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final config = BusinessConfigProvider();
    await config.load();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>(
            create: (_) => CommerceStore(seedDemoData: false),
          ),
          ChangeNotifierProvider<ErpStore>(create: (_) => ErpStore()),
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: const OwnerProductFormScreen(productId: null),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final mediaPanel = find.byKey(
      const ValueKey('owner-product-form-media-scroll'),
    );
    expect(mediaPanel, findsOneWidget);
    final panelScrollable = find.descendant(
      of: mediaPanel,
      matching: find.byType(Scrollable),
    );
    expect(panelScrollable, findsOneWidget);
    expect(
      tester.state<ScrollableState>(panelScrollable).position.maxScrollExtent,
      greaterThan(0),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home Builder can feature a collection in a live hero banner', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final config = BusinessConfigProvider();
    await config.load();
    final store = CommerceStore(seedDemoData: false)
      ..seedProducts(DemoCatalog.build(config.config.categories))
      ..upsertCollection(
        const ShopCollection(
          id: 'bridal-edit',
          name: 'Bridal Edit',
          route: '/collection/bridal-edit',
          imageUrl: 'https://example.test/bridal-edit.jpg',
        ),
      );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: const OwnerHomeBuilderScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Add promotional banner'),
      320,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Add promotional banner'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('hero-collection-selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('bridal-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('hero-max-width')),
      '2400',
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
          .onPressed,
      isNull,
    );
    await tester.enterText(
      find.byKey(const ValueKey('hero-max-width')),
      '1100',
    );
    await tester.enterText(
      find.byKey(const ValueKey('hero-desktop-height')),
      '360',
    );
    await tester.enterText(
      find.byKey(const ValueKey('hero-mobile-height')),
      '280',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    final banner = store.heroSlides!.last;
    expect(banner.collectionId, 'bridal-edit');
    expect(banner.location, '/collection/bridal-edit');
    expect(banner.productId, isEmpty);
    expect(HeroSlide.fromJson(banner.toJson()).collectionId, 'bridal-edit');
    expect(banner.maxWidth, 1100);
    expect(banner.desktopHeight, 360);
    expect(banner.mobileHeight, 280);

    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, _) => Scaffold(
            body: HeroCarousel(products: store.shopProducts.take(1).toList()),
          ),
        ),
        GoRoute(
          path: '/collection/bridal-edit',
          builder: (_, _) =>
              const Scaffold(body: Text('Collection destination reached')),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
        ],
        child: MaterialApp.router(
          theme: config.config.getTheme(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(PageView)).width, 1100);
    expect(tester.getSize(find.byType(PageView)).height, 360);
    expect(
      tester.widget<ProductImageTile>(find.byType(ProductImageTile)).url,
      'https://example.test/bridal-edit.jpg',
    );
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(PageView)).width, lessThanOrEqualTo(390));
    expect(tester.getSize(find.byType(PageView)).height, 280);
    await tester.tap(find.text('Shop now'));
    await tester.pumpAndSettle();
    expect(find.text('Collection destination reached'), findsOneWidget);
    expect(tester.takeException(), isNull);
    router.dispose();
  });

  testWidgets('Home Builder still links a banner to a product', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final config = BusinessConfigProvider();
    await config.load();
    final store = CommerceStore()
      ..seedProducts(DemoCatalog.build(config.config.categories));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: const OwnerHomeBuilderScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Add promotional banner'),
      320,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Add promotional banner'));
    await tester.pumpAndSettle();

    final product = store.shopProducts.first;
    await tester.tap(find.byKey(const ValueKey('hero-product-selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(product.id)));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    final banner = store.heroSlides!.last;
    expect(banner.productId, product.id);
    expect(banner.collectionId, isEmpty);
    expect(banner.location, '/product/${product.id}');
    expect(banner.imageUrl, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Home Builder curates built-in stock with a square responsive frame',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1024, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final config = BusinessConfigProvider();
      await config.load();
      final stock = Product(
        id: 'curated-stock',
        name: 'Curated stock',
        brand: 'Aurelle',
        category: config.config.categories.first,
        sku: 'CURATED-001',
        price: 100,
        mrp: 120,
        rating: 5,
        reviewCount: 1,
        images: const [],
        icon: Icons.diamond_outlined,
        inStock: true,
        stock: 5,
        isPublished: true,
      );
      final store = CommerceStore(seedDemoData: false)..seedProducts([stock]);
      final erp = ErpStore()
        ..stockRows.add(
          ErpStockRowModel(
            id: 'legacy-stock-row-id',
            sku: stock.sku,
            name: stock.name,
            metal: 'Gold',
            purity: '22K',
            onHand: stock.stock,
            createdAt: DateTime(2026),
          ),
        );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
            ChangeNotifierProvider<CommerceStore>.value(value: store),
            ChangeNotifierProvider<ErpStore>.value(value: erp),
          ],
          child: MaterialApp(
            theme: config.config.getTheme(),
            home: const OwnerHomeBuilderScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final editBtn = find.byKey(
        const ValueKey('home-section-edit-bestsellers'),
      );
      await tester.scrollUntilVisible(
        editBtn,
        280,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(editBtn);
      await tester.tap(editBtn);
      await tester.pumpAndSettle();

      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();

      expect(find.text('Product frame format'), findsOneWidget);
      expect(find.text('Product frame size'), findsOneWidget);
      expect(find.text('Product frame effect'), findsOneWidget);
      expect(find.textContaining('Square · 1:1'), findsOneWidget);
      final frameEffectTop = tester
          .getTopLeft(find.text('Product frame effect'))
          .dy;

      final dialogScroll = find
          .descendant(
            of: find.byKey(
              const ValueKey('home-edit-section-scroll-bestsellers'),
            ),
            matching: find.byType(Scrollable),
          )
          .first;
      final useProductsBtn = find.byKey(
        const ValueKey('home-use-selected-products-bestsellers'),
      );
      await tester.scrollUntilVisible(
        useProductsBtn,
        240,
        scrollable: dialogScroll,
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(useProductsBtn).dy, greaterThan(frameEffectTop));
      await tester.tap(useProductsBtn);
      await tester.pumpAndSettle();

      final chooseStockBtn = find.byKey(
        const ValueKey('home-choose-stock-bestsellers'),
      );
      await tester.ensureVisible(chooseStockBtn);
      await tester.pumpAndSettle();
      await tester.tap(chooseStockBtn);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('home-stock-list-bestsellers')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('home-stock-curated-stock')),
        findsOneWidget,
      );
      expect(find.textContaining('Published'), findsOneWidget);

      final searchField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Search stock',
      );
      await tester.enterText(searchField, stock.sku);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining(stock.sku).last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('home-stock-picker-apply')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Button label (optional)'),
        -240,
        scrollable: dialogScroll,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Insert emoji').last);
      await tester.tap(find.byTooltip('Insert emoji').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('💎'));
      await tester.pumpAndSettle();

      final saveButton = find.widgetWithText(FilledButton, 'Save');
      expect(tester.getRect(saveButton).bottom, lessThanOrEqualTo(844));
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      final content = store.homeSectionContentFor('bestsellers')!;
      expect(content.productIds, [stock.id]);
      expect(content.productFrameFormat, 'square');
      expect(content.productFrameSize, 'standard');
      expect(content.productFrameEffect, 'none');
      expect(content.cta, contains('💎'));
      expect(
        store.homeProductsFor('bestsellers').map((product) => product.id),
        [stock.id],
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Home Builder banner editor fits a narrow phone viewport', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final config = BusinessConfigProvider();
    await config.load();
    final store = CommerceStore(seedDemoData: false);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: const OwnerHomeBuilderScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Builder initial layout');
    await tester.scrollUntilVisible(
      find.text('Add promotional banner'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull, reason: 'Builder after scroll');
    await tester.tap(find.text('Add promotional banner'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('hero-max-width')), findsOneWidget);
    expect(find.byKey(const ValueKey('hero-mobile-height')), findsOneWidget);
    final dialogError = tester.takeException();
    if (dialogError is FlutterError) {
      for (final diagnostic in dialogError.diagnostics) {
        debugPrint(diagnostic.toStringDeep());
      }
    }
    expect(dialogError, isNull);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Removing a home section preserves content and can restore it', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final config = BusinessConfigProvider();
    await config.load();
    final store = CommerceStore(seedDemoData: false)
      ..setHomeSectionContent(
        const HomeSectionContent(
          sectionId: 'deals',
          displayMode: 'products',
          title: 'Curated pieces',
          productIds: ['prod-1'],
        ),
      );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: const OwnerHomeBuilderScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-section-delete-deals')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Remove section'));
    await tester.pumpAndSettle();

    expect(store.homeSectionHidden, contains('deals'));
    expect(store.homeSectionContentFor('deals')?.title, 'Curated pieces');
    expect(
      resolveHomeLayout(store).sections.any((section) => section.id == 'deals'),
      isFalse,
    );

    await tester.tap(find.byKey(const ValueKey('home-section-delete-deals')));
    await tester.pumpAndSettle();
    expect(store.homeSectionHidden, isNot(contains('deals')));
    expect(store.homeSectionContentFor('deals')?.title, 'Curated pieces');
    expect(
      resolveHomeLayout(store).sections.any((section) => section.id == 'deals'),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });
}
