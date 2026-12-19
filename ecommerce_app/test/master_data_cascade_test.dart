import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:common_widgets/common_widgets.dart';

import 'package:ecommerce_app/core/models/masters.dart';
import 'package:ecommerce_app/core/store/commerce_store.dart';
import 'package:ecommerce_app/features/owner/screens/owner_masters_screen.dart';

/// Repro for: "while creating master data, if I change a parent value the
/// dependent values don't load immediately — e.g. select Rose Gold and the
/// related purity/HSN doesn't show; select an Item and the related
/// metal/purity/HSN doesn't show."
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Finder comboLabeled(String labelText) => find.byWidgetPredicate(
        (w) => w is SearchableComboBox && w.label == labelText,
      );

  Future<void> pumpMasters(WidgetTester tester, CommerceStore store) async {
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const MaterialApp(home: OwnerMastersScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openCombo(WidgetTester tester, String hint) async {
    await tester.tap(find.text(hint).last);
    await tester.pumpAndSettle();
  }

  Future<void> openComboByLabel(WidgetTester tester, String labelText) async {
    final combo = comboLabeled(labelText);
    expect(combo, findsOneWidget, reason: 'no combo labelled "$labelText"');
    // The Metal dialog is taller than the viewport, so scroll the field into
    // view first — otherwise the tap lands on the dialog background.
    await tester.ensureVisible(combo);
    await tester.pumpAndSettle();
    await tester.tap(combo, warnIfMissed: true);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Add Item Master reveals the auto-inherited Purity/HSN strip right after picking a Metal',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = CommerceStore(seedDemoData: false);
      await store.saveMetal(
        const MetalMasterEntry(
          id: 'met-rgd',
          name: 'Rose Gold',
          shortCode: 'RGD',
          purityKarat: '18K Fine Jewellery Gold',
          hsnCode: '7113',
        ),
      );
      await store.saveItemMaster(
        const ItemMasterEntry(
          id: 'ite-brc',
          name: 'Bracelet',
          shortCode: 'BRC',
          metalId: 'met-rgd',
          metalName: 'Rose Gold',
        ),
      );

      await pumpMasters(tester, store);
      expect(store.metals, isNotEmpty);

      await tester.tap(find.text('5. Item'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Master'));
      await tester.pumpAndSettle();

      // Nothing inherited before a Metal is chosen.
      expect(find.textContaining('Auto-inherited from Metal'), findsNothing);

      await openCombo(tester, 'Select an option');
      final metalId = store.metals.first.id;
      await tester.tap(find.byKey(ValueKey(metalId)));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Auto-inherited from Metal'),
        findsOneWidget,
        reason: 'Picking a Metal must immediately reveal Purity + HSN',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Add Design Master reveals the auto-inherited Metal/Purity/HSN strip right after picking an Item',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = CommerceStore(seedDemoData: false);
      await store.saveMetal(
        const MetalMasterEntry(
          id: 'met-rgd',
          name: 'Rose Gold',
          shortCode: 'RGD',
          purityKarat: '18K Fine Jewellery Gold',
          hsnCode: '7113',
        ),
      );
      await store.saveItemMaster(
        const ItemMasterEntry(
          id: 'ite-brc',
          name: 'Bracelet',
          shortCode: 'BRC',
          metalId: 'met-rgd',
          metalName: 'Rose Gold',
          purityKarat: '18K Fine Jewellery Gold',
          hsnCode: '7113',
        ),
      );

      await pumpMasters(tester, store);
      expect(store.itemsMaster, isNotEmpty);

      await tester.tap(find.text('6. Design'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Master'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Auto-inherited:'), findsNothing);

      await openCombo(tester, 'Select an option');
      final itemId = store.itemsMaster.first.id;
      await tester.tap(find.byKey(ValueKey(itemId)));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Auto-inherited:'),
        findsOneWidget,
        reason: 'Picking an Item must immediately reveal Metal + Purity + HSN',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Add Size & Dimension lists the sizes already related to the chosen Item',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = CommerceStore(seedDemoData: false);
      await store.saveItemMaster(
        const ItemMasterEntry(id: 'ite-bng', name: 'Bangle', shortCode: 'BNG'),
      );

      await pumpMasters(tester, store);
      expect(store.itemsMaster, isNotEmpty);

      // Give whichever Item the dialog will offer exactly one related size.
      final itemName = store.itemsMaster.first.name;
      await store.saveSize(
        SizeMasterEntry(
          id: 'siz-related',
          category: itemName,
          sizeLabel: '9.9',
          standardMm: '19.0 mm',
        ),
      );
      final itemId = store.itemsMaster.first.id;

      await tester.ensureVisible(find.text('10. Sizes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('10. Sizes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Master'));
      await tester.pumpAndSettle();

      // Nothing related until an Item is chosen.
      expect(find.byKey(const ValueKey('size-related-sizes')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('size-item-selector')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey(itemId)));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('size-related-sizes')),
        findsOneWidget,
        reason: 'Choosing an Item must immediately surface its related sizes',
      );
      expect(find.text('Item: $itemName'), findsOneWidget);
      expect(
        find.textContaining('Existing sizes (1): 9.9'),
        findsOneWidget,
        reason: 'The related size list must be populated, not left blank',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Add Metal reveals the Purity/HSN defaults resolved by each selection',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = CommerceStore(seedDemoData: false);
      await store.savePurity(
        const PurityMasterEntry(
          id: 'pur-18k',
          metalId: '',
          name: '18K',
          karat: '18K',
          fineness: 750,
          hallmarkStandard: 'BIS 916',
        ),
      );
      await store.saveHsn(
        const HsnMasterEntry(
          id: 'hsn-7113',
          code: '7113',
          categoryName: 'Gold jewellery',
          description: 'Gold jewellery',
          gstPercent: 3,
        ),
      );

      await pumpMasters(tester, store);
      expect(store.purities, isNotEmpty);
      expect(store.hsnCodes, isNotEmpty);

      final purityId = store.purities.first.id;
      final hsnCode = store.hsnCodes.first.code;

      await tester.tap(find.text('4. Metal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Master'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('metal-defaults')), findsNothing);

      // First combo on the dialog is Default Purity, second is Default HSN.
      await openComboByLabel(tester, 'Default Purity *');
      await tester.tap(find.byKey(ValueKey(purityId)));
      await tester.pumpAndSettle();

      final note = find.byKey(const ValueKey('metal-defaults'));
      expect(
        note,
        findsOneWidget,
        reason: 'Picking a Purity must immediately show the resolved defaults',
      );
      expect(
        find.descendant(of: note, matching: find.textContaining('Purity 18K')),
        findsOneWidget,
      );

      await openComboByLabel(tester, 'Default HSN Code *');
      await tester.tap(find.byKey(ValueKey(hsnCode)));
      await tester.pumpAndSettle();

      expect(note, findsOneWidget);
      expect(
        find.descendant(of: note, matching: find.textContaining('HSN $hsnCode')),
        findsOneWidget,
        reason: 'Picking an HSN must immediately append it to the defaults',
      );
      expect(
        find.descendant(of: note, matching: find.textContaining('% GST')),
        findsOneWidget,
        reason: 'The GST rate resolved from the HSN must be shown',
      );
      expect(tester.takeException(), isNull);
    },
  );
}
