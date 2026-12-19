import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:common_widgets/common_widgets.dart';

/// The generic contract every cascading picker in this app depends on:
/// when a parent selection changes the child's option list, the child must
/// reflect the new list immediately — including while its dropdown is open.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const byMetal = <String, List<String>>{
    'Gold': ['Bangle', 'Chain', 'Ring'],
    'Rose Gold': ['Bracelet', 'Stud Earring'],
  };

  late StateSetter rebuild;
  String metal = 'Gold'; // parent state -> drives the child's options
  String? picked; // child's own selected value

  List<ComboBoxItem<String>> itemsFor(String m) => [
        for (final name in byMetal[m] ?? const <String>[])
          ComboBoxItem<String>(value: name, label: name),
      ];

  setUp(() {
    metal = 'Gold';
    picked = null;
  });

  Finder fieldOf(String key) => find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(InkWell),
      ).first;

  Future<void> pumpPicker(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return SearchableComboBox<String>(
                key: const ValueKey('cascade-picker'),
                label: 'Metal',
                selectedValue: picked,
                items: itemsFor(metal),
                onChanged: (v) => setState(() => picked = v),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('an open dropdown re-reads items after the parent changes them', (
    tester,
  ) async {
    await pumpPicker(tester);

    // Open the dropdown while the parent is on Gold.
    await tester.tap(fieldOf('cascade-picker'));
    await tester.pumpAndSettle();
    expect(find.text('Bangle'), findsOneWidget);
    expect(find.text('Stud Earring'), findsNothing);

    // Parent switches to Rose Gold while the dropdown is still open.
    rebuild(() => metal = 'Rose Gold');
    await tester.pumpAndSettle();

    expect(
      find.text('Stud Earring'),
      findsOneWidget,
      reason: 'Open dropdown must show the new related options immediately',
    );
    expect(
      find.text('Bangle'),
      findsNothing,
      reason: 'Stale options from the previous parent must disappear',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('closed dropdown shows the new related options on reopen', (
    tester,
  ) async {
    await pumpPicker(tester);

    await tester.tap(fieldOf('cascade-picker'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bangle'));
    await tester.pumpAndSettle();
    expect(picked, 'Bangle');

    rebuild(() => metal = 'Rose Gold');
    await tester.pumpAndSettle();

    await tester.tap(fieldOf('cascade-picker'));
    await tester.pumpAndSettle();

    expect(find.text('Stud Earring'), findsOneWidget);
    expect(find.text('Bangle'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an empty related list renders an explicit empty state', (
    tester,
  ) async {
    await pumpPicker(tester);

    await tester.tap(fieldOf('cascade-picker'));
    await tester.pumpAndSettle();

    rebuild(() => metal = 'Platinum'); // no related options at all
    await tester.pumpAndSettle();

    expect(
      find.text('No metal options available'),
      findsOneWidget,
      reason: 'A parent with no children must name the field, not stay silent',
    );
    expect(tester.takeException(), isNull);
  });
}
