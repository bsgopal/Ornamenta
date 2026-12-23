import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:common_widgets/common_widgets.dart';

import '../../../core/business_config.dart';
import '../../../core/models/erp_models.dart';
import '../../../core/models/order.dart';
import '../../../core/pricing.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../../auth/providers/auth_provider.dart';
import '../../config/providers/business_config_provider.dart';
import '../widgets/b2b_tax_invoice_dialog.dart';
import '../widgets/order_status_chip.dart';

enum _OrdersViewTab { all, active, past, payments }

/// Customer-facing Orders, Live Tracking & Payments Hub.
///
/// Unifies online checkout orders and showroom/custom ERP reservations with:
/// - KPI overview strip (Total Orders, Active Tracking, Total Paid, Balance Due)
/// - Filter tabs: All / Active Tracking / Past & Delivered / Payments Ledger
/// - Direct drill-down into live stage tracking, GST Tax Invoices, and
///   installment payment receipts.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, this.initialTab});

  final String? initialTab;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  late _OrdersViewTab _selectedTab = _tabFromQuery(widget.initialTab);
  bool _refreshing = false;

  static _OrdersViewTab _tabFromQuery(String? tab) {
    switch ((tab ?? '').toLowerCase()) {
      case 'active':
        return _OrdersViewTab.active;
      case 'past':
      case 'delivered':
        return _OrdersViewTab.past;
      case 'payments':
        return _OrdersViewTab.payments;
      default:
        return _OrdersViewTab.all;
    }
  }

  static T? _watchOptional<T>(BuildContext context) {
    try {
      return Provider.of<T>(context);
    } on ProviderNotFoundException {
      return null;
    }
  }

  static T? _readOptional<T>(BuildContext context) {
    try {
      return Provider.of<T>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    final user = _readOptional<AuthProvider>(context)?.user;
    if (user == null || !mounted) return;
    final store = _readOptional<CommerceStore>(context);
    final erp = _readOptional<ErpStore>(context);
    setState(() => _refreshing = true);
    try {
      await Future.wait([
        if (store != null)
          store
              .fetchLiveOrders(
                isOwner: false,
                currentCustomerId: user.id,
                force: true,
              )
              .timeout(const Duration(seconds: 6)),
        if (erp != null)
          erp.fetchMyCustomerOrders().timeout(const Duration(seconds: 6)),
        if (erp != null)
          erp.fetchMyPayments().timeout(const Duration(seconds: 6)),
      ]);
    } catch (_) {
      // Offline / test HttpClient errors fall back to local store cache.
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

  @override
  Widget build(BuildContext context) {
    final config = context.watch<BusinessConfigProvider>().config;
    final store = context.watch<CommerceStore>();
    final user = context.watch<AuthProvider>().user;
    final erp = _watchOptional<ErpStore>(context);

    final retailOrders = user == null
        ? const <Order>[]
        : store.ordersForCustomer(user.id);
    final erpOrders = user == null
        ? const <ErpCustomerOrderModel>[]
        : (erp?.customerOrders ?? const <ErpCustomerOrderModel>[]);
    final erpPayments = erp?.myPayments ?? const <CustomerPaymentLogModel>[];

    final activeRetail = retailOrders.where((o) => o.status.isActive).toList();
    final pastRetail = retailOrders.where((o) => !o.status.isActive).toList();
    final activeErp = erpOrders
        .where(
          (o) =>
              o.deliveryStatus != 'delivered' &&
              o.status != 'delivered' &&
              o.status != 'cancelled' &&
              o.status != 'returned',
        )
        .toList();
    final pastErp = erpOrders
        .where(
          (o) =>
              o.deliveryStatus == 'delivered' ||
              o.status == 'delivered' ||
              o.status == 'cancelled' ||
              o.status == 'returned',
        )
        .toList();

    final visibleRetail = switch (_selectedTab) {
      _OrdersViewTab.all => retailOrders,
      _OrdersViewTab.active => activeRetail,
      _OrdersViewTab.past => pastRetail,
      _OrdersViewTab.payments => const <Order>[],
    };
    final visibleErp = switch (_selectedTab) {
      _OrdersViewTab.all => erpOrders,
      _OrdersViewTab.active => activeErp,
      _OrdersViewTab.past => pastErp,
      _OrdersViewTab.payments => const <ErpCustomerOrderModel>[],
    };

    final retailPaidTotal = retailOrders
        .where(
          (o) =>
              o.status != OrderStatus.cancelled &&
              o.paymentMethod.toUpperCase() != 'COD',
        )
        .fold<double>(0, (sum, o) => sum + o.total);
    final erpPaidTotal = erpOrders
        .where((o) => o.status != 'cancelled' && o.status != 'returned')
        .fold<double>(0, (sum, o) => sum + o.paidAmount);
    final erpDueTotal = erpOrders
        .where((o) => o.status != 'cancelled' && o.status != 'returned')
        .fold<double>(0, (sum, o) => sum + o.balanceDue);
    final codDueTotal = retailOrders
        .where(
          (o) =>
              o.status.isActive && o.paymentMethod.toUpperCase() == 'COD',
        )
        .fold<double>(0, (sum, o) => sum + o.total);
    final totalPaid = retailPaidTotal + erpPaidTotal;
    final totalBalanceDue = erpDueTotal + codDueTotal;

    final padding = Responsive.padding(context);

    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: AppBarWidget(
        title: 'My Orders, Tracking & Payments',
        centerTitle: false,
        titleSpacing: 4,
        actions: [
          IconButton(
            tooltip: 'Refresh orders & payments',
            onPressed: _refreshing ? null : _refresh,
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: EdgeInsets.fromLTRB(padding.left, 16, padding.right, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _OrdersKpiOverview(
                      totalOrders: retailOrders.length + erpOrders.length,
                      activeCount: activeRetail.length + activeErp.length,
                      totalPaid: totalPaid,
                      balanceDue: totalBalanceDue,
                      currency: config.currencySymbol,
                    ),
                    const SizedBox(height: 14),
                    _ViewTabStrip(
                      selected: _selectedTab,
                      allCount: retailOrders.length + erpOrders.length,
                      activeCount: activeRetail.length + activeErp.length,
                      pastCount: pastRetail.length + pastErp.length,
                      paymentCount:
                          erpPayments.length +
                          retailOrders
                              .where((o) => o.status != OrderStatus.cancelled)
                              .length,
                      onChanged: (tab) => setState(() => _selectedTab = tab),
                    ),
                    const SizedBox(height: 16),
                    if (_selectedTab == _OrdersViewTab.payments)
                      _PaymentsLedgerView(
                        erpPayments: erpPayments,
                        erpOrders: erpOrders,
                        retailOrders: retailOrders,
                        currency: config.currencySymbol,
                        fmtDate: _fmtDate,
                      )
                    else if (visibleRetail.isEmpty && visibleErp.isEmpty)
                      _EmptyOrders(tab: _selectedTab)
                    else ...[
                      if (visibleErp.isNotEmpty) ...[
                        _SectionTitle(
                          icon: Icons.diamond_outlined,
                          title:
                              'Showroom & Custom Orders (${visibleErp.length})',
                        ),
                        const SizedBox(height: 10),
                        for (final order in visibleErp) ...[
                          _ErpDeliveryTrackingCard(
                            order: order,
                            currency: config.currencySymbol,
                            fmtDate: _fmtDate,
                          ),
                          const SizedBox(height: 12),
                        ],
                      ],
                      if (visibleRetail.isNotEmpty) ...[
                        if (visibleErp.isNotEmpty) const SizedBox(height: 6),
                        _SectionTitle(
                          icon: Icons.shopping_bag_outlined,
                          title: 'Online Storefront Orders (${visibleRetail.length})',
                        ),
                        const SizedBox(height: 10),
                        for (final order in visibleRetail) ...[
                          _OrderCard(
                            order: order,
                            config: config,
                            fmtDate: _fmtDate,
                          ),
                          const SizedBox(height: 12),
                        ],
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrdersKpiOverview extends StatelessWidget {
  const _OrdersKpiOverview({
    required this.totalOrders,
    required this.activeCount,
    required this.totalPaid,
    required this.balanceDue,
    required this.currency,
  });

  final int totalOrders;
  final int activeCount;
  final double totalPaid;
  final double balanceDue;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        label: 'Total Orders',
        value: '$totalOrders',
        icon: Icons.receipt_long_outlined,
        accent: const Color(0xFF6D1824),
      ),
      (
        label: 'Active Tracking',
        value: '$activeCount',
        icon: Icons.local_shipping_outlined,
        accent: AppPalette.goldDark,
      ),
      (
        label: 'Total Paid',
        value: '$currency${totalPaid.toStringAsFixed(0)}',
        icon: Icons.verified_outlined,
        accent: AppPalette.success,
      ),
      (
        label: 'Balance Due',
        value: balanceDue <= 0
            ? 'Settled'
            : '$currency${balanceDue.toStringAsFixed(0)}',
        icon: Icons.payments_outlined,
        accent: balanceDue > 0 ? const Color(0xFFB45309) : AppPalette.success,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 680 ? 4 : 2;
        final width = (constraints.maxWidth - (cols - 1) * 10) / cols;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final item in items)
              SizedBox(
                width: width,
                child: Container(
                  padding: const EdgeInsets.all(14),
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
                          Icon(item.icon, size: 16, color: item.accent),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppPalette.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          item.value,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: item.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ViewTabStrip extends StatelessWidget {
  const _ViewTabStrip({
    required this.selected,
    required this.allCount,
    required this.activeCount,
    required this.pastCount,
    required this.paymentCount,
    required this.onChanged,
  });

  final _OrdersViewTab selected;
  final int allCount;
  final int activeCount;
  final int pastCount;
  final int paymentCount;
  final ValueChanged<_OrdersViewTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final tabs = [
      (_OrdersViewTab.all, 'All Orders ($allCount)'),
      (_OrdersViewTab.active, 'Active Tracking ($activeCount)'),
      (_OrdersViewTab.past, 'Delivered & Past ($pastCount)'),
      (_OrdersViewTab.payments, 'Payments Ledger ($paymentCount)'),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in tabs)
          ChoiceChip(
            label: Text(t.$2),
            selected: selected == t.$1,
            selectedColor: const Color(0xFF08524F),
            labelStyle: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: selected == t.$1
                  ? const Color(0xFFF6E7C8)
                  : AppPalette.textPrimary,
            ),
            onSelected: (_) => onChanged(t.$1),
          ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 17, color: AppPalette.goldDark),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppPalette.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ErpDeliveryTrackingCard extends StatelessWidget {
  const _ErpDeliveryTrackingCard({
    required this.order,
    required this.currency,
    required this.fmtDate,
  });

  final ErpCustomerOrderModel order;
  final String currency;
  final String Function(DateTime) fmtDate;

  @override
  Widget build(BuildContext context) {
    final eta = order.effectiveDeliveryDate;
    final settled = order.balanceDue <= 0;
    final progress = order.totalQuantity > 0
        ? (order.deliveredQuantity / order.totalQuantity).clamp(0.0, 1.0)
        : (order.deliveryStatus == 'delivered' ? 1.0 : 0.25);

    return Material(
      color: AppPalette.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => context.push('/erp-order/${order.id}'),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppPalette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                order.orderNumber,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3EFE7),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                order.orderKind == 'custom_order'
                                    ? 'Custom Order'
                                    : 'Reservation',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppPalette.goldDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Placed ${fmtDate(order.placedAt)}${order.invoiceNumber.isNotEmpty ? '  •  Invoice ${order.invoiceNumber}' : ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppPalette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: (settled
                              ? AppPalette.success
                              : const Color(0xFFD97706))
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      settled
                          ? 'PAID'
                          : 'DUE $currency${order.balanceDue.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: settled
                            ? AppPalette.success
                            : const Color(0xFFB45309),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Delivery: ${order.deliveryStatus.toUpperCase()}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppPalette.textPrimary,
                    ),
                  ),
                  if (eta != null)
                    Text(
                      order.revisedDeliveryDate != null
                          ? 'Revised ETA: ${fmtDate(eta)}'
                          : 'Expected ETA: ${fmtDate(eta)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: order.revisedDeliveryDate != null
                            ? AppPalette.goldDark
                            : AppPalette.textSecondary,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: AppPalette.surfaceMuted,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    order.deliveryStatus == 'delivered'
                        ? AppPalette.success
                        : AppPalette.goldDark,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppPalette.surfaceMuted,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    _kv('Total', '$currency${order.total.toStringAsFixed(0)}'),
                    _kv(
                      'Paid',
                      '$currency${order.paidAmount.toStringAsFixed(0)}',
                      color: AppPalette.success,
                    ),
                    if (order.oldGoldDeduction > 0)
                      _kv(
                        'Old Gold',
                        '$currency${order.oldGoldDeduction.toStringAsFixed(0)}',
                      ),
                    _kv(
                      'Balance Due',
                      '$currency${order.balanceDue.toStringAsFixed(0)}',
                      color: order.balanceDue > 0
                          ? const Color(0xFFB45309)
                          : AppPalette.success,
                    ),
                    _kv('Receipts', '${order.payments.length}'),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Text(
                    '${order.deliveredQuantity}/${order.totalQuantity > 0 ? order.totalQuantity : order.items.length} pcs delivered',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppPalette.textSecondary,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Text(
                        'Track & Payment Details',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppPalette.goldDark,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 15,
                        color: AppPalette.goldDark,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kv(String label, String value, {Color? color}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: const TextStyle(fontSize: 12, color: AppPalette.textSecondary),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: color ?? AppPalette.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.config,
    required this.fmtDate,
  });

  final Order order;
  final BusinessConfig config;
  final String Function(DateTime) fmtDate;

  double _progressValue() {
    switch (order.status) {
      case OrderStatus.placed:
        return 0.2;
      case OrderStatus.confirmed:
        return 0.4;
      case OrderStatus.packed:
        return 0.65;
      case OrderStatus.shipped:
        return 0.85;
      case OrderStatus.outForDelivery:
        return 0.92;
      case OrderStatus.delivered:
        return 1.0;
      case OrderStatus.cancelled:
      case OrderStatus.returned:
        return 0.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final first = order.items.isNotEmpty ? order.items.first : null;
    final extra = order.items.length - 1;
    final cod = order.paymentMethod.toUpperCase() == 'COD';

    return Material(
      color: AppPalette.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => context.push('/order/${order.id}'),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppPalette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Order ${order.id}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Placed ${fmtDate(order.placedAt)}  •  Waybill BVC-${order.id.replaceAll('ORD-', '')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppPalette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  OrderStatusChip(status: order.status, dense: true),
                ],
              ),
              if (first != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 56,
                        height: 56,
                        child: ProductImageTile(
                          url: first.images.isNotEmpty ? first.images.first : '',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            extra > 0
                                ? '${first.name} + $extra more'
                                : first.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${order.itemCount} item(s)  •  ${cod ? 'COD Due' : 'Paid via ${order.paymentMethod}'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: cod
                                  ? const Color(0xFFB45309)
                                  : AppPalette.success,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (config.rules.showPrices) ...[
                      const SizedBox(width: 10),
                      Text(
                        Pricing.money(
                          order.total,
                          currencySymbol: config.currencySymbol,
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              if (order.status != OrderStatus.cancelled &&
                  order.status != OrderStatus.returned) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _progressValue(),
                    minHeight: 5,
                    backgroundColor: AppPalette.surfaceMuted,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      order.status == OrderStatus.delivered
                          ? AppPalette.success
                          : AppPalette.goldDark,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      side: const BorderSide(color: AppPalette.goldDark),
                      foregroundColor: AppPalette.goldDark,
                    ),
                    onPressed: () => B2bTaxInvoiceDialog.show(context, order),
                    icon: const Icon(Icons.receipt_long_outlined, size: 15),
                    label: const Text(
                      'GST Invoice',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Text(
                        'Track & Details',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppPalette.goldDark,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 15,
                        color: AppPalette.goldDark,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentsLedgerView extends StatelessWidget {
  const _PaymentsLedgerView({
    required this.erpPayments,
    required this.erpOrders,
    required this.retailOrders,
    required this.currency,
    required this.fmtDate,
  });

  final List<CustomerPaymentLogModel> erpPayments;
  final List<ErpCustomerOrderModel> erpOrders;
  final List<Order> retailOrders;
  final String currency;
  final String Function(DateTime) fmtDate;

  @override
  Widget build(BuildContext context) {
    final activeRetail = retailOrders
        .where((o) => o.status != OrderStatus.cancelled)
        .toList();

    if (erpPayments.isEmpty && activeRetail.isEmpty && erpOrders.isEmpty) {
      return const _EmptyOrders(tab: _OrdersViewTab.payments);
    }

    final dueOrders = erpOrders.where((o) => o.balanceDue > 0).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (dueOrders.isNotEmpty) ...[
          const _SectionTitle(
            icon: Icons.pending_actions_outlined,
            title: 'Orders with Pending Balance',
          ),
          const SizedBox(height: 10),
          for (final o in dueOrders) ...[
            Material(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: () => context.push('/erp-order/${o.id}'),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.account_balance_wallet_outlined,
                        color: Color(0xFFB45309),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              o.orderNumber,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              'Paid $currency${o.paidAmount.toStringAsFixed(0)} of $currency${o.total.toStringAsFixed(0)}'
                              '${o.dueDays > 0 ? ' · Due ${o.dueDays}d' : ''}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppPalette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        'Due $currency${o.balanceDue.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFB45309),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 6),
        ],
        if (erpPayments.isNotEmpty) ...[
          _SectionTitle(
            icon: Icons.receipt_outlined,
            title: 'Showroom Payment Receipts (${erpPayments.length})',
          ),
          const SizedBox(height: 10),
          for (final log in erpPayments) ...[
            Material(
              color: AppPalette.surface,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: log.orderId == null
                    ? null
                    : () => context.push('/erp-order/${log.orderId}'),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppPalette.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: AppPalette.success.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.check_circle_outline,
                          size: 18,
                          color: AppPalette.success,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${log.receiptNo.isNotEmpty ? log.receiptNo : 'Receipt'} • ${log.orderNumber}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${fmtDate(log.paidAt)}  •  ${log.paymentMode.toUpperCase()} (${log.paymentType})'
                              '${log.referenceNo.isNotEmpty ? '  •  Ref ${log.referenceNo}' : ''}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppPalette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '$currency${log.amount.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: AppPalette.success,
                            ),
                          ),
                          Text(
                            log.remainingDue <= 0
                                ? 'Order Settled'
                                : 'Rem. $currency${log.remainingDue.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppPalette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 6),
        ],
        if (activeRetail.isNotEmpty) ...[
          _SectionTitle(
            icon: Icons.credit_score_outlined,
            title: 'Online Checkout Transactions (${activeRetail.length})',
          ),
          const SizedBox(height: 10),
          for (final order in activeRetail) ...[
            Material(
              color: AppPalette.surface,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: () => context.push('/order/${order.id}'),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppPalette.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${order.id} • ${order.paymentMethod}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Placed ${fmtDate(order.placedAt)}  •  ${order.itemCount} item(s)',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppPalette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            Pricing.money(
                              order.total,
                              currencySymbol: currency,
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            order.paymentMethod.toUpperCase() == 'COD'
                                ? 'Due on delivery'
                                : 'Settled',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: order.paymentMethod.toUpperCase() == 'COD'
                                  ? const Color(0xFFB45309)
                                  : AppPalette.success,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }
}

class _EmptyOrders extends StatelessWidget {
  const _EmptyOrders({required this.tab});

  final _OrdersViewTab tab;

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (tab) {
      _OrdersViewTab.active => (
        'No active shipments right now',
        'Active orders in production or transit will appear here with live ETA tracking.',
      ),
      _OrdersViewTab.past => (
        'No delivered or past orders yet',
        'Completed deliveries and archived orders will appear here.',
      ),
      _OrdersViewTab.payments => (
        'No payment receipts yet',
        'Advances, settlements, and online transactions will appear in your ledger.',
      ),
      _OrdersViewTab.all => (
        'No orders yet',
        'Pieces you reserve or checkout appear here with live tracking and GST invoices.',
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            tab == _OrdersViewTab.payments
                ? Icons.payments_outlined
                : Icons.receipt_long_outlined,
            size: 54,
            color: AppPalette.goldDark.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 14),
          Text(title, style: AppTypography.title, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: AppTypography.bodyMuted,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => context.go('/catalogue'),
            child: const Text('Explore Jewellery Catalogue'),
          ),
        ],
      ),
    );
  }
}
