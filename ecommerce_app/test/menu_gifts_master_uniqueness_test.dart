import 'package:ecommerce_app/core/models/cms.dart';
import 'package:ecommerce_app/core/models/masters.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:ecommerce_app/features/home/home_sections.dart';
import 'package:ecommerce_app/features/owner/screens/owner_categories_screen.dart';
import 'package:ecommerce_app/features/owner/screens/owner_masters_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('OwnerCategoriesScreen menu dialog is wide, sticky, and filters quick-add list', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = CommerceStore(seedDemoData: false);
    await store.saveItemMaster(
      const ItemMasterEntry(
        id: 'ite-1',
        name: 'Temple Bangle',
        shortCode: 'TBG',
      ),
    );
    await store.saveItemMaster(
      const ItemMasterEntry(
        id: 'ite-2',
        name: 'Royal Necklace',
        shortCode: 'RNC',
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const MaterialApp(home: OwnerCategoriesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Menu'));
    await tester.pumpAndSettle();

    final searchFinder = find.byKey(const ValueKey('menu-quick-add-search'));
    expect(searchFinder, findsOneWidget);
    final dialogBox = tester.getSize(find.byType(AlertDialog));
    expect(dialogBox.width, greaterThanOrEqualTo(700));

    expect(find.text('Temple Bangle'), findsOneWidget);
    expect(find.text('Royal Necklace'), findsOneWidget);

    await tester.enterText(searchFinder, 'Necklace');
    await tester.pumpAndSettle();

    expect(find.text('Temple Bangle'), findsNothing);
    expect(find.text('Royal Necklace'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GiftSplit shows zero hardcoded items in non-demo mode and renders configured For Her/Him cards', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = CommerceStore(seedDemoData: false);
    final config = BusinessConfigProvider();
    await config.load();
    final erp = ErpStore();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CommerceStore>.value(value: store),
          ChangeNotifierProvider<BusinessConfigProvider>.value(value: config),
          ChangeNotifierProvider<ErpStore>.value(value: erp),
        ],
        child: const MaterialApp(home: Scaffold(body: GiftSplit())),
      ),
    );
    await tester.pumpAndSettle();

    // Unconfigured in non-demo mode -> nothing hardcoded.
    expect(find.text('For Everyone, For Every Style'), findsNothing);
    expect(find.text('Earrings'), findsNothing);

    store.setHomeSectionContent(
      const HomeSectionContent(
        sectionId: 'gifts',
        sectionName: 'Curated For Styles',
        customItems: [
          HomeCustomItem(
            label: 'Bridal Chokers',
            route: '/catalogue?search=Choker',
            group: 'For Her',
          ),
          HomeCustomItem(
            label: 'Mens Kada',
            route: '/catalogue?search=Kada',
            group: 'For Him',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Curated For Styles'), findsOneWidget);
    expect(find.text('Bridal Chokers'), findsOneWidget);
    expect(find.text('Mens Kada'), findsNothing);

    await tester.tap(find.text('For Him'));
    await tester.pumpAndSettle();
    expect(find.text('Mens Kada'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('OwnerMastersScreen blocks creating duplicate metal names or short codes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = CommerceStore(seedDemoData: false);
    await store.saveMetal(
      const MetalMasterEntry(
        id: 'met-gold',
        name: 'Gold',
        shortCode: 'GLD',
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const MaterialApp(home: OwnerMastersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('4. Metal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Master'));
    await tester.pumpAndSettle();

    Finder fieldWithLabel(String prefix) => find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          (w.decoration?.labelText?.startsWith(prefix) ?? false),
    );

    await tester.enterText(fieldWithLabel('Metal Name'), '  gold ');
    await tester.enterText(fieldWithLabel('Short Code'), 'gld');
    await tester.tap(find.text('Save'));
    await tester.pump(const Duration(milliseconds: 200));

    // Still only 1 metal — duplicate was rejected with message stripe + snackbar.
    expect(store.metals.length, equals(1));
    expect(find.textContaining('already exists'), findsAtLeastNWidgets(1));
    expect(find.byKey(const ValueKey('masters-message-stripe')), findsOneWidget);

    // Fix to a valid unique metal and verify success message stripe.
    await tester.enterText(fieldWithLabel('Metal Name'), 'Platinum');
    await tester.enterText(fieldWithLabel('Short Code'), 'PLT');
    await tester.tap(find.text('Save'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(store.metals.length, equals(2));
    expect(find.textContaining('saved cleanly'), findsAtLeastNWidgets(1));
    await tester.pumpAndSettle(const Duration(seconds: 6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('OwnerMastersScreen allows same Purity name with different fineness, saves description, and blocks duplicate (name + fineness)', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = CommerceStore(seedDemoData: false);
    await store.savePurity(
      const PurityMasterEntry(
        id: 'pur-22k-916',
        metalId: '',
        name: '22K',
        karat: '22K',
        fineness: 916,
        hallmarkStandard: 'BIS 916',
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const MaterialApp(home: OwnerMastersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Master'));
    await tester.pumpAndSettle();

    Finder fieldWithLabel(String prefix) => find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          (w.decoration?.labelText?.startsWith(prefix) ?? false),
    );

    // Same name + same fineness -> blocked.
    await tester.enterText(fieldWithLabel('Purity Name'), '22K');
    await tester.enterText(fieldWithLabel('Fineness'), '916');
    await tester.tap(find.text('Save'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(store.purities.length, equals(1));
    expect(find.byKey(const ValueKey('masters-message-stripe')), findsOneWidget);
    expect(find.textContaining('already exists'), findsAtLeastNWidgets(1));

    // Same name + different fineness + description -> allowed!
    await tester.enterText(fieldWithLabel('Fineness'), '918');
    await tester.enterText(fieldWithLabel('Description'), 'Export KDM melt');
    await tester.tap(find.text('Save'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(store.purities.length, equals(2));
    expect(store.purities.last.fineness, equals(918));
    expect(store.purities.last.description, equals('Export KDM melt'));
    expect(find.text('Export KDM melt'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 6));
    expect(tester.takeException(), isNull);
  });

  test('Master entries parse Excel PascalCase payloads with zero hardcoded defaults', () {
    final purity = PurityMasterEntry.fromJson({
      'id': 'pur-1',
      'name': '14K Everyday',
      'payload': {
        'Name': '14K Everyday',
        'ShortCode': '14K',
        'Fineness': '585',
        'HallmarkStandard': 'BIS 585',
        'Description': 'Everyday alloy',
      },
    });
    expect(purity.karat, equals('14K'));
    expect(purity.fineness, equals(585));
    expect(purity.hallmarkStandard, equals('BIS 585'));
    expect(purity.description, equals('Everyday alloy'));

    final blankPurity = PurityMasterEntry.fromJson({'id': 'pur-2', 'name': 'Custom'});
    expect(blankPurity.karat, equals(''));
    expect(blankPurity.fineness, equals(0));

    final hsn = HsnMasterEntry.fromJson({
      'id': 'hsn-7113',
      'code': '7113',
      'payload': {'Code': '7113', 'Name': 'Gold Jewellery', 'GstPercent': '3'},
    });
    expect(hsn.categoryName, equals('Gold Jewellery'));
    expect(hsn.gstPercent, equals(3.0));

    final blankHsn = HsnMasterEntry.fromJson({'id': 'hsn-x', 'code': '7117'});
    expect(blankHsn.categoryName, equals(''));
    expect(blankHsn.gstPercent, equals(0.0));

    final blankMetal = MetalMasterEntry.fromJson({'id': 'met-1', 'name': 'Titanium'});
    expect(blankMetal.colorHex, equals(''));

    final blankShade = ShadeMasterEntry.fromJson({'id': 'shd-1', 'name': 'Natural'});
    expect(blankShade.colorHex, equals(''));

    final blankLoc = LocationMasterEntry.fromJson({'id': 'loc-1', 'name': 'Floor 1'});
    expect(blankLoc.capacityKg, equals(0.0));
    expect(blankLoc.securityLevel, equals(''));

    final blankSize = SizeMasterEntry.fromJson({'id': 'siz-1', 'name': '14'});
    expect(blankSize.gender, equals(''));
  });

  testWidgets('Purity dialog includes Short Code, Fineness, Hallmark Standard, and Description without hardcoded 916', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = CommerceStore(seedDemoData: false);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const MaterialApp(home: OwnerMastersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Master'));
    await tester.pumpAndSettle();

    Finder fieldWithLabel(String prefix) => find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          (w.decoration?.labelText?.startsWith(prefix) ?? false),
    );

    await tester.enterText(fieldWithLabel('Purity Name'), 'Platinum 950');
    await tester.enterText(fieldWithLabel('Short Code'), 'PT950');
    await tester.enterText(fieldWithLabel('Hallmark Standard'), 'BIS PT');
    await tester.enterText(fieldWithLabel('Description'), 'Fine platinum');
    await tester.tap(find.text('Save'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(store.purities.length, equals(1));
    expect(store.purities.first.karat, equals('PT950'));
    expect(store.purities.first.fineness, equals(0));
    expect(store.purities.first.hallmarkStandard, equals('BIS PT'));
    expect(store.purities.first.description, equals('Fine platinum'));
    expect(find.text('PT950'), findsOneWidget);
    expect(find.text('BIS PT'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 6));
    expect(tester.takeException(), isNull);
  });
}
