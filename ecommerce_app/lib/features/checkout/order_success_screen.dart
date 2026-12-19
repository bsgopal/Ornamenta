import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:common_widgets/common_widgets.dart';

import '../../core/pricing.dart';
import '../../core/store/commerce_store.dart';
import '../config/providers/business_config_provider.dart';
import '../orders/widgets/b2b_tax_invoice_dialog.dart';

/// The §9.3 landing after an order is placed: the check mark, the order id,
/// the arrival estimate and the two exits back into the shop.
class OrderSuccessScreen extends StatelessWidget {
  const OrderSuccessScreen({super.key, required this.orderId});

  final String orderId;

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final order = store.orderById(orderId);
    final eta = (order?.placedAt ?? DateTime.now()).add(
      const Duration(days: 4),
    );
    final etaLabel =
        'Delivery by ${_weekdays[eta.weekday - 1]}, ${eta.day} ${_months[eta.month - 1]}';

    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: AppBar(title: const Text('Order confirmed')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.xl),
              decoration: BoxDecoration(
                color: AppPalette.surface,
                borderRadius: AppRadius.allLg,
                border: Border.all(color: AppPalette.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppPalette.success.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppPalette.success.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Icon(
                      Icons.check_circle_rounded,
                      size: 44,
                      color: AppPalette.success,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Order placed!',
                    style: AppTypography.headline.copyWith(fontSize: 22),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    order == null
                        ? orderId
                        : '${order.id} · ${order.itemCount} item(s)',
                    style: AppTypography.subtitle.copyWith(
                      color: AppPalette.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppPalette.surfaceMuted,
                      borderRadius: AppRadius.allMd,
                      border: Border.all(color: AppPalette.divider),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.local_shipping_outlined,
                              size: 16,
                              color: AppPalette.goldDark,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              etaLabel,
                              style: AppTypography.caption.copyWith(
                                fontWeight: FontWeight.w600,
                                color: AppPalette.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        if (order != null && config.rules.showPrices) ...[
                          const SizedBox(height: 6),
                          Text(
                            '${Pricing.money(order.total, currencySymbol: config.currencySymbol)} via ${order.paymentMethod}',
                            style: AppTypography.body.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppPalette.goldDark,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                    width: double.infinity,
                    child: AppButton(
                      text: 'Track order',
                      icon: Icons.radar_outlined,
                      isExpanded: true,
                      onPressed: () => context.push('/order/$orderId'),
                    ),
                  ),
                  if (order != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppPalette.goldDark,
                          side: const BorderSide(color: AppPalette.goldDark),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        icon: const Icon(Icons.receipt_long_outlined, size: 18),
                        label: const Text('Download GST Tax Invoice'),
                        onPressed: () =>
                            B2bTaxInvoiceDialog.show(context, order),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => context.go('/orders'),
                          child: const Text('Orders & Payments'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: AppButton(
                          text: 'Continue shopping',
                          type: AppButtonType.outlined,
                          isExpanded: true,
                          onPressed: () => context.go('/app'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
