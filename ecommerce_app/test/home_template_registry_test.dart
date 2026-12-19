import 'package:ecommerce_app/core/models/cms.dart';
import 'package:ecommerce_app/core/product.dart';
import 'package:ecommerce_app/features/home/home_tokens.dart';
import 'package:ecommerce_app/features/home/templates/home_template_registry.dart';
import 'package:ecommerce_app/features/home/theme_presets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleProducts = List<Product>.generate(
    4,
    (i) => Product(
      id: 'prod-$i',
      name: 'Royal Kundan Ring ${i + 1}',
      brand: 'Aurelia',
      category: 'Rings',
      sku: 'SKU-00$i',
      price: 45000 + i * 5000,
      mrp: 52000 + i * 5000,
      rating: 4.8,
      reviewCount: 12 + i,
      images: const ['assets/demo_jewellery/ring_unsplash.jpg'],
      icon: Icons.diamond_outlined,
      stock: 5,
    ),
  );

  Widget harness({
    required double width,
    required HomeThemeTokens tokens,
    required HomeSectionContent content,
  }) {
    final resolved = ResolvedHomeTokens.resolve(tokens);
    return MaterialApp(
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(size: Size(width, 900)),
          child: HomeThemeScope(
            tokens: resolved,
            child: Builder(
              builder: (context) => SingleChildScrollView(
                child: HomeTemplateRegistry.render(
                  context,
                  content: content,
                  products: sampleProducts,
                  primaryColor: resolved.accent,
                  accentColor: resolved.ink,
                  currencySymbol: '₹',
                  showPrices: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('All 12 editorial templates render cleanly on 375px mobile & 1280px desktop', (
    tester,
  ) async {
    expect(kHomeTemplateCatalog.length, 12);
    final tokens = kHomeThemePresets.first.tokens;

    for (final tpl in kHomeTemplateCatalog) {
      final content = HomeSectionContent(
        sectionId: 'test_${tpl.id}',
        sectionName: tpl.label,
        title: 'Royal ${tpl.label}',
        body: 'Handcrafted heirloom gold showcase.',
        cta: 'Explore Collection',
        route: '/catalogue',
        templateId: tpl.id,
        layout: const HomeLayoutSpec(
          aspectRatio: '4:5',
          spanWeights: [2.0, 1.0, 1.0],
          scrimStrength: 55,
        ),
        customItems: const [
          HomeCustomItem(label: 'Kundan Choker', subtitle: '22K Gold', cta: 'Shop Now'),
          HomeCustomItem(label: 'Polki Jhumkas', subtitle: 'Bridal', cta: 'Explore'),
          HomeCustomItem(label: 'Solitaire Bangle', subtitle: '18K', cta: 'View'),
          HomeCustomItem(label: 'Temple Haar', subtitle: 'Antique', cta: 'Shop'),
        ],
      );

      for (final viewportWidth in [1280.0, 375.0]) {
        await tester.pumpWidget(
          harness(width: viewportWidth, tokens: tokens, content: content),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${tpl.id} threw exception at ${viewportWidth}px',
        );
      }
    }
  });

  testWidgets('Section visibleOn filters cleanly across desktop vs mobile', (
    tester,
  ) async {
    const desktopOnly = HomeSectionContent(
      sectionId: 'desk_only',
      sectionName: 'Desktop Eyebrow',
      title: 'Desktop Headline',
      templateId: 'editorial_split',
      visibleOn: 'desktop',
    );
    await tester.pumpWidget(
      harness(
        width: 1280,
        tokens: const HomeThemeTokens(),
        content: desktopOnly,
      ),
    );
    expect(find.text('Desktop Headline'), findsOneWidget);

    await tester.pumpWidget(
      harness(
        width: 375,
        tokens: const HomeThemeTokens(),
        content: desktopOnly,
      ),
    );
    expect(find.text('Desktop Headline'), findsNothing);
  });

  test('BreakpointMediaPair prefers mobile override on small viewports', () {
    const pair = BreakpointMediaPair(
      desktop: MediaPlacement(url: '/api/images/desktop', focalX: 0.2, focalY: 0.3),
      mobile: MediaPlacement(url: '/api/images/mobile', focalX: 0.8, focalY: 0.4),
    );
    expect(pair.resolve(isMobile: false).url, contains('/api/images/desktop'));
    expect(pair.resolve(isMobile: true).url, contains('/api/images/mobile'));
    expect(pair.resolve(isMobile: true).focalX, closeTo(0.8, 0.001));
  });
}
