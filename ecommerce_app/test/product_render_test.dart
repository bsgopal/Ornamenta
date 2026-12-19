import 'package:common_widgets/common_widgets.dart';
import 'package:ecommerce_app/core/demo_catalog.dart';
import 'package:ecommerce_app/core/product.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/product/screens/product_detail_screen.dart';
import 'package:ecommerce_app/widgets/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Product _product({
  int images = 4,
  bool discounted = true,
  bool variant = false,
  bool inStock = true,
  Map<String, String> specs = const {},
}) {
  return Product(
    id: 'p1',
    name: 'Classic Oxford Shirt',
    brand: 'Acme',
    category: 'Men',
    sku: 'SKU-0001',
    price: discounted ? 1299 : 1499,
    mrp: discounted ? 2999 : 1499,
    rating: 4.4,
    reviewCount: 1284,
    images: List.generate(images, (i) => 'https://example.com/p1_$i.jpg'),
    badges: const ['Bestseller'],
    icon: Icons.checkroom,
    sizes: variant
        ? const [ProductVariant('S'), ProductVariant('M')]
        : const [],
    shades: variant
        ? const [ProductVariant('Ivory', swatch: Color(0xFFF5F1E6))]
        : const [],
    inStock: inStock,
    deliveryDays: 3,
    specs: specs,
  );
}

/// Shared with [ProductCard] hosts and the detail screen, which now reads the
/// catalogue and the bag from the same store the app uses.
late CommerceStore store;

/// The detail screen reads the signed-in user to decide whether to offer the
/// rating entry, and `main.dart` always has an `AuthProvider` in the tree —
/// the host has to mirror that or the screen throws `ProviderNotFoundException`
/// before it can draw anything.
final AuthProvider auth = AuthProvider();

Widget _host(Widget child, BusinessConfigProvider provider) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<BusinessConfigProvider>.value(value: provider),
      ChangeNotifierProvider<CommerceStore>.value(value: store),
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
    ],
    child: MaterialApp(theme: provider.config.getTheme(), home: child),
  );
}

void main() {
  late BusinessConfigProvider provider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    provider = BusinessConfigProvider();
    await provider.load();
    store = CommerceStore()
      ..seedProducts(DemoCatalog.build(provider.config.categories));
  });

  group('Product model', () {
    test('computes discount metadata', () {
      final product = _product();
      expect(product.hasDiscount, isTrue);
      expect(product.discountPercent, greaterThan(0));
      expect(product.priceNote, contains('OFF'));
      expect(product.deliveryLabel, contains('3'));
    });

    test('reports no discount when price equals MRP', () {
      expect(_product(discounted: false).hasDiscount, isFalse);
    });

    test('detects required variant selection', () {
      expect(_product(variant: true).needsVariantSelection, isTrue);
      expect(_product().needsVariantSelection, isFalse);
    });

    test(
      'catalog gives every product bundled jewellery cover and details',
      () async {
        final products = DemoCatalog.build(const ['Men', 'Women']);
        expect(products, isNotEmpty);
        for (final product in products) {
          expect(
            product.images,
            isNotEmpty,
            reason: '${product.name} needs a photo',
          );
          expect(
            product.images.every(
              (image) => image.startsWith('assets/demo_jewellery/'),
            ),
            isTrue,
            reason: '${product.name} should use a local jewellery photo',
          );
          expect(
            product.images,
            hasLength(greaterThanOrEqualTo(3)),
            reason: '${product.name} should include the cover and detail views',
          );
        }
        for (final asset
            in products.expand((product) => product.images).toSet()) {
          await rootBundle.load(asset);
        }
      },
    );

    test('catalog resolves products by id', () {
      final products = DemoCatalog.build(const ['Men']);
      expect(
        DemoCatalog.byId(products, products.first.id)?.name,
        products.first.name,
      );
      expect(DemoCatalog.byId(products, 'does-not-exist'), isNull);
      expect(DemoCatalog.byId(const [], 'p0'), isNull);
    });
  });

  group('ProductCard', () {
    testWidgets('product photo carousel advances and exposes image zoom', (
      tester,
    ) async {
      final product = DemoCatalog.build(const ['gold rings']).first;
      var zoomOpened = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 220,
              height: 260,
              child: ProductImageCarousel(
                images: product.images,
                autoSlide: true,
                showCounter: true,
                onImageTap: () => zoomOpened = true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final carousel = tester.state<ProductImageCarouselState>(
        find.byType(ProductImageCarousel),
      );
      final pages = product.images.length;
      expect(find.text('1 / $pages'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 500));
      expect(carousel.currentIndex, 1);
      expect(find.text('2 / $pages'), findsOneWidget);

      await tester.tapAt(const Offset(110, 100));
      await tester.pump();
      expect(zoomOpened, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('shows brand, price, MRP and discount', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          Scaffold(
            body: SizedBox(
              width: 180,
              height: 320,
              child: ProductCard(
                product: _product(),
                primaryColor: const Color(0xFF1E3A5F),
                accentColor: const Color(0xFFE8EFF9),
                currency: '₹',
                showRating: true,
              ),
            ),
          ),
          provider,
        ),
      );
      await tester.pump();

      expect(find.text('ACME'), findsOneWidget);
      expect(find.text('Classic Oxford Shirt'), findsOneWidget);
      expect(find.text('₹1,299'), findsOneWidget);
      expect(find.text('₹2,999'), findsOneWidget);
      expect(find.text('(1284)'), findsOneWidget);
      expect(find.text('57% OFF'), findsOneWidget);
      expect(find.text('BESTSELLER'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows brand and available stone and metal details', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          Scaffold(
            body: SizedBox(
              width: 250,
              height: 450,
              child: ProductCard(
                product: _product(
                  images: 0,
                  specs: const {
                    'Gold Purity': '22K',
                    'Net Gold Weight': '12.500 g',
                    'Stone Type': 'Natural Diamond',
                    'Stone Weight': '2.500 g',
                    'Stone Value': '₹4,500',
                  },
                ),
                primaryColor: const Color(0xFF1E3A5F),
                accentColor: const Color(0xFFE8EFF9),
                onQuickAdd: () {},
              ),
            ),
          ),
          provider,
        ),
      );
      await tester.pump();

      expect(find.text('ACME'), findsOneWidget);
      expect(find.text('22K Gold · Net 12.500 g'), findsOneWidget);
      expect(find.text('Natural Diamond · Stone 2.500 g'), findsOneWidget);
      expect(find.text('Quick add'), findsOneWidget);
      expect(find.textContaining('Stone Value'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hides prices when the business requires enquiry', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // `flush()` touches the platform channel, which never completes under
      // the fake-async test zone, so run it on the real async loop.
      await tester.runAsync(() async {
        provider.updateSingleRule('showPrices', false);
        await provider.flush();
      });
      expect(provider.config.rules.showPrices, isFalse);

      await tester.pumpWidget(
        _host(
          Scaffold(
            body: SizedBox(
              width: 180,
              height: 320,
              child: ProductCard(
                product: _product(),
                primaryColor: const Color(0xFF1E3A5F),
                accentColor: const Color(0xFFE8EFF9),
                currency: '₹',
                // Same wiring the catalogue and home rail use.
                showPrice: provider.config.rules.showPrices,
              ),
            ),
          ),
          provider,
        ),
      );
      await tester.pump();

      expect(find.text('Contact for Price'), findsOneWidget);
      expect(find.text('₹1299'), findsNothing);
      expect(find.text('₹2999'), findsNothing);
      expect(find.text('57% OFF'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('invokes the tap and wishlist callbacks', (tester) async {
      var taps = 0;
      var wishlists = 0;

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          Scaffold(
            body: SizedBox(
              width: 180,
              height: 320,
              child: ProductCard(
                product: _product(),
                primaryColor: const Color(0xFF1E3A5F),
                accentColor: const Color(0xFFE8EFF9),
                onTap: () => taps++,
                onWishlist: () => wishlists++,
              ),
            ),
          ),
          provider,
        ),
      );
      await tester.pump();

      await tester.tapAt(tester.getCenter(find.byType(ProductImageCarousel)));
      await tester.pump();
      expect(taps, 1, reason: 'Tapping a product photo opens product details');

      await tester.tap(find.text('Classic Oxford Shirt'));
      await tester.pump();
      expect(taps, 2);

      await tester.tap(find.byType(WishlistButton));
      await tester.pump();
      expect(wishlists, 1);
    });

    testWidgets('lays out without overflow on a small phone', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          Scaffold(
            body: SizedBox(
              width: 150,
              height: 300,
              child: ProductCard(
                product: _product(),
                primaryColor: const Color(0xFF1E3A5F),
                accentColor: const Color(0xFFE8EFF9),
              ),
            ),
          ),
          provider,
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
    });
  });

  group('ProductDetailScreen', () {
    // The detail page resolves its product from the shared store, so these
    // tests drive the real catalogue entries seeded into it.
    late List<Product> catalog;

    setUp(() {
      catalog = DemoCatalog.build(provider.config.categories);
      store.seedProducts(catalog);
    });

    Future<void> pumpDetail(WidgetTester tester, String id) async {
      await tester.pumpWidget(
        _host(ProductDetailScreen(productId: id), provider),
      );
      await tester.pump();
    }

    testWidgets('asks for a variant before allowing add to bag', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final variantProduct = catalog.firstWhere((p) => p.needsVariantSelection);
      await pumpDetail(tester, variantProduct.id);

      // Shade + size are both required before the CTA unlocks. The selectors
      // sit below the gallery, so bring each one into view before tapping.
      if (variantProduct.shades.isNotEmpty) {
        expect(find.text('Select Shade'), findsOneWidget);
        final shade = find.text(variantProduct.shades.first.name);
        await tester.ensureVisible(shade);
        await tester.pump();
        await tester.tap(shade);
        await tester.pump();
      }
      if (variantProduct.sizes.isNotEmpty) {
        expect(find.text('Select Size'), findsOneWidget);
        final size = find.text(variantProduct.sizes.first.name);
        await tester.ensureVisible(size);
        await tester.pump();
        await tester.tap(size);
        await tester.pump();
      }
      expect(find.text('Add to Bag'), findsOneWidget);
    });

    testWidgets('enables add to bag when no variant is needed', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final simple = catalog.firstWhere(
        (p) => !p.needsVariantSelection && p.inStock,
      );
      await pumpDetail(tester, simple.id);
      expect(find.text('Add to Bag'), findsOneWidget);
    });

    testWidgets('renders the gallery and trust metadata', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final target = catalog.first;
      await pumpDetail(tester, target.id);

      // Each product gets a gallery; a thumbnail rail is only shown when the
      // seller has supplied more than one distinct photo.
      expect(find.byType(ProductImageCarousel), findsWidgets);
      expect(
        find.byType(ProductThumbnailRail),
        target.images.length > 1 ? findsOneWidget : findsNothing,
      );
      expect(find.text(target.name), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('marks out-of-stock products', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final soldOut = catalog.firstWhere((p) => !p.inStock);
      await pumpDetail(tester, soldOut.id);
      expect(find.textContaining('Out of stock'), findsWidgets);
    });

    testWidgets('shows a not-found state for an unknown id', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpDetail(tester, 'no-such-product');
      expect(find.text('Product unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
