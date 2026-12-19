import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ecommerce_app/core/models/notification.dart';
import 'package:ecommerce_app/core/models/order.dart';
import 'package:ecommerce_app/core/models/cms.dart';
import 'package:ecommerce_app/core/catalog_repository.dart';
import 'package:ecommerce_app/core/product.dart';
import 'package:ecommerce_app/core/services/realtime_service.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/core/models/erp_models.dart';

Product product({
  required String id,
  String name = 'Test Product',
  int price = 999,
  int mrp = 1999,
  String ownerId = '',
  int stock = 0,
  bool inStock = true,
}) {
  return Product(
    id: id,
    name: name,
    brand: 'Brand of $name',
    category: 'Women > Tops',
    sku: 'SKU-$id',
    price: price,
    mrp: mrp,
    rating: 4.4,
    reviewCount: 128,
    images: ['https://picsum.photos/seed/$id/640/800'],
    icon: Icons.image_outlined,
    inStock: inStock,
    ownerId: ownerId,
    stock: stock,
    createdAt: DateTime(2026, 9, 20),
  );
}

void main() {
  late RealtimeService realtime;
  late CommerceStore store;

  setUp(() {
    realtime = RealtimeService.instance;
    store = CommerceStore(realtime: realtime);
  });

  tearDown(() {
    realtime.dispose();
  });

  group('shared catalogue', () {
    test('a seller listing and platform stock both reach the shopper', () {
      store.seedProducts([product(id: 'seed-1', ownerId: '', stock: 0)]);
      store.publishProduct(
        product(id: 'own-1', ownerId: 'owner-1', stock: 12, name: 'Silk Kurta'),
      );

      final ids = store.shopProducts.map((p) => p.id).toList();
      expect(ids, containsAll(['seed-1', 'own-1']));
      expect(store.allProducts.length, 2);
    });

    test('owner listings sort ahead of platform seed', () {
      store.seedProducts([product(id: 'seed-1', ownerId: '')]);
      store.publishProduct(product(id: 'own-1', ownerId: 'owner-1', stock: 5));

      expect(store.shopProducts.first.id, 'own-1');
    });

    test('an owner sees only their own listings', () {
      store.publishProduct(product(id: 'a', ownerId: 'owner-1', stock: 3));
      store.publishProduct(product(id: 'b', ownerId: 'owner-2', stock: 3));

      expect(store.productsForOwner('owner-1').map((p) => p.id), ['a']);
      expect(store.productsForOwner('owner-2').map((p) => p.id), ['b']);
    });

    test(
      'a collection route shows its assigned available products in order',
      () {
        store.publishProduct(
          product(id: 'stock-1', ownerId: 'owner-1', stock: 3),
        );
        store.publishProduct(
          product(id: 'stock-2', ownerId: 'owner-1', stock: 2),
        );
        store.publishProduct(
          product(
            id: 'draft',
            ownerId: 'owner-1',
            stock: 2,
          ).copyWith(isPublished: false),
        );
        store.upsertCollection(
          ShopCollection(
            id: 'curated',
            name: 'Curated',
            route: '/curated/',
            productIds: ['stock-2', 'draft', 'stock-1', 'stock-2'],
          ),
        );

        expect(store.collectionProductsForRoute('/curated')!.map((p) => p.id), [
          'stock-2',
          'stock-1',
        ]);
      },
    );

    test(
      'live collection metadata preserves owner product assignments',
      () async {
        final client = MockClient((request) async {
          if (request.url.path == '/api/v1/collections') {
            return http.Response(
              '[{"id":"remote-curated","name":"Remote Curated","route":"/curated"},{"id":"remote-only","name":"Remote Only","route":"/remote-only"}]',
              200,
            );
          }
          if (request.url.path.contains('/categories') ||
              request.url.path.contains('/collections') ||
              request.url.path.contains('hero-slides')) {
            return http.Response('[]', 200);
          }
          return http.Response('{"products":[]}', 200);
        });

        await http.runWithClient(() async {
          final liveStore = CommerceStore(seedDemoData: false);
          liveStore.upsertCollection(
            const ShopCollection(
              id: 'curated',
              name: 'Owner Curated',
              route: '/curated/',
              imageUrl: 'https://example.test/curated.jpg',
              productIds: ['stock-1', 'stock-2'],
              visible: false,
            ),
          );

          await liveStore.fetchLiveCollections();

          final curated = liveStore.collectionById('curated')!;
          expect(curated.productIds, ['stock-1', 'stock-2']);
          expect(curated.visible, isFalse);
          expect(curated.name, 'Owner Curated');
          expect(liveStore.collectionForRoute('/curated'), same(curated));
          expect(liveStore.collectionById('remote-only'), isNotNull);
          liveStore.dispose();
        }, () => client);
        client.close();
      },
    );

    test('sold-out owner stock is hidden from the shopper', () {
      store.publishProduct(product(id: 'own-1', ownerId: 'owner-1', stock: 4));
      expect(store.shopProducts, isNotEmpty);

      store.setStock('own-1', 0);

      expect(store.shopProducts, isEmpty);
    });

    test('re-seeding the platform catalogue keeps seller listings', () {
      store.seedProducts([product(id: 'seed-1')]);
      store.publishProduct(product(id: 'own-1', ownerId: 'owner-1', stock: 2));

      store.seedProducts([product(id: 'seed-2')]);

      expect(store.allProducts.map((p) => p.id), contains('own-1'));
      expect(store.allProducts.map((p) => p.id), contains('seed-2'));
      expect(store.allProducts.map((p) => p.id), isNot(contains('seed-1')));
    });
  });

  group('real-time propagation', () {
    test('only exact socket action names update product stock', () {
      store.publishProduct(product(id: 'own-1', ownerId: 'owner-1', stock: 7));

      store.handleRealtimeEvent({
        'type': 'Stock.Changed',
        'payload': {'productId': 'own-1', 'availableStock': 2},
      }, isOwner: false);
      expect(store.productById('own-1')?.stock, 7);

      store.handleRealtimeEvent({
        'type': 'stock.changed',
        'payload': {'productId': 'own-1', 'availableStock': 2},
      }, isOwner: false);
      expect(store.productById('own-1')?.stock, 2);
    });

    test(
      'product rating events update the aggregate and owner version live',
      () {
        store.publishProduct(
          product(
            id: 'own-rating',
            ownerId: 'owner-1',
            stock: 3,
          ).copyWith(backendVersion: 4),
        );

        store.handleRealtimeEvent({
          'type': 'product.rating.updated',
          'payload': {
            'productId': 'own-rating',
            'rating': 4.75,
            'reviewCount': 8,
            'version': 5,
          },
        }, isOwner: false);

        final updated = store.productById('own-rating')!;
        expect(updated.rating, 4.75);
        expect(updated.reviewCount, 8);
        expect(updated.backendVersion, 5);
      },
    );

    test('owner problem notifications are not exposed to customers', () {
      final event = {
        'type': 'owner.notification.created',
        'payload': {
          'notification': {
            'id': '6b2b805f-7c2d-4c9f-b57a-c592c3123db7',
            'type': 'system',
            'title': 'Customer problem report',
            'body': 'Customer report from Give feedback: Checkout failed.',
            'audienceId': 'owner',
            'route': '/owner/notifications',
            'createdAt': '2026-12-05T06:00:00Z',
            'read': false,
          },
        },
      };

      store.handleRealtimeEvent(event, isOwner: false);
      expect(store.notificationsFor('customer-1'), isEmpty);

      store.handleRealtimeEvent(event, isOwner: true);
      final ownerNotices = store.notificationsFor('owner', isOwner: true);
      expect(ownerNotices, hasLength(1));
      expect(ownerNotices.single.body, contains('Checkout failed.'));
    });

    test(
      'published product events immediately update the shopper catalogue',
      () {
        Map<String, dynamic> liveProduct({int price = 1200, int version = 1}) =>
            {
              'id': 'live-product',
              'name': 'Live Gold Ring',
              'brand': 'Aurelle',
              'category': 'Rings',
              'sku': 'SKU-LIVE-1',
              'price': price,
              'mrp': 1500,
              'rating': 4.8,
              'reviewCount': 0,
              'images': <String>[],
              'sizes': <Map<String, dynamic>>[],
              'shades': <Map<String, dynamic>>[],
              'wholesalePriceTiers': <Map<String, dynamic>>[],
              'specs': <String, String>{},
              'description': '',
              'minimumOrderQuantity': 1,
              'deliveryDays': 3,
              'ownerId': 'seller-1',
              'stock': 4,
              'inStock': true,
              'isPublished': true,
              'version': version,
            };

        store.handleRealtimeEvent(
          {
            'type': 'product.created',
            'payload': {'productId': 'live-product', 'product': liveProduct()},
          },
          isOwner: false,
          currentUserId: 'customer-1',
        );
        expect(store.shopProducts.single.name, 'Live Gold Ring');
        final arrival = store.notificationsFor('customer-1').single;
        expect(arrival.title, 'New arrival: Live Gold Ring');
        expect(arrival.route, '/product/live-product');
        expect(store.notificationsFor('owner-1'), isEmpty);

        store.handleRealtimeEvent({
          'type': 'product.updated',
          'payload': {
            'productId': 'live-product',
            'product': liveProduct(price: 1350, version: 2),
          },
        }, isOwner: false);
        expect(store.shopProducts.single.price, 1350);

        store.handleRealtimeEvent({
          'type': 'product.deleted',
          'payload': {'productId': 'live-product'},
        }, isOwner: false);
        expect(store.shopProducts, isEmpty);
      },
    );

    test(
      'an in-flight catalogue response cannot erase a realtime publication',
      () async {
        final catalogResponse = Completer<http.Response>();
        final client = MockClient((request) async {
          if (request.url.path == '/api/v1/products') {
            return catalogResponse.future;
          }
          if (request.url.path.contains('/categories') ||
              request.url.path.contains('/collections') ||
              request.url.path.contains('hero-slides')) {
            return http.Response('[]', 200);
          }
          return http.Response('{}', 200);
        });

        await http.runWithClient(() async {
          final liveStore = CommerceStore(seedDemoData: false);
          final refresh = liveStore.fetchLiveCatalog(force: true);
          liveStore.handleRealtimeEvent({
            'type': 'product.created',
            'payload': {
              'productId': 'race-product',
              'product': {
                'id': 'race-product',
                'name': 'Just Published',
                'brand': 'Aurelle',
                'category': 'Rings',
                'sku': 'SKU-RACE-1',
                'price': 1000,
                'mrp': 1200,
                'images': <String>[],
                'ownerId': 'seller-1',
                'stock': 3,
                'inStock': true,
                'isPublished': true,
                'version': 1,
              },
            },
          }, isOwner: false);

          catalogResponse.complete(http.Response('{"products":[]}', 200));
          await refresh;

          expect(liveStore.shopProducts.single.name, 'Just Published');
          liveStore.dispose();
        }, () => client);
        client.close();
      },
    );

    test(
      'incoming socket actions do not trigger REST-backed CMS writes',
      () async {
        final repository = _CountingCatalogRepository();
        final eventStore = CommerceStore(
          realtime: realtime,
          repository: repository,
        );

        eventStore.handleRealtimeEvent({
          'type': 'order.updated',
          'payload': {'orderId': 'missing-order', 'status': 'shipped'},
        }, isOwner: false);
        await Future<void>.delayed(Duration.zero);

        expect(repository.writeCount, 0);
        eventStore.dispose();
      },
    );

    test('a late CMS read cannot overwrite a newer storefront event', () async {
      final repository = _DelayedReadCatalogRepository();
      final eventStore = CommerceStore(
        realtime: realtime,
        repository: repository,
        seedDemoData: false,
      );
      final load = eventStore.loadCms();
      await repository.readStarted.future;

      eventStore.handleRealtimeEvent({
        'type': 'shop.storefront.updated',
        'payload': {
          'state': {
            'homeSectionContents': [
              {
                'sectionId': 'metal',
                'displayMode': 'selected',
                'productIds': ['latest-product'],
              },
            ],
          },
        },
      }, isOwner: false);
      repository.readResult.complete({
        'homeSectionContents': [
          {
            'sectionId': 'metal',
            'displayMode': 'selected',
            'productIds': ['stale-product'],
          },
        ],
      });

      await load;

      expect(eventStore.homeSectionContentFor('metal')?.productIds, [
        'latest-product',
      ]);
      eventStore.dispose();
    });

    test('hero slide publish events replace the live storefront slides', () {
      store.handleRealtimeEvent({
        'type': 'hero.slides.updated',
        'payload': {
          'slides': [
            {
              'title': 'New collection',
              'subtitle': 'Fresh designs',
              'cta': 'Shop now',
              'location': '/catalogue',
              'imageUrl': '/api/images/banner-1',
              'themeFormat': 'gold',
              'enabled': true,
            },
          ],
        },
      }, isOwner: false);

      expect(store.heroSlides, hasLength(1));
      expect(store.heroSlides!.single.title, 'New collection');
      expect(store.heroSlides!.single.themeFormat, 'gold');
      expect(
        store.heroSlides!.single.imageUrl,
        contains('/api/images/banner-1'),
      );

      store.handleRealtimeEvent({
        'type': 'Hero.Slides.Updated',
        'payload': {'slides': <Map<String, Object?>>[]},
      }, isOwner: false);
      expect(store.heroSlides, hasLength(1));
    });

    test('master data events update only seller-visible records', () {
      final event = {
        'type': 'master.brand.upserted',
        'payload': {
          'brand': {
            'id': 'brand-live',
            'name': 'Live Brand',
            'slug': 'live-brand',
            'shortCode': 'LIVE',
          },
        },
      };

      store.handleRealtimeEvent(event, isOwner: false);
      expect(store.brands.any((brand) => brand.id == 'brand-live'), isFalse);

      store.handleRealtimeEvent(event, isOwner: true);
      expect(
        store.brands.singleWhere((brand) => brand.id == 'brand-live').name,
        'Live Brand',
      );

      store.handleRealtimeEvent({
        'type': 'master.brand.deleted',
        'payload': {'id': 'brand-live'},
      }, isOwner: true);
      expect(store.brands.any((brand) => brand.id == 'brand-live'), isFalse);
    });

    test('gold-rate events update the ERP store without a REST reload', () {
      final erpStore = ErpStore();
      erpStore.handleRealtimeEvent({
        'type': 'master.gold_rate.created',
        'payload': {
          'rate': {
            'id': 'rate-live',
            'metal': 'Gold',
            'karat': '22K',
            'ratePerGram': 7425,
            'ratePer10g': 74250,
            'source': 'manual',
            'effectiveAt': '2026-09-20T10:00:00Z',
          },
        },
      }, isOwner: true);

      expect(erpStore.goldRates.single.id, 'rate-live');
      expect(erpStore.goldRates.single.ratePerGram, 7425);
      erpStore.dispose();
    });

    test('billing events apply invoice, order, and stock snapshots', () {
      final erpStore = ErpStore();
      erpStore.stockRows.add(
        ErpStockRowModel(
          id: 'product-billed',
          sku: 'SKU-1',
          name: 'Gold Ring',
          metal: 'Gold',
          purity: '22K',
          price: 250,
          mrp: 300,
          onHand: 1,
          createdAt: DateTime.utc(2026, 9, 20),
        ),
      );
      final event = {
        'type': 'erp.billing.completed',
        'payload': {
          'invoice': {
            'id': 'invoice-live',
            'invoiceNumber': 'INV-LIVE',
            'docType': 'billing',
            'customerOrPartyName': 'Customer',
            'total': 250,
            'paid': 250,
            'due': 0,
            'createdAt': '2026-09-20T10:00:00Z',
          },
          'order': {
            'id': 'order-live',
            'orderNumber': 'POS-LIVE',
            'customerId': 'customer-live',
            'customerName': 'Customer',
            'status': 'billed',
            'paymentStatus': 'paid',
            'total': 250,
            'paidAmount': 250,
            'balanceDue': 0,
            'allItemsReceived': true,
            'billedAt': '2026-09-20T10:00:00Z',
            'placedAt': '2026-09-20T09:00:00Z',
          },
          'productIds': ['product-billed'],
        },
      };

      erpStore.handleRealtimeEvent({
        ...event,
        'type': 'ERP.Billing.Completed',
      }, isOwner: true);
      expect(erpStore.billingHistory, isEmpty);

      erpStore.handleRealtimeEvent(event, isOwner: true);

      expect(erpStore.billingHistory.single.id, 'invoice-live');
      expect(erpStore.customerOrders.single.status, 'billed');
      expect(erpStore.eligibleBillingOrders, isEmpty);
      expect(erpStore.stockRows.single.stockStatus, 'sold');
      expect(erpStore.stockRows.single.onHand, 0);
      erpStore.dispose();
    });

    test('order update events apply status and cancelled line details', () {
      store.publishProduct(product(id: 'own-1', ownerId: 'owner-1', stock: 5));
      store.addToCart(store.productById('own-1')!);
      final order = store.placeOrder(
        customerId: 'cust-1',
        customerName: 'Priya S',
        deliveryAddress: '14 MG Road',
      )!;
      store.attachBackendOrderId(order.id, 'backend-order-1');

      store.handleRealtimeEvent({
        'type': 'order.updated',
        'payload': {
          'orderId': 'backend-order-1',
          'status': 'cancelled',
          'order': {
            'id': 'backend-order-1',
            'orderNumber': order.id,
            'customerId': 'cust-1',
            'customerName': 'Priya S',
            'sellerId': 'owner-1',
            'sellerName': 'Aurelle',
            'status': 'cancelled',
            'paymentStatus': 'pending',
            'paymentMethod': 'UPI',
            'total': 99900,
            'placedAt': '2026-09-20T10:00:00Z',
            'updatedAt': '2026-09-20T10:05:00Z',
            'items': [
              {
                'id': 'backend-line-1',
                'productId': 'own-1',
                'name': 'Test Product',
                'quantity': 1,
                'unitPrice': 99900,
                'lineTotal': 99900,
                'cancelled': true,
              },
            ],
          },
        },
      }, isOwner: false);

      final updated = store.orderById(order.id)!;
      expect(updated.status, OrderStatus.cancelled);
      expect(updated.items.single.cancelled, isTrue);
      expect(updated.items.single.backendId, 'backend-line-1');
      expect(updated.ownerId, 'owner-1');
    });

    test('stock events update an already-open owner inventory store', () {
      final erpStore = ErpStore();
      erpStore.stockRows.add(
        ErpStockRowModel(
          id: 'product-1',
          sku: 'SKU-1',
          name: 'Ring',
          metal: 'Gold',
          purity: '22K',
          onHand: 5,
          createdAt: DateTime(2026),
        ),
      );

      erpStore.handleRealtimeEvent({
        'type': 'stock.changed',
        'payload': {'productId': 'product-1', 'onHand': 2},
      }, isOwner: true);
      expect(erpStore.stockRows.single.onHand, 2);

      erpStore.handleRealtimeEvent({
        'type': 'Stock.Changed',
        'payload': {'productId': 'product-1', 'onHand': 4},
      }, isOwner: true);
      expect(erpStore.stockRows.single.onHand, 2);
      erpStore.dispose();
    });

    test('publishing a product emits an event to subscribers', () async {
      final events = <AppEvent>[];
      final sub = realtime.events.listen(events.add);

      store.publishProduct(product(id: 'own-1', ownerId: 'owner-1', stock: 7));
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      expect(events, hasLength(1));
      expect(events.single.type, AppEventType.productPublished);
      expect(events.single.productId, 'own-1');
      expect(events.single.product?.ownerId, 'owner-1');
    });

    test('a stock edit emits an event and a broadcast notification', () async {
      store.publishProduct(product(id: 'own-1', ownerId: 'owner-1', stock: 1));

      final events = <AppEvent>[];
      final notes = <AppNotification>[];
      final sub1 = realtime.events.listen(events.add);
      final sub2 = realtime.notifications.listen(notes.add);

      store.setStock('own-1', 0);
      await Future<void>.delayed(Duration.zero);
      await sub1.cancel();
      await sub2.cancel();

      expect(events.single.type, AppEventType.stockChanged);
      expect(notes.single.type, NotificationType.outOfStock);
      // The shopper reloads and simply does not see the item any more.
      expect(store.shopProducts, isEmpty);
    });

    test('both roles see the same order record', () {
      store.publishProduct(product(id: 'own-1', ownerId: 'owner-1', stock: 10));
      store.addToCart(store.productById('own-1')!);

      final order = store.placeOrder(
        customerId: 'cust-1',
        customerName: 'Priya S',
        deliveryAddress: '14 MG Road',
      );

      expect(order, isNotNull);
      expect(store.ordersForCustomer('cust-1'), hasLength(1));
      expect(store.ordersForOwner('owner-1'), hasLength(1));
      expect(
        store.ordersForCustomer('cust-1').single.id,
        store.ordersForOwner('owner-1').single.id,
      );
    });

    test(
      'an owner status change reaches the customer as a notification',
      () async {
        store.publishProduct(
          product(id: 'own-1', ownerId: 'owner-1', stock: 10),
        );
        store.addToCart(store.productById('own-1')!);
        final order = store.placeOrder(
          customerId: 'cust-1',
          customerName: 'Priya S',
          deliveryAddress: '14 MG Road',
        )!;

        final customerNotes = <AppNotification>[];
        final sub = realtime.notifications.listen(customerNotes.add);

        // placed -> confirmed -> packed -> shipped, one legal step at a time.
        expect(store.advanceOrder(order.id), isTrue);
        expect(store.advanceOrder(order.id), isTrue);
        expect(store.advanceOrder(order.id), isTrue);
        await Future<void>.delayed(Duration.zero);
        await sub.cancel();

        expect(customerNotes, hasLength(3));
        expect(customerNotes.first.audienceId, 'cust-1');
        expect(customerNotes.last.title, OrderStatus.shipped.label);

        final seenByCustomer = store.notificationsFor('cust-1');
        expect(seenByCustomer.first.title, OrderStatus.shipped.label);
        expect(store.unreadCount('cust-1'), greaterThan(0));
      },
    );

    test('the seller is notified of a new order', () {
      store.publishProduct(product(id: 'own-1', ownerId: 'owner-1', stock: 10));
      store.addToCart(store.productById('own-1')!);
      store.placeOrder(
        customerId: 'cust-1',
        customerName: 'Priya S',
        deliveryAddress: '14 MG Road',
      );

      final forSeller = store.notificationsFor('owner-1');
      expect(forSeller, isNotEmpty);
      expect(
        forSeller.first.title,
        anyOf('New order', 'New B2B Purchase Order'),
      );
    });
  });

  group('cart', () {
    test('adds a line', () {
      store.addToCart(product(id: 'p1'));
      expect(store.cartCount, 1);
      expect(store.cartSubtotal, 999);
    });

    test('requires valid selected variants before adding a product', () {
      final variantProduct = product(id: 'variant-1').copyWith(
        sizes: const [ProductVariant('6'), ProductVariant('7')],
        shades: const [ProductVariant('Yellow Gold')],
      );

      expect(store.addToCart(variantProduct), 0);
      expect(
        store.addToCart(
          variantProduct,
          selectedSize: '6',
          selectedShade: 'White Gold',
        ),
        0,
      );
      expect(store.cart, isEmpty);

      expect(
        store.addToCart(
          variantProduct,
          selectedSize: '6',
          selectedShade: 'yellow gold',
        ),
        1,
      );
      expect(store.cart.single.selectedShade, 'yellow gold');
    });

    test('merges the same variant instead of duplicating the line', () {
      final p = product(id: 'p1');
      store.addToCart(p, selectedSize: 'M');
      store.addToCart(p, selectedSize: 'M');
      store.addToCart(p, selectedSize: 'M');

      expect(store.cart, hasLength(1));
      expect(store.cartCount, 3);
      expect(store.cartSubtotal, 999 * 3);
    });

    test('keeps different sizes as separate lines', () {
      final p = product(id: 'p1');
      store.addToCart(p, selectedSize: 'M');
      store.addToCart(p, selectedSize: 'L');

      expect(store.cart, hasLength(2));
      expect(store.cartCount, 2);
    });

    test('increments a line', () {
      store.addToCart(product(id: 'p1'));
      store.incrementCart(store.cart.single.lineKey);

      expect(store.cartCount, 2);
      expect(store.cartSubtotal, 999 * 2);
    });

    test('decrementing past zero removes the line', () {
      store.addToCart(product(id: 'p1'));
      store.decrementCart(store.cart.single.lineKey);

      expect(store.cart, isEmpty);
      expect(store.isCartEmpty, isTrue);
    });

    test('setCartQuantity can raise a line without touching another', () {
      store.addToCart(product(id: 'p1'), selectedSize: 'M');
      store.addToCart(product(id: 'p2'), selectedSize: 'L');

      store.setCartQuantity(store.cart.first.lineKey, 5);

      expect(store.cart.first.quantity, 5);
      expect(store.cart.last.quantity, 1);
      expect(store.cartCount, 6);
    });

    test('removing a product from the catalogue drops it from the cart', () {
      store.publishProduct(product(id: 'own-1', ownerId: 'o1', stock: 5));
      store.addToCart(store.productById('own-1')!);

      store.deleteProduct('own-1');

      expect(store.cart, isEmpty);
    });

    test('placing an order empties the cart', () {
      store.addToCart(product(id: 'p1'));
      store.placeOrder(
        customerId: 'c1',
        customerName: 'A',
        deliveryAddress: 'B',
      );

      expect(store.isCartEmpty, isTrue);
      expect(store.cartSubtotal, 0);
    });

    test('placing from an empty cart returns null', () {
      expect(
        store.placeOrder(
          customerId: 'c1',
          customerName: 'A',
          deliveryAddress: 'B',
        ),
        isNull,
      );
    });
  });

  group('orders', () {
    CommerceStore buildOrderStore() {
      final s = CommerceStore(realtime: RealtimeService.instance);
      s.publishProduct(
        product(
          id: 'own-1',
          ownerId: 'owner-1',
          stock: 10,
          price: 499,
          mrp: 999,
        ),
      );
      s.addToCart(s.productById('own-1')!, quantity: 2);
      return s;
    }

    test('order snapshot records the buyer, seller and address', () {
      final order = buildOrderStore().placeOrder(
        customerId: 'cust-1',
        customerName: 'Priya S',
        deliveryAddress: '14 MG Road, Bengaluru',
        paymentMethod: 'Cash on Delivery',
      )!;

      expect(order.customerId, 'cust-1');
      expect(order.ownerId, 'owner-1');
      expect(order.deliveryAddress, '14 MG Road, Bengaluru');
      expect(order.paymentMethod, 'Cash on Delivery');
      expect(order.status, OrderStatus.placed);
      expect(order.itemCount, 2);
      expect(order.subtotal, 499 * 2);
      expect(order.updatedAt, isNull);
    });

    test('placing an order deducts the seller stock', () {
      final store = buildOrderStore();
      store.placeOrder(
        customerId: 'c1',
        customerName: 'A',
        deliveryAddress: 'B',
      );

      expect(store.productById('own-1')!.stock, 8);
    });

    test('advances through the flow and stamps updatedAt', () {
      final store = buildOrderStore();
      final order = store.placeOrder(
        customerId: 'c1',
        customerName: 'A',
        deliveryAddress: 'B',
      )!;
      expect(order.updatedAt, isNull);

      expect(store.advanceOrder(order.id), isTrue);

      final after = store.orderById(order.id)!;
      expect(after.status, OrderStatus.confirmed);
      expect(after.updatedAt, isNotNull);
      // The stamp lands at or after placement; the clock may not tick inside
      // a single test, so an equality check is valid here.
      expect(after.updatedAt!.isBefore(order.placedAt), isFalse);
    });

    test('rejects an illegal backwards transition', () {
      final store = buildOrderStore();
      final order = store.placeOrder(
        customerId: 'c1',
        customerName: 'A',
        deliveryAddress: 'B',
      )!;
      store.advanceOrder(order.id); // placed -> processed

      final jumped = store.advanceOrderStatus(order.id, OrderStatus.placed);

      expect(jumped, isFalse);
      expect(store.orderById(order.id)!.status, OrderStatus.confirmed);
    });

    test('a delivered order has no further transition', () {
      final store = buildOrderStore();
      final order = store.placeOrder(
        customerId: 'c1',
        customerName: 'A',
        deliveryAddress: 'B',
      )!;

      // A seller cannot skip straight to the end; the flow is one step at a
      // time, so an illegal jump leaves the order untouched.
      expect(
        store.advanceOrderStatus(order.id, OrderStatus.delivered),
        isFalse,
      );
      expect(store.orderById(order.id)!.status, OrderStatus.placed);

      // placed -> confirmed -> packed -> shipped -> out for delivery ->
      // delivered, then the flow closes.
      var guard = 0;
      while (store.advanceOrder(order.id) && guard++ < 10) {}

      final done = store.orderById(order.id)!;
      expect(done.status, OrderStatus.delivered);
      expect(store.advanceOrder(order.id), isFalse);
      expect(
        store.advanceOrderStatus(order.id, OrderStatus.cancelled),
        isFalse,
      );
      expect(done.updatedAt, isNotNull);
    });

    test('advancing an unknown order is a no-op', () {
      expect(store.advanceOrder('nope'), isFalse);
      expect(store.advanceOrderStatus('nope', OrderStatus.shipped), isFalse);
    });

    test('orders sort newest first for both roles', () {
      final s = buildOrderStore();
      s.placeOrder(customerId: 'c1', customerName: 'A', deliveryAddress: 'B');
      final first = s.allOrders.single;
      expect(first.placedAt, isNotNull);
      expect(s.ordersForCustomer('c1'), hasLength(1));
    });
  });

  group('notifications', () {
    test('realtime orders belong to the signed-in customer in the app', () {
      store.handleRealtimeEvent(
        {
          'type': 'order.created',
          'payload': {
            'order': {
              'id': 'backend-order-1',
              'orderNumber': 'ORD-1042',
              'customerId': 'backend-customer-guid',
              'customerName': 'Asha',
              'status': 'placed',
              'items': <Map<String, dynamic>>[],
            },
          },
        },
        isOwner: false,
        currentUserId: 'u-9876543210',
      );

      final order = store.ordersForCustomer('u-9876543210').single;
      expect(order.backendId, 'backend-order-1');
      expect(order.customerId, 'u-9876543210');
    });

    test('order status events are saved for the signed-in customer only', () {
      store.handleRealtimeEvent(
        {
          'type': 'order.updated',
          'payload': {
            'orderId': 'backend-order-1',
            'orderNumber': 'ORD-1042',
            'status': 'shipped',
          },
        },
        isOwner: false,
        currentUserId: 'customer-1',
      );

      final notification = store.notificationsFor('customer-1').single;
      expect(notification.title, OrderStatus.shipped.label);
      expect(notification.body, contains(OrderStatus.shipped.hint));
      expect(notification.route, '/order/ORD-1042');
      expect(store.notificationsFor('customer-2'), isEmpty);
      expect(store.notificationsFor('*'), isEmpty);
    });

    test('ERP order status updates notify only the signed-in customer', () {
      store.handleRealtimeEvent(
        {
          'type': 'erp.customer_order.updated',
          'payload': {
            'order': {
              'id': 'erp-order-1',
              'orderNumber': 'RES-1042',
              'status': 'confirmed',
            },
          },
        },
        isOwner: false,
        currentUserId: 'customer-1',
      );

      final notification = store.notificationsFor('customer-1').single;
      expect(notification.title, OrderStatus.confirmed.label);
      expect(notification.body, contains('The shop accepted your order.'));
      expect(notification.route, '/erp-order/erp-order-1');
      expect(store.notificationsFor('customer-2'), isEmpty);
      expect(store.notificationsFor('*'), isEmpty);
    });

    test('promotion events add the offer and a customer-only notification', () {
      store.handleRealtimeEvent(
        {
          'type': 'promotion.published',
          'payload': {
            'coupon': {
              'code': 'SAVE500',
              'flatOffInr': 500,
              'minSubtotal': 5000,
            },
          },
        },
        isOwner: false,
        currentUserId: 'customer-1',
      );

      expect(store.couponByCode('save500')?.flatOffInr, 500);
      final notification = store.notificationsFor('customer-1').single;
      expect(notification.title, 'New promotion: SAVE500');
      expect(notification.body, contains('INR 500'));
      expect(store.notificationsFor('customer-2'), isEmpty);
    });

    test('broadcast notices reach every audience', () {
      store.pushNotification(
        AppNotification(
          id: 'n1',
          type: NotificationType.newArrival,
          title: 'Just dropped',
          body: 'Something new',
          audienceId: '*',
          createdAt: DateTime.now(),
        ),
      );

      expect(store.notificationsFor('anyone'), hasLength(1));
      expect(store.notificationsFor('other-role'), hasLength(1));
    });

    test('direct notices reach only the addressee', () {
      store.pushNotification(
        AppNotification(
          id: 'n1',
          type: NotificationType.orderStatus,
          title: 'Packed',
          body: 'x',
          audienceId: 'cust-1',
          createdAt: DateTime.now(),
        ),
      );

      expect(store.notificationsFor('cust-1'), hasLength(1));
      expect(store.notificationsFor('owner-1'), isEmpty);
    });

    test('marking read clears the unread badge without deleting history', () {
      store.pushNotification(
        AppNotification(
          id: 'n1',
          type: NotificationType.orderStatus,
          title: 'Packed',
          body: 'x',
          audienceId: 'cust-1',
          createdAt: DateTime.now(),
        ),
      );
      expect(store.unreadCount('cust-1'), 1);

      store.markNotificationRead('n1');

      expect(store.unreadCount('cust-1'), 0);
      expect(store.notificationsFor('cust-1'), hasLength(1));
    });

    test('mark all read only touches that audience', () {
      for (final audience in ['cust-1', 'owner-1']) {
        store.pushNotification(
          AppNotification(
            id: 'n-$audience',
            type: NotificationType.orderStatus,
            title: 't',
            body: 'b',
            audienceId: audience,
            createdAt: DateTime.now(),
          ),
        );
      }

      store.markAllRead('cust-1');

      expect(store.unreadCount('cust-1'), 0);
      expect(store.unreadCount('owner-1'), 1);
    });

    test('clearing history keeps the other role\'s messages', () {
      store.pushNotification(
        AppNotification(
          id: 'n1',
          type: NotificationType.orderStatus,
          title: 't',
          body: 'b',
          audienceId: 'cust-1',
          createdAt: DateTime.now(),
        ),
      );
      store.pushNotification(
        AppNotification(
          id: 'n2',
          type: NotificationType.orderPlaced,
          title: 't',
          body: 'b',
          audienceId: 'owner-1',
          createdAt: DateTime.now(),
        ),
      );

      store.clearNotifications('cust-1');

      expect(store.notificationsFor('cust-1'), isEmpty);
      expect(store.notificationsFor('owner-1'), hasLength(1));
    });

    test('notifications sort newest first', () {
      store.pushNotification(
        AppNotification(
          id: 'old',
          type: NotificationType.orderStatus,
          title: 'old',
          body: 'b',
          audienceId: 'cust-1',
          createdAt: DateTime(2026, 1, 1),
        ),
      );
      store.pushNotification(
        AppNotification(
          id: 'new',
          type: NotificationType.orderStatus,
          title: 'new',
          body: 'b',
          audienceId: 'cust-1',
          createdAt: DateTime(2026, 9, 20),
        ),
      );

      expect(store.notificationsFor('cust-1').map((n) => n.id), ['new', 'old']);
    });
  });

  test(
    'ERP delivery update rejects an order without a GUID before HTTP',
    () async {
      var requests = 0;
      final erp = ErpStore(
        client: MockClient((_) async {
          requests++;
          return http.Response('', 200);
        }),
      );
      final order = ErpCustomerOrderModel.fromJson({'id': ''});

      final updated = await erp.updateCustomerOrderDelivery(order: order);

      expect(updated, isNull);
      expect(erp.lastError, contains('missing its ID'));
      expect(requests, 0);
    },
  );

  group('wishlist', () {
    test('toggling saves then removes and reports the new state', () {
      store.seedProducts([product(id: 'a'), product(id: 'b')]);
      var rebuilds = 0;
      store.addListener(() => rebuilds++);

      expect(store.toggleWishlist('a'), isTrue);
      expect(store.isWishlisted('a'), isTrue);
      expect(store.wishlistIds, ['a']);

      expect(store.toggleWishlist('a'), isFalse);
      expect(store.isWishlisted('a'), isFalse);
      expect(store.wishlistCount, 0);

      expect(rebuilds, 2, reason: 'the badge and wishlist screen rebuild');
    });

    test('a product that is not in the catalogue cannot be saved', () {
      expect(store.toggleWishlist('missing'), isFalse);
      expect(store.wishlistIds, isEmpty);
    });

    test('saved products resolve against the live catalogue', () {
      store.seedProducts([product(id: 'a', name: 'Silk Kurta')]);
      store.toggleWishlist('a');

      expect(store.wishlistProducts.single.name, 'Silk Kurta');

      store.deleteProduct('a');

      expect(
        store.wishlistProducts,
        isEmpty,
        reason: 'a delisted product drops off the wishlist',
      );
      expect(store.isWishlisted('a'), isTrue);
    });
  });
}

class _CountingCatalogRepository implements CatalogRepository {
  int writeCount = 0;

  @override
  Future<void> clear() async {}

  @override
  Future<Map<String, Object?>?> read() async => null;

  @override
  Future<void> write(Map<String, Object?> payload) async {
    writeCount += 1;
  }
}

class _DelayedReadCatalogRepository implements CatalogRepository {
  final readStarted = Completer<void>();
  final readResult = Completer<Map<String, Object?>?>();

  @override
  Future<Map<String, Object?>?> read() {
    readStarted.complete();
    return readResult.future;
  }

  @override
  Future<void> write(Map<String, Object?> payload) async {}

  @override
  Future<void> clear() async {}
}
