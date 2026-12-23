import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:common_widgets/common_widgets.dart';

import '../../../core/models/order.dart';
import '../../../core/models/notification.dart';
import '../../../core/models/user.dart';
import '../../../core/pricing.dart';
import '../../../core/product.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../../auth/providers/auth_provider.dart';
import '../../config/providers/business_config_provider.dart';
import '../../orders/widgets/order_status_chip.dart';
import '../widgets/dashboard_kanban_board.dart';
import '../widgets/stat_card.dart';

/// Seller home: live Kanban Board (matching workspace layout) + classic KPI Overview.
class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  int _viewIndex = 0; // 0 = Board, 1 = Overview

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final store = context.watch<CommerceStore>();
    final erp = context.watch<ErpStore>();
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();

    final products = store.productsForOwner(user.id);
    final orders = store.ordersForOwner(user.id);
    final openOrders = orders.where((o) => o.status.isActive).toList();
    final lowStock = products
        .where((p) => p.isLowStock || !p.isAvailable)
        .toList();
    final revenue = orders
        .where((o) => o.status != OrderStatus.cancelled)
        .fold<int>(0, (sum, o) => sum + o.subtotal);
    final config = context.watch<BusinessConfigProvider>().config;

    // SPEC-18 dashboard additions: today's activity, coupon redemptions and
    // the pieces actually selling.
    final now = DateTime.now();
    final todayOrders = orders
        .where(
          (o) =>
              o.placedAt.year == now.year &&
              o.placedAt.month == now.month &&
              o.placedAt.day == now.day,
        )
        .length;
    final redemptions = orders.where((o) => o.couponCode != null).length;

    final unitsByName = <String, int>{};
    final revenueByName = <String, int>{};
    for (final order in orders) {
      if (order.status == OrderStatus.cancelled) continue;
      for (final item in order.items) {
        unitsByName[item.name] = (unitsByName[item.name] ?? 0) + item.quantity;
        revenueByName[item.name] =
            (revenueByName[item.name] ?? 0) + item.lineTotal;
      }
    }
    final topNames = unitsByName.keys.toList()
      ..sort((a, b) => unitsByName[b]!.compareTo(unitsByName[a]!));
    final topProducts = [
      for (final name in topNames.take(5))
        (name: name, units: unitsByName[name]!, revenue: revenueByName[name]!),
    ];
    final openWorkshopOrders = erp.workshopOrders
        .where(
          (o) =>
              o.status != 'consumed' &&
              o.status != 'settled' &&
              o.status != 'cancelled',
        )
        .toList();
    final overdueWorkshopOrders = openWorkshopOrders.where((o) {
      final due = o.effectiveDueDate?.toLocal();
      if (due == null) return false;
      final date = DateTime(due.year, due.month, due.day);
      final todayDate = DateTime(now.year, now.month, now.day);
      return date.difference(todayDate).inDays <= 2;
    }).toList();
    final b2bDeliveryOrders = erp.customerOrders
        .where(
          (o) =>
              o.deliveryStatus != 'delivered' &&
              o.status != 'cancelled' &&
              o.status != 'rejected' &&
              o.status != 'returned',
        )
        .toList();
    final overdueB2bOrders = b2bDeliveryOrders.where((o) {
      final due = o.effectiveDeliveryDate?.toLocal();
      if (due == null) return false;
      final date = DateTime(due.year, due.month, due.day);
      final todayDate = DateTime(now.year, now.month, now.day);
      return date.difference(todayDate).inDays <= 2;
    }).toList();
    final pendingCustomCount = erp.customOrders
        .where(
          (o) =>
              !o.isConverted &&
              o.status.name != 'rejected' &&
              o.status.name != 'approved',
        )
        .length;
    final totalReceivables = erp.customerOrders
        .where((o) => o.status != 'cancelled' && o.status != 'returned')
        .fold<double>(0, (sum, o) => sum + o.balanceDue);
    final liveGoldRate = erp.goldRates
        .where(
          (r) => r.metal.toLowerCase().contains('gold') && r.ratePerGram > 0,
        )
        .firstOrNull;
    final latestUpdates = store
        .notificationsFor(user.id, isOwner: true)
        .take(4)
        .toList();

    final todayLabel = () {
      const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
      const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
      return '${days[now.weekday - 1]}, ${months[now.month - 1]} ${now.day}';
    }();

    final viewHeader = Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: const Border(bottom: BorderSide(color: AppPalette.divider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_today_outlined, size: 14, color: AppPalette.textHint),
              const SizedBox(width: 6),
              Text(
                todayLabel,
                style: const TextStyle(fontSize: 12, color: AppPalette.textSecondary, fontWeight: FontWeight.w500),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Shop settings',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.manage_accounts_outlined, size: 20),
                onPressed: () => context.go('/owner/settings'),
              ),
              IconButton(
                tooltip: 'Notifications',
                visualDensity: VisualDensity.compact,
                icon: Badge(
                  isLabelVisible: store.unreadCount(user.id, isOwner: true) > 0,
                  label: Text('${store.unreadCount(user.id, isOwner: true)}'),
                  child: const Icon(Icons.notifications_outlined, size: 20),
                ),
                onPressed: () => context.go('/owner/notifications'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _DashboardViewTab(
                label: 'Board',
                icon: Icons.view_kanban_outlined,
                selected: _viewIndex == 0,
                onTap: () => setState(() => _viewIndex = 0),
              ),
              const SizedBox(width: 20),
              _DashboardViewTab(
                label: 'Overview',
                icon: Icons.analytics_outlined,
                selected: _viewIndex == 1,
                onTap: () => setState(() => _viewIndex = 1),
              ),
            ],
          ),
        ],
      ),
    );

    if (_viewIndex == 0) {
      return Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            viewHeader,
            Expanded(
              child: DashboardKanbanBoard(
                store: store,
                erp: erp,
                ownerId: user.id,
                currencySymbol: config.currencySymbol,
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          viewHeader,
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: Responsive.padding(context),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _ShopOverview(
                  user: user,
                  shopName: config.name,
                  revenue: revenue,
                  currency: config.currencySymbol,
                  orderCount: orders.length,
                  pendingReceivables: totalReceivables,
                  liveRateLabel: liveGoldRate == null
                      ? null
                      : '${liveGoldRate.metal} ${liveGoldRate.karat}: ${config.currencySymbol}${liveGoldRate.ratePerGram.toStringAsFixed(0)}/g',
                ),
                SizedBox(height: Responsive.spacing(context, mobile: 12)),
                _StatGrid(
                  revenue: revenue,
                  orderCount: orders.length,
                  currency: config.currencySymbol,
                  listed: products.length,
                  open: openOrders.length,
                  low: lowStock.length,
                  today: todayOrders,
                  redemptions: redemptions,
                ),
                SizedBox(height: Responsive.spacing(context, mobile: 12)),
                _LiveOperationsPanel(
                  openWorkshopCount: openWorkshopOrders.length,
                  overdueWorkshopCount: overdueWorkshopOrders.length,
                  pendingB2bCount: b2bDeliveryOrders.length,
                  overdueB2bCount: overdueB2bOrders.length,
                  pendingCustomCount: pendingCustomCount,
                  latestUpdates: latestUpdates,
                  onWorkshopTap: () => context.go('/owner/workshop'),
                  onOrdersTap: () => context.go('/owner/orders'),
                  onCustomReviewTap: () => context.go('/owner/order-review'),
                  onNotificationsTap: () => context.go('/owner/notifications'),
                ),
                SizedBox(height: Responsive.spacing(context, mobile: 12)),
                _SectionHeader(title: 'Quick actions', onSeeAll: null),
                SizedBox(height: Responsive.spacing(context, mobile: 12)),
                _QuickActions(lowStock: lowStock.length),
                if (topProducts.isNotEmpty) ...[
                  SizedBox(height: Responsive.spacing(context, mobile: 12)),
                  _SectionHeader(title: 'Top products', onSeeAll: null),
                  SizedBox(height: Responsive.spacing(context, mobile: 12)),
                  for (final item in topProducts)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: Responsive.spacing(context, mobile: 10),
                      ),
                      child: _TopProductRow(
                        name: item.name,
                        units: item.units,
                        revenue: item.revenue,
                        currency: config.currencySymbol,
                      ),
                    ),
                ],
                if (lowStock.isNotEmpty) ...[
                  SizedBox(height: Responsive.spacing(context, mobile: 12)),
                  _SectionHeader(
                    title: 'Low stock',
                    onSeeAll: () => context.go('/owner/products'),
                  ),
                  SizedBox(height: Responsive.spacing(context, mobile: 12)),
                  for (final product in lowStock.take(4))
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: Responsive.spacing(context, mobile: 10),
                      ),
                      child: _LowStockRow(product: product),
                    ),
                ],
                SizedBox(height: Responsive.spacing(context, mobile: 12)),
                _SectionHeader(
                  title: 'Recent orders',
                  onSeeAll: orders.isEmpty
                      ? null
                      : () => context.go('/owner/orders'),
                ),
                SizedBox(height: Responsive.spacing(context, mobile: 12)),
                if (orders.isEmpty)
                  const _EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'No orders yet',
                  )
                else
                  ...orders
                      .take(4)
                      .map(
                        (o) => Padding(
                          padding: EdgeInsets.only(
                            bottom: Responsive.spacing(context, mobile: 10),
                          ),
                          child: _OrderRow(order: o),
                        ),
                      ),
                SizedBox(height: Responsive.spacing(context, mobile: 12)),
              ]),
            ),
          ),
        ],
      ),
    ),
        ],
      ),
    );
  }
}

class _DashboardViewTab extends StatelessWidget {
  const _DashboardViewTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.only(bottom: 10, top: 2),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? const Color(0xFF141A1A) : Colors.transparent,
              width: 2.2,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected
                  ? const Color(0xFF141A1A)
                  : AppPalette.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? AppPalette.textPrimary
                    : AppPalette.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveOperationsPanel extends StatelessWidget {
  const _LiveOperationsPanel({
    required this.openWorkshopCount,
    required this.overdueWorkshopCount,
    required this.pendingB2bCount,
    required this.overdueB2bCount,
    this.pendingCustomCount = 0,
    required this.latestUpdates,
    required this.onWorkshopTap,
    required this.onOrdersTap,
    this.onCustomReviewTap,
    required this.onNotificationsTap,
  });

  final int openWorkshopCount;
  final int overdueWorkshopCount;
  final int pendingB2bCount;
  final int overdueB2bCount;
  final int pendingCustomCount;
  final List<AppNotification> latestUpdates;
  final VoidCallback onWorkshopTap;
  final VoidCallback onOrdersTap;
  final VoidCallback? onCustomReviewTap;
  final VoidCallback onNotificationsTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.radar_outlined, color: Color(0xFF6D1824)),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Live operations',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'New orders, workshop progress and customer delivery dates',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onNotificationsTap,
                icon: const Icon(Icons.notifications_active_outlined, size: 17),
                label: const Text('Activity'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth < 560
                  ? 2
                  : (constraints.maxWidth >= 920 ? 5 : 3);
              final width =
                  (constraints.maxWidth - (columns - 1) * 10) / columns;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _PulseMetric(
                    width: width,
                    label: 'Custom requests',
                    value: '$pendingCustomCount',
                    alert: pendingCustomCount > 0,
                    onTap: onCustomReviewTap ?? onOrdersTap,
                  ),
                  _PulseMetric(
                    width: width,
                    label: 'Workshop in progress',
                    value: '$openWorkshopCount',
                    alert: false,
                    onTap: onWorkshopTap,
                  ),
                  _PulseMetric(
                    width: width,
                    label: 'Kaarigar due / late',
                    value: '$overdueWorkshopCount',
                    alert: overdueWorkshopCount > 0,
                    onTap: onWorkshopTap,
                  ),
                  _PulseMetric(
                    width: width,
                    label: 'Customer deliveries',
                    value: '$pendingB2bCount',
                    alert: false,
                    onTap: onOrdersTap,
                  ),
                  _PulseMetric(
                    width: width,
                    label: 'Deliveries due / late',
                    value: '$overdueB2bCount',
                    alert: overdueB2bCount > 0,
                    onTap: onOrdersTap,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Recent activity',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
              if (latestUpdates.isNotEmpty)
                TextButton(
                  onPressed: onNotificationsTap,
                  child: const Text('View all'),
                ),
            ],
          ),
          if (latestUpdates.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Live order and delivery updates will appear here.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            )
          else
            for (final update in latestUpdates)
              Material(
                color: Colors.transparent,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 17,
                    backgroundColor: update.read
                        ? const Color(0xFFF3F0EA)
                        : const Color(0xFFFFF1D6),
                    child: Icon(update.type.icon, size: 17),
                  ),
                  title: Text(
                    update.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    update.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(
                    _relativeTime(update.createdAt),
                    style: const TextStyle(fontSize: 10, color: Colors.black45),
                  ),
                  onTap: () {
                    if (update.route != null && update.route!.isNotEmpty) {
                      context.go(update.route!);
                    }
                  },
                ),
              ),
        ],
      ),
    );
  }

  static String _relativeTime(DateTime createdAt) {
    final elapsed = DateTime.now().difference(createdAt);
    if (elapsed.inMinutes < 1) return 'now';
    if (elapsed.inHours < 1) return '${elapsed.inMinutes}m';
    if (elapsed.inDays < 1) return '${elapsed.inHours}h';
    return '${elapsed.inDays}d';
  }
}

class _PulseMetric extends StatelessWidget {
  const _PulseMetric({
    required this.width,
    required this.label,
    required this.value,
    required this.alert,
    required this.onTap,
  });

  final double width;
  final String label;
  final String value;
  final bool alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = alert ? const Color(0xFF9B2C2C) : const Color(0xFF6D1824);
    return SizedBox(
      width: width,
      child: Material(
        color: alert ? const Color(0xFFFFF4F1) : const Color(0xFFF7F5F0),
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShopOverview extends StatelessWidget {
  const _ShopOverview({
    required this.user,
    required this.shopName,
    required this.revenue,
    required this.currency,
    required this.orderCount,
    this.pendingReceivables = 0,
    this.liveRateLabel,
  });

  final AppUser user;
  final String shopName;
  final int revenue;
  final String currency;
  final int orderCount;
  final double pendingReceivables;
  final String? liveRateLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(Responsive.spacing(context, mobile: 18)),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF191513), Color(0xFF3E0D16)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFB08D57).withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFB08D57).withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFB08D57).withValues(alpha: 0.35),
                  ),
                ),
                child: const Icon(
                  Icons.diamond_outlined,
                  color: Color(0xFFB08D57),
                  size: 19,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shopName.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'DASHBOARD OVERVIEW  ·  ${user.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFB08D57),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: .4,
                      ),
                    ),
                  ],
                ),
              ),
              if (liveRateLabel != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFFB08D57).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Color(0xFF4ADE80),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        liveRateLabel!,
                        style: const TextStyle(
                          color: Color(0xFFF6E7C8),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Sales & Collections Pulse',
            style: TextStyle(
              color: Colors.white.withValues(alpha: .72),
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.end,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                Pricing.money(revenue, currencySymbol: currency),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -.7,
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (pendingReceivables > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFB08D57).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFFB08D57).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        'Due: $currency${pendingReceivables.toStringAsFixed(0)}',
                        style: const TextStyle(
                          color: Color(0xFFF6E7C8),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$orderCount orders',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({
    required this.revenue,
    required this.orderCount,
    required this.currency,
    required this.listed,
    required this.open,
    required this.low,
    required this.today,
    required this.redemptions,
  });

  final int revenue;
  final int orderCount;
  final String currency;
  final int listed;
  final int open;
  final int low;
  final int today;
  final int redemptions;

  @override
  Widget build(BuildContext context) {
    final stats = [
      (
        icon: Icons.currency_rupee,
        label: 'Avg. order',
        value: Pricing.money(
          orderCount == 0 ? 0 : revenue ~/ orderCount,
          currencySymbol: currency,
        ),
      ),
      (icon: Icons.inventory_2_outlined, label: 'Listed', value: '$listed'),
      (
        icon: Icons.pending_actions_outlined,
        label: 'To fulfil',
        value: '$open',
      ),
      (icon: Icons.warning_amber_outlined, label: 'Low stock', value: '$low'),
      (icon: Icons.today_outlined, label: "Today's orders", value: '$today'),
      (
        icon: Icons.local_offer_outlined,
        label: 'Coupon redemptions',
        value: '$redemptions',
      ),
    ];

    // 2 columns keeps the numbers readable on a phone; 4 on a wide screen.
    final raw = Responsive.gridColumns(context);
    final columns = raw < 2 ? 2 : (raw > 4 ? 4 : raw);

    return GridView.count(
      crossAxisCount: columns,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: columns >= 4 ? 1.6 : 1.4,
      children: [
        for (final s in stats)
          DashboardStatCard(icon: s.icon, label: s.label, value: s.value),
      ],
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.lowStock});

  final int lowStock;

  @override
  Widget build(BuildContext context) {
    final config = context.read<BusinessConfigProvider>().config;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: AppButton(
                text: 'Add product',
                icon: Icons.add,
                color: config.primaryColor,
                isExpanded: true,
                onPressed: () => context.go('/owner/products/new'),
              ),
            ),
            SizedBox(width: Responsive.spacing(context, mobile: 12)),
            Expanded(
              child: AppButton(
                text: lowStock > 0 ? 'Restock ($lowStock)' : 'Orders',
                type: AppButtonType.outlined,
                icon: lowStock > 0
                    ? Icons.warning_amber_outlined
                    : Icons.receipt_long_outlined,
                isExpanded: true,
                onPressed: () => context.go(
                  lowStock > 0 ? '/owner/products' : '/owner/orders',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.analytics_outlined, size: 18),
                label: const Text('Reports & Vault Analytics'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF141A1A),
                  side: const BorderSide(color: Color(0xFF141A1A)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => context.go('/owner/reports'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.badge_outlined, size: 18),
                label: const Text('Staff & Team (RBAC)'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF141A1A),
                  side: const BorderSide(color: Color(0xFF141A1A)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => context.go('/owner/staff'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('Edit Banners & Theme'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF141A1A),
                  side: const BorderSide(color: Color(0xFF141A1A)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => context.go('/owner/home-builder'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.notifications_active_outlined, size: 18),
                label: const Text('Push Wishlist Promo'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF8C6D23),
                  side: const BorderSide(color: Color(0xFFD4AF37)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () {
                  context
                      .read<CommerceStore>()
                      .sendWishlistPromotionalReminder();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Promotional push sent to shoppers with waiting wishlist items.',
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.onSeeAll});

  final String title;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: Responsive.fontSize(context, mobile: 16),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (onSeeAll != null) ...[
          const SizedBox(width: AppSpacing.sm),
          TextButton(onPressed: onSeeAll, child: const Text('See all')),
        ],
      ],
    );
  }
}

/// One line of the "Top products" ranking: units sold and revenue across
/// the seller's own orders (SPEC-18).
class _TopProductRow extends StatelessWidget {
  const _TopProductRow({
    required this.name,
    required this.units,
    required this.revenue,
    required this.currency,
  });

  final String name;
  final int units;
  final int revenue;
  final String currency;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: Responsive.borderRadius(context),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.trending_up, size: 20, color: AppPalette.goldDark),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              '$units sold',
              style: TextStyle(fontSize: 12.5, color: AppPalette.textSecondary),
            ),
            const SizedBox(width: 12),
            Text(
              Pricing.money(revenue, currencySymbol: currency),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A listing running out (SPEC-18): the piece, what is left, and a hop to
/// the form where the seller restocks it.
class _LowStockRow extends StatelessWidget {
  const _LowStockRow({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final label = product.isAvailable
        ? '${product.stock} left'
        : 'Out of stock';
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: Responsive.borderRadius(context),
      child: InkWell(
        borderRadius: Responsive.borderRadius(context),
        onTap: () => context.go('/owner/products/${product.id}/edit'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                product.isAvailable
                    ? Icons.warning_amber_outlined
                    : Icons.remove_shopping_cart_outlined,
                size: 20,
                color: product.isAvailable
                    ? AppPalette.goldDark
                    : const Color(0xFF8A4943),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppPalette.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: Responsive.borderRadius(context),
      child: InkWell(
        borderRadius: Responsive.borderRadius(context),
        onTap: () => context.go('/owner/orders/${order.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(order.status.icon, color: order.status.color, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${order.customerName} · ${order.itemCount} item(s)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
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
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(icon, size: 40, color: AppPalette.textMuted),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
