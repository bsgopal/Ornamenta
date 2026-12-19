import 'package:common_widgets/common_widgets.dart';
import 'package:ecommerce_app/core/demo_catalog.dart';
import 'package:ecommerce_app/core/models/cms.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/home/home_sections.dart';
import 'package:ecommerce_app/features/product/screens/product_detail_screen.dart';
import 'package:ecommerce_app/features/shell/app_header.dart';
import 'package:ecommerce_app/features/shell/bottom_bar.dart';
import 'package:ecommerce_app/widgets/product_review_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('HeroSlide and HomeSectionContent round-trip imageFit, theme and customItems', () {
    const slide = HeroSlide(
      title: 'Emerald Solitaires',
      subtitle: 'Pure diamond brilliance',
      cta: 'Shop Solitaires',
      location: '/catalogue?category=Solitaire',
      imageUrl: '/api/images/abc',
      imageFit: 'contain',
      themeFormat: 'emerald',
    );
    final restoredSlide = HeroSlide.fromJson(slide.toJson());
    expect(restoredSlide.imageFit, 'contain');
    expect(restoredSlide.themeFormat, 'emerald');

    const content = HomeSectionContent(
      sectionId: 'gifts',
      sectionName: 'Curated Style Edit',
      imageFit: 'contain',
      themeFormat: 'sapphire',
      customItems: [
        HomeCustomItem(
          label: 'Custom Studs',
          route: '/catalogue?category=Earrings',
          imageUrl: '/api/images/studs',
          group: 'For Her',
        ),
        HomeCustomItem(
          label: 'Royal Signet',
          route: '/catalogue?category=Rings',
          imageUrl: '/api/images/signet',
          group: 'For Him',
        ),
      ],
    );
    final restored = HomeSectionContent.fromJson(content.toJson());
    expect(restored.imageFit, 'contain');
    expect(restored.themeFormat, 'sapphire');
    expect(restored.customItems.length, 2);
    expect(restored.customItems[0].group, 'For Her');
    expect(restored.customItems[1].label, 'Royal Signet');
  });

  testWidgets('Luxury AppHeader renders cleanly on 320px mobile and 1440px desktop', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final auth = AuthProvider();
    final config = BusinessConfigProvider();
    await config.load();
    final store = CommerceStore(seedDemoData: false)
      ..setHomeSectionContent(
        const HomeSectionContent(
          sectionId: 'announcement',
          title: 'VIP Free Insured Delivery | Lifetime Buyback',
          route: '/catalogue',
        ),
      );
    final erp = ErpStore();

    Widget buildHeaderApp(String initialPath) {
      final router = GoRouter(
        initialLocation: initialPath,
        routes: [
          GoRoute(
            path: '/app',
            builder: (_, _) => Scaffold(
              body: Column(
                children: [
                  AppHeader(onMenu: () {}),
                  const Expanded(child: SizedBox()),
                ],
              ),
              bottomNavigationBar: BottomBar(
                selectedIndex: 0,
                onSelect: (_) {},
                cartCount: 2,
              ),
            ),
          ),
        ],
      );
      return MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: config),
          ChangeNotifierProvider.value(value: store),
          ChangeNotifierProvider.value(value: erp),
        ],
        child: MaterialApp.router(routerConfig: router),
      );
    }

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildHeaderApp('/app'));
    await tester.pumpAndSettle();
    expect(find.text('VIP Free Insured Delivery'), findsOneWidget);
    expect(find.text('Lifetime Buyback'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppHeader),
        matching: find.text('Custom Orders'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpWidget(buildHeaderApp('/app'));
    await tester.pumpAndSettle();
    expect(find.text('Custom'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Kaarigar workbench mode hides storefront Tier 2 sub-navigation strip.
    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: config),
          ChangeNotifierProvider.value(value: store),
          ChangeNotifierProvider.value(value: erp),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                AppHeader(onMenu: () {}, showSubNav: false),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Jewellery Catalogue'), findsNothing);
    expect(find.text('Custom Orders'), findsNothing);
    expect(find.text('Coupons'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HeroCarousel, CollectionsRail, and GiftSplit support mobile auto-fit and customization', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final auth = AuthProvider();
    final config = BusinessConfigProvider();
    await config.load();
    final store = CommerceStore()
      ..seedProducts(DemoCatalog.build(config.config.categories))
      ..setHeroSlides([
        const HeroSlide(
          title: 'Handcrafted Diamond Cutouts',
          subtitle: 'Transparent PNG showcase',
          cta: 'Explore Studio',
          location: '/catalogue',
          themeFormat: 'emerald',
          imageFit: 'contain',
          desktopHeight: 380,
          mobileHeight: 240,
        ),
        const HeroSlide(
          title: 'Second Slide',
          subtitle: 'Midnight edit',
          cta: 'View All',
          location: '/catalogue',
          themeFormat: 'midnight',
        ),
      ])
      ..setHomeSectionContent(
        const HomeSectionContent(
          sectionId: 'heroPromises',
          customItems: [
            HomeCustomItem(label: 'Zero Making Fee Deal'),
            HomeCustomItem(label: 'BIS 916 Pure'),
          ],
        ),
      )
      ..setHomeSectionContent(
        const HomeSectionContent(
          sectionId: 'collections',
          sectionName: 'Curated Studio Line',
          cta: 'Explore Piece',
          imageFit: 'contain',
        ),
      )
      ..setHomeSectionContent(
        const HomeSectionContent(
          sectionId: 'gifts',
          sectionName: 'Style Showcase',
          customItems: [
            HomeCustomItem(label: 'Chokers', group: 'For Her', route: '/catalogue'),
            HomeCustomItem(label: 'Kadas', group: 'For Him', route: '/catalogue'),
          ],
        ),
      );

    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: config),
          ChangeNotifierProvider.value(value: store),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: const [
                  HeroBanner(),
                  SizedBox(height: 16),
                  ExpressStrip(),
                  SizedBox(height: 16),
                  CollectionsRail(),
                  SizedBox(height: 16),
                  GiftSplit(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Handcrafted Diamond Cutouts'), findsOneWidget);
    expect(find.text('Curated Studio Line'), findsOneWidget);
    expect(find.text('Style Showcase'), findsOneWidget);
    expect(find.text('Chokers'), findsOneWidget);
    expect(find.text('Kadas'), findsNothing);

    await tester.ensureVisible(find.text('For Him'));
    await tester.tap(find.text('For Him'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Kadas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('HomeCustomItem and HomeSectionContent round-trip box layout, shapes, and weights', () {
    const content = HomeSectionContent(
      sectionId: 'categories',
      sectionName: 'Curated Categories',
      cardStyle: 'box_collage',
      boxArrangement: 'square_bento_5',
      desktopColumns: 5,
      mobileColumns: 2,
      imageWidth: 720,
      imageHeight: 720,
      showPriceOnEditorial: false,
      customItems: [
        HomeCustomItem(
          label: 'Bridal',
          cta: 'Explore Now',
          shape: 'arch',
          imageFit: 'contain',
          widthWeight: 2.0,
          imageUrl: '/api/images/slot1',
        ),
        HomeCustomItem(
          label: 'Rings',
          shape: 'circle',
          widthWeight: 1.0,
          imageUrl: '/api/images/slot2',
        ),
        HomeCustomItem(
          label: 'Necklaces',
          shape: 'pill',
          widthWeight: 1.25,
          imageUrl: '/api/images/slot3',
        ),
      ],
    );
    final restored = HomeSectionContent.fromJson(content.toJson());
    expect(restored.cardStyle, 'box_collage');
    expect(restored.boxArrangement, 'square_bento_5');
    expect(restored.desktopColumns, 5);
    expect(restored.mobileColumns, 2);
    expect(restored.showPriceOnEditorial, isFalse);
    expect(restored.customItems.length, 3);
    expect(restored.customItems[0].shape, 'arch');
    expect(restored.customItems[0].widthWeight, 2.0);
    expect(restored.customItems[0].cta, 'Explore Now');
    expect(restored.customItems[1].shape, 'circle');
    expect(restored.customItems[2].shape, 'pill');
  });

  testWidgets('ShopByCategory, NewArrivalsRail, and 5-shape Designer Box auto-fit on 320px mobile and desktop', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final auth = AuthProvider();
    final config = BusinessConfigProvider();
    await config.load();
    final store = CommerceStore()
      ..seedProducts(DemoCatalog.build(config.config.categories))
      ..setHomeSectionContent(
        const HomeSectionContent(
          sectionId: 'deals',
          sectionName: '5-Shape Designer Box',
          cardStyle: 'box_collage',
          boxArrangement: 'square_bento_5',
          imageWidth: 720,
          imageHeight: 720,
          customItems: [
            HomeCustomItem(label: 'Slot 1', shape: 'arch', widthWeight: 1.5, route: '/catalogue'),
            HomeCustomItem(label: 'Slot 2', shape: 'circle', widthWeight: 1.0, route: '/catalogue'),
            HomeCustomItem(label: 'Slot 3', shape: 'square', widthWeight: 1.0, route: '/catalogue'),
            HomeCustomItem(label: 'Slot 4', shape: 'pill', widthWeight: 1.25, route: '/catalogue'),
            HomeCustomItem(label: 'Slot 5', shape: 'pentagon', widthWeight: 1.0, route: '/catalogue'),
          ],
        ),
      );

    Widget buildTestPage() => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: config),
        ChangeNotifierProvider.value(value: store),
      ],
      child: MaterialApp(
        theme: config.config.getTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: const [
                ShopByCategory(),
                SizedBox(height: 16),
                NewArrivalsRail(),
                SizedBox(height: 16),
                WholesaleDealsRail(),
              ],
            ),
          ),
        ),
      ),
    );

    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildTestPage());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Shop by Category'), findsOneWidget);
    expect(find.text('New Arrivals'), findsOneWidget);
    expect(find.text('Shop Now'), findsWidgets);
    expect(find.text('View All Products'), findsOneWidget);
    final categoryList = tester.widget<ListView>(
      find.descendant(
        of: find.byType(ShopByCategory),
        matching: find.byType(ListView),
      ),
    );
    expect(categoryList.scrollDirection, Axis.horizontal);
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpWidget(buildTestPage());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('ProductDetailScreen shows Back button, right-side hover zoom popup, and customer reviews', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final auth = AuthProvider();
    final config = BusinessConfigProvider();
    await config.load();
    final demo = DemoCatalog.build(config.config.categories);
    final product = demo.first;
    final store = CommerceStore()
      ..seedProducts(demo)
      ..addOrUpdateProductReview(
        productId: product.id,
        rating: 5,
        comment: 'Crisp prong setting and fast insured dispatch.',
        authorName: 'Ananya Jewels',
        verifiedPurchase: true,
      );

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: config),
          ChangeNotifierProvider.value(value: store),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: ProductDetailScreen(productId: product.id),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const ValueKey('product-detail-back')), findsOneWidget);
    expect(find.text('CUSTOMER REVIEWS & RATINGS'), findsOneWidget);
    expect(find.text('Buyer Ratings & Feedback'), findsOneWidget);
    expect(find.text('Verified Purchase'), findsOneWidget);
    expect(
      find.text('Crisp prong setting and fast insured dispatch.'),
      findsOneWidget,
    );

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    final galleryBox = tester.getRect(find.byType(ProductHoverZoomGallery));
    await gesture.moveTo(galleryBox.center);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('2.6× High-Detail Focus'), findsOneWidget);

    await gesture.moveTo(const Offset(10, 10));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('2.6× High-Detail Focus'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
