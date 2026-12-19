import 'package:common_widgets/common_widgets.dart';
import 'package:ecommerce_app/constants/api_constants.dart';
import 'package:ecommerce_app/core/demo_catalog.dart';
import 'package:ecommerce_app/core/models/dynamic_category.dart';
import 'package:ecommerce_app/core/models/cms.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/home/home_layout.dart';
import 'package:ecommerce_app/features/home/home_sections.dart';
import 'package:ecommerce_app/widgets/storefront_image_clip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('relative database category images resolve against the API origin', () {
    final category = DynamicCategory.fromJson({
      'id': 'db-category',
      'name': 'Solitare',
      'slug': 'solitare',
      'imageUrl': '/api/images/category-image',
    });

    expect(
      category.imageUrl,
      '${ApiConstants.baseUrl}/api/images/category-image',
    );
  });

  Future<(BusinessConfigProvider, CommerceStore)> createLiveStore({
    required int stock,
    String? categoryImageUrl,
  }) async {
    final config = BusinessConfigProvider();
    final store = CommerceStore(seedDemoData: false);
    store.dynamicCategories.add(
      DynamicCategory(
        id: 'db-category',
        name: 'Solitare',
        slug: 'solitare',
        imageUrl: categoryImageUrl,
      ),
    );
    final product = DemoCatalog.build(['Solitare']).first.copyWith(
      id: 'db-product',
      ownerId: 'db-seller',
      stock: stock,
      inStock: stock > 0,
      images: const ['https://cdn.example.test/db-product.jpg'],
    );
    store.seedProducts([product]);
    return (config, store);
  }

  Future<void> pumpCategoryRail(
    WidgetTester tester,
    BusinessConfigProvider config,
    CommerceStore store,
  ) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<CommerceStore>.value(value: store),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: ShopByCategory())),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('live category rail uses only stocked database categories', (
    tester,
  ) async {
    final (config, store) = await createLiveStore(
      stock: 1,
      categoryImageUrl: 'https://cdn.example.test/db-category.jpg',
    );
    addTearDown(config.dispose);
    addTearDown(store.dispose);
    await pumpCategoryRail(tester, config, store);

    expect(find.text('Shop by Category'), findsOneWidget);
    expect(find.text('Solitare'), findsOneWidget);
    expect(find.text('Necklaces'), findsNothing);

    final image = tester.widget<Image>(find.byType(Image).first);
    final resizedImage = image.image as ResizeImage;
    expect(
      (resizedImage.imageProvider as NetworkImage).url,
      'https://cdn.example.test/db-category.jpg',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'live category without its own image does not borrow a product image',
    (tester) async {
      final (config, store) = await createLiveStore(stock: 1);
      addTearDown(config.dispose);
      addTearDown(store.dispose);
      await pumpCategoryRail(tester, config, store);

      expect(find.text('Solitare'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('live category rail hides categories with no available stock', (
    tester,
  ) async {
    final (config, store) = await createLiveStore(stock: 0);
    addTearDown(config.dispose);
    addTearDown(store.dispose);
    await pumpCategoryRail(tester, config, store);

    expect(find.text('Shop by Category'), findsNothing);
    expect(find.byType(CategoryCarousel), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'home banner without an uploaded image does not borrow a product image',
    (tester) async {
      final (config, store) = await createLiveStore(stock: 1);
      addTearDown(config.dispose);
      addTearDown(store.dispose);
      store.setHomeSectionContent(
        const HomeSectionContent(
          sectionId: 'categories',
          sectionName: 'COLLECTIONS',
          displayMode: 'banner',
          title: 'Solitare Necklace',
          productIds: ['db-product'],
          imageShape: 'pentagon',
          imageWidth: 400,
          imageHeight: 240,
        ),
      );
      final section = resolveHomeLayout(
        store,
      ).sections.firstWhere((item) => item.id == 'categories');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
            ChangeNotifierProvider<CommerceStore>.value(value: store),
          ],
          child: MaterialApp(
            home: Scaffold(body: Builder(builder: section.build)),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('COLLECTIONS'), findsOneWidget);
      expect(find.text('Solitare Necklace'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      final clip = tester.widget<StorefrontImageClip>(
        find.byType(StorefrontImageClip),
      );
      expect(clip.shape, 'pentagon');
      expect(
        tester.getSize(find.byType(StorefrontImageClip)),
        const Size(400, 240),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
