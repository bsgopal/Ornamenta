import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class _LiveWsHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.idleTimeout = Duration.zero;
    return client;
  }
}

Future<Map<String, dynamic>> _loginOtp(String phone) async {
  const base = 'http://127.0.0.1:5080';
  final req = await http.post(
    Uri.parse('$base/api/v1/auth/otp/request'),
    headers: const {'Content-Type': 'application/json'},
    body: jsonEncode({'phone': phone}),
  );
  if (req.statusCode != 200 && req.statusCode != 202) {
    throw StateError('OTP request failed ($phone): ${req.statusCode} ${req.body}');
  }
  final ver = await http.post(
    Uri.parse('$base/api/v1/auth/otp/verify'),
    headers: const {'Content-Type': 'application/json'},
    body: jsonEncode({'phone': phone, 'code': '123456'}),
  );
  if (ver.statusCode != 200) {
    throw StateError('OTP verify failed ($phone): ${ver.statusCode} ${ver.body}');
  }
  return Map<String, dynamic>.from(jsonDecode(ver.body) as Map);
}

Future<void> _runPsql(String sql) async {
  const psql = r'C:\Program Files\PostgreSQL\19\bin\psql.exe';
  if (!File(psql).existsSync()) return;
  await Process.run(
    psql,
    ['-U', 'jewelry', '-d', 'jewelryb2b', '-c', sql],
    environment: {'PGPASSWORD': 'jewelry'},
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Live WebSocket E2E: Owner, Customer & Kaarigar receive realtime notifications and live state updates',
    () async {
      final prevOverrides = HttpOverrides.current;
      HttpOverrides.global = _LiveWsHttpOverrides();
      addTearDown(() => HttpOverrides.global = prevOverrides);
      SharedPreferences.setMockInitialValues({});

      const base = 'http://127.0.0.1:5080';
      const wsBase = 'ws://127.0.0.1:5080/api/v1/realtime';

      final ownerAuth = await _loginOtp('+919894840711');
      final custAuth = await _loginOtp('+918667395753');
      final karAuth = await _loginOtp('+919361226043');

      final ownerToken = ownerAuth['accessToken'] as String;
      final custToken = custAuth['accessToken'] as String;
      final karToken = karAuth['accessToken'] as String;
      final custUserId = (custAuth['user'] as Map)['id'].toString();
      final karUserId = (karAuth['user'] as Map)['id'].toString();

      final ownerHdr = {
        'Authorization': 'Bearer $ownerToken',
        'Content-Type': 'application/json',
      };
      final custHdr = {
        'Authorization': 'Bearer $custToken',
        'Content-Type': 'application/json',
      };
      final karHdr = {
        'Authorization': 'Bearer $karToken',
        'Content-Type': 'application/json',
      };

      final ownerCommerce = CommerceStore();
      final ownerErp = ErpStore();
      final custCommerce = CommerceStore();
      final custErp = ErpStore();
      final karCommerce = CommerceStore();
      final karErp = ErpStore();

      final ownerEvents = <Map<String, dynamic>>[];
      final custEvents = <Map<String, dynamic>>[];
      final karEvents = <Map<String, dynamic>>[];

      final ownerWs = await WebSocket.connect('$wsBase?access_token=$ownerToken');
      final custWs = await WebSocket.connect('$wsBase?access_token=$custToken');
      final karWs = await WebSocket.connect('$wsBase?access_token=$karToken');

      final subs = <StreamSubscription<dynamic>>[
        ownerWs.listen((raw) {
          if (raw is! String) return;
          final ev = Map<String, dynamic>.from(jsonDecode(raw) as Map);
          ownerEvents.add(ev);
          ownerCommerce.handleRealtimeEvent(
            ev,
            isOwner: true,
            isKaarigar: false,
            currentUserId: (ownerAuth['user'] as Map)['id'].toString(),
          );
          ownerErp.handleRealtimeEvent(ev, isOwner: true, isKaarigar: false);
        }),
        custWs.listen((raw) {
          if (raw is! String) return;
          final ev = Map<String, dynamic>.from(jsonDecode(raw) as Map);
          custEvents.add(ev);
          custCommerce.handleRealtimeEvent(
            ev,
            isOwner: false,
            isKaarigar: false,
            currentUserId: custUserId,
          );
          custErp.handleRealtimeEvent(ev, isOwner: false, isKaarigar: false);
        }),
        karWs.listen((raw) {
          if (raw is! String) return;
          final ev = Map<String, dynamic>.from(jsonDecode(raw) as Map);
          karEvents.add(ev);
          karCommerce.handleRealtimeEvent(
            ev,
            isOwner: false,
            isKaarigar: true,
            currentUserId: karUserId,
          );
          karErp.handleRealtimeEvent(ev, isOwner: false, isKaarigar: true);
        }),
      ];

      Future<Map<String, dynamic>> waitForEvent(
        List<Map<String, dynamic>> list,
        String type, {
        bool Function(Map<String, dynamic>)? where,
      }) async {
        final deadline = DateTime.now().add(const Duration(seconds: 6));
        while (DateTime.now().isBefore(deadline)) {
          for (final ev in List<Map<String, dynamic>>.from(list)) {
            if (ev['type'] == type && (where == null || where(ev))) {
              return ev;
            }
          }
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        fail('Timed out waiting for WebSocket event "$type" (seen: ${list.map((e) => e['type']).toList()})');
      }

      String? customOrderId;
      String? woId;
      String? productId;
      String? erpOrderId;
      String? invoiceId;
      String? transportId;
      String kaarigarId = 'K-01a24664c31c74';
      double kaarigarPendingBefore = 0;

      try {
        // Resolve kaarigar id + initial dues
        final kRes = await http.get(
          Uri.parse('$base/api/v1/owner/workshop/kaarigars'),
          headers: ownerHdr,
        );
        final kList = jsonDecode(kRes.body) as List;
        final matchedKar = kList
            .whereType<Map>()
            .firstWhere((k) => k['userId'] == karUserId, orElse: () => kList.first);
        kaarigarId = matchedKar['id'].toString();
        kaarigarPendingBefore = (matchedKar['pendingDues'] as num?)?.toDouble() ?? 0;

        // ─── A. Customer creates Custom Order -> Owner WS notification + ERP data update ───
        final coResp = await http.post(
          Uri.parse('$base/api/v1/customer/custom-orders'),
          headers: custHdr,
          body: jsonEncode({
            'items': [
              {
                'itemName': 'WS Live Ring',
                'category': 'Rings',
                'metal': 'Gold',
                'purity': '22K',
                'grossWeightMinGrams': 8.0,
                'grossWeightMaxGrams': 10.0,
                'quantity': 1,
              },
            ],
            'estimatedTotal': 72000,
          }),
        );
        expect(coResp.statusCode, anyOf(200, 201));
        customOrderId = (jsonDecode(coResp.body) as Map)['id'].toString();

        await waitForEvent(
          ownerEvents,
          'erp.custom_order.created',
          where: (e) => (e['payload']['customOrder'] as Map)['id'] == customOrderId,
        );
        expect(ownerErp.customOrders.any((o) => o.id == customOrderId), isTrue);
        expect(
          ownerCommerce.allNotifications.any(
            (n) => n.title == 'New custom order request',
          ),
          isTrue,
        );
        expect(
          karEvents.any((e) => e['type'] == 'erp.custom_order.created'),
          isFalse,
          reason: 'Kaarigar socket must never receive raw customer custom order PII',
        );

        // ─── B. ERP converts Custom Order -> Workshop Order -> Kaarigar WS + Customer WS ───
        final woResp = await http.post(
          Uri.parse('$base/api/v1/owner/workshop/orders/from-custom-order'),
          headers: ownerHdr,
          body: jsonEncode({
            'customOrderId': customOrderId,
            'kaarigarId': kaarigarId,
            'metal': 'Gold',
            'purity': '22K',
            'materials': [
              {
                'kind': 'metal_bar',
                'materialName': '22K Gold Bar',
                'purity': '22K',
                'weightGrams': 12.0,
                'unit': 'grams',
              },
            ],
          }),
        );
        expect(woResp.statusCode, 200);
        woId = (jsonDecode(woResp.body) as Map)['id'].toString();

        final karOrderCreated = await waitForEvent(
          karEvents,
          'workshop.order.created',
          where: (e) => (e['payload']['order'] as Map)['id'] == woId,
        );
        expect(
          ((karOrderCreated['payload']['order'] as Map)['customerName'] ?? '').toString(),
          isEmpty,
          reason: 'Kaarigar workshop.order.created payload must scrub customerName',
        );
        expect(karErp.workshopOrders.any((w) => w.id == woId), isTrue);
        expect(
          karCommerce.allNotifications.any((n) => n.title == 'New craft job assigned'),
          isTrue,
        );

        await waitForEvent(
          custEvents,
          'erp.custom_order.status.updated',
          where: (e) => (e['payload']['customOrder'] as Map)['id'] == customOrderId,
        );
        expect(
          custCommerce.allNotifications.any(
            (n) => n.title == 'Custom Order in Production',
          ),
          isTrue,
        );

        // ─── C. Kaarigar accepts & consumes -> Owner WS notifications + unstockedOrders update ───
        final accResp = await http.patch(
          Uri.parse('$base/api/v1/kaarigar/my-orders/$woId/status'),
          headers: karHdr,
          body: jsonEncode({'status': 'in_progress'}),
        );
        expect(accResp.statusCode, 200);

        await waitForEvent(
          ownerEvents,
          'workshop.order.status.updated',
          where: (e) => (e['payload']['order'] as Map)['id'] == woId,
        );
        expect(
          ownerCommerce.allNotifications.any(
            (n) => n.title == 'Kaarigar accepted workshop order',
          ),
          isTrue,
        );

        final conResp = await http.post(
          Uri.parse('$base/api/v1/kaarigar/my-orders/$woId/consume'),
          headers: karHdr,
          body: jsonEncode({
            'consumptionType': 'full_complete',
            'itemName': 'WS Live Ring',
            'metal': 'Gold',
            'purity': '22K',
            'grossWeightGrams': 10.0,
            'metalReturnedGrams': 1.5,
            'labourPayable': 1200,
          }),
        );
        expect(conResp.statusCode, 200);
        final consumptionId = (jsonDecode(conResp.body) as Map)['id'].toString();

        await waitForEvent(
          ownerEvents,
          'workshop.order.consumed',
          where: (e) => (e['payload']['order'] as Map)['id'] == woId,
        );
        expect(
          ownerErp.unstockedOrders.any((u) => u.workshopOrderId == woId),
          isTrue,
        );
        expect(
          ownerCommerce.allNotifications.any(
            (n) => n.title == 'Workshop order completed',
          ),
          isTrue,
        );

        // ─── D. Owner creates Stock from consumption -> WS adds stockRow & removes unstockedOrder ───
        final mastersJson = jsonDecode(
          (await http.get(Uri.parse('$base/api/v1/masters'), headers: ownerHdr)).body,
        ) as Map;
        final catsJson = jsonDecode(
          (await http.get(Uri.parse('$base/api/v1/categories'))).body,
        ) as List;
        final brandId = ((mastersJson['brands'] as List).first as Map)['id'].toString();
        final catId = (catsJson.first as Map)['id'].toString();

        final prodResp = await http.post(
          Uri.parse('$base/api/v1/owner/products'),
          headers: ownerHdr,
          body: jsonEncode({
            'brandId': brandId,
            'categoryId': catId,
            'name': 'WS Live Ring',
            'sku': 'WS-RNG-${DateTime.now().millisecondsSinceEpoch % 10000}',
            'description': 'WS live stock test',
            'price': 75000,
            'mrp': 79000,
            'minimumOrderQuantity': 1,
            'initialStock': 1,
            'deliveryDays': 2,
            'family': 'Ring',
            'style': 'Classic',
            'metal': 'Gold',
            'purity': '22K',
            'audience': 'Women',
            'occasions': ['Daily'],
            'highlights': ['BIS 916'],
            'imageMediaIds': [],
            'sizes': [],
            'shades': [],
            'wholesalePriceTiers': [],
            'specs': {},
            'version': null,
            'status': 'active',
            'stockStatus': 'available',
            'sourceOrderKind': 'workshop',
            'sourceOrderId': woId,
            'sourceConsumptionId': consumptionId,
          }),
        );
        expect(prodResp.statusCode, anyOf(200, 201));
        productId = (jsonDecode(prodResp.body) as Map)['id'].toString();

        await waitForEvent(
          ownerEvents,
          'owner.product.created',
          where: (e) => (e['payload']['product'] as Map)['id'] == productId,
        );
        expect(ownerErp.stockRows.any((r) => r.id == productId), isTrue);
        expect(
          ownerErp.unstockedOrders.any((u) => u.workshopOrderId == woId),
          isFalse,
        );

        // ─── E. Reservation Order -> Billing -> Transport -> Customer WS Notifications ───
        final ordResp = await http.post(
          Uri.parse('$base/api/v1/owner/customer-orders'),
          headers: ownerHdr,
          body: jsonEncode({
            'walkInName': 'Arul',
            'walkInPhone': '+918667395753',
            'orderKind': 'reservation',
            'rateMode': 'fixed_rate',
            'reservedProductIds': [productId],
            'advanceAmount': 10000,
            'paymentMode': 'UPI',
          }),
        );
        expect(ordResp.statusCode, anyOf(200, 201));
        erpOrderId = (jsonDecode(ordResp.body) as Map)['id'].toString();

        final billResp = await http.post(
          Uri.parse('$base/api/v1/owner/billing/complete'),
          headers: ownerHdr,
          body: jsonEncode({
            'billingMode': 'customer_order',
            'customerOrderId': erpOrderId,
            'customerName': 'Arul',
            'customerPhone': '+918667395753',
            'items': [
              {'productId': productId},
            ],
            'splitPayments': [
              {'mode': 'Cash', 'amount': 67250},
            ],
            'oldGoldDeduction': 0,
            'discountAmount': 0,
            'taxPercent': 3.0,
          }),
        );
        expect(billResp.statusCode, 200);
        await waitForEvent(ownerEvents, 'erp.billing.completed');
        invoiceId = ownerErp.billingHistory
            .firstWhere((b) => b.sourceId == erpOrderId)
            .id;

        final trpResp = await http.post(
          Uri.parse('$base/api/v1/owner/transport-stocks'),
          headers: ownerHdr,
          body: jsonEncode({
            'customerOrderId': erpOrderId,
            'customerName': 'Arul',
            'customerPhone': '+918667395753',
            'customerAddress': 'Chennai',
            'transporterName': 'Blue Dart',
            'trackingNumber': 'BD-WS-01',
            'items': [
              {
                'id': '1',
                'productId': productId,
                'name': 'WS Live Ring',
                'quantity': 1,
                'weightGrams': 10.0,
                'value': 75000,
              },
            ],
            'totalWeightGrams': 10.0,
            'totalValue': 75000,
          }),
        );
        expect(trpResp.statusCode, 200);
        transportId = (jsonDecode(trpResp.body) as Map)['id'].toString();

        await waitForEvent(
          ownerEvents,
          'erp.transport_stock.created',
          where: (e) => (e['payload']['transportStock'] as Map)['id'] == transportId,
        );
        await waitForEvent(
          custEvents,
          'erp.transport_stock.created',
          where: (e) => (e['payload']['transportStock'] as Map)['id'] == transportId,
        );
        expect(
          custCommerce.allNotifications.any((n) => n.title == 'Shipment Created'),
          isTrue,
        );

        final delivResp = await http.patch(
          Uri.parse('$base/api/v1/owner/transport-stocks/$transportId/status'),
          headers: ownerHdr,
          body: jsonEncode({'status': 'delivered'}),
        );
        expect(delivResp.statusCode, 200);

        await waitForEvent(
          custEvents,
          'erp.transport_stock.status.updated',
          where: (e) =>
              (e['payload']['transportStock'] as Map)['id'] == transportId &&
              (e['payload']['transportStock'] as Map)['status'] == 'delivered',
        );
        expect(
          custCommerce.allNotifications.any((n) => n.title == 'Shipment Update'),
          isTrue,
        );
        expect(
          karEvents.any(
            (e) =>
                e['type'].toString().startsWith('erp.custom_order.') ||
                e['type'].toString().startsWith('erp.customer_order.') ||
                e['type'].toString().startsWith('erp.billing.') ||
                e['type'].toString().startsWith('erp.transport_stock.'),
          ),
          isFalse,
          reason: 'Kaarigar socket must never receive ERP/customer PII events',
        );
      } finally {
        for (final s in subs) {
          await s.cancel();
        }
        await ownerWs.close();
        await custWs.close();
        await karWs.close();

        if (transportId != null) {
          await _runPsql(
            "DELETE FROM ordering.transport_stocks WHERE id = '$transportId'; "
            "DELETE FROM platform.audit_log WHERE entity_id = '$transportId';",
          );
        }
        if (invoiceId != null) {
          await _runPsql(
            "DELETE FROM ordering.custom_invoices WHERE id = '$invoiceId';",
          );
        }
        if (erpOrderId != null) {
          await _runPsql(
            "DELETE FROM ordering.customer_payment_logs WHERE order_id = '$erpOrderId'; "
            "DELETE FROM ordering.orders WHERE id = '$erpOrderId';",
          );
        }
        if (productId != null) {
          await _runPsql(
            "DELETE FROM catalog.stock_levels WHERE product_id = '$productId'; "
            "DELETE FROM catalog.products WHERE id = '$productId';",
          );
        }
        if (woId != null) {
          await _runPsql(
            "DELETE FROM workshop.consumption_logs WHERE workshop_order_id = '$woId'; "
            "DELETE FROM workshop.order_materials WHERE workshop_order_id = '$woId'; "
            "DELETE FROM workshop.orders WHERE id = '$woId'; "
            "UPDATE workshop.kaarigars SET pending_dues_minor = ${(kaarigarPendingBefore * 100).round()} WHERE id = '$kaarigarId';",
          );
        }
        if (customOrderId != null) {
          await _runPsql(
            "DELETE FROM ordering.custom_orders WHERE id = '$customOrderId';",
          );
        }
      }
    },
  );
}
