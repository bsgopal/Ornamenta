import 'package:common_widgets/common_widgets.dart';
import 'package:ecommerce_app/core/demo_catalog.dart';
import 'package:ecommerce_app/core/models/cms.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/home/home_layout.dart';
import 'package:ecommerce_app/features/main_screen.dart';
import 'package:ecommerce_app/features/shell/site_footer.dart';
import 'package:ecommerce_app/widgets/editorial_showcase_box.dart';
import 'package:ecommerce_app/widgets/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/shop_harness.dart';

/// Phase 4 gate (§16.3): the home page is an ordered `home_layout` list whose
/// skeleton hands over to content, and every tile in the stack navigates to a
/// real §4.3 route.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sectionOrder = <String>[
    'hero',
    'categories',
    'collections',
    'occasion',
    'gifts',
    'newArrivals',
    'bestsellers',
    'trending',
    'metal',
    'price',
    'deals',
    'bridal',
    'completeLook',
    'details',
    'services',
    'about',
    'express',
    'recentlyViewed',
    'social',
    'footer',
  ];

  Future<BusinessConfigProvider> loadConfig() async {
    SharedPreferences.setMockInitialValues({});
    final provider = BusinessConfigProvider();
    await provider.load();
    return provider;
  }

  Widget wrap(
    Widget home,
    BusinessConfigProvider config,
    CommerceStore store,
    AuthProvider auth,
  ) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
        ChangeNotifierProvider<CommerceStore>.value(value: store),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ],
      child: MaterialApp(theme: config.config.getTheme(), home: home),
    );
  }

  testWidgets('skeleton hands over to every §6.1 section, in order', (
    tester,
  ) async {
    final config = await loadConfig();
    final demo = DemoCatalog.build(config.config.categories);
    final store = CommerceStore()
      ..seedProducts(demo)
      ..setHeroSlides([
        const HeroSlide(
          title: 'Heritage Edit',
          subtitle: 'Timeless craftsmanship',
          cta: 'Explore',
          location: '/catalogue',
          enabled: true,
        ),
      ])
      ..recordView(demo.first.id);
    final auth = AuthProvider();

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(const MainScreen(), config, store, auth));
    await tester.pump();

    expect(
      find.byKey(const Key('home-skeleton')),
      findsOneWidget,
      reason: '§6.3: the skeleton must paint before content',
    );
    expect(find.byType(EditorialShowcaseCarousel), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('home-skeleton')),
        matching: find.byType(SkeletonBox),
      ),
      findsWidgets,
    );

    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const Key('home-skeleton')), findsNothing);
    expect(find.byType(EditorialShowcaseCarousel), findsWidgets);

    expect(
      resolveHomeLayout(store).sections.map((s) => s.id).toList(),
      sectionOrder,
      reason: 'the standard layout is exactly the §6.1 sections in order',
    );

    final scrollable = find.byType(Scrollable).first;
    final seenIds = <String>[];
    String? prevId;
    for (final id in sectionOrder) {
      final section = find.byKey(Key('home-section-$id'));
      if (section.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          section,
          450,
          scrollable: scrollable,
          maxScrolls: 60,
        );
      }
      expect(section, findsOneWidget, reason: 'missing section $id');
      if (prevId != null) {
        final prevFinder = find.byKey(Key('home-section-$prevId'));
        if (prevFinder.evaluate().isNotEmpty) {
          expect(
            tester.getTopLeft(prevFinder).dy,
            lessThan(tester.getTopLeft(section).dy),
            reason: 'section $id is out of §6.1 order',
          );
        }
      }
      prevId = id;
      seenIds.add(id);
    }
    expect(find.byType(SiteFooter), findsOneWidget);
    expect(
      seenIds,
      sectionOrder,
      reason: 'all 20 standard sections rendered cleanly in order',
    );
  });

  testWidgets('a custom HomeLayout reorders sections', (tester) async {
    final config = await loadConfig();
    final demo = DemoCatalog.build(config.config.categories);
    final store = CommerceStore()
      ..seedProducts(demo)
      ..setHeroSlides([
        const HeroSlide(
          title: 'Heritage Edit',
          subtitle: 'Timeless craftsmanship',
          cta: 'Explore',
          location: '/catalogue',
          enabled: true,
        ),
      ])
      ..recordView(demo.first.id);
    final auth = AuthProvider();

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final layout = HomeLayout.standard().reorder(['about', 'price']);
    expect(layout.sections.take(2).map((section) => section.id), [
      'about',
      'price',
    ]);

    await tester.pumpWidget(
      wrap(MainScreen(layout: layout), config, store, auth),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final about = find.byKey(const Key('home-section-about'));
    final price = find.byKey(const Key('home-section-price'));
    final hero = find.byKey(const Key('home-section-hero'));
    expect(about, findsOneWidget);
    expect(price, findsOneWidget);
    expect(hero, findsOneWidget);
    expect(
      tester.getTopLeft(about).dy,
      lessThan(tester.getTopLeft(price).dy),
      reason: 'reorder() must honour the requested leading order',
    );
    expect(
      tester.getTopLeft(about).dy,
      lessThan(tester.getTopLeft(hero).dy),
      reason: 'reordered sections lead the stack',
    );
  });

  testWidgets('every home tile navigates to a real route', (tester) async {
    final (router, config, _) = await pumpShop(
      tester,
      viewport: const Size(390, 844),
    );

    Future<void> openHome() async {
      router.go('/app');
      // Router → Navigator page swap needs a frame before the popped route
      // starts its exit, and the exit needs its own timed frame to finish.
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      for (final element in find.byType(Scrollable).evaluate()) {
        final state = (element as StatefulElement).state;
        if (state is ScrollableState &&
            state.position.axis == Axis.vertical &&
            state.position.pixels != 0) {
          state.position.jumpTo(0);
        }
      }
      await tester.pump();
    }

    await openHome();
    expect(find.byKey(const Key('home-skeleton')), findsNothing);

    // Expand the SEO accordion up front so its five H3 links are in the tree.
    final aboutSection = find.byKey(const Key('home-section-about'));
    await tester.scrollUntilVisible(
      aboutSection,
      400,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 35,
    );
    await tester.pump();
    await tester.ensureVisible(aboutSection);
    final aboutToggle = find.text('Online Diamond Jewellery Store');
    if (aboutToggle.evaluate().isNotEmpty) {
      await tester.tap(aboutToggle);
      await tester.pump(const Duration(milliseconds: 400));
    }

    bool isTileKey(String value) => value.startsWith('home-tile:');

    final processed = <String>{};
    var guard = 0;
    var scrollOffset = 0.0;
    while (guard++ < 120) {
      await openHome();
      final homeScroll = find.byType(Scrollable).first;
      if (scrollOffset > 0) {
        await tester.drag(homeScroll, Offset(0, -scrollOffset));
        await tester.pump();
      }

      List<String> pending = [];
      for (var step = 0; step < 15; step++) {
        final keys = tester
            .widgetList(
              find.byWidgetPredicate(
                (widget) =>
                    widget.key is ValueKey<String> &&
                    isTileKey((widget.key as ValueKey<String>).value),
              ),
            )
            .map((widget) => (widget.key as ValueKey<String>).value)
            .toList();
        pending = keys.where((key) => !processed.contains(key)).toList();
        if (pending.isNotEmpty) break;
        scrollOffset += 480;
        await tester.drag(homeScroll, const Offset(0, -480));
        await tester.pump();
      }
      if (pending.isEmpty) break;

      final key = pending.first;
      final tile = find.byKey(ValueKey<String>(key)).first;
      if (tile.evaluate().isEmpty) {
        // A carousel page swapped underneath us — it is re-collected on the
        // next round when its page comes back around.
        continue;
      }

      final parts = key.substring('home-tile:'.length).split('|');
      final sectionId = parts[0];
      final route = parts.sublist(2).join('|');

      final section = find.byKey(Key('home-section-$sectionId'));
      expect(section, findsOneWidget, reason: 'tile $key has no section');
      await tester.ensureVisible(section);
      await tester.pump();
      await tester.ensureVisible(tile);
      await tester.pump();

      // A previous route's exit (or a carousel page change) can still be
      // covering the tile; give in-flight animations timed frames to settle
      // until the hit test actually reaches it.
      for (var attempt = 0; attempt < 4; attempt++) {
        if (tile.evaluate().isEmpty) break;
        final target = tester.renderObject(tile);
        final hit = tester.hitTestOnBinding(tester.getCenter(tile));
        if (hit.path.any((entry) => entry.target == target)) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 500));
        await tester.ensureVisible(tile);
        await tester.pump();
      }
      if (tile.evaluate().isEmpty) continue;

      await tester.tap(tile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull, reason: 'tapping $key threw');
      expect(
        router.state.uri.toString(),
        route,
        reason: 'tile $key did not open $route',
      );
      processed.add(key);
    }
    expect(processed, isNotEmpty);
    expect(processed.length, greaterThanOrEqualTo(20));

    // The category circles carry their own carousel keys, so they are walked
    // by label: whichever page of the rail is on screen must navigate.
    var categoryTaps = 0;
    for (final category in config.config.categories) {
      await openHome();
      final section = find.byKey(const Key('home-section-categories'));
      if (section.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          section,
          400,
          scrollable: find.byType(Scrollable).first,
          maxScrolls: 15,
        );
      }
      await tester.ensureVisible(section);
      await tester.pump();

      final circle = find.descendant(
        of: section,
        matching: find.text(category),
      );
      if (circle.evaluate().isEmpty) continue;
      await tester.ensureVisible(circle.first);
      await tester.pump();

      await tester.tap(circle.first, warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull, reason: 'tapping $category');
      expect(
        router.state.uri.toString(),
        '/catalogue?category=${Uri.encodeQueryComponent(category)}',
        reason: 'category $category opened the wrong listing',
      );
      categoryTaps++;
    }
    expect(categoryTaps, greaterThan(0));

    // A product card deep in the bestsellers rail lands on its PDP.
    await openHome();
    final bestsellers = find.byKey(const Key('home-section-bestsellers'));
    if (bestsellers.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        bestsellers,
        450,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 30,
      );
    }
    await tester.ensureVisible(bestsellers);
    await tester.pump();
    final cards = find.descendant(
      of: bestsellers,
      matching: find.byType(ProductCard),
    );
    expect(cards, findsWidgets);
    await tester.ensureVisible(cards.first);
    await tester.pump();
    await tester.tap(cards.first, warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(router.state.uri.toString(), startsWith('/product/'));
  });
}
