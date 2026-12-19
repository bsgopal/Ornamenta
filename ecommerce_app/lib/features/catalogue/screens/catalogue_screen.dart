import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';
import 'package:provider/provider.dart';

import '../../config/providers/business_config_provider.dart';
import '../../../core/business_config.dart';
import '../../../core/navigation/nav_helpers.dart';
import '../../../core/store/commerce_store.dart';
import '../../shell/site_footer.dart';
import '../listing_view.dart';

/// The canonical PLP (§7): an enterprise shell around [ListingView] with
/// persistent top navigation, breadcrumbs, home return, and live cart indicators.
class CatalogueScreen extends StatelessWidget {
  /// Category and price band handed in from a deep link, e.g. a home tile
  /// that promises to open this category or price range.
  final String? initialCategory;
  final int? priceMin;
  final int? priceMax;
  final String? initialQuery;
  final String? initialSort;

  /// Metal shade from a home hero or nav link, e.g. `/catalogue?metal=Rose%20Gold`.
  final String? initialMetal;

  /// Exit action used when the catalogue is embedded in the customer tab shell.
  /// Standalone catalogue routes continue to use normal route back navigation.
  final VoidCallback? onExit;

  const CatalogueScreen({
    super.key,
    this.initialCategory,
    this.priceMin,
    this.priceMax,
    this.initialQuery,
    this.initialSort,
    this.initialMetal,
    this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final cartCount = store.cartCount;

    return Scaffold(
      backgroundColor: AppPalette.background,
      body: ListingView(
        categoryChips: store.liveCategoryNames.isNotEmpty
            ? store.liveCategoryNames
            : (store.seedDemoData ? config.categories : const <String>[]),
        showSearchField: true,
        initialCategory: initialCategory,
        initialQuery: initialQuery,
        initialSort: initialSort,
        initialPriceMin: priceMin,
        initialPriceMax: priceMax,
        initialMetal: initialMetal,
        footer: const SiteFooter(),
      ),
    );
  }
}
