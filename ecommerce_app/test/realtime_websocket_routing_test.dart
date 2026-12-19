import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:ecommerce_app/core/models/erp_models.dart';
import 'package:ecommerce_app/core/services/binary_media_service.dart';
import 'package:ecommerce_app/core/services/realtime_service.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/services/realtime_socket_service.dart';

void main() {
  group('RealtimeSocketService', () {
    test('tracks disconnected state transitions safely', () {
      final socket = RealtimeSocketService();
      expect(socket.status, RealtimeConnectionStatus.disconnected);
      expect(socket.isConnected, isFalse);

      socket.disconnect();
      expect(socket.status, RealtimeConnectionStatus.disconnected);
      socket.dispose();
    });
  });

  group('ErpStore.handleRealtimeEvent role routing', () {
    test(
      'customer receives payment recorded, billing completed, company settings, and gold rate events',
      () {
        final erp = ErpStore();

        erp.handleRealtimeEvent({
          'type': 'erp.customer_order.payment.recorded',
          'payload': {
            'order': {
              'id': 'ord-1',
              'orderNumber': 'CO-1001',
              'customerId': 'cust-1',
              'customerName': 'Meera',
              'customerPhone': '9876543210',
              'orderKind': 'b2b',
              'rateMode': 'today',
              'lockedRatePerGram': 14500,
              'billedRatePerGram': 14500,
              'status': 'confirmed',
              'paymentStatus': 'paid',
              'subtotal': 100000,
              'tax': 3000,
              'total': 103000,
              'paidAmount': 103000,
              'balanceDue': 0,
              'oldGoldDeduction': 0,
              'deliveryStatus': 'pending',
              'deliveredQuantity': 0,
              'totalQuantity': 1,
              'allItemsReceived': true,
              'createdAt': '2026-12-05T06:00:00Z',
              'items': <Map<String, dynamic>>[],
            },
          },
        }, isOwner: false);
        expect(erp.customerOrders, hasLength(1));
        expect(erp.customerOrders.first.paymentStatus, 'paid');

        erp.handleRealtimeEvent({
          'type': 'master.gold_rate.created',
          'payload': {
            'rate': {
              'id': 'rate-1',
              'metal': 'Gold',
              'karat': '22K',
              'ratePerGram': 14600,
              'ratePer10g': 146000,
              'source': 'live',
              'effectiveAt': '2026-12-05T06:10:00Z',
            },
          },
        }, isOwner: false);
        expect(erp.goldRates, hasLength(1));
        expect(erp.goldRates.first.ratePerGram, 14600);

        erp.handleRealtimeEvent({
          'type': 'company.settings.updated',
          'payload': {
            'settings': {'companyName': 'Aurelle Heritage'},
          },
        }, isOwner: false);
        expect(erp.companySettings.companyName, 'Aurelle Heritage');

        // Privileged owner-only events remain blocked for customers.
        erp.handleRealtimeEvent({
          'type': 'erp.customer.upserted',
          'payload': {
            'customer': {
              'id': 'c-secret',
              'name': 'Hidden B2B Client',
              'phone': '9000000000',
            },
          },
        }, isOwner: false);
        expect(erp.erpCustomers, isEmpty);
        erp.dispose();
      },
    );

    test('kaarigar receives workshop order and payment events', () {
      final erp = ErpStore();

      erp.handleRealtimeEvent(
        {
          'type': 'workshop.order.created',
          'payload': {
            'order': {
              'id': 'wo-1',
              'orderNumber': 'WO-1001',
              'customerName': 'Walk-in',
              'kaarigarId': 'K-1',
              'kaarigarName': 'Mahesh Soni',
              'status': 'issued',
              'metal': 'Gold',
              'purity': '22K',
              'hsnCode': '7113',
              'issuedWeightGrams': 50,
              'consumedWeightGrams': 0,
              'returnedWeightGrams': 0,
              'issuedAt': '2026-12-05T06:00:00Z',
              'notes': '',
              'materials': <Map<String, dynamic>>[],
            },
          },
        },
        isOwner: false,
        isKaarigar: true,
      );
      expect(erp.workshopOrders, hasLength(1));
      expect(erp.workshopOrders.first.orderNumber, 'WO-1001');

      erp.handleRealtimeEvent(
        {
          'type': 'workshop.payment.created',
          'payload': {
            'payment': {
              'id': 'wp-1',
              'kaarigarId': 'K-1',
              'kaarigarName': 'Mahesh Soni',
              'amount': 5500,
              'paymentStatus': 'paid',
              'paymentMode': 'upi',
              'referenceNo': 'UPI123',
              'paidAt': '2026-12-05T06:15:00Z',
              'createdByName': 'Owner',
              'notes': '',
            },
          },
        },
        isOwner: false,
        isKaarigar: true,
      );
      expect(erp.kaarigarPayments, hasLength(1));
      expect(erp.kaarigarPayments.first.amount, 5500);

      // With kaarigar profile loaded, orders for another kaarigar are ignored,
      // while deletion removes matching orders live.
      erp.kaarigars.add(
        ErpKaarigarModel(
          id: 'K-1',
          name: 'Mahesh Soni',
          phone: '9876543210',
        ),
      );
      erp.handleRealtimeEvent(
        {
          'type': 'workshop.order.created',
          'payload': {
            'order': {
              'id': 'wo-other',
              'orderNumber': 'WO-9999',
              'customerName': 'Other',
              'kaarigarId': 'K-OTHER',
              'kaarigarName': 'Other Kaarigar',
              'status': 'issued',
              'metal': 'Gold',
              'purity': '22K',
              'issuedWeightGrams': 10,
              'consumedWeightGrams': 0,
              'returnedWeightGrams': 0,
              'issuedAt': '2026-12-05T06:00:00Z',
              'notes': '',
              'materials': <Map<String, dynamic>>[],
            },
          },
        },
        isOwner: false,
        isKaarigar: true,
      );
      expect(erp.workshopOrders.any((o) => o.id == 'wo-other'), isFalse);

      erp.handleRealtimeEvent(
        {'type': 'workshop.order.deleted', 'payload': {'id': 'wo-1'}},
        isOwner: false,
        isKaarigar: true,
      );
      expect(erp.workshopOrders, isEmpty);
      erp.dispose();
    });
  });

  group('CommerceStore.handleRealtimeEvent rate & workshop updates', () {
    test('customer applies Home Builder state from storefront updates', () {
      final store = CommerceStore(
        realtime: RealtimeService.instance,
        seedDemoData: false,
      );

      store.handleRealtimeEvent({
        'type': 'shop.storefront.updated',
        'payload': {
          'state': {
            'homeSectionContents': [
              {
                'sectionId': 'metal',
                'displayMode': 'selected',
                'productIds': ['product-1'],
              },
            ],
          },
        },
      }, isOwner: false);

      expect(store.homeSectionContentFor('metal')?.productIds, ['product-1']);
      store.dispose();
    });

    test(
      'updates storefront metal rates live on goldRateUpdated and notifies kaarigar on workshop events',
      () {
        final store = CommerceStore(
          realtime: RealtimeService.instance,
          seedDemoData: false,
        );

        store.handleRealtimeEvent({
          'type': 'shop.storefront.updated',
          'payload': {
            'goldRateUpdated': {
              'metal': 'Gold',
              'karat': '22K',
              'ratePerGram': 14850,
            },
          },
        }, isOwner: false);
        expect(store.goldRateInrPerGram, 14850);
        expect(store.ratesUpdatedAt, isNotNull);

        store.handleRealtimeEvent(
          {
            'type': 'workshop.order.created',
            'payload': {
              'order': {
                'orderNumber': 'WO-777',
                'kaarigarName': 'Mahesh Soni',
                'customerName': 'Stock lot',
              },
            },
          },
          isOwner: false,
          isKaarigar: true,
        );
        final notices = store.notificationsFor(
          'kar-9876511223',
          isOwner: false,
        );
        expect(notices, hasLength(1));
        expect(notices.first.route, '/kaarigar');
        expect(notices.first.title, 'New craft job assigned');

        store.handleRealtimeEvent(
          {
            'type': 'workshop.order.status.updated',
            'payload': {
              'order': {
                'id': 'wo-1',
                'orderNumber': 'WO-777',
                'kaarigarName': 'Renic',
                'customerName': 'Aurelle Buyer',
                'status': 'in_progress',
              },
            },
          },
          isOwner: true,
          isKaarigar: false,
        );
        final ownerNotices = store.notificationsFor('owner', isOwner: true);
        expect(
          ownerNotices.any(
            (n) =>
                n.title == 'Kaarigar accepted workshop order' &&
                n.body.contains('Renic accepted WO-777') &&
                n.route == '/owner/workshop',
          ),
          isTrue,
        );
        store.dispose();
      },
    );
  });

  group('BinaryMediaService GIF handling', () {
    test('detects GIF MIME type from header bytes and preserves animated thumbnails', () {
      final gifBytes = Uint8List.fromList('GIF89a\x01\x00\x01\x00'.codeUnits);
      expect(
        BinaryMediaService.inferContentType('upload_no_ext', bytes: gifBytes),
        'image/gif',
      );
      expect(
        BinaryMediaService.inferContentType('sample.GIF'),
        'image/gif',
      );
      expect(BinaryMediaService.isAnimatedOrVector('/api/images/abc.gif'), isTrue);
      expect(BinaryMediaService.isAnimatedOrVector('data:image/gif;base64,AAA'), isTrue);
      expect(BinaryMediaService.isAnimatedOrVector('/api/images/photo.jpg'), isFalse);
    });
  });
}
