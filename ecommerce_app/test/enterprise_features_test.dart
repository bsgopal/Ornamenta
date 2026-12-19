import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ecommerce_app/core/models/cms.dart';
import 'package:ecommerce_app/core/models/kaarigar.dart';
import 'package:ecommerce_app/core/models/order.dart';
import 'package:ecommerce_app/core/pricing.dart';
import 'package:ecommerce_app/core/product.dart';
import 'package:ecommerce_app/core/services/realtime_service.dart';
import 'package:ecommerce_app/core/services/screenshot_protection_service.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';

Product _makeProduct({
  required String id,
  required int stock,
  int price = 45000,
  List<String> videos = const [],
}) => Product(
  id: id,
  name: '22K Temple Bridal Haar',
  brand: 'Aurelle Signature',
  category: 'Necklaces',
  sku: 'SKU-$id',
  price: price,
  mrp: price + 5000,
  rating: 4.9,
  reviewCount: 12,
  images: const ['assets/demo_jewellery/bridal_set.jpg'],
  videos: videos,
  icon: Icons.diamond_outlined,
  ownerId: 'owner-1',
  stock: stock,
  inStock: stock > 0,
  specs: const {'Gross Weight': '18.545 g', 'Net Gold Weight': '17.125 g'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Milligram precision pricing', () {
    test('tracks exact 1 mg differences without float drift', () {
      expect(Pricing.toMilligrams(12.345), 12345);
      expect(Pricing.toMilligrams(0.001), 1);
      expect(Pricing.formatGrams(12.345), '12.345 g');
      expect(Pricing.formatGrams(5.5), '5.500 g');

      final low = Pricing.milligramBullionValue(
        grams: 10.000,
        ratePerGram: 8000,
      );
      final plus100mg = Pricing.milligramBullionValue(
        grams: 10.100,
        ratePerGram: 8000,
      );
      expect(plus100mg - low, 800);
    });
  });

  group('Item-level & full order cancellation + automatic stock restock', () {
    test(
      'cancelling one item keeps order active and returns its quantity to stock',
      () {
        final store = CommerceStore(realtime: RealtimeService.instance);
        final p1 = _makeProduct(id: 'j1', stock: 5);
        final p2 = _makeProduct(id: 'j2', stock: 1, price: 20000);
        store.publishProduct(p1);
        store.publishProduct(p2);

        store.addToCart(p1, quantity: 2);
        store.addToCart(p2, quantity: 1);
        final order = store.placeOrder(
          customerId: 'cust-1',
          customerName: 'Ananya Jewels',
          deliveryAddress: 'Bengaluru',
        )!;

        expect(store.productById('j1')!.stock, 3);
        expect(store.productById('j2')!.stock, 0);
        expect(store.productById('j2')!.inStock, isFalse);

        final cancelledOne = store.cancelOrder(
          order.id,
          productIds: const ['j2'],
          reason: 'Buyer changed design size',
        );
        expect(cancelledOne, isTrue);

        final updatedOrder = store.orderById(order.id)!;
        expect(updatedOrder.status, OrderStatus.placed);
        expect(updatedOrder.itemCount, 2);
        expect(updatedOrder.cancelledItemCount, 1);
        expect(updatedOrder.subtotal, 90000);

        // Sold-out piece automatically returns to active purchasable inventory
        expect(store.productById('j2')!.stock, 1);
        expect(store.productById('j2')!.inStock, isTrue);
        expect(store.productById('j1')!.stock, 3);

        // Cancelling the remaining item cancels the whole order
        final cancelledRest = store.cancelOrder(order.id);
        expect(cancelledRest, isTrue);
        expect(store.orderById(order.id)!.status, OrderStatus.cancelled);
        expect(store.productById('j1')!.stock, 5);
      },
    );
  });

  group('Kaarigar OTP notification, wishlist promo, videos, banners & lock', () {
    test('Kaarigar OTP confirmation notifies owner and records payment', () {
      final store = CommerceStore(realtime: RealtimeService.instance);
      final k = store.addKaarigar(
        name: 'Suresh Goldsmith',
        phone: '9876501234',
        specialization: 'Temple Necklaces',
        experienceYears: 14,
      );
      final job = store.issueKaarigarOrder(
        kaarigarId: k.id,
        title: 'Custom Bridal Haar',
        grossWeightMinGrams: 22.100,
        grossWeightMaxGrams: 22.850,
        netWeightMinGrams: 20.000,
        netWeightMaxGrams: 20.750,
        amount: 25000,
      );

      expect(store.verifyKaarigarOtp(job.id, '000000'), isFalse);
      expect(store.verifyKaarigarOtp(job.id, job.otp), isTrue);

      final ownerNotes = store.notificationsFor('owner');
      expect(
        ownerNotes.any((n) => n.title.contains('Kaarigar Received Job')),
        isTrue,
      );

      store.recordKaarigarPayment(job.id, 10000);
      final refreshed = store.kaarigarOrdersFor(k.id).first;
      expect(refreshed.paidAmount, 10000);
      expect(refreshed.pendingAmount, 15000);
      store.setKaarigarOrderStatus(job.id, KaarigarOrderStatus.redesigning);
      expect(store.kaarigarReport.redesigning, greaterThanOrEqualTo(1));
    });

    test(
      'Wishlist reminder push, product videos & banner themeFormat roundtrip',
      () {
        final store = CommerceStore(realtime: RealtimeService.instance);
        final p = _makeProduct(
          id: 'vid-1',
          stock: 4,
          videos: const ['http://localhost:5080/api/images/demo-vid'],
        );
        store.publishProduct(p);
        store.toggleWishlist(p.id);
        store.sendWishlistPromotionalReminder();

        expect(
          store
              .notificationsFor('*')
              .where((n) => n.title.contains('wishlist'))
              .length,
          greaterThanOrEqualTo(2),
        );

        final jsonProduct = Product.fromJson({
          'id': 'p-vid',
          'name': 'Demo Ring',
          'videos': ['http://localhost:5080/api/images/clip.mp4'],
        });
        expect(jsonProduct.videos, [
          'http://localhost:5080/api/images/clip.mp4',
        ]);

        final slide = HeroSlide(
          title: 'Heritage Bridal',
          subtitle: '22K BIS 916',
          cta: 'Shop',
          location: '/catalogue',
          productId: 'product-existing-1',
          imageShape: 'pentagon',
          themeFormat: BannerThemeFormat.obsidian.name,
        );
        final roundtrip = HeroSlide.fromJson(slide.toJson());
        expect(roundtrip.themeFormat, 'obsidian');
        expect(roundtrip.productId, 'product-existing-1');
        expect(roundtrip.imageShape, 'pentagon');

        const sectionContent = HomeSectionContent(
          sectionId: 'deals',
          sectionName: 'Bangle Deals',
          displayMode: 'promotion',
          title: 'Festival offers',
          body: 'Selected pieces for the season',
          productIds: ['product-existing-1'],
          imageUrl: 'https://example.test/deals.jpg',
          imageShape: 'circle',
          imageWidth: 480,
          imageHeight: 480,
          cta: 'Shop now',
          route: '/product/product-existing-1',
        );
        final sectionRoundtrip = HomeSectionContent.fromJson(
          sectionContent.toJson(),
        );
        expect(sectionRoundtrip.toJson(), sectionContent.toJson());
      },
    );

    test(
      'Super-admin Prevent Share & Screenshots toggles service synchronously',
      () async {
        final provider = BusinessConfigProvider();
        await provider.load();

        provider.updateRules(
          provider.config.rules.copyWith(
            allowScreenshots: false,
            allowShare: false,
            allowDownload: false,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(ScreenshotProtectionService().isEnabled, isTrue);
        expect(provider.config.rules.allowShare, isFalse);

        provider.updateRules(
          provider.config.rules.copyWith(
            allowScreenshots: true,
            allowShare: true,
            allowDownload: true,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(ScreenshotProtectionService().isEnabled, isFalse);
        expect(provider.config.rules.allowShare, isTrue);
      },
    );

    test(
      'Owner / Super Admin sees store orders and alerts regardless of OTP userId',
      () async {
        final store = CommerceStore();
        store.publishProduct(
          Product(
            id: 'db-ring-1',
            name: 'Royal Ring',
            brand: 'Aurelle',
            category: 'Rings',
            sku: 'AUR-1',
            price: 52800,
            mrp: 58500,
            rating: 4.9,
            reviewCount: 10,
            images: const ['assets/demo_jewellery/ring_unsplash.jpg'],
            icon: Icons.diamond_outlined,
            highlights: const ['BIS 916'],
            badges: const ['new'],
            ownerId: '22222222-2222-4222-8222-222222222222',
            stock: 10,
            inStock: true,
          ),
        );
        store.addToCart(store.productById('db-ring-1')!);
        final order = store.placeOrder(
          customerId: 'u-9998887776',
          customerName: 'Buyer One',
          deliveryAddress: 'Bengaluru',
        );
        expect(order, isNotNull);

        // OTP-signed-in owner (`u-9876543210`) & OwnerShell (`owner`) both see it.
        expect(store.ordersForAdmin('u-9876543210'), hasLength(1));
        expect(store.unreadCount('owner', isOwner: true), greaterThan(0));
        expect(
          store.unreadCount('u-9876543210', isOwner: true),
          greaterThan(0),
        );
        final notes = store.notificationsFor('u-9876543210', isOwner: true);
        expect(notes.any((n) => n.title == 'New B2B Purchase Order'), isTrue);

        // Advancing status updates customer timeline + emits customer update alert.
        expect(store.advanceOrder(order!.id), isTrue);
        expect(store.orderById(order.id)!.status, OrderStatus.confirmed);
        final buyerNotes = store.notificationsFor('u-9998887776');
        expect(buyerNotes.first.title, OrderStatus.confirmed.label);
      },
    );
  });
}
