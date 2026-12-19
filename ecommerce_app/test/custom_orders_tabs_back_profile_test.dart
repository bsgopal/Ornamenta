import 'package:common_widgets/common_widgets.dart';
import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/services/binary_media_service.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/customer/screens/customer_custom_order_screen.dart';
import 'package:ecommerce_app/features/shell/app_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('AppUser hides synthetic .local emails and shows real emails', () {
    const synthetic = AppUser(
      id: 'u1',
      name: 'Arul',
      email: 'buyer.8667395753@aurellejewels.local',
      phone: '8667395753',
      role: UserRole.customer,
    );
    expect(synthetic.hasRealEmail, isFalse);
    expect(synthetic.displayEmail, 'Not provided');

    final real = synthetic.copyWith(email: 'arul@goldhouse.in');
    expect(real.hasRealEmail, isTrue);
    expect(real.displayEmail, 'arul@goldhouse.in');
  });

  test('AuthProvider.updateProfile updates name, phone, and email', () async {
    final auth = AuthProvider();
    await auth.restore();
    auth.sendOtp('9876543210');
    await auth.verifyOtp('9876543210', AuthProvider.demoOtp);

    final err = await auth.updateProfile(
      name: 'Arul Jewels Pvt Ltd',
      phone: '9876543210',
      email: 'arul@jewels.in',
    );
    expect(err, isNull);
    expect(auth.user?.name, 'Arul Jewels Pvt Ltd');
    expect(auth.user?.email, 'arul@jewels.in');
    expect(auth.user?.hasRealEmail, isTrue);
  });

  testWidgets(
    'AppBarWidget Back button falls back to /app when GoRouter cannot pop',
    (tester) async {
      final router = GoRouter(
        initialLocation: '/custom-orders',
        routes: [
          GoRoute(
            path: '/app',
            builder: (_, __) => const Scaffold(body: Text('HOME SCREEN')),
          ),
          GoRoute(
            path: '/custom-orders',
            builder: (_, __) => const Scaffold(
              appBar: AppBarWidget(title: 'Custom Orders', showBack: true),
              body: Text('CUSTOM BODY'),
            ),
          ),
        ],
      );

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      expect(find.text('CUSTOM BODY'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
      await tester.pumpAndSettle();
      expect(find.text('HOME SCREEN'), findsOneWidget);
    },
  );

  testWidgets(
    'Desktop AppHeader renders Custom Orders tab and Back button when not on /app',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final auth = AuthProvider();
      final config = BusinessConfigProvider();
      final commerce = CommerceStore(seedDemoData: false);
      final erp = ErpStore();

      final router = GoRouter(
        initialLocation: '/custom-orders',
        routes: [
          GoRoute(
            path: '/app',
            builder: (_, __) => const Scaffold(body: Text('HOME PAGE')),
          ),
          GoRoute(
            path: '/custom-orders',
            builder: (_, __) => Scaffold(
              body: Column(
                children: [
                  AppHeader(onMenu: () {}),
                  const Expanded(child: CustomerCustomOrderScreen()),
                ],
              ),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider.value(value: config),
            ChangeNotifierProvider.value(value: commerce),
            ChangeNotifierProvider.value(value: erp),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Custom Orders'), findsWidgets);
      expect(find.text('Jewellery Catalogue'), findsOneWidget);
      expect(find.text('Orders & Payments'), findsOneWidget);
      expect(find.text('New Custom Order'), findsOneWidget);
      expect(find.text('Create Custom Order'), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);

      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('HOME PAGE'), findsOneWidget);
    },
  );

  testWidgets(
    'Clicking New Custom Order opens responsive dialog with weight ranges, no making charge, and added items table',
    (tester) async {
      for (final size in const [
        Size(320, 640),
        Size(390, 844),
        Size(768, 1024),
        Size(1440, 900),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        final auth = AuthProvider();
        final config = BusinessConfigProvider();
        final commerce = CommerceStore(seedDemoData: false);
        final erp = ErpStore();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: config),
              ChangeNotifierProvider.value(value: commerce),
              ChangeNotifierProvider.value(value: erp),
            ],
            child: const MaterialApp(home: CustomerCustomOrderScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('New Custom Order'));
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsOneWidget);
        expect(find.text('Create Custom Jewellery Order'), findsOneWidget);
        expect(find.text('1. PURITY *'), findsOneWidget);
        expect(find.text('2. METAL *'), findsOneWidget);
        expect(find.text('3. ITEM *'), findsOneWidget);
        expect(find.text('5. DESIGN'), findsOneWidget);
        expect(find.text('10. MAKING CHARGE TYPE'), findsNothing);
        expect(find.text('Making Charge Value'), findsNothing);
        expect(find.text('Gross Weight Range (g)'), findsOneWidget);
        expect(find.text('Net Weight Range (g)'), findsOneWidget);
        expect(find.text('Added Items for Custom Order'), findsOneWidget);
        expect(find.text('Submit Custom Order'), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'custom order dialog at ${size.width}x${size.height}',
        );

        await tester.enterText(
          find.widgetWithText(
            TextField,
            'Custom Item Title * (auto-filled from Purity + Metal + Item)',
          ),
          '22K Gold Choker',
        );
        final minFields = find.widgetWithText(TextField, 'Min (g)');
        final maxFields = find.widgetWithText(TextField, 'Max (g)');
        await tester.enterText(minFields.at(0), '45');
        await tester.enterText(maxFields.at(0), '50');
        await tester.enterText(minFields.at(1), '40');
        await tester.enterText(maxFields.at(1), '45');
        await tester.pump();

        final addBtn = find.text('Add Item to Table');
        await tester.ensureVisible(addBtn);
        await tester.pumpAndSettle();
        await tester.tap(addBtn);
        await tester.pumpAndSettle();

        expect(find.text('22K Gold Choker'), findsOneWidget);
        expect(find.textContaining('45–50 g'), findsOneWidget);
        expect(find.textContaining('40–45 g'), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'custom order table populated at ${size.width}x${size.height}',
        );

        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  test('BinaryMediaService infers all image and video MIME types accurately', () {
    expect(BinaryMediaService.inferContentType('hero.png'), 'image/png');
    expect(BinaryMediaService.inferContentType('hero.jpeg'), 'image/jpeg');
    expect(BinaryMediaService.inferContentType('hero.gif'), 'image/gif');
    expect(BinaryMediaService.inferContentType('hero.avif'), 'image/avif');
    expect(BinaryMediaService.inferContentType('hero.webp'), 'image/webp');
    expect(BinaryMediaService.inferContentType('logo.svg'), 'image/svg+xml');
    expect(BinaryMediaService.inferContentType('clip.mp4'), 'video/mp4');
    expect(BinaryMediaService.inferContentType('clip.webm'), 'video/webm');
    expect(BinaryMediaService.inferContentType('clip.mov'), 'video/quicktime');
    expect(BinaryMediaService.isVideo('https://host/banner.mp4'), isTrue);
    expect(BinaryMediaService.isVideo('https://host/banner.avif'), isFalse);
  });
}
