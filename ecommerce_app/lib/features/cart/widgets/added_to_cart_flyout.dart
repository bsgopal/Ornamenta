import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:common_widgets/common_widgets.dart';

import '../../../core/product.dart';
import '../../../core/pricing.dart';
import '../../../core/store/commerce_store.dart';

/// Shows the industry-standard "Added to Cart" confirmation flyout.
Future<void> showAddedToCartFlyout({
  required BuildContext context,
  required Product product,
  int quantity = 1,
  String? selectedSize,
  String? selectedShade,
  int? selectedKarat,
}) {
  if (Responsive.isMobile(context)) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _AddedToCartSheet(
        product: product,
        quantity: quantity,
        selectedSize: selectedSize,
        selectedShade: selectedShade,
        selectedKarat: selectedKarat,
      ),
    );
  }

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.black45,
    pageBuilder: (dialogContext, _, _) => SafeArea(
      child: Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: AppPalette.surface,
          elevation: 20,
          borderRadius: const BorderRadius.horizontal(left: Radius.circular(20)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SizedBox(
              width: double.infinity,
              height: double.infinity,
              child: _AddedToCartSheet(
                product: product,
                quantity: quantity,
                selectedSize: selectedSize,
                selectedShade: selectedShade,
                selectedKarat: selectedKarat,
              ),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
        child: child,
      );
    },
  );
}

class _AddedToCartSheet extends StatelessWidget {
  const _AddedToCartSheet({
    required this.product,
    required this.quantity,
    this.selectedSize,
    this.selectedShade,
    this.selectedKarat,
  });

  final Product product;
  final int quantity;
  final String? selectedSize;
  final String? selectedShade;
  final int? selectedKarat;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final totals = store.cartTotals;
    final cartCount = store.cartCount;
    final leadImage = product.images.isNotEmpty ? product.images.first : '';

    return Container(
      decoration: const BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top drag pill
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppPalette.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Header: Checkmark + Title + Close
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E8E3E).withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF1E8E3E),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Added to Cart',
                      style: AppTypography.title.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E8E3E),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 20, color: AppPalette.hairline),

              // Product Snapshot Card
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 80,
                      height: 80,
                      child: ProductImageTile(url: leadImage),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: AppTypography.body.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          children: [
                            if (selectedKarat != null)
                              _tag('${selectedKarat}K Gold'),
                            if (selectedShade != null)
                              _tag(selectedShade!),
                            if (selectedSize != null)
                              _tag('Size: $selectedSize'),
                            _tag('Qty: $quantity'),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          Pricing.money(product.price),
                          style: AppTypography.title.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppPalette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Subtotal Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppPalette.surfaceMuted,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppPalette.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cart Subtotal ($cartCount ${cartCount == 1 ? 'item' : 'items'}):',
                            style: AppTypography.caption.copyWith(
                              color: AppPalette.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            Pricing.money(totals.grandTotal),
                            style: AppTypography.headline.copyWith(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppPalette.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.verified_outlined,
                      color: AppPalette.goldDark,
                      size: 24,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Primary Action: Proceed to Checkout
              FilledButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  context.push('/checkout');
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppPalette.textPrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Proceed to Checkout',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 10),

              // Secondary Action: Go to Cart
              OutlinedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  context.push('/cart');
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  side: const BorderSide(color: AppPalette.border, width: 1.2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'View Shopping Bag',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppPalette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Frequently Paired Items Rail
              Text(
                'CUSTOMERS ALSO VIEWED',
                style: AppTypography.overline.copyWith(
                  letterSpacing: 1.2,
                  color: AppPalette.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 110,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: store.allProducts.take(4).length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, idx) {
                    final item = store.allProducts[idx];
                    return _PairingTile(item: item);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tag(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppPalette.border.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 10.5, color: AppPalette.textSecondary),
      ),
    );
  }
}

class _PairingTile extends StatelessWidget {
  const _PairingTile({required this.item});

  final Product item;

  @override
  Widget build(BuildContext context) {
    final image = item.images.isNotEmpty ? item.images.first : '';
    return InkWell(
      onTap: () {
        Navigator.of(context).pop();
        context.push('/product/${item.id}');
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppPalette.surfaceMuted,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppPalette.border),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 50,
                height: 50,
                child: ProductImageTile(url: image),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    Pricing.money(item.price),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: AppPalette.goldDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
