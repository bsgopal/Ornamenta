import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('R7 Gate: zero hardcoded Color(0x...) literals in storefront section renderers', () {
    final files = [
      File('lib/features/home/home_sections.dart'),
      File('lib/features/home/home_layout.dart'),
      File('lib/widgets/editorial_showcase_box.dart'),
      File('lib/features/home/templates/home_template_registry.dart'),
      File('lib/features/shell/app_header.dart'),
    ];
    final hexColorRe = RegExp(r'Color\(\s*0x[0-9a-fA-F]+\s*\)');
    final demoImageRe = RegExp(r'DemoCatalog\.imageForCategory');

    for (final file in files) {
      expect(file.existsSync(), isTrue, reason: '${file.path} must exist');
      final text = file.readAsStringSync();
      final colorMatches = hexColorRe.allMatches(text).toList();
      expect(
        colorMatches,
        isEmpty,
        reason:
            '${file.path} still contains ${colorMatches.length} hardcoded Color(0x...) literal(s): '
            '${colorMatches.map((m) => m.group(0)).take(5).join(', ')}',
      );
      final demoMatches = demoImageRe.allMatches(text).toList();
      expect(
        demoMatches,
        isEmpty,
        reason: '${file.path} must not call DemoCatalog.imageForCategory directly',
      );
    }
  });
}
