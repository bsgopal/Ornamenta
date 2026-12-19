import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:common_widgets/common_widgets.dart';

import '../../../core/business_config.dart';
import '../../../core/navigation/nav_helpers.dart';
import '../../../core/product.dart';
import '../../../core/pricing.dart';
import '../../../core/store/commerce_store.dart';
import '../../config/providers/business_config_provider.dart';
import '../../shell/site_footer.dart';

/// The shopper's saved products, backed by the shared store so a heart
/// toggled on a card or the detail page is reflected here instantly.
class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final products = store.wishlistProducts;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            children: [
              // Breadcrumbs
              Row(
                children: [
                  Flexible(
                    child: InkWell(
                      onTap: () => navTo(context, '/app'),
                      child: const Text(
                        'Home',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      '›',
                      style: TextStyle(fontSize: 14, color: Color(0xFF94A3B8)),
                    ),
                  ),
                  Flexible(
                    child: InkWell(
                      onTap: () => navTo(context, '/profile'),
                      child: const Text(
                        'Your Account',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      '›',
                      style: TextStyle(fontSize: 14, color: Color(0xFF94A3B8)),
                    ),
                  ),
                  Flexible(
                    child: const Text(
                      'Your Wishlist',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Title & Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          products.isEmpty
                              ? 'Your Wishlist'
                              : 'Your Wishlist (${products.length} ${products.length == 1 ? 'item' : 'items'})',
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Saved fine jewellery designs, bridal collections, and solitaires.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (products.isNotEmpty)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                        side: const BorderSide(color: Color(0xFFFCA5A5)),
                      ),
                      icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                      label: const Text('Remove all'),
                      onPressed: () =>
                          _confirmClear(context, store, products.length),
                    ),
                ],
              ),
              const SizedBox(height: 24),

              if (products.isEmpty)
                _empty(context)
              else
                for (final prod in products) ...[
                  _tile(context, config, store, prod),
                  const SizedBox(height: 12),
                ],

              const SizedBox(height: 48),
              const SiteFooter(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empty(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.favorite_border, size: 64, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            'No items in wishlist',
            style: TextStyle(
              fontSize: Responsive.fontSize(context, mobile: 16),
              color: AppPalette.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap the heart on any product to save it here',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: Responsive.fontSize(context, mobile: 13),
              color: Colors.grey[400],
            ),
          ),
          const SizedBox(height: 20),
          AppButton(
            text: 'Continue shopping',
            type: AppButtonType.outlined,
            onPressed: () => context.go('/app'),
          ),
        ],
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    BusinessConfig config,
    CommerceStore store,
    Product product,
  ) {
    final showPrice = config.rules.showPrices;
    final accent = config.accentColor;
    final primary = config.primaryColor;

    return AppCard(
      onTap: () => context.push('/product/${product.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 60,
                  height: 60,
                  child: product.images.isEmpty
                      ? ColoredBox(
                          color: accent,
                          child: Icon(
                            config.icon,
                            size: 28,
                            color: primary.withValues(alpha: 0.5),
                          ),
                        )
                      : ProductImageTile(
                          url: product.images.first,
                          fit: BoxFit.cover,
                          placeholderIcon: config.icon,
                          placeholderColor: accent,
                          placeholderAccent: primary,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: Responsive.fontSize(context, mobile: 14),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${product.brand.toUpperCase()} · ${product.sku}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: Responsive.fontSize(context, mobile: 11),
                        color: AppPalette.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    showPrice
                        ? Text(
                            Pricing.money(
                              product.price,
                              currencySymbol: config.currencySymbol,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: Responsive.fontSize(
                                context,
                                mobile: 14,
                              ),
                              fontWeight: FontWeight.bold,
                              color: primary,
                            ),
                          )
                        : Text(
                            'Contact for Price',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: Responsive.fontSize(
                                context,
                                mobile: 12,
                              ),
                              fontWeight: FontWeight.bold,
                              color: Colors.grey,
                            ),
                          ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Remove from wishlist',
                icon: Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: Colors.red[300],
                ),
                onPressed: () => store.toggleWishlist(product.id),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Spacer(),
              SizedBox(
                height: 30,
                child: AppButton(
                  text: 'Move to cart',
                  type: AppButtonType.text,
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  textColor: primary,
                  onPressed: () => _moveToCart(context, store, product),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _moveToCart(BuildContext context, CommerceStore store, Product product) {
    if (product.needsVariantSelection) {
      context.push('/product/${product.id}');
      return;
    }
    final added = store.addToCart(product);
    if (added <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Available stock cannot cover this item.'),
        ),
      );
      return;
    }
    if (store.isWishlisted(product.id)) store.toggleWishlist(product.id);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Moved to cart'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _confirmClear(
    BuildContext context,
    CommerceStore store,
    int count,
  ) async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Clear wishlist?',
      message: 'This removes all $count saved item(s).',
      confirmText: 'Clear all',
      confirmColor: Colors.red,
    );
    if (confirmed != true) return;

    // Snapshot first: every toggle notifies and rebuilds the list.
    final saved = List.of(store.wishlistProducts);
    for (final product in saved) {
      store.toggleWishlist(product.id);
    }
  }
}
