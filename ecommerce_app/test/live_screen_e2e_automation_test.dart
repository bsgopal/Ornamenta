import 'dart:io';

import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/owner/screens/owner_transport_creation_screen.dart';
import 'package:ecommerce_app/features/product/screens/product_detail_screen.dart';
import 'package:ecommerce_app/utils/token_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LiveHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.idleTimeout = Duration.zero;
    return client;
  }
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

  testWidgets(
    'Live Screen E2E Automation: Billing -> Transport Creation UI & Customer PDP Reviews -> PostgreSQL',
    (tester) async {
      final prevOverrides = HttpOverrides.current;
      HttpOverrides.global = _LiveHttpOverrides();
      addTearDown(() => HttpOverrides.global = prevOverrides);

      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final configProvider = BusinessConfigProvider();
      await tester.runAsync(() => configProvider.load());
      final auth = AuthProvider(requireBackendUserCheck: true);
      final commerce = CommerceStore();
      final erp = ErpStore();

      String? billedStockId;
      String? createdOrderId;
      String? createdInvoiceId;
      String? createdTransportId;
      String? createdReviewId;
      String? reviewedProductId;

      try {
        // ─── PHASE 1: Shop Owner live OTP login + POS billing + Transport UI ───
        await tester.runAsync(() async {
          final reqErr = await auth.requestOtpFromBackend(
            '+919345578103',
            role: UserRole.owner,
          );
          expect(reqErr, isNull);
          final verErr = await auth.verifyOtp(
            '+919345578103',
            '123456',
            role: UserRole.owner,
          );
          expect(verErr, isNull);
          expect(TokenManager.getToken(), isNotNull);

          await erp.fetchStockRows();
          final availableStock = erp.stockRows.firstWhere(
            (s) => s.stockStatus == 'available',
          );
          billedStockId = availableStock.id;
          final payAmount = (availableStock.price * 1.03).roundToDouble();

          await erp.completeBilling({
            'billingMode': 'single_stock',
            'customerName': 'E2E Auto Buyer',
            'customerPhone': '+919876500000',
            'items': [
              {'productId': availableStock.id},
            ],
            'splitPayments': [
              {'mode': 'cash', 'amount': payAmount},
            ],
            'oldGoldDeduction': 0,
            'discountAmount': 0,
            'taxPercent': 3.0,
          });
        });

        final targetInvoice = erp.billingHistory.firstWhere(
          (inv) =>
              inv.customerOrPartyName == 'E2E Auto Buyer' &&
              inv.sourceId.isNotEmpty,
        );
        createdInvoiceId = targetInvoice.id;
        createdOrderId = targetInvoice.sourceId;

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<BusinessConfigProvider>.value(
                value: configProvider,
              ),
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<CommerceStore>.value(value: commerce),
              ChangeNotifierProvider<ErpStore>.value(value: erp),
            ],
            child: MaterialApp(
              theme: configProvider.config.getTheme(),
              home: const OwnerTransportCreationScreen(),
            ),
          ),
        );
        // Allow initState post-frame live fetches to settle.
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 600)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text(targetInvoice.invoiceNumber), findsOneWidget);

        await tester.tap(find.text(targetInvoice.invoiceNumber));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Transport Details'), findsOneWidget);
        expect(find.text('Items to Transport'), findsOneWidget);

        final trackingTag = 'BD-AUTO-${DateTime.now().millisecondsSinceEpoch}';
        await tester.enterText(
          find.widgetWithText(TextField, 'Transporter / Courier Service Name'),
          'Blue Dart Express',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Tracking Number'),
          trackingTag,
        );
        await tester.pump();

        await tester.ensureVisible(find.text('Create Transport Record'));
        await tester.pump();
        await tester.tap(find.text('Create Transport Record'));
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          if (find.text('Transport Created Successfully').evaluate().isNotEmpty) {
            break;
          }
        }

        final created = erp.transportStocks.firstWhere(
          (t) => t.trackingNumber == trackingTag,
        );
        createdTransportId = created.id;

        expect(find.text('Transport Created Successfully'), findsOneWidget);
        expect(find.textContaining(created.transportNumber), findsOneWidget);

        await tester.tap(find.text('Close'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // ─── PHASE 2: Customer live OTP login + PDP 2-panel & DB Review E2E ───
        await tester.runAsync(() async {
          await auth.signOut();
          final reqErr = await auth.requestOtpFromBackend(
            '+918667395753',
            role: UserRole.customer,
          );
          expect(reqErr, isNull);
          final verErr = await auth.verifyOtp(
            '+918667395753',
            '123456',
            role: UserRole.customer,
          );
          expect(verErr, isNull);
          await commerce.fetchLiveCatalog(force: true);
        });

        final liveProduct = commerce.shopProducts.isNotEmpty
            ? commerce.shopProducts.first
            : commerce.allProducts.first;
        reviewedProductId = liveProduct.id;

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<BusinessConfigProvider>.value(
                value: configProvider,
              ),
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProvider<CommerceStore>.value(value: commerce),
              ChangeNotifierProvider<ErpStore>.value(value: erp),
            ],
            child: MaterialApp(
              theme: configProvider.config.getTheme(),
              home: ProductDetailScreen(productId: liveProduct.id),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 600)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byKey(const ValueKey('pdp-left-scroll')), findsOneWidget);
        expect(find.byKey(const ValueKey('pdp-right-scroll')), findsOneWidget);
        expect(find.text('Buy Now'), findsOneWidget);
        expect(find.text('Add to Bag'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const ValueKey('detail-review-star-5')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('detail-review-star-5')));
        await tester.pump();

        await tester.enterText(
          find.byKey(const ValueKey('detail-review-title')),
          'E2E Screen Verified',
        );
        await tester.enterText(
          find.byKey(const ValueKey('detail-review-comment')),
          'Verified via automated screen execution.',
        );
        await tester.pump();

        await tester.ensureVisible(
          find.byKey(const ValueKey('detail-review-submit')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('detail-review-submit')));
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          final matching = commerce
              .reviewsForProduct(liveProduct.id)
              .where(
                (r) =>
                    r.title == 'E2E Screen Verified' &&
                    !r.id.startsWith('REV-'),
              );
          if (matching.isNotEmpty) {
            createdReviewId = matching.first.id;
            break;
          }
        }
        await tester.pump(const Duration(milliseconds: 200));

        expect(createdReviewId, isNotNull);
        expect(find.text('E2E Screen Verified'), findsOneWidget);
        expect(
          find.text('Verified via automated screen execution.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 20));
      } finally {
        await tester.runAsync(() async {
          if (createdTransportId != null) {
            await _runPsql(
              "DELETE FROM ordering.transport_stocks WHERE id = '$createdTransportId'; "
              "DELETE FROM platform.audit_log WHERE entity_id = '$createdTransportId';",
            );
          }
          if (createdInvoiceId != null) {
            await _runPsql(
              "DELETE FROM ordering.custom_invoices WHERE id = '$createdInvoiceId';",
            );
          }
          if (createdOrderId != null) {
            await _runPsql(
              "DELETE FROM ordering.customer_payment_logs WHERE order_id = '$createdOrderId'; "
              "DELETE FROM ordering.orders WHERE id = '$createdOrderId';",
            );
          }
          if (billedStockId != null) {
            await _runPsql(
              "UPDATE catalog.products SET stock_status = 'available' WHERE id = '$billedStockId'; "
              "UPDATE catalog.stock_levels SET on_hand = GREATEST(1, on_hand) WHERE product_id = '$billedStockId';",
            );
          }
          if (createdReviewId != null && reviewedProductId != null) {
            await _runPsql(
              "DELETE FROM engagement.reviews WHERE id = '$createdReviewId'; "
              "UPDATE catalog.products SET rating_sum = GREATEST(0, rating_sum - 5), "
              "review_count = GREATEST(0, review_count - 1) WHERE id = '$reviewedProductId';",
            );
          }
        });
      }
    },
  );
}
