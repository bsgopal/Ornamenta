import 'package:common_widgets/common_widgets.dart';
import 'package:ecommerce_app/features/config/providers/business_config_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return la > lb ? (la + 0.05) / (lb + 0.05) : (lb + 0.05) / (la + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Light and dark AppTheme use translucent focus/hover tints with >=4.5 contrast',
    () async {
      SharedPreferences.setMockInitialValues({});
      final provider = BusinessConfigProvider();
      await provider.load();

      for (final theme in [
        AppTheme.lightTheme(),
        provider.config.getTheme(),
        AppTheme.darkTheme(),
        provider.config.getDarkTheme(),
      ]) {
        expect(
          theme.focusColor.a,
          lessThanOrEqualTo(0.25),
          reason: 'Opaque focusColor fills DropdownButton selected rows solidly',
        );
        expect(theme.hoverColor.a, lessThanOrEqualTo(0.25));

        final highlightedBg = Color.alphaBlend(
          theme.focusColor,
          theme.canvasColor,
        );
        final textColor =
            theme.textTheme.titleMedium?.color ?? theme.colorScheme.onSurface;
        expect(
          _contrastRatio(highlightedBg, textColor),
          greaterThanOrEqualTo(4.5),
          reason: 'Dropdown highlighted item text must keep AA contrast',
        );
      }
    },
  );

  testWidgets('DropdownButtonFormField items stay visible when opened and selected', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final provider = BusinessConfigProvider();
    await provider.load();
    String selected = 'metal_bar';

    await tester.pumpWidget(
      MaterialApp(
        theme: provider.config.getTheme(),
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, setState) => SizedBox(
                width: 420,
                child: DropdownButtonFormField<String>(
                  initialValue: selected,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Material Type'),
                  items: const [
                    DropdownMenuItem(
                      value: 'metal_bar',
                      child: Text('Metal Bar / Biscuit'),
                    ),
                    DropdownMenuItem(
                      value: 'raw_stone',
                      child: Text('Raw Stones / Gems'),
                    ),
                  ],
                  onChanged: (v) => setState(() => selected = v ?? selected),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Metal Bar / Biscuit'));
    await tester.pumpAndSettle();

    expect(find.text('Metal Bar / Biscuit').last, findsOneWidget);
    expect(find.text('Raw Stones / Gems').last, findsOneWidget);

    await tester.tap(find.text('Raw Stones / Gems').last);
    await tester.pumpAndSettle();

    expect(selected, 'raw_stone');
    expect(find.text('Raw Stones / Gems'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
