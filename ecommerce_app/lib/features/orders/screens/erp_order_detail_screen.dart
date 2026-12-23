import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:common_widgets/common_widgets.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../../../widgets/product_review_widgets.dart';
import '../../config/providers/business_config_provider.dart';

/// Customer-facing detail view for a Custom / Reservation / B2B ERP order:
/// craftsmanship & delivery timeline, itemized jewellery weight & price table,
/// and live installment/settlement payment ledger.
class ErpOrderCustomerDetailScreen extends StatefulWidget {
  const ErpOrderCustomerDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  State<ErpOrderCustomerDetailScreen> createState() =>
      _ErpOrderCustomerDetailScreenState();
}

class _ErpOrderCustomerDetailScreenState
    extends State<ErpOrderCustomerDetailScreen> {
  List<CustomerPaymentLogModel>? _fetchedPayments;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    ErpStore? erp;
    try {
      erp = context.read<ErpStore>();
    } on ProviderNotFoundException {
      return;
    }
    if (!mounted) return;
    setState(() => _refreshing = true);
    try {
      await Future.wait([
        erp.fetchMyCustomerOrders(),
        erp.fetchMyOrderPayments(widget.orderId).then((logs) {
          if (mounted) _fetchedPayments = logs;
        }),
      ]);
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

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

  static String _fmtDate(DateTime dt) {
    final l = dt.toLocal();
    return '${l.day.toString().padLeft(2, '0')} ${_months[l.month - 1]} ${l.year}';
  }

  static String _fmtDateTime(DateTime dt) {
    final l = dt.toLocal();
    final hh = l.hour.toString().padLeft(2, '0');
    final mm = l.minute.toString().padLeft(2, '0');
    return '${_fmtDate(l)}, $hh:$mm';
  }

  static String _money(double amount, String symbol) =>
      '$symbol${amount.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final symbol = config.currencySymbol;
    ErpStore? erp;
    try {
      erp = Provider.of<ErpStore>(context);
    } on ProviderNotFoundException {
      erp = null;
    }

    final order = erp?.customerOrders
        .where((o) => o.id == widget.orderId)
        .firstOrNull;

    if (order == null) {
      return Scaffold(
        backgroundColor: AppPalette.background,
        appBar: AppBarWidget(title: 'Order Details', centerTitle: false),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_refreshing)
                  const CircularProgressIndicator()
                else ...[
                  const Icon(
                    Icons.receipt_long_outlined,
                    size: 52,
                    color: AppPalette.textSecondary,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Order record not found',
                    style: AppTypography.title,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap refresh or return to your Orders & Payments overview.',
                    style: AppTypography.bodyMuted,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _refresh,
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Refresh'),
                      ),
                      FilledButton(
                        onPressed: () => context.go('/orders'),
                        child: const Text('Back to Orders'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final payments = (_fetchedPayments != null && _fetchedPayments!.isNotEmpty)
        ? _fetchedPayments!
        : (order.payments.isNotEmpty
              ? order.payments
              : (erp?.myPayments
                        .where((p) => p.orderId == order.id)
                        .toList() ??
                    const <CustomerPaymentLogModel>[]));

    final deliveryCard = _DeliveryProgressCard(
      order: order,
      fmtDate: _fmtDate,
    );
    final itemsCard = _ItemsBreakdownCard(
      order: order,
      symbol: symbol,
      money: _money,
    );
    final paymentSummaryCard = _PaymentTrackingCard(
      order: order,
      payments: payments,
      symbol: symbol,
      money: _money,
      fmtDateTime: _fmtDateTime,
      refreshing: _refreshing,
      onRefresh: _refresh,
    );

    final padding = Responsive.padding(context);

    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: AppBarWidget(
        title: 'Order ${order.orderNumber}',
        centerTitle: false,
        titleSpacing: 4,
        actions: [
          IconButton(
            tooltip: 'Refresh live status & payments',
            onPressed: _refreshing ? null : _refresh,
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _PaymentBadge(
              paymentStatus: order.paymentStatus,
              balanceDue: order.balanceDue,
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 920;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(padding.left, 18, padding.right, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _OrderHeroBanner(
                      order: order,
                      symbol: symbol,
                      money: _money,
                      fmtDate: _fmtDate,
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
                                deliveryCard,
                                const SizedBox(height: 16),
                                itemsCard,
                              ],
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(flex: 5, child: paymentSummaryCard),
                        ],
                      )
                    else ...[
                      deliveryCard,
                      const SizedBox(height: 14),
                      paymentSummaryCard,
                      const SizedBox(height: 14),
                      itemsCard,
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
}

class _OrderHeroBanner extends StatelessWidget {
  const _OrderHeroBanner({
    required this.order,
    required this.symbol,
    required this.money,
    required this.fmtDate,
  });

  final ErpCustomerOrderModel order;
  final String symbol;
  final String Function(double, String) money;
  final String Function(DateTime) fmtDate;

  @override
  Widget build(BuildContext context) {
    final kindLabel = order.orderKind == 'custom_order'
        ? 'Custom Workshop Order'
        : 'Jewellery Reservation';
    final rateLabel = order.rateMode == 'custom_rate'
        ? 'Custom Rate'
        : (order.lockedRatePerGram > 0
              ? 'Rate Locked @ ${money(order.lockedRatePerGram, symbol)}/g'
              : 'Standard Rate');

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A1614), Color(0xFF3E0D16)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFD8C39A).withValues(alpha: 0.4),
        ),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD8C39A).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      kindLabel.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: Color(0xFFF6E7C8),
                      ),
                    ),
                  ),
                  if (order.invoiceNumber.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Invoice: ${order.invoiceNumber}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Text(
                order.orderNumber,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Placed ${fmtDate(order.placedAt)}  •  $rateLabel',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'ORDER TOTAL',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.65),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                money(order.total, symbol),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFF6E7C8),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                order.balanceDue <= 0
                    ? 'Fully Paid'
                    : 'Balance Due: ${money(order.balanceDue, symbol)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: order.balanceDue <= 0
                      ? const Color(0xFF4ADE80)
                      : const Color(0xFFFBBF24),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeliveryProgressCard extends StatelessWidget {
  const _DeliveryProgressCard({required this.order, required this.fmtDate});

  final ErpCustomerOrderModel order;
  final String Function(DateTime) fmtDate;

  static const _stages = [
    ('placed', 'Placed', Icons.receipt_long_outlined),
    ('confirmed', 'Confirmed', Icons.verified_outlined),
    ('packed', 'Crafted / Packed', Icons.inventory_2_outlined),
    ('shipped', 'Dispatched', Icons.local_shipping_outlined),
    ('delivered', 'Delivered', Icons.check_circle_outline),
  ];

  int _currentStageIndex() {
    if (order.deliveryStatus == 'delivered' || order.status == 'delivered') {
      return 4;
    }
    if (order.status == 'out_for_delivery' || order.status == 'shipped') {
      return 3;
    }
    if (order.deliveryStatus == 'partial' || order.status == 'packed') {
      return 2;
    }
    if (order.status == 'confirmed') return 1;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final stageIdx = _currentStageIndex();
    final totalQty = order.totalQuantity;
    final delQty = order.deliveredQuantity;
    final qtyProgress = totalQty > 0 ? (delQty / totalQty).clamp(0.0, 1.0) : 0.0;
    final eta = order.effectiveDeliveryDate;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_shipping_outlined,
                size: 18,
                color: AppPalette.goldDark,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Live Delivery & Fulfillment Tracking',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: order.deliveryStatus == 'delivered'
                      ? AppPalette.success.withValues(alpha: 0.12)
                      : AppPalette.gold.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  order.deliveryStatus.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: order.deliveryStatus == 'delivered'
                        ? AppPalette.success
                        : AppPalette.goldDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _stages.length; i++) ...[
                  Column(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i <= stageIdx
                              ? (i == 4 && stageIdx == 4
                                    ? AppPalette.success
                                    : AppPalette.goldDark)
                              : AppPalette.surfaceMuted,
                          border: Border.all(
                            color: i <= stageIdx
                                ? Colors.transparent
                                : AppPalette.border,
                          ),
                        ),
                        child: Icon(
                          i < stageIdx ? Icons.check : _stages[i].$3,
                          size: 17,
                          color: i <= stageIdx
                              ? Colors.white
                              : AppPalette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _stages[i].$2,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: i == stageIdx
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: i <= stageIdx
                              ? AppPalette.textPrimary
                              : AppPalette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  if (i < _stages.length - 1)
                    Container(
                      width: 36,
                      height: 2,
                      margin: const EdgeInsets.only(bottom: 18, left: 4, right: 4),
                      color: i < stageIdx
                          ? AppPalette.goldDark
                          : AppPalette.divider,
                    ),
                ],
              ],
            ),
          ),
          if (totalQty > 0) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Piece Delivery Progress',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppPalette.textSecondary,
                  ),
                ),
                Text(
                  '$delQty / $totalQty delivered',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: qtyProgress,
                minHeight: 7,
                backgroundColor: AppPalette.surfaceMuted,
                valueColor: AlwaysStoppedAnimation<Color>(
                  order.deliveryStatus == 'delivered'
                      ? AppPalette.success
                      : AppPalette.goldDark,
                ),
              ),
            ),
          ],
          if (eta != null || order.revisedDeliveryDate != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppPalette.surfaceMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppPalette.divider),
              ),
              child: Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  if (order.expectedDeliveryDate != null)
                    Text(
                      'Expected Delivery: ${fmtDate(order.expectedDeliveryDate!)}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  if (order.revisedDeliveryDate != null)
                    Text(
                      'Revised Schedule: ${fmtDate(order.revisedDeliveryDate!)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppPalette.goldDark,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ItemsBreakdownCard extends StatelessWidget {
  const _ItemsBreakdownCard({
    required this.order,
    required this.symbol,
    required this.money,
  });

  final ErpCustomerOrderModel order;
  final String symbol;
  final String Function(double, String) money;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.diamond_outlined,
                size: 18,
                color: AppPalette.goldDark,
              ),
              const SizedBox(width: 8),
              Text(
                'Order Pieces (${order.items.length})',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (order.items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Custom craftsmanship specification order.',
                style: TextStyle(color: AppPalette.textSecondary),
              ),
            )
          else
            for (var i = 0; i < order.items.length; i++) ...[
              _OrderPieceTile(
                item: order.items[i],
                orderId: order.id,
                symbol: symbol,
                money: money,
              ),
              if (i < order.items.length - 1) const Divider(height: 18),
            ],
        ],
      ),
    );
  }
}

class _OrderPieceTile extends StatelessWidget {
  const _OrderPieceTile({
    required this.item,
    required this.orderId,
    required this.symbol,
    required this.money,
  });

  final ErpOrderItemModel item;
  final String orderId;
  final String symbol;
  final String Function(double, String) money;

  @override
  Widget build(BuildContext context) {
    CommerceStore? store;
    try {
      store = Provider.of<CommerceStore>(context);
    } on ProviderNotFoundException {
      store = null;
    }
    final reviewTargetId = (item.productId ?? '').trim().isNotEmpty
        ? item.productId!.trim()
        : item.sku;
    final existingReview =
        store?.reviewForOrderItem(reviewTargetId, orderId);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      item.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        decoration: item.cancelled
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                  if (item.cancelled) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppPalette.error.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'CANCELLED',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppPalette.error,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (item.sku.isNotEmpty) _metaChip('SKU: ${item.sku}'),
                  if (item.metal.isNotEmpty)
                    _metaChip('${item.metal} ${item.purity}'.trim()),
                  if (item.netWeightGrams > 0)
                    _metaChip(
                      'Net ${item.netWeightGrams.toStringAsFixed(3)}g / Gross ${item.grossWeightGrams.toStringAsFixed(3)}g',
                    ),
                  if (item.hsnCode.isNotEmpty) _metaChip('HSN ${item.hsnCode}'),
                  _metaChip('Delivered ${item.deliveredQuantity}/${item.quantity}'),
                ],
              ),
              if (!item.cancelled && store != null && reviewTargetId.isNotEmpty) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => showProductReviewDialog(
                    context,
                    productId: reviewTargetId,
                    productName: item.name,
                    orderId: orderId,
                    verifiedPurchase: true,
                  ),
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
                        ? '★ ${existingReview.rating} · Edit Review'
                        : 'Rate & Comment',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              money(item.lineNet + item.tax, symbol),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            Text(
              'Qty ${item.quantity}  •  Tax ${money(item.tax, symbol)}',
              style: const TextStyle(
                fontSize: 11,
                color: AppPalette.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _metaChip(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: AppPalette.surfaceMuted,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      style: const TextStyle(fontSize: 11, color: AppPalette.textSecondary),
    ),
  );
}

class _PaymentTrackingCard extends StatelessWidget {
  const _PaymentTrackingCard({
    required this.order,
    required this.payments,
    required this.symbol,
    required this.money,
    required this.fmtDateTime,
    required this.refreshing,
    required this.onRefresh,
  });

  final ErpCustomerOrderModel order;
  final List<CustomerPaymentLogModel> payments;
  final String symbol;
  final String Function(double, String) money;
  final String Function(DateTime) fmtDateTime;
  final bool refreshing;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final totalPaidRatio = order.total > 0
        ? ((order.paidAmount + order.oldGoldDeduction) / order.total)
            .clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.payments_outlined,
                size: 18,
                color: AppPalette.goldDark,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Payment & Settlement Ledger',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Refresh payment receipts',
                onPressed: refreshing ? null : onRefresh,
                icon: const Icon(Icons.sync, size: 18),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _row('Subtotal', money(order.subtotal, symbol)),
          _row('GST / Tax', money(order.tax, symbol)),
          if (order.oldGoldDeduction > 0)
            _row(
              'Old Gold Exchange',
              '-${money(order.oldGoldDeduction, symbol)}',
              valueColor: AppPalette.success,
            ),
          _row('Order Total', money(order.total, symbol), bold: true),
          const Divider(height: 18),
          _row(
            'Total Paid',
            money(order.paidAmount, symbol),
            valueColor: AppPalette.success,
            bold: true,
          ),
          _row(
            'Balance Due',
            money(order.balanceDue, symbol),
            valueColor: order.balanceDue > 0
                ? const Color(0xFFB45309)
                : AppPalette.success,
            bold: true,
          ),
          if (order.dueDays > 0 && order.balanceDue > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Due pending for ${order.dueDays} day(s)',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFB45309),
                ),
              ),
            ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: totalPaidRatio,
              minHeight: 7,
              backgroundColor: AppPalette.surfaceMuted,
              valueColor: AlwaysStoppedAnimation<Color>(
                order.balanceDue <= 0 ? AppPalette.success : AppPalette.goldDark,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'RECEIPT HISTORY (${payments.length})',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: AppPalette.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          if (payments.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppPalette.surfaceMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppPalette.divider),
              ),
              child: const Text(
                'No individual payment installments recorded yet.',
                style: TextStyle(fontSize: 12.5, color: AppPalette.textSecondary),
              ),
            )
          else
            for (final log in payments)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppPalette.surfaceMuted,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppPalette.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          log.receiptNo.isNotEmpty
                              ? log.receiptNo
                              : 'Payment Receipt',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          money(log.amount, symbol),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: AppPalette.success,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          '${log.paymentMode.toUpperCase()} · ${log.paymentType}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppPalette.textSecondary,
                          ),
                        ),
                        Text(
                          '• ${fmtDateTime(log.paidAt)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppPalette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    if (log.referenceNo.isNotEmpty || log.notes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (log.referenceNo.isNotEmpty)
                            'Ref: ${log.referenceNo}',
                          if (log.notes.isNotEmpty) log.notes,
                        ].join(' · '),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppPalette.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          log.collectedByName.isNotEmpty
                              ? 'Collected by ${log.collectedByName}'
                              : 'Showroom Desk',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppPalette.textMuted,
                          ),
                        ),
                        Text(
                          'Rem. Due: ${money(log.remainingDue, symbol)}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppPalette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _row(
    String label,
    String value, {
    bool bold = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: bold ? AppPalette.textPrimary : AppPalette.textSecondary,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 14 : 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: valueColor ?? AppPalette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentBadge extends StatelessWidget {
  const _PaymentBadge({
    required this.paymentStatus,
    required this.balanceDue,
  });

  final String paymentStatus;
  final double balanceDue;

  @override
  Widget build(BuildContext context) {
    final settled = balanceDue <= 0 || paymentStatus.toLowerCase() == 'paid';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: settled
            ? AppPalette.success.withValues(alpha: 0.14)
            : const Color(0xFFD97706).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        settled ? 'PAID' : paymentStatus.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: settled ? AppPalette.success : const Color(0xFFB45309),
        ),
      ),
    );
  }
}
