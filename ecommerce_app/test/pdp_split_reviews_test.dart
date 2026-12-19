import 'package:ecommerce_app/core/demo_catalog.dart';
import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/product.dart';
import 'package:ecommerce_app/core/services/engagement_service.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/product/screens/product_detail_screen.dart';
import 'package:ecommerce_app/widgets/product_review_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SignedInCustomerAuth extends AuthProvider {
  _SignedInCustomerAuth() : super();

  static const AppUser _fakeUser = AppUser(
    id: 'buyer-1',
    name: 'Arul Buyer',
    email: 'arul@example.com',
    phone: '+919999999999',
    role: UserRole.customer,
  );

  @override
  AuthStatus get status => AuthStatus.signedIn;

  @override
  bool get isSignedIn => true;

  @override
  AppUser? get user => _fakeUser;

  @override
  UserRole? get role => UserRole.customer;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late BusinessConfigProvider configProvider;
  late CommerceStore store;
  late _SignedInCustomerAuth auth;
  late Product sample;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    configProvider = BusinessConfigProvider();
    await configProvider.load();
    final catalog = DemoCatalog.build(configProvider.config.categories);
    sample = catalog.first.copyWith(rating: 4.5, reviewCount: 2);
    store = CommerceStore()..seedProducts([sample, ...catalog.skip(1)]);
    auth = _SignedInCustomerAuth();

    EngagementService.fetchProductReviewsOverride = (productId) async {
      return ProductReviewsSnapshot(
        productId: productId,
        rating: 4.5,
        reviewCount: 2,
        histogram: const ProductRatingHistogram(fiveStar: 1, fourStar: 1),
        reviews: [
          ProductReviewEntry(
            id: 'rev-1',
            productId: productId,
            userId: 'u-10',
            authorName: 'Meera S',
            rating: 5,
            title: 'Heirloom workmanship',
            comment: 'Looks even better in daylight.',
            createdAt: DateTime.utc(2026, 12, 1),
            verifiedPurchase: true,
          ),
          ProductReviewEntry(
            id: 'rev-2',
            productId: productId,
            userId: 'u-11',
            authorName: 'Kavya R',
            rating: 4,
            title: 'Elegant clasp',
            comment: 'Comfortable weight for festive wear.',
            createdAt: DateTime.utc(2026, 12, 2),
          ),
        ],
      );
    };

    EngagementService.submitProductRatingOverride = ({
      required String productId,
      required int rating,
      String? title,
      String? comment,
    }) async {
      return ProductRatingResult(
        rating: 4.7,
        reviewCount: 3,
        version: 2,
        histogram: ProductRatingHistogram(
          fiveStar: rating == 5 ? 2 : 1,
          fourStar: rating == 4 ? 2 : 1,
          threeStar: rating == 3 ? 1 : 0,
          twoStar: rating == 2 ? 1 : 0,
          oneStar: rating == 1 ? 1 : 0,
        ),
        review: ProductReviewEntry(
          id: 'rev-3',
          productId: productId,
          userId: 'buyer-1',
          authorName: 'Arul Buyer',
          rating: rating,
          title: title ?? '',
          comment: comment ?? '',
          createdAt: DateTime.utc(2026, 12, 13),
          verifiedPurchase: true,
        ),
      );
    };
  });

  tearDown(() {
    EngagementService.fetchProductReviewsOverride = null;
    EngagementService.submitProductRatingOverride = null;
  });

  Widget buildHost() {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<BusinessConfigProvider>.value(
          value: configProvider,
        ),
        ChangeNotifierProvider<CommerceStore>.value(value: store),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ],
      child: MaterialApp(
        theme: configProvider.config.getTheme(),
        home: ProductDetailScreen(productId: sample.id),
      ),
    );
  }

  testWidgets(
    'desktop renders independent left & right scroll panels with Amazon reviews below gallery',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildHost());
      await tester.pumpAndSettle();

      final leftScrollbar = tester.widget<Scrollbar>(
        find.byKey(const ValueKey('pdp-left-scroll')),
      );
      final rightScrollbar = tester.widget<Scrollbar>(
        find.byKey(const ValueKey('pdp-right-scroll')),
      );

      expect(leftScrollbar.controller, isNotNull);
      expect(rightScrollbar.controller, isNotNull);
      expect(
        identical(leftScrollbar.controller, rightScrollbar.controller),
        isFalse,
      );

      // ProductReviewsPanel is inside the left panel scroll view.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('pdp-left-scroll')),
          matching: find.byType(ProductReviewsPanel),
        ),
        findsOneWidget,
      );

      // Hydrated DB reviews + Amazon histogram appear.
      expect(find.text('Heirloom workmanship'), findsOneWidget);
      expect(find.text('Elegant clasp'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('detail-review-filter-5')),
        findsOneWidget,
      );

      // Independent scroll: scrolling right panel leaves left at 0 and vice versa.
      rightScrollbar.controller!.jumpTo(120);
      await tester.pump();
      expect(rightScrollbar.controller!.offset, 120);
      expect(leftScrollbar.controller!.offset, 0);

      leftScrollbar.controller!.jumpTo(180);
      await tester.pump();
      expect(leftScrollbar.controller!.offset, 180);
      expect(rightScrollbar.controller!.offset, 120);

      // Histogram filter narrows visible comments to 5-star only, then toggles off.
      await tester.ensureVisible(
        find.byKey(const ValueKey('detail-review-filter-5')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('detail-review-filter-5')));
      await tester.pump();
      expect(find.text('Heirloom workmanship'), findsOneWidget);
      expect(find.text('Elegant clasp'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('detail-review-filter-5')));
      await tester.pump();
      expect(find.text('Elegant clasp'), findsOneWidget);

      // Submit a new 5-star review + headline + comment and verify DB persistence update.
      await tester.ensureVisible(
        find.byKey(const ValueKey('detail-review-star-5')),
      );
      await tester.tap(find.byKey(const ValueKey('detail-review-star-5')));
      await tester.pump();

      await tester.enterText(
        find.byKey(const ValueKey('detail-review-title')),
        'Royal bridal shine',
      );
      await tester.enterText(
        find.byKey(const ValueKey('detail-review-comment')),
        'Perfect hallmark finish and secure clasp.',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('detail-review-submit')),
      );
      await tester.tap(find.byKey(const ValueKey('detail-review-submit')));
      await tester.pumpAndSettle();

      expect(find.text('Royal bridal shine'), findsOneWidget);
      expect(
        find.text('Perfect hallmark finish and secure clasp.'),
        findsOneWidget,
      );
      expect(store.productById(sample.id)?.rating, 4.7);
      expect(store.productById(sample.id)?.reviewCount, 3);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('tablet layout renders compact horizontal BuyBar without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(768, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildHost());
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('pdp-left-scroll')), findsNothing);
    expect(find.text('Buy Now'), findsOneWidget);
    expect(find.byType(ProductReviewsPanel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile stacked layout renders cleanly without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildHost());
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('pdp-left-scroll')), findsNothing);
    expect(find.byType(ProductReviewsPanel), findsOneWidget);
    expect(find.text('Heirloom workmanship'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
