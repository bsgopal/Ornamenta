import 'package:ecommerce_app/core/catalog_repository.dart';
import 'package:ecommerce_app/core/demo_catalog.dart';
import 'package:ecommerce_app/core/models/cms.dart';
import 'package:ecommerce_app/core/models/dynamic_category.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/home/home_layout.dart';
import 'package:ecommerce_app/features/home/home_tokens.dart';
import 'package:ecommerce_app/features/home/theme_presets.dart';
import 'package:ecommerce_app/features/main_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryCatalogRepo implements CatalogRepository {
  Map<String, Object?>? saved;

  @override
  Future<Map<String, Object?>?> read() async => saved;

  @override
  Future<void> write(Map<String, Object?> payload) async {
    saved = Map<String, Object?>.from(payload);
  }

  @override
  Future<void> clear() async {
    saved = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Home section full CRUD, duplicate, reorder and custom rendering work without hardcoding', () {
    final repo = _InMemoryCatalogRepo();
    final store = CommerceStore(repository: repo, seedDemoData: false);
    final standardIds = HomeLayout.standard().sections.map((s) => s.id).toList();

    // CREATE custom section beyond the 20 built-ins
    final createdId = store.createHomeSection(
      const HomeSectionContent(
        sectionId: 'festive_editorial',
        sectionName: 'Festive Kundan',
        title: 'Heirloom Gold Edit',
        templateId: 'bento_asymmetric',
        background: 'band',
      ),
      standardFallbackOrder: standardIds,
    );
    expect(store.homeSectionOrder.contains(createdId), isTrue);
    expect(store.homeSectionContentFor(createdId)?.templateId, 'bento_asymmetric');

    // DUPLICATE section
    final dupId = store.duplicateHomeSection(
      createdId,
      standardFallbackOrder: standardIds,
    );
    expect(dupId, isNotNull);
    expect(store.homeSectionOrder.contains(dupId!), isTrue);
    expect(store.homeSectionContentFor(dupId)?.sectionName, contains('Copy'));

    // REORDER drag simulation
    final oldIdx = store.homeSectionOrder.indexOf(dupId);
    store.reorderHomeSection(oldIdx, 1);
    expect(store.homeSectionOrder[1], dupId);

    // Custom section resolves automatically in storefront resolveHomeLayout
    final resolvedLayout = resolveHomeLayout(store);
    expect(resolvedLayout.sections.any((s) => s.id == createdId), isTrue);
    expect(resolvedLayout.sections.any((s) => s.id == dupId), isTrue);

    // DELETE custom section
    store.deleteHomeSection(dupId, isBuiltIn: false);
    expect(store.homeSectionOrder.contains(dupId), isFalse);
    expect(store.homeSectionContentFor(dupId), isNull);
  });

  test('Theme presets, token defaults (R10) and CMS round-trip preserve homeTokens key', () async {
    final repo = _InMemoryCatalogRepo();
    final store = CommerceStore(repository: repo, seedDemoData: false);

    // Unconfigured initially -> using default
    expect(store.homeTokens.isUsingDefault, isTrue);

    // Apply preset + rhythm background cycle
    final bridalPreset = kHomeThemePresets.firstWhere(
      (p) => p.id == 'royal_bridal_maroon',
    );
    store.applyHomeTokensPreset(bridalPreset, applyBackgroundCycle: true);
    expect(store.homeTokens.isUsingDefault, isFalse);
    expect(store.homeTokens.presetId, 'royal_bridal_maroon');

    // Allow coalesced _persist flush
    await Future<void>.delayed(const Duration(milliseconds: 800));
    expect(repo.saved, isNotNull);
    expect(repo.saved!.containsKey('homeTokens'), isTrue);

    // Reload into fresh store instance
    final reloaded = CommerceStore(repository: repo, seedDemoData: false);
    await reloaded.loadCms();
    expect(reloaded.homeTokens.presetId, 'royal_bridal_maroon');
    expect(
      reloaded.homeTokens.palette.accent?.toARGB32(),
      const Color(0xFF5D1322).toARGB32(),
    );

    // Revert back to default cleanly
    reloaded.resetHomeTokens();
    expect(reloaded.homeTokens.isUsingDefault, isTrue);
    final fallbackTokens = ResolvedHomeTokens.resolve(reloaded.homeTokens);
    expect(fallbackTokens.displayFont, isNotEmpty);

    // Three-tier rhythm (P1) & 5-act order (P2)
    expect(ResolvedHomeTokens.actForSection('hero'), 1);
    expect(ResolvedHomeTokens.actForSection('categories'), 2);
    expect(ResolvedHomeTokens.actForSection('newArrivals'), 3);
    expect(ResolvedHomeTokens.actForSection('bridal'), 4);
    expect(ResolvedHomeTokens.actForSection('recentlyViewed'), 5);
    expect(
      fallbackTokens.gapBetween('hero', 'categories', isMobile: false),
      fallbackTokens.groupGap,
    );
    expect(
      fallbackTokens.gapBetween('categories', 'collections', isMobile: false),
      fallbackTokens.sectionGap,
    );

    // Eyebrow, headerAlign & hideWhenEmpty round-trip (P3, P7, P10)
    const section = HomeSectionContent(
      sectionId: 'editorial_test',
      sectionName: 'Test Edit',
      eyebrow: 'SIGNATURE SERIES',
      headerAlign: 'center',
      hideWhenEmpty: false,
    );
    final restoredSection = HomeSectionContent.fromJson(section.toJson());
    expect(restoredSection.eyebrow, 'SIGNATURE SERIES');
    expect(restoredSection.headerAlign, 'center');
    expect(restoredSection.hideWhenEmpty, isFalse);
  });

  testWidgets('Empty hero section leaves zero top gap before Shop by Category', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final config = BusinessConfigProvider();
    await config.load();
    final store = CommerceStore(seedDemoData: true);
    store.setHeroSlides(const []);
    final auth = AuthProvider();

    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: const Scaffold(body: MainScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    final scrollView = find.byType(CustomScrollView);
    final categoriesSection = find.byKey(const Key('home-section-categories'));
    expect(scrollView, findsOneWidget);
    expect(categoriesSection, findsOneWidget);
    final scrollTop = tester.getTopLeft(scrollView).dy;
    final catTop = tester.getTopLeft(categoriesSection).dy;
    expect(
      (catTop - scrollTop).abs(),
      lessThanOrEqualTo(4.0),
      reason: 'Empty hero must collapse completely with 0px unwanted top gap',
    );
  });

  testWidgets(
    'Empty hero + empty bestsellers before categories leaves zero top gap on live store',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final config = BusinessConfigProvider();
      await config.load();
      final store = CommerceStore(seedDemoData: false);
      store.setHeroSlides(const []);
      store.ensureHomeOrder(const [
        'hero',
        'bestsellers',
        'categories',
        'footer',
      ]);
      final cat = config.config.categories.first;
      store.dynamicCategories.add(
        DynamicCategory(
          id: 'cat-1',
          name: cat,
          slug: cat.toLowerCase(),
        ),
      );
      store.seedProducts([
        DemoCatalog.build([cat]).first.copyWith(
          id: 'live-prod-1',
          ownerId: 'seller-1',
          stock: 3,
          inStock: true,
        ),
      ]);
      final auth = AuthProvider();

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
            ChangeNotifierProvider<CommerceStore>.value(value: store),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ],
          child: MaterialApp(
            theme: config.config.getTheme(),
            home: const Scaffold(body: MainScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      final scrollView = find.byType(CustomScrollView);
      final categoriesSection = find.byKey(const Key('home-section-categories'));
      expect(scrollView, findsOneWidget);
      expect(categoriesSection, findsOneWidget);
      final scrollTop = tester.getTopLeft(scrollView).dy;
      final catTop = tester.getTopLeft(categoriesSection).dy;
      expect(
        (catTop - scrollTop).abs(),
        lessThanOrEqualTo(4.0),
        reason:
            'Empty bestsellers ahead of categories must not add groupGap (88px) above Shop by Category',
      );
    },
  );
}
