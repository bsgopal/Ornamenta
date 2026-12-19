import 'dart:convert';

import 'package:common_widgets/common_widgets.dart';
import 'package:ecommerce_app/core/models/masters.dart';
import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/customer/screens/customer_custom_order_screen.dart';
import 'package:ecommerce_app/features/shell/app_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'AppBarWidget dark #4A0E17 and black headers apply legible tab and action contrast',
    (tester) async {
      for (final headerBg in const [Color(0xFF4A0E17), Color(0xFF171717)]) {
        late ThemeData capturedTheme;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(
              primary: headerBg,
              secondary: const Color(0xFF8A2B3B),
              accent: const Color(0xFFF4EAD4),
            ),
            home: DefaultTabController(
              length: 2,
              child: Scaffold(
                appBar: AppBarWidget(
                  title: 'Master Data Hub',
                  actions: [
                    Builder(
                      builder: (ctx) {
                        capturedTheme = Theme.of(ctx);
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: () {},
                              child: const Text('Export'),
                            ),
                            FilledButton(
                              onPressed: () {},
                              child: const Text('Add Master'),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                  bottom: const TabBar(
                    tabs: [
                      Tab(text: '1. Purity'),
                      Tab(text: '2. Metal'),
                    ],
                  ),
                ),
                body: const TabBarView(
                  children: [Text('Tab 1'), Text('Tab 2')],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(capturedTheme.tabBarTheme.labelColor, Colors.white);
        expect(
          capturedTheme.tabBarTheme.indicatorColor,
          const Color(0xFFF3DFA2),
        );
        expect(
          capturedTheme.filledButtonTheme.style?.backgroundColor?.resolve({}),
          const Color(0xFFF4EAD4),
        );
        expect(
          capturedTheme.filledButtonTheme.style?.foregroundColor?.resolve({}),
          headerBg,
        );
        expect(
          capturedTheme.textButtonTheme.style?.foregroundColor?.resolve({}),
          Colors.white,
        );
        expect(
          capturedTheme.menuButtonTheme.style?.foregroundColor?.resolve({}),
          isNot(Colors.white),
        );
      }
    },
  );

  testWidgets(
    'Custom Order cascades Purity -> Metal -> Item -> Category -> Design and supports +/- & manual count entry',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/api/v1/masters')) {
          return http.Response(jsonEncode({'masters': {}}), 200);
        }
        return http.Response('[]', 200);
      });

      final config = BusinessConfigProvider();
      await config.load();

      final store = CommerceStore(seedDemoData: false);
      await tester.runAsync(() async {
        await Future.wait([
          store.savePurity(
            const PurityMasterEntry(
              id: 'pur-22k',
              metalId: '',
              name: '22K',
              karat: '22K',
              fineness: 916,
              hallmarkStandard: 'BIS 916',
            ),
          ),
          store.savePurity(
            const PurityMasterEntry(
              id: 'pur-925',
              metalId: '',
              name: '925 Silver',
              karat: '925',
              fineness: 925,
              hallmarkStandard: '925',
            ),
          ),
          store.saveMetal(
            const MetalMasterEntry(
              id: 'met-gold',
              name: 'GOLD',
              shortCode: 'GLD',
              purityId: 'pur-22k',
              purityKarat: '22K',
            ),
          ),
          store.saveMetal(
            const MetalMasterEntry(
              id: 'met-silver',
              name: 'SILVER',
              shortCode: 'SLV',
              purityId: 'pur-925',
              purityKarat: '925',
            ),
          ),
          store.saveItemMaster(
            const ItemMasterEntry(
              id: 'ite-chain',
              name: 'Chain',
              shortCode: 'CHN',
              metalId: 'met-gold',
              metalName: 'GOLD',
              purityKarat: '22K',
            ),
          ),
          store.saveItemMaster(
            const ItemMasterEntry(
              id: 'ite-anklet',
              name: 'Anklet',
              shortCode: 'ANK',
              metalId: 'met-silver',
              metalName: 'SILVER',
              purityKarat: '925',
            ),
          ),
          store.saveCategoryMaster(
            const CategoryMasterEntry(
              id: 'cat-maal',
              name: 'Maalgoam Gold',
              shortCode: 'MAL',
              itemId: 'ite-chain',
              itemName: 'Chain',
              metalName: 'GOLD',
              purityKarat: '22K',
            ),
          ),
          store.saveCategoryMaster(
            const CategoryMasterEntry(
              id: 'cat-payal',
              name: 'Bridal Payal',
              shortCode: 'PYL',
              itemId: 'ite-anklet',
              itemName: 'Anklet',
              metalName: 'SILVER',
              purityKarat: '925',
            ),
          ),
          store.saveItemDesign(
            const ItemDesignMasterEntry(
              id: 'des-nakshi',
              name: 'Temple Nakshi',
              code: 'TNK',
              categoryName: 'Maalgoam Gold',
            ),
          ),
          store.saveItemDesign(
            const ItemDesignMasterEntry(
              id: 'des-payal',
              name: 'Ghungroo Bead',
              code: 'GGB',
              categoryName: 'Bridal Payal',
            ),
          ),
        ]);
      });

      final auth = AuthProvider();
      await tester.runAsync(() async {
        auth.signInAsDemo(UserRole.customer);
        await auth.flush();
      });
      final erp = ErpStore(client: client);

      tester.view.physicalSize = const Size(1400, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
            ChangeNotifierProvider<CommerceStore>.value(value: store),
            ChangeNotifierProvider<ErpStore>.value(value: erp),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ],
          child: MaterialApp(
            theme: config.config.getTheme(),
            home: const CustomerCustomOrderScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('New Custom Order').first);
      await tester.pumpAndSettle();

      // 1. Select Purity = 22K -> only GOLD should appear in Metal dropdown.
      await tester.tap(find.text('Select purity (e.g. 22K)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('22K (22K)').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Select metal (e.g. Gold)'));
      await tester.pumpAndSettle();
      expect(find.text('GOLD'), findsOneWidget);
      expect(find.text('SILVER'), findsNothing);
      await tester.tap(find.text('GOLD').last);
      await tester.pumpAndSettle();

      // 2. Selected metal GOLD -> only Chain should appear in Item dropdown.
      await tester.tap(find.text('Select jewellery item'));
      await tester.pumpAndSettle();
      expect(find.text('Chain'), findsOneWidget);
      expect(find.text('Anklet'), findsNothing);
      await tester.tap(find.text('Chain').last);
      await tester.pumpAndSettle();

      // 3. Single matching category auto-selects Maalgoam Gold; Design shows Temple Nakshi only.
      expect(find.text('Maalgoam Gold'), findsOneWidget);
      await tester.tap(find.text('Select design pattern'));
      await tester.pumpAndSettle();
      expect(find.text('Temple Nakshi'), findsOneWidget);
      expect(find.text('Ghungroo Bead'), findsNothing);
      await tester.tap(find.text('Temple Nakshi').last);
      await tester.pumpAndSettle();

      // 4. Switching Purity to 925 clears incompatible GOLD / Chain / Maalgoam Gold / Temple Nakshi.
      await tester.tap(find.text('22K (22K)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('925 Silver (925)').last);
      await tester.pumpAndSettle();

      expect(find.text('GOLD'), findsNothing);
      expect(find.text('Temple Nakshi'), findsNothing);
      await tester.tap(find.text('Select metal (e.g. Gold)'));
      await tester.pumpAndSettle();
      expect(find.text('SILVER'), findsOneWidget);
      expect(find.text('GOLD'), findsNothing);
      await tester.tap(find.text('SILVER').last);
      await tester.pumpAndSettle();

      // 5. Quantity & Stone Count steppers support both +/- buttons and manual text entry.
      Finder fieldFor(String label) => find.descendant(
        of: find.ancestor(
          of: find.text(label),
          matching: find.byType(InputDecorator),
        ),
        matching: find.byType(TextField),
      );
      String textFor(String label) =>
          tester.widget<TextField>(fieldFor(label)).controller?.text ?? '';

      await tester.tap(find.byTooltip('Increase Quantity').first);
      await tester.pump();
      await tester.tap(find.byTooltip('Increase Quantity').first);
      await tester.pump();
      expect(textFor('Quantity'), '3');

      await tester.tap(find.byTooltip('Decrease Quantity').first);
      await tester.pump();
      expect(textFor('Quantity'), '2');

      await tester.enterText(fieldFor('Quantity'), '12');
      await tester.pump();
      expect(textFor('Quantity'), '12');

      await tester.tap(find.byTooltip('Increase Stone Count').first);
      await tester.pump();
      expect(textFor('Stone Count'), '1');

      await tester.enterText(fieldFor('Stone Count'), '24');
      await tester.pump();
      expect(textFor('Stone Count'), '24');

      await tester.tap(find.byTooltip('Decrease Stone Count').first);
      await tester.pump();
      expect(textFor('Stone Count'), '23');
    },
  );

  testWidgets(
    'AppHeader account menu bottom sheet does not overflow on short tablet or mobile heights',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final config = BusinessConfigProvider();
      await tester.runAsync(() => config.load());
      final store = CommerceStore(seedDemoData: false);
      final auth = AuthProvider();
      await tester.runAsync(() async {
        auth.signInAsDemo(UserRole.customer);
        await auth.flush();
      });
      final erp = ErpStore();

      for (final size in const [Size(1024, 600), Size(800, 360)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<BusinessConfigProvider>.value(
                value: config,
              ),
              ChangeNotifierProvider<CommerceStore>.value(value: store),
              ChangeNotifierProvider<ErpStore>.value(value: erp),
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ],
            child: MaterialApp(
              theme: config.config.getTheme(),
              home: Scaffold(
                appBar: PreferredSize(
                  preferredSize: const Size.fromHeight(120),
                  child: AppHeader(onMenu: () {}, showSubNav: false),
                ),
                body: const SizedBox.shrink(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Account menu'));
        await tester.pumpAndSettle();

        expect(find.text('Orders & Payments'), findsOneWidget);
        expect(find.text('Wishlist'), findsOneWidget);
        expect(find.text('Account'), findsOneWidget);
        expect(tester.takeException(), isNull);

        Navigator.of(tester.element(find.text('Orders & Payments'))).pop();
        await tester.pumpAndSettle();
      }

      tester.view.resetPhysicalSize();
    },
  );
}
