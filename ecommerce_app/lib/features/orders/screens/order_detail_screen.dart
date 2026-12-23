import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:common_widgets/common_widgets.dart';

import '../../../core/models/order.dart';
import '../../../core/pricing.dart';
import '../../../core/product.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/ui_messages.dart';
import '../../../widgets/product_review_widgets.dart';
import '../../config/providers/business_config_provider.dart';
import '../widgets/b2b_tax_invoice_dialog.dart';
import '../widgets/order_status_chip.dart';

/// A single order from the buyer's point of view.
///
/// The timeline is derived from the live status, so it moves on its own when
/// the seller advances the order.
class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final rules = config.rules;
    final order = store.orderById(orderId);

    if (order == null) {
      return Scaffold(
        appBar: AppBarWidget(title: 'Order', centerTitle: false),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.receipt_long_outlined, size: 52),
                const SizedBox(height: 16),
                const Text('We could not find that order'),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: () => context.go('/orders'),
                  child: const Text('Back to orders'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final padding = Responsive.padding(context);

    final itemsCard = _Card(
      title:
          '${order.itemCount} active item(s)${order.cancelledItemCount > 0 ? ' · ${order.cancelledItemCount} cancelled' : ''}',
      child: Column(
        children: [
          for (var i = 0; i < order.items.length; i++)
            _ItemRow(
              item: order.items[i],
              showPrice: rules.showPrices,
              currency: config.currencySymbol,
              accent: config.accentColor,
              brand: config.primaryColor,
              last: i == order.items.length - 1,
              existingReview: store.reviewForOrderItem(
                order.items[i].productId,
                order.id,
              ),
              onRate: !order.items[i].cancelled
                  ? () => showProductReviewDialog(
                      context,
                      productId: order.items[i].productId,
                      productName: order.items[i].name,
                      imageUrl: order.items[i].images.firstOrNull,
                      orderId: order.id,
                      verifiedPurchase: true,
                    )
                  : null,
              onCancel:
                  (order.status == OrderStatus.placed ||
                          order.status == OrderStatus.confirmed) &&
                      !order.items[i].cancelled
                  ? () => _confirmCancel(
                      context,
                      store,
                      order,
                      productIds: [order.items[i].productId],
                      itemLabel: order.items[i].name,
                    )
                  : null,
            ),
        ],
      ),
    );

    final deliveryCard = _Card(
      title: 'Insured Delivery & Dispatch',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _kv(
            context,
            'Ship to',
            order.deliveryAddress.isEmpty
                ? 'No address supplied'
                : order.deliveryAddress,
          ),
          _kv(context, 'From', order.ownerName),
          _kv(
            context,
            'Waybill',
            'BVC-VAULT-${order.id.replaceAll('ORD-', '')}',
          ),
          _kv(context, 'Placed on', _date(order.placedAt)),
          _kv(
            context,
            'Updated',
            _date(order.updatedAt ?? order.placedAt),
            last: true,
          ),
        ],
      ),
    );

    final paymentCard = _Card(
      title: 'Payment & GST Summary',
      child: Column(
        children: [
          _money(
            context,
            'Item total',
            Pricing.money(
              order.subtotal,
              currencySymbol: config.currencySymbol,
            ),
            showPrice: rules.showPrices,
          ),
          if (order.couponDiscount > 0)
            _money(
              context,
              'Privilege discount',
              '-${Pricing.money(order.couponDiscount, currencySymbol: config.currencySymbol)}',
              showPrice: rules.showPrices,
            ),
          _money(
            context,
            'GST (18%)',
            Pricing.money(order.tax, currencySymbol: config.currencySymbol),
            showPrice: rules.showPrices,
          ),
          _money(
            context,
            'Delivery',
            order.shipping == 0
                ? 'Free (Insured)'
                : Pricing.money(
                    order.shipping,
                    currencySymbol: config.currencySymbol,
                  ),
            showPrice: rules.showPrices,
          ),
          const Divider(height: 20),
          _money(
            context,
            'Total',
            Pricing.money(order.total, currencySymbol: config.currencySymbol),
            showPrice: rules.showPrices,
            bold: true,
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppPalette.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppPalette.divider),
            ),
            child: Row(
              children: [
                Icon(
                  order.paymentMethod.toUpperCase() == 'COD'
                      ? Icons.schedule_outlined
                      : Icons.verified_user_outlined,
                  size: 16,
                  color: order.paymentMethod.toUpperCase() == 'COD'
                      ? const Color(0xFFB45309)
                      : AppPalette.success,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    order.paymentMethod.toUpperCase() == 'COD'
                        ? 'Payment on Delivery (COD)'
                        : 'Paid via ${order.paymentMethod}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF08524F),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: (order.paymentMethod.toUpperCase() == 'COD'
                            ? const Color(0xFFD97706)
                            : AppPalette.success)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    order.paymentMethod.toUpperCase() == 'COD'
                        ? 'DUE AT DELIVERY'
                        : 'SETTLED',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: order.paymentMethod.toUpperCase() == 'COD'
                          ? const Color(0xFFB45309)
                          : AppPalette.success,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final actionsCard = _Card(
      title: 'Order Actions',
      child: Column(
        children: [
          _ActionButton(
            icon: Icons.receipt_long_outlined,
            label: 'Download invoice',
            onTap: () => _downloadInvoice(context, order),
          ),
          const SizedBox(height: 8),
          _ActionButton(
            icon: Icons.shopping_bag_outlined,
            label: 'Reorder',
            onTap: () => _reorder(context, store, order),
          ),
          if (order.status == OrderStatus.placed ||
              order.status == OrderStatus.confirmed) ...[
            const SizedBox(height: 8),
            _ActionButton(
              icon: Icons.cancel_outlined,
              label: 'Cancel entire order & return to stock',
              onTap: () => _confirmCancel(context, store, order),
            ),
          ],
          if (order.status == OrderStatus.delivered) ...[
            const SizedBox(height: 8),
            _ActionButton(
              icon: Icons.swap_horiz_rounded,
              label: 'Return / Exchange',
              onTap: () => _returnExchange(context),
            ),
          ],
          const SizedBox(height: 8),
          _ActionButton(
            icon: Icons.support_agent_outlined,
            label: 'Contact customer delight',
            onTap: () => ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                const SnackBar(
                  content: Text(
                    'Call 1800 120 0411 or WhatsApp +91 98948 40711',
                  ),
                ),
              ),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: AppBarWidget(
        title: 'Order ${order.id}',
        centerTitle: false,
        titleSpacing: 4,
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long_outlined),
            tooltip: 'View B2B GST Tax Invoice',
            onPressed: () => B2bTaxInvoiceDialog.show(context, order),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: OrderStatusChip(status: order.status, dense: true),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, viewport) {
          final isWide = viewport.maxWidth >= 940;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(padding.left, 18, padding.right, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _StatusBanner(
                      order: order,
                      placedLabel: _date(order.placedAt),
                      updatedLabel: _date(order.updatedAt ?? order.placedAt),
                      onOpenInvoice: () =>
                          B2bTaxInvoiceDialog.show(context, order),
                    ),
                    const SizedBox(height: 16),
                    if (isWide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 7,
                            child: Column(
                              children: [
                                _Card(
                                  title: 'Timeline & Craftsmanship Lifecycle',
                                  child: _Timeline(status: order.status),
                                ),
                                const SizedBox(height: 16),
                                itemsCard,
                              ],
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            flex: 5,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                deliveryCard,
                                const SizedBox(height: 16),
                                paymentCard,
                                const SizedBox(height: 16),
                                actionsCard,
                                const SizedBox(height: 14),
                                OutlinedButton.icon(
                                  onPressed: () => context.go('/orders'),
                                  icon: const Icon(Icons.arrow_back, size: 18),
                                  label: const Text('Back to orders'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    else ...[
                      _Card(
                        title: 'Timeline',
                        child: _Timeline(status: order.status),
                      ),
                      const SizedBox(height: 14),
                      itemsCard,
                      const SizedBox(height: 14),
                      deliveryCard,
                      const SizedBox(height: 14),
                      paymentCard,
                      const SizedBox(height: 14),
                      actionsCard,
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/orders'),
                        icon: const Icon(Icons.arrow_back, size: 18),
                        label: const Text('Back to orders'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _downloadInvoice(BuildContext context, Order order) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Download invoice'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Invoice for ${order.id} is ready.',
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 10),
            Text(
              'A copy is also emailed to the address on the order.',
              style: TextStyle(fontSize: 12.5, color: AppPalette.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(content: Text(UiMessages.saved('Invoice for ${order.id}'))),
                );
            },
            child: const Text('Download'),
          ),
        ],
      ),
    );
  }

  void _reorder(BuildContext context, CommerceStore store, Order order) {
    var added = 0;
    for (final item in order.items) {
      final product = store.productById(item.productId);
      if (product == null) continue;
      store.addToCart(
        product,
        quantity: item.quantity,
        selectedSize: item.selectedSize,
        selectedShade: item.selectedShade,
      );
      added += item.quantity;
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            added == 0
                ? 'Those designs are no longer available'
                : '$added item${added == 1 ? '' : 's'} added to your bag',
          ),
          action: SnackBarAction(
            label: 'View bag',
            onPressed: () => context.go('/cart'),
          ),
        ),
      );
  }

  void _confirmCancel(
    BuildContext context,
    CommerceStore store,
    Order order, {
    List<String>? productIds,
    String? itemLabel,
  }) {
    final reasonController = TextEditingController(
      text: 'Requested by buyer before dispatch',
    );
    final isSingle = itemLabel != null;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isSingle ? 'Cancel "$itemLabel"?' : 'Cancel full order?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Cancelled pieces are released back into inventory immediately and owner alerts are sent.',
              style: TextStyle(fontSize: 13.5, height: 1.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Cancellation reason',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Keep order'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB91C1C),
            ),
            onPressed: () async {
              final ok = await store.cancelLiveOrder(
                order.id,
                productIds: productIds,
                reason: reasonController.text.trim().isEmpty
                    ? 'Cancelled by customer'
                    : reasonController.text.trim(),
              );
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? (isSingle
                                ? '$itemLabel cancelled & returned to stock'
                                : 'Order ${order.id} cancelled & stock restored')
                          : store.lastSyncError ??
                                'Order can no longer be cancelled',
                    ),
                  ),
                );
            },
            child: Text(isSingle ? 'Cancel item' : 'Cancel order'),
          ),
        ],
      ),
    ).then((_) => reasonController.dispose());
  }

  void _returnExchange(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Return or exchange'),
        content: const Text(
          'Our team will arrange a reverse pickup within two working days. '
          'Exchanges are free once per order; refunds reach you within seven '
          'working days of the pickup.',
          style: TextStyle(fontSize: 14, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Request raised — we will call you to confirm the pickup',
                    ),
                  ),
                );
            },
            child: const Text('Raise request'),
          ),
        ],
      ),
    );
  }

  Widget _kv(
    BuildContext context,
    String label,
    String value, {
    bool last = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 78,
            child: Text(
              label,
              style: TextStyle(
                fontSize: Responsive.fontSize(context, mobile: 12),
                color: AppPalette.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: Responsive.fontSize(context, mobile: 13),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _money(
    BuildContext context,
    String label,
    String value, {
    bool showPrice = true,
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: Responsive.fontSize(context, mobile: 13),
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          Flexible(
            child: Text(
              showPrice ? value : 'Contact for Price',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: Responsive.fontSize(context, mobile: 13),
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: showPrice ? null : AppPalette.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _date(DateTime time) {
    const names = [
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
    final month = names[time.month < 1 || time.month > 12 ? 0 : time.month - 1];
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final meridiem = time.hour < 12 ? 'AM' : 'PM';
    return '${time.day} $month ${time.year}, $hour:$minute $meridiem';
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.order,
    required this.placedLabel,
    required this.updatedLabel,
    required this.onOpenInvoice,
  });

  final Order order;
  final String placedLabel;
  final String updatedLabel;
  final VoidCallback onOpenInvoice;

  @override
  Widget build(BuildContext context) {
    final status = order.status;
    final headline = status == OrderStatus.delivered
        ? 'Delivered — thanks for shopping with us'
        : '${status.label} · ${status.hint}';
    final halted =
        status == OrderStatus.cancelled || status == OrderStatus.returned;
    final stages = OrderStatus.timeline;
    final activeIdx = halted ? -1 : stages.indexOf(status);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: halted
            ? null
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF230B10), Color(0xFF3E0F18)],
              ),
        color: halted ? status.color.withValues(alpha: 0.1) : null,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: halted
              ? status.color.withValues(alpha: 0.35)
              : const Color(0xFFD4AF37).withValues(alpha: 0.45),
        ),
        boxShadow: halted
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF230B10).withValues(alpha: 0.14),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, bannerConstraints) {
              return Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: bannerConstraints.maxWidth,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: halted
                                ? status.color.withValues(alpha: 0.15)
                                : const Color(
                                    0xFFD4AF37,
                                  ).withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: halted
                                  ? status.color.withValues(alpha: 0.3)
                                  : const Color(
                                      0xFFD4AF37,
                                    ).withValues(alpha: 0.45),
                            ),
                          ),
                          child: Icon(
                            status.icon,
                            color: halted
                                ? status.color
                                : const Color(0xFFF3DFA2),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                headline,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: halted ? status.color : Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Placed $placedLabel · Updated $updatedLabel',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: halted
                                      ? AppPalette.textSecondary
                                      : Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: halted
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: halted
                                ? AppPalette.border
                                : Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        child: Text(
                          'Waybill: BVC-${order.id}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: halted
                                ? AppPalette.textPrimary
                                : const Color(0xFFF3DFA2),
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: onOpenInvoice,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: halted
                              ? AppPalette.textPrimary
                              : const Color(0xFFF3DFA2),
                          side: BorderSide(
                            color: halted
                                ? AppPalette.border
                                : const Color(
                                    0xFFD4AF37,
                                  ).withValues(alpha: 0.65),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.receipt_long_outlined, size: 16),
                        label: const Text(
                          'Tax Invoice',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
          if (!halted) ...[
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 600;
                return Row(
                  children: [
                    for (var i = 0; i < stages.length; i++) ...[
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              height: 5,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                color: i <= activeIdx
                                    ? const Color(0xFFD4AF37)
                                    : Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                            if (!compact) ...[
                              const SizedBox(height: 6),
                              Text(
                                stages[i].label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: i == activeIdx
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: i <= activeIdx
                                      ? const Color(0xFFF3DFA2)
                                      : Colors.white54,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (i < stages.length - 1) const SizedBox(width: 6),
                    ],
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          side: BorderSide(color: Colors.grey[300]!),
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8DFD1), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF230B10),
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _JewelleryTimelineStep {
  final OrderStatus status;
  final String stageTitle;
  final String stageSubtitle;
  final String customerDescription;
  final IconData icon;
  final String badge;

  const _JewelleryTimelineStep({
    required this.status,
    required this.stageTitle,
    required this.stageSubtitle,
    required this.customerDescription,
    required this.icon,
    required this.badge,
  });
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.status});

  final OrderStatus status;

  static const List<_JewelleryTimelineStep> _flow = [
    _JewelleryTimelineStep(
      status: OrderStatus.placed,
      stageTitle: 'Order Placed & Bullion Allocated',
      stageSubtitle: 'Gold Weight & Booking Rate Locked in Vault',
      customerDescription:
          'Order received. Pure gold bullion weight allocated from vault and locked at transaction rate.',
      icon: Icons.lock_clock_outlined,
      badge: 'Bullion Locked',
    ),
    _JewelleryTimelineStep(
      status: OrderStatus.confirmed,
      stageTitle: 'Artisan Workshop Allocation & 3D CAD',
      stageSubtitle: 'Wax Moulding by Certified Master Goldsmiths',
      customerDescription:
          'Allocated to Master Goldsmith Atelier. 3D CAD design rendering and high-density wax moulding in progress.',
      icon: Icons.precision_manufacturing_outlined,
      badge: 'Master Atelier',
    ),
    _JewelleryTimelineStep(
      status: OrderStatus.packed,
      stageTitle: 'Handcrafted Setting & BIS 916 Hallmarking',
      stageSubtitle: 'Filigree Detailing, Stone Setting & Laser HUID Assay',
      customerDescription:
          'Gold hand-cast, prongs set, and assayed at Govt BIS Centre with 6-digit laser HUID. Ultrasonically polished & packed in velvet box.',
      icon: Icons.verified_outlined,
      badge: 'BIS 916 Hallmarked',
    ),
    _JewelleryTimelineStep(
      status: OrderStatus.shipped,
      stageTitle: 'Insured Armoured Transit Dispatched',
      stageSubtitle: 'High-Value Logistics (BVC / Sequel Armed Transit)',
      customerDescription:
          'Sealed in tamper-evident security vault box and dispatched via dedicated armoured jewellery logistics with 100% Transit Insurance.',
      icon: Icons.shield_outlined,
      badge: '100% Insured Transit',
    ),
    _JewelleryTimelineStep(
      status: OrderStatus.outForDelivery,
      stageTitle: 'Secured Out for Delivery (OTP Handover)',
      stageSubtitle: 'Armed Escort Agent in Your Area',
      customerDescription:
          'Courier partner approaching your address. Please keep your delivery OTP ready for identity verification upon handover.',
      icon: Icons.pin_outlined,
      badge: 'OTP Verified',
    ),
    _JewelleryTimelineStep(
      status: OrderStatus.delivered,
      stageTitle: 'Delivered & Authenticity Certificate Handover',
      stageSubtitle: 'Lifetime Buyback & Exchange Card Active',
      customerDescription:
          'Delivered with official Govt BIS Hallmark certificate, gemological grading card, and Lifetime Buyback guarantee.',
      icon: Icons.card_membership_outlined,
      badge: 'Lifetime Guarantee',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final halted =
        status == OrderStatus.cancelled || status == OrderStatus.returned;
    final current = halted ? -1 : _flow.indexWhere((s) => s.status == status);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFD4AF37).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: const Color(0xFFD4AF37).withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.diamond_outlined, size: 14, color: Color(0xFF8C6D23)),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Handcrafted Jewellery Creation & Insured Transit Lifecycle',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF8C6D23),
                  ),
                ),
              ),
            ],
          ),
        ),
        for (var i = 0; i < _flow.length; i++)
          _JewelleryTimelineRow(
            step: _flow[i],
            done: !halted && (current == -1 ? false : i <= current),
            current: !halted && i == current,
            last: i == _flow.length - 1,
          ),
        if (halted)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Icon(status.icon, size: 16, color: status.color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'This order was ${status.label.toLowerCase()}',
                    style: TextStyle(
                      color: status.color,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _JewelleryTimelineRow extends StatelessWidget {
  const _JewelleryTimelineRow({
    required this.step,
    required this.done,
    required this.current,
    required this.last,
  });

  final _JewelleryTimelineStep step;
  final bool done;
  final bool current;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final statusColor = step.status.color;
    final base = done || current ? statusColor : Colors.grey[300]!;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: done
                      ? const Color(0xFF15803D)
                      : (current
                            ? const Color(0xFFD4AF37)
                            : Theme.of(context).colorScheme.surface),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: done
                        ? const Color(0xFF15803D)
                        : (current
                              ? const Color(0xFF8C6D23)
                              : Colors.grey[300]!),
                    width: 1.8,
                  ),
                  boxShadow: current
                      ? [
                          BoxShadow(
                            color: const Color(
                              0xFFD4AF37,
                            ).withValues(alpha: 0.4),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: done
                    ? const Icon(Icons.check, size: 16, color: Colors.white)
                    : (current
                          ? Icon(
                              step.icon,
                              size: 15,
                              color: const Color(0xFF08524F),
                            )
                          : Icon(step.icon, size: 14, color: Colors.grey[400])),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2.2,
                    color: done ? const Color(0xFF15803D) : Colors.grey[300]!,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        step.stageTitle,
                        style: TextStyle(
                          fontWeight: current
                              ? FontWeight.w700
                              : (done ? FontWeight.w600 : FontWeight.w500),
                          fontSize: 13.5,
                          color: current
                              ? const Color(0xFF08524F)
                              : (done
                                    ? Theme.of(context).colorScheme.onSurface
                                    : AppPalette.textMuted),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: done
                              ? const Color(0xFFF0FDF4)
                              : (current
                                    ? const Color(0xFFFFFBEB)
                                    : const Color(0xFFF8FAFC)),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: done
                                ? const Color(0xFFBBF7D0)
                                : (current
                                      ? const Color(0xFFFDE68A)
                                      : Colors.grey[300]!),
                          ),
                        ),
                        child: Text(
                          step.badge,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: done
                                ? const Color(0xFF15803D)
                                : (current
                                      ? const Color(0xFFB45309)
                                      : Colors.grey[500]),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    step.stageSubtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: current
                          ? const Color(0xFF8C6D23)
                          : AppPalette.textSecondary,
                    ),
                  ),
                  if (current || done) ...[
                    const SizedBox(height: 4),
                    Text(
                      step.customerDescription,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: current
                            ? const Color(0xFF475569)
                            : AppPalette.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.showPrice,
    required this.currency,
    required this.accent,
    required this.brand,
    required this.last,
    this.existingReview,
    this.onRate,
    this.onCancel,
  });

  final OrderItem item;
  final bool showPrice;
  final String currency;
  final Color accent;
  final Color brand;
  final bool last;
  final ProductReviewEntry? existingReview;
  final VoidCallback? onRate;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Opacity(
        opacity: item.cancelled ? 0.65 : 1,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 46,
                height: 58,
                child: item.images.isEmpty
                    ? ColoredBox(
                        color: accent,
                        child: Icon(
                          Icons.image_outlined,
                          size: 20,
                          color: brand.withValues(alpha: 0.5),
                        ),
                      )
                    : ProductImageTile(
                        url: item.images.first,
                        fit: BoxFit.cover,
                        placeholderIcon: Icons.broken_image_outlined,
                        placeholderColor: accent,
                        placeholderAccent: brand,
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      decoration: item.cancelled
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  if (item.variantLabel.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      item.variantLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppPalette.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 2),
                  Text(
                    'Qty ${item.quantity}',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppPalette.textMuted,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      if (item.cancelled)
                        _specBadge(
                          'Cancelled · Restocked',
                          const Color(0xFFB91C1C),
                          const Color(0xFFFEF2F2),
                        ),
                      if (item.purity != null && item.purity!.isNotEmpty)
                        _specBadge(
                          item.purity!,
                          const Color(0xFF8C6D23),
                          const Color(0xFFFBF8F1),
                        ),
                      if (item.netGoldWeight != null &&
                          item.netGoldWeight!.isNotEmpty)
                        _specBadge(
                          'Net: ${item.netGoldWeight}',
                          const Color(0xFF334155),
                          const Color(0xFFF1F5F9),
                        ),
                      if (item.huid != null && item.huid!.isNotEmpty)
                        _specBadge(
                          'HUID: ${item.huid}',
                          const Color(0xFF15803D),
                          const Color(0xFFF0FDF4),
                        ),
                      _specBadge(
                        'Certified Master Goldsmith Atelier',
                        const Color(0xFF64748B),
                        const Color(0xFFF8FAFC),
                      ),
                    ],
                  ),
                  if (onRate != null || onCancel != null) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (onRate != null)
                          OutlinedButton.icon(
                            key: ValueKey('rate-order-item-${item.productId}'),
                            onPressed: onRate,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: const Size(0, 28),
                              foregroundColor: const Color(0xFF08524F),
                              side: const BorderSide(color: Color(0xFFD5BE98)),
                            ),
                            icon: Icon(
                              existingReview != null
                                  ? Icons.star_rounded
                                  : Icons.rate_review_outlined,
                              size: 14,
                              color: const Color(0xFF0B6E6A),
                            ),
                            label: Text(
                              existingReview != null
                                  ? '★ ${existingReview!.rating} · Edit Review'
                                  : 'Rate & Comment',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        if (onCancel != null)
                          TextButton.icon(
                            onPressed: onCancel,
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 28),
                              foregroundColor: const Color(0xFFB91C1C),
                            ),
                            icon: const Icon(Icons.close_rounded, size: 15),
                            label: const Text(
                              'Cancel item',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              showPrice
                  ? Pricing.money(
                      item.activeLineTotal,
                      currencySymbol: currency,
                    )
                  : 'Contact',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: item.cancelled
                    ? AppPalette.textMuted
                    : (showPrice ? brand : AppPalette.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _specBadge(String label, Color fg, Color bg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: fg.withValues(alpha: 0.25)),
    ),
    child: Text(
      label,
      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: fg),
    ),
  );
}
