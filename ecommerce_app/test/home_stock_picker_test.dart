import 'package:ecommerce_app/core/models/erp_models.dart';
import 'package:ecommerce_app/core/product.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/owner/screens/owner_home_builder_screen.dart';
import 'package:ecommerce_app/features/owner/widgets/home_stock_picker_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Product _makeProduct(int i, {String category = 'Rings', bool published = true}) {
  final idx = i.toString().padLeft(4, '0');
  return Product(
    id: 'prod-$idx',
    name: 'Heirloom Piece $idx',
    brand: 'Aurelle',
    category: category,
    sku: 'SKU-$idx',
    price: 12000 + i * 10,
    mrp: 15000 + i * 10,
    rating: 4.8,
    reviewCount: 4,
    images: const [],
    icon: Icons.diamond_outlined,
    inStock: true,
    stock: 5,
    isPublished: published,
  );
}

ErpStockRowModel _makeStockRow(Product product, {String? idOverride}) {
  return ErpStockRowModel(
    id: idOverride ?? product.id,
    sku: product.sku,
    name: product.name,
    metal: 'Gold',
    purity: '22K',
    onHand: product.stock,
    createdAt: DateTime(2026),
  );
}

Future<void> _scrollRowIntoView(
  WidgetTester tester,
  Finder target, {
  double maxBottom = 760,
}) async {
  final outerScroll = find
      .descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      )
      .first;
  for (var i = 0; i < 16; i++) {
    if (target.evaluate().isNotEmpty &&
        tester.getRect(target).bottom <= maxBottom) {
      break;
    }
    await tester.drag(outerScroll, const Offset(0, -260));
    await tester.pumpAndSettle();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('HomeStockLoader caches by revision and migrates legacy stock IDs', () {
    final p1 = _makeProduct(1);
    final p2 = _makeProduct(2);
    final store = CommerceStore(seedDemoData: false)..seedProducts([p1, p2]);
    final erp = ErpStore()
      ..stockRows.add(_makeStockRow(p1, idOverride: 'legacy-row-1'));
    final loader = HomeStockLoader();

    final first = loader.load(store, erp);
    expect(loader.debugBuildCount, 1);
    expect(first.length, 2);
    expect(first.firstWhere((o) => o.id == p1.id).hasStockRow, isTrue);
    expect(first.firstWhere((o) => o.id == p2.id).hasStockRow, isFalse);

    // Identical revision -> cache hit.
    final second = loader.load(store, erp);
    expect(loader.debugBuildCount, 1);
    expect(identical(first, second), isTrue);

    // Changing stockRows + bumping stockRowsRevision invalidates cache.
    erp.stockRows.add(_makeStockRow(p2));
    erp.stockRowsRevision += 1;
    final third = loader.load(store, erp);
    expect(loader.debugBuildCount, 2);
    expect(third.every((o) => o.hasStockRow), isTrue);

    // Legacy ID migration remaps stockRow.id -> product.id.
    final selected = {'legacy-row-1'};
    HomeStockLoader.migrateLegacyIds(selected, third);
    expect(selected, {p1.id});
  });

  test('HomeStockVerdict computes EMPTY, MOCK, PARTIAL, and LIVE accurately', () {
    HomeStockOption opt(String id, bool hasRow) => HomeStockOption(
      id: id,
      name: 'Item $id',
      sku: 'SKU-$id',
      brand: 'Aurelle',
      category: 'Rings',
      isPublished: true,
      isAvailable: true,
      onHand: 3,
      hasStockRow: hasRow,
      searchBlob: 'item $id sku-$id aurelle rings',
    );

    final empty = HomeStockVerdict.compute(
      const [],
      selectedIds: const {},
      seedDemoData: false,
    );
    expect(empty.kind, HomeStockSourceKind.empty);
    expect(empty.badgeLabel, '○ EMPTY');

    final live = HomeStockVerdict.compute(
      [opt('1', true), opt('2', true)],
      selectedIds: {'1'},
      seedDemoData: false,
    );
    expect(live.kind, HomeStockSourceKind.live);
    expect(live.badgeLabel, '● LIVE — Postgres');
    expect(live.inTable, 2);
    expect(live.orphan, 0);
    expect(live.selected, 1);

    final partial = HomeStockVerdict.compute(
      [opt('1', true), opt('2', false)],
      selectedIds: {'1'},
      seedDemoData: false,
    );
    expect(partial.kind, HomeStockSourceKind.partial);
    expect(partial.badgeLabel, '● PARTIAL — Mixed DB');
    expect(partial.inTable, 1);
    expect(partial.orphan, 1);

    final mockSeed = HomeStockVerdict.compute(
      [opt('1', true)],
      selectedIds: const {},
      seedDemoData: true,
    );
    expect(mockSeed.kind, HomeStockSourceKind.mock);
    expect(mockSeed.badgeLabel, '● MOCK — demo data');

    final mockNoRows = HomeStockVerdict.compute(
      [opt('1', false)],
      selectedIds: const {},
      seedDemoData: false,
    );
    expect(mockNoRows.kind, HomeStockSourceKind.mock);
  });

  testWidgets(
    'Built-in section opens with 0 stock builds, lazy-loads on products toggle, and keeps cache',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(900, 960);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final config = BusinessConfigProvider();
      await config.load();
      final p1 = _makeProduct(1, category: config.config.categories.first);
      final store = CommerceStore(seedDemoData: false)..seedProducts([p1]);
      final erp = ErpStore()..stockRows.add(_makeStockRow(p1));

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
      await _scrollRowIntoView(tester, editBtn, maxBottom: 880);
      await tester.tap(editBtn);
      await tester.pumpAndSettle();

      // Zero stock work on open when displayMode == 'default'.
      expect(OwnerHomeBuilderScreen.debugLastStockBuildCount, 0);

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
      expect(
        find.byKey(const ValueKey('home-stock-zone-collapsed-bestsellers')),
        findsOneWidget,
      );

      // Flip to 'products' -> loads once, Save disabled until >= 1 item selected (W11).
      await tester.tap(useProductsBtn);
      await tester.pumpAndSettle();
      expect(OwnerHomeBuilderScreen.debugLastStockBuildCount, 1);
      expect(
        find.byKey(const ValueKey('home-stock-zone-expanded-bestsellers')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('home-stock-verdict-card')),
        findsOneWidget,
      );
      expect(find.textContaining('● LIVE — Postgres'), findsOneWidget);
      final saveDisabled = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Save'),
      );
      expect(saveDisabled.onPressed, isNull);

      // Scroll back up, switch back to 'Built-in section' -> cache preserved (still 1).
      await tester.scrollUntilVisible(
        find.text('Storefront content'),
        -240,
        scrollable: dialogScroll,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Selected products').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Built-in section').last);
      await tester.pumpAndSettle();
      expect(OwnerHomeBuilderScreen.debugLastStockBuildCount, 1);

      final saveEnabled = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Save'),
      );
      expect(saveEnabled.onPressed, isNotNull);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Single-scroll editor keeps Zones A/B/C reachable at 1250 items and flags orphaned stock rows',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final config = BusinessConfigProvider();
      await config.load();
      final category = config.config.categories.first;
      final products = [
        for (var i = 0; i < 1250; i++) _makeProduct(i, category: category),
      ];
      final store = CommerceStore(seedDemoData: false)..seedProducts(products);
      final erp = ErpStore()
        ..stockRows.addAll([
          for (var i = 1; i < products.length; i++) _makeStockRow(products[i]),
        ]);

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
      await _scrollRowIntoView(tester, editBtn, maxBottom: 780);
      await tester.tap(editBtn);
      await tester.pumpAndSettle();

      final dialogScroll = find
          .descendant(
            of: find.byKey(
              const ValueKey('home-edit-section-scroll-bestsellers'),
            ),
            matching: find.byType(Scrollable),
          )
          .first;

      // Reach Zones A/B/C controls smoothly with pinned Save button visible.
      await tester.scrollUntilVisible(
        find.text('Aspect Ratio Lock'),
        220,
        scrollable: dialogScroll,
      );
      expect(find.text('Aspect Ratio Lock'), findsOneWidget);
      expect(
        tester
            .getRect(find.widgetWithText(FilledButton, 'Save'))
            .bottom,
        lessThanOrEqualTo(844),
      );

      final useProductsBtn = find.byKey(
        const ValueKey('home-use-selected-products-bestsellers'),
      );
      await tester.scrollUntilVisible(
        useProductsBtn,
        240,
        scrollable: dialogScroll,
      );
      await tester.ensureVisible(useProductsBtn);
      await tester.pumpAndSettle();
      await tester.tap(useProductsBtn);
      await tester.pumpAndSettle();

      expect(find.textContaining('● PARTIAL — Mixed DB'), findsOneWidget);
      expect(find.textContaining('1,250 stock') , findsNothing);

      final chooseBtn = find.byKey(
        const ValueKey('home-choose-stock-bestsellers'),
      );
      await tester.ensureVisible(chooseBtn);
      await tester.tap(chooseBtn);
      await tester.pumpAndSettle();

      expect(find.text('0 / 1250'), findsOneWidget);

      // Filter to the 1 orphaned row (SKU-0000) -> verify warning badge renders.
      final searchField = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'Search stock',
      );
      await tester.enterText(searchField, 'SKU-0000');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('home-stock-orphan-prod-0000')),
        findsOneWidget,
      );
      expect(find.text('⚠ No stock row'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('home-stock-prod-0000')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-stock-picker-apply')));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      expect(store.homeSectionContentFor('bestsellers')?.productIds, [
        'prod-0000',
      ]);
      expect(tester.takeException(), isNull);
    },
  );
}
