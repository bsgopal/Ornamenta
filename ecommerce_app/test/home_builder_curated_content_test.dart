import 'package:ecommerce_app/core/models/cms.dart';
import 'package:ecommerce_app/core/models/erp_models.dart';
import 'package:ecommerce_app/core/product.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/home/home_sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Product _product(String id, {bool isPublished = true, bool inStock = true}) =>
    Product(
      id: id,
      name: id,
      brand: 'Aurelle',
      category: 'Necklace',
      sku: id.toUpperCase(),
      price: 100,
      mrp: 120,
      rating: 5,
      reviewCount: 0,
      images: const [],
      icon: Icons.diamond_outlined,
      inStock: inStock,
      stock: inStock ? 2 : 0,
      isPublished: isPublished,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'live home sections require an explicit available published selection',
    () {
      SharedPreferences.setMockInitialValues({});
      final store = CommerceStore(seedDemoData: false)
        ..seedProducts([
          _product('first'),
          _product('draft', isPublished: false),
          _product('sold-out', inStock: false),
          _product('second'),
        ]);

      expect(store.homeProductsFor('bestsellers'), isEmpty);

      store.setHomeSectionContent(
        const HomeSectionContent(
          sectionId: 'bestsellers',
          productIds: ['second', 'draft', 'first', 'sold-out', 'missing'],
        ),
      );

      expect(
        store.homeProductsFor('bestsellers').map((product) => product.id),
        ['second', 'first'],
      );
    },
  );

  test(
    'home frame configuration survives serialization and validates values',
    () {
      const content = HomeSectionContent(
        sectionId: 'newArrivals',
        productFrameFormat: 'square',
        productFrameSize: 'large',
        productFrameEffect: 'border',
      );
      final restored = HomeSectionContent.fromJson(content.toJson());
      expect(restored.productFrameFormat, 'square');
      expect(restored.productFrameSize, 'large');
      expect(restored.productFrameEffect, 'border');

      final legacy = HomeSectionContent.fromJson({
        'sectionId': 'newArrivals',
        'productFrameFormat': 'landscape',
        'productFrameSize': 'huge',
        'productFrameEffect': 'glow',
      });
      expect(legacy.productFrameFormat, 'square');
      expect(legacy.productFrameSize, 'standard');
      expect(legacy.productFrameEffect, 'none');
    },
  );

  testWidgets('built-in Metal section shows only selected published stock', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final config = BusinessConfigProvider();
    await config.load();
    final store = CommerceStore(seedDemoData: false)
      ..seedProducts([
        _product('selected-metal-stock'),
        _product('unselected-metal-stock'),
        _product('draft-metal-stock', isPublished: false),
      ])
      ..setHomeSectionContent(
        const HomeSectionContent(
          sectionId: 'metal',
          productIds: ['selected-metal-stock', 'draft-metal-stock'],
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
          home: const Scaffold(body: ShopByMetal()),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('selected-metal-stock'), findsOneWidget);
    expect(find.text('unselected-metal-stock'), findsNothing);
    expect(find.text('draft-metal-stock'), findsNothing);
    expect(find.text('Yellow Gold'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test(
    'missing publication state defaults to draft for owner stock payloads',
    () {
      final product = Product.fromJson({
        'id': 'new-product',
        'name': 'New product',
        'sku': 'NEW-1',
      });
      final stockRow = ErpStockRowModel.fromJson({
        'id': 'new-stock',
        'sku': 'NEW-2',
        'name': 'New stock',
      });

      expect(product.isPublished, isFalse);
      expect(stockRow.isPublished, isFalse);
    },
  );

  testWidgets(
    'NewArrivalsRail displays live published products without manual Home Builder selection',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final config = BusinessConfigProvider();
      await config.load();
      final store = CommerceStore(seedDemoData: false)
        ..seedProducts([
          _product('live-necklace'),
          _product('draft-ring', isPublished: false),
        ]);
      final erp = ErpStore();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
            ChangeNotifierProvider<CommerceStore>.value(value: store),
            ChangeNotifierProvider<ErpStore>.value(value: erp),
          ],
          child: MaterialApp(
            theme: config.config.getTheme(),
            home: const Scaffold(body: NewArrivalsRail()),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('New Arrivals'), findsOneWidget);
      expect(find.text('live-necklace'), findsOneWidget);
      expect(find.text('draft-ring'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
