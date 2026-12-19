import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:common_widgets/common_widgets.dart';

import 'package:ecommerce_app/core/models/masters.dart';
import 'package:ecommerce_app/core/models/notification.dart';
import 'package:ecommerce_app/core/models/user.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/auth/providers/auth_provider.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/owner/screens/owner_categories_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_masters_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_product_form_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('CommerceStore(seedDemoData: false) starts all master lists empty', () {
    final store = CommerceStore(seedDemoData: false);

    expect(store.brands, isEmpty);
    expect(store.categoriesMaster, isEmpty);
    expect(store.itemDesigns, isEmpty);
    expect(store.metals, isEmpty);
    expect(store.purities, isEmpty);
    expect(store.shades, isEmpty);
    expect(store.locations, isEmpty);
    expect(store.stones, isEmpty);
    expect(store.sizes, isEmpty);
    expect(store.hsnCodes, isEmpty);
    expect(store.heroSlides, isEmpty);
    expect(store.goldRateInrPerGram, isNull);
  });

  test(
    'Master rates & purity fineness resolve dynamically from created masters',
    () async {
      final store = CommerceStore(seedDemoData: false);

      await store.saveMetal(
        const MetalMasterEntry(
          id: 'met-gold-custom',
          name: 'Yellow Bullion',
          symbol: 'Au',
          densityGcm3: 19.32,
          currentRatePerGram: 8100,
          colorHex: '#D4AF37',
        ),
      );
      await store.savePurity(
        const PurityMasterEntry(
          id: 'pur-22k-custom',
          metalId: 'met-gold-custom',
          name: 'BIS 916',
          karat: '22K',
          fineness: 916,
          hallmarkStandard: 'BIS 916',
        ),
      );

      expect(store.metalRateFor('Yellow Bullion'), 8100.0);
      expect(store.purityFinenessFor('22K'), closeTo(0.916, 0.0001));
      expect(store.purityFinenessFor('BIS 916'), closeTo(0.916, 0.0001));
    },
  );

  testWidgets(
    'OwnerProductFormScreen Save & Add Next keeps masters/WA%/MC and clears weights/stones',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(1400, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = CommerceStore(seedDemoData: false);
      await store.saveBrand(const BrandMasterEntry(id: 'b1', name: 'Aurelle'));
      await store.saveCategoryMaster(
        const CategoryMasterEntry(id: 'c1', name: 'Necklaces'),
      );
      await store.saveItemDesign(
        const ItemDesignMasterEntry(id: 'd1', name: 'Temple Haram'),
      );
      await store.saveMetal(
        const MetalMasterEntry(
          id: 'm1',
          name: 'Gold',
          symbol: 'Au',
          densityGcm3: 19.32,
          currentRatePerGram: 7500,
          colorHex: '#D4AF37',
        ),
      );
      await store.savePurity(
        const PurityMasterEntry(
          id: 'p1',
          metalId: 'm1',
          name: '22K (916)',
          karat: '22K',
          fineness: 916,
          hallmarkStandard: 'BIS 916',
        ),
      );
      await store.saveStone(
        const StoneMasterEntry(
          id: 's1',
          stoneType: 'Ruby',
          clarity: 'Eye Clean',
          colorGrade: 'Red',
          cutGrade: 'Oval',
          defaultCertAgency: 'IGI',
        ),
      );
      await store.saveHsn(
        const HsnMasterEntry(
          id: 'hsn1',
          code: '7113 19 10',
          description: 'Plain Gold Jewellery',
          categoryName: 'Gold',
        ),
      );

      final auth = AuthProvider();
      await tester.runAsync(() async {
        auth.signInAsDemo(UserRole.owner);
        await auth.flush();
      });
      final config = BusinessConfigProvider();
      await config.load();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: store),
            ChangeNotifierProvider<ErpStore>(create: (_) => ErpStore()),
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider.value(value: config),
          ],
          child: const MaterialApp(
            home: OwnerProductFormScreen(productId: null),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Finder fieldFinder(String label) => find.descendant(
        of: find.widgetWithText(AppTextField, label),
        matching: find.byType(TextFormField),
      );

      TextFormField fieldWidget(String label) =>
          tester.widget<TextFormField>(fieldFinder(label));

      // Add a photo URL
      await tester.tap(find.text('Direct Web URL'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'https://example.com/haram.jpg',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Add'),
        ),
      );
      await tester.pumpAndSettle();

      // Enter product name
      await tester.enterText(fieldFinder('Product name'), 'Royal Temple Haram');

      // Select Brand from Master
      await tester.tap(find.byKey(const ValueKey('product-brand')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aurelle').last);
      await tester.pumpAndSettle();

      // Select Category from Master
      await tester.tap(find.byKey(const ValueKey('product-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Necklaces').last);
      await tester.pumpAndSettle();

      // Fill weights, WA%, MC, Stone Value
      await tester.scrollUntilVisible(
        find.text('Gross Weight (g)'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(fieldFinder('Gross Weight (g)'), '24.5');
      await tester.enterText(fieldFinder('Stone Weight (g)'), '2.5');
      await tester.enterText(fieldFinder('Stone Value (₹)'), '4500');
      await tester.enterText(fieldFinder('Wastage (WA %)'), '12');
      await tester.enterText(fieldFinder('Making Charge (₹ / g)'), '550');

      // Enter Selling price & Stock
      await tester.scrollUntilVisible(
        find.text('Selling price'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(fieldFinder('Selling price'), '155000');
      await tester.enterText(fieldFinder('Units in stock'), '4');

      // Tap "Save & Add Next Piece"
      await tester.scrollUntilVisible(
        find.text('Save & Add Next Piece'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Save & Add Next Piece'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save & Add Next Piece'));
      await tester.pumpAndSettle();

      // Product saved with WA%, MC, Stone Value & Weight
      expect(store.allProducts, hasLength(1));
      final saved = store.allProducts.first;
      expect(saved.name, 'Royal Temple Haram');
      expect(saved.brand, 'Aurelle');
      expect(saved.category, 'Necklaces');
      expect(saved.specs['Gross Weight'], '24.5 g');
      expect(saved.specs['Net Gold Weight'], '22.000 g');
      expect(saved.specs['Stone Weight'], '2.5 g');
      expect(saved.specs['Stone Value'], '₹4500');
      expect(saved.specs['Wastage (VA)'], '12%');
      expect(saved.specs['Making Charge'], '₹550 / g');

      // Masters & WA%/MC kept sticky, while stones, weights, name & price cleared!
      await tester.scrollUntilVisible(
        find.text('Selling price'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(fieldWidget('Selling price').controller!.text, isEmpty);

      await tester.scrollUntilVisible(
        find.text('Gross Weight (g)'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(fieldWidget('Gross Weight (g)').controller!.text, isEmpty);
      expect(fieldWidget('Stone Weight (g)').controller!.text, isEmpty);
      expect(fieldWidget('Stone Value (₹)').controller!.text, isEmpty);
      expect(fieldWidget('Wastage (WA %)').controller!.text, '12');
      expect(fieldWidget('Making Charge (₹ / g)').controller!.text, '550');

      await tester.scrollUntilVisible(
        find.text('Product name'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(fieldWidget('Product name').controller!.text, isEmpty);
      expect(find.text('Aurelle'), findsOneWidget);
      expect(find.text('Necklaces'), findsOneWidget);
    },
  );

  testWidgets('metal icon and shade color selectors save selected values', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = CommerceStore(seedDemoData: false);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const MaterialApp(home: OwnerMastersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    Finder fieldWithLabel(String label) => find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == label,
    );

    await tester.tap(find.text('4. Metal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Add Master'));
    await tester.pumpAndSettle();
    await tester.enterText(
      fieldWithLabel('Metal Name (e.g. Gold, Silver) *'),
      'Platinum',
    );
    await tester.enterText(
      fieldWithLabel('Short Code (Used for SKU e.g. GLD) *'),
      'PLT',
    );
    await tester.tap(find.byKey(const ValueKey('metal-icon-Gem')));
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(store.metals.single.iconEmoji, '💎');

    await tester.ensureVisible(find.text('9. Shades'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('9. Shades'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Add Master'));
    await tester.pumpAndSettle();
    await tester.enterText(
      fieldWithLabel('Shade Name (e.g. Antique, Rose Gold) *'),
      'Rose Finish',
    );
    await tester.tap(find.byKey(const ValueKey('shade-color-Rose gold')));
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(store.shades.single.colorHex, '#B76E79');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Size master selects active items with readable dark text', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = CommerceStore(seedDemoData: false);
    await store.saveItemMaster(
      const ItemMasterEntry(
        id: 'item-bangle',
        name: 'Bangle',
        shortCode: 'BGL',
      ),
    );
    await store.saveItemMaster(
      const ItemMasterEntry(
        id: 'item-inactive',
        name: 'Inactive ring',
        shortCode: 'IR',
        isActive: false,
      ),
    );
    final darkTheme = ThemeData.dark();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(theme: darkTheme, home: const OwnerMastersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('10. Sizes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10. Sizes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Add Master'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('size-item-selector')));
    await tester.pumpAndSettle();
    final activeItem = find.text('Bangle (BGL)');
    expect(activeItem, findsOneWidget);
    expect(find.text('Inactive ring (IR)'), findsNothing);
    expect(
      tester.widget<Text>(activeItem).style?.color,
      darkTheme.colorScheme.onSurface,
    );

    await tester.tap(find.byKey(const ValueKey('item-bangle')));
    await tester.pumpAndSettle();
    final sizeLabel = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText ==
              'Size Label (e.g. 14, 2.4, 18 inch) *',
    );
    await tester.enterText(sizeLabel, '2.6');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(store.sizes.single.category, 'Bangle');
    expect(store.sizes.single.sizeLabel, '2.6');
    expect(tester.takeException(), isNull);
  });

  testWidgets('product sizes are limited to the selected Item', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1440, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = CommerceStore(seedDemoData: false);
    await store.saveItemMaster(
      const ItemMasterEntry(
        id: 'item-bangle',
        name: 'Bangle',
        shortCode: 'BGL',
      ),
    );
    await store.saveItemMaster(
      const ItemMasterEntry(id: 'item-ring', name: 'Ring', shortCode: 'RNG'),
    );
    await store.saveSize(
      const SizeMasterEntry(
        id: 'size-bangle',
        category: 'Bangle',
        sizeLabel: '2.6',
        standardMm: '66 mm',
      ),
    );
    await store.saveSize(
      const SizeMasterEntry(
        id: 'size-ring',
        category: 'Ring',
        sizeLabel: '14',
        standardMm: '17.2 mm',
      ),
    );

    final config = BusinessConfigProvider();
    await config.load();
    final auth = AuthProvider();
    final erp = ErpStore();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommerceStore>.value(value: store),
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<ErpStore>.value(value: erp),
        ],
        child: MaterialApp(
          theme: config.config.getTheme(),
          home: const OwnerProductFormScreen(productId: null),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('product-item-selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('Bangle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('product-size-selector')));
    await tester.pumpAndSettle();

    expect(find.text('2.6 (Bangle)'), findsOneWidget);
    expect(find.text('14 (Ring)'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Metal dialog has no auto icon, supports color picker & Size includes Gender', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = CommerceStore(seedDemoData: false);
    await store.saveItemMaster(
      const ItemMasterEntry(
        id: 'item-ring',
        name: 'Ring',
        shortCode: 'RNG',
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const MaterialApp(home: OwnerMastersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    Finder fieldWithLabel(String label) => find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == label,
    );

    // Metal tab: verify no auto icon on create + color picker swatch saves
    await tester.tap(find.text('4. Metal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Master'));
    await tester.pumpAndSettle();
    await tester.enterText(
      fieldWithLabel('Metal Name (e.g. Gold, Silver) *'),
      'White Gold',
    );
    await tester.enterText(
      fieldWithLabel('Short Code (Used for SKU e.g. GLD) *'),
      'WGD',
    );
    await tester.tap(find.byKey(const ValueKey('metal-color-White gold')));
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(store.metals.single.iconEmoji, '');
    expect(store.metals.single.colorHex, '#ECEAE4');

    // Size tab: verify Gender field saves and appears in table
    await tester.ensureVisible(find.text('10. Sizes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10. Sizes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Master'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('size-item-selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('item-ring')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('size-gender-Women')));
    await tester.pumpAndSettle();
    await tester.enterText(
      fieldWithLabel('Size Label (e.g. 14, 2.4, 18 inch) *'),
      '16',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(store.sizes.single.gender, 'Women');
    expect(find.text('Women'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Technical error notifications are suppressed and non-demo menus start empty', () {
    final store = CommerceStore(seedDemoData: false);
    expect(store.headerMenus, isEmpty);
    expect(store.drawerMenus, isEmpty);

    store.pushNotification(
      AppNotification(
        id: 'tech-1',
        type: NotificationType.system,
        title: 'Application/API failure',
        body: 'HTTP 500 issue in API during Owner HTTP POST.',
        audienceId: 'owner',
        createdAt: DateTime.now(),
      ),
      persist: false,
    );
    store.pushNotification(
      AppNotification(
        id: 'biz-1',
        type: NotificationType.orderStatus,
        title: 'Order confirmed',
        body: 'Customer order #ORD-1 is confirmed.',
        audienceId: 'owner',
        createdAt: DateTime.now(),
      ),
      persist: false,
    );

    final notes = store.notificationsFor('owner', isOwner: true);
    expect(notes.map((n) => n.id), ['biz-1']);

    store.createCustomNavMenu(
      label: 'Bridal Rings',
      route: '/catalogue?search=Bridal+Rings',
      targetView: 'both',
    );
    expect(store.headerMenus.single.label, 'Bridal Rings');
    expect(store.drawerMenus.single.label, 'Bridal Rings');
  });

  testWidgets('OwnerShell preserves tab state cleanly when shrinking across mobile breakpoint', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1280, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = CommerceStore(seedDemoData: false);
    await store.saveMetal(
      const MetalMasterEntry(
        id: 'met-plt',
        name: 'Platinum',
        shortCode: 'PLT',
        colorHex: '#E5E4E2',
      ),
    );
    final auth = AuthProvider();
    final erp = ErpStore();
    final config = BusinessConfigProvider();
    await config.load();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommerceStore>.value(value: store),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<ErpStore>.value(value: erp),
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
        ],
        child: const MaterialApp(
          home: OwnerShell(
            currentLocation: '/owner/masters',
            child: OwnerMastersScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('4. Metal'));
    await tester.pumpAndSettle();
    expect(find.text('Metal Name'), findsOneWidget);
    expect(find.text('Platinum'), findsOneWidget);

    await tester.binding.setSurfaceSize(const Size(390, 820));
    await tester.pumpAndSettle();
    expect(find.text('Metal Name'), findsOneWidget);
    expect(find.text('Platinum'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('OwnerCategoriesScreen creates custom menus cleanly with zero mock seed', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = CommerceStore(seedDemoData: false);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const MaterialApp(home: OwnerCategoriesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No menu items configured'), findsOneWidget);
    await tester.tap(find.text('Add Menu'));
    await tester.pumpAndSettle();

    final labelField = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.decoration?.labelText ==
              'Menu Label (e.g. Rings, Bridal, Chains) *',
    );
    await tester.enterText(labelField, 'Chains');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create & Add Menu'));
    await tester.pumpAndSettle();

    expect(store.headerMenus.single.label, 'Chains');
    expect(find.text('Chains'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
