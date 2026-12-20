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
      backgroundColor: const Color(0xFFF4FAF9),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 38),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFDDE7E6)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x120D5C58),
                    blurRadius: 28,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 78,
                    height: 78,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE6F4F3),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 48,
                      color: Color(0xFF1B7D78),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Order Confirmed',
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF141A1A),
                      letterSpacing: -0.3,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    order == null
                        ? 'We have received your order ($orderId).'
                        : 'We have received order ${order.id} · ${order.itemCount} item(s).',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: Color(0xFF5A6B6A),
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4FAF9),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFDDE7E6)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.local_shipping_outlined,
                              size: 16,
                              color: Color(0xFF0D5C58),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              etaLabel,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF141A1A),
                              ),
                            ),
                          ],
                        ),
                        if (order != null && config.rules.showPrices) ...[
                          const SizedBox(height: 6),
                          Text(
                            '${Pricing.money(order.total, currencySymbol: config.currencySymbol)} via ${order.paymentMethod}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0D5C58),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () => context.push('/order/$orderId'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0D5C58),
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: Color(0xFFDDE7E6)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      child: const Text(
                        'View order details',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: () => context.go('/app'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1B7D78),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      child: const Text(
                        'Continue shopping',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 14,
                    children: [
                      if (order != null)
                        TextButton.icon(
                          onPressed: () =>
                              B2bTaxInvoiceDialog.show(context, order),
                          icon: const Icon(
                            Icons.receipt_long_outlined,
                            size: 16,
                            color: Color(0xFF0D5C58),
                          ),
                          label: const Text(
                            'GST Tax Invoice',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF0D5C58),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      TextButton(
                        onPressed: () => context.go('/orders'),
                        child: const Text(
                          'Orders & Payments',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF5A6B6A),
                            fontWeight: FontWeight.w600,
                          ),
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
