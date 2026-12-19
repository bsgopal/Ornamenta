import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/models/order.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';

class OwnerTransportStocksScreen extends StatefulWidget {
  const OwnerTransportStocksScreen({super.key});

  @override
  State<OwnerTransportStocksScreen> createState() =>
      _OwnerTransportStocksScreenState();
}

class _OwnerTransportStocksScreenState
    extends State<OwnerTransportStocksScreen> {
  final Set<String> _updatingOrders = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.wait([
        context.read<CommerceStore>().fetchLiveOrders(
          isOwner: true,
          force: true,
        ),
        context.read<ErpStore>().fetchCustomerOrders(),
      ]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final commerce = context.watch<CommerceStore>();
    final erp = context.watch<ErpStore>();
    final onlineOrders = commerce.allOrders
        .where(
          (order) => {
            OrderStatus.confirmed,
            OrderStatus.packed,
            OrderStatus.shipped,
            OrderStatus.outForDelivery,
            OrderStatus.delivered,
          }.contains(order.status),
        )
        .toList();
    final reservations = erp.customerOrders
        .where(
          (order) => {
            'confirmed',
            'packed',
            'shipped',
            'out_for_delivery',
            'delivered',
          }.contains(order.status),
        )
        .toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBarWidget(
          title: 'Shipment Tracking',
          centerTitle: false,
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Online orders'),
              Tab(text: 'Reservations'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _OrderList(
              emptyMessage: 'No online orders are being shipped.',
              itemCount: onlineOrders.length,
              itemBuilder: (context, index) {
                final order = onlineOrders[index];
                final nextStatus = order.status.next;
                final key = 'online:${order.id}';
                return _ShipmentCard(
                  title: order.id,
                  customer: order.customerName,
                  details:
                      '${order.itemCount} items · placed ${_formatDate(order.placedAt)}',
                  total: order.total,
                  status: order.status.label,
                  updating: _updatingOrders.contains(key),
                  actionLabel: nextStatus == null
                      ? null
                      : 'Mark ${nextStatus.label.toLowerCase()}',
                  onAdvance: nextStatus == null
                      ? null
                      : () => _advanceOnlineOrder(order, nextStatus),
                );
              },
            ),
            _OrderList(
              emptyMessage: 'No reservations are being shipped.',
              itemCount: reservations.length,
              itemBuilder: (context, index) {
                final order = reservations[index];
                final nextStatus = _nextErpStatus(order.status);
                final key = 'erp:${order.id}';
                return _ShipmentCard(
                  title: order.orderNumber,
                  customer: order.customerName,
                  details: [
                    '${order.totalQuantity} items',
                    if (order.expectedDeliveryDate != null)
                      'Expected ${_formatDate(order.expectedDeliveryDate!)}',
                  ].join(' · '),
                  total: order.total,
                  status: _erpStatusLabel(order.status),
                  updating: _updatingOrders.contains(key),
                  actionLabel: nextStatus == null
                      ? null
                      : 'Mark ${_erpStatusLabel(nextStatus).toLowerCase()}',
                  onAdvance: nextStatus == null
                      ? null
                      : () => _advanceErpOrder(order, nextStatus),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _advanceOnlineOrder(Order order, OrderStatus nextStatus) async {
    final key = 'online:${order.id}';
    if (!_updatingOrders.add(key)) return;
    setState(() {});
    final commerce = context.read<CommerceStore>();
    try {
      final updated = await commerce.updateOrderStatusFromOwner(
        order.id,
        nextStatus,
      );
      if (!mounted) return;
      _showMessage(
        updated
            ? 'Order marked ${nextStatus.label.toLowerCase()}.'
            : commerce.lastSyncError ??
                  UiMessages.actionFailed('update this order'),
      );
    } catch (error) {
      UiMessages.report('Shipment status update', error);
      if (mounted) {
        _showMessage(UiMessages.actionFailed('update this order'));
      }
    } finally {
      _updatingOrders.remove(key);
      if (mounted) setState(() {});
    }
  }

  Future<void> _advanceErpOrder(
    ErpCustomerOrderModel order,
    String nextStatus,
  ) async {
    final key = 'erp:${order.id}';
    if (!_updatingOrders.add(key)) return;
    setState(() {});
    final erp = context.read<ErpStore>();
    try {
      final updated = await erp.updateCustomerOrderStatus(
        orderId: order.id,
        status: nextStatus,
      );
      if (!mounted) return;
      _showMessage(
        updated
            ? 'Order marked ${_erpStatusLabel(nextStatus).toLowerCase()}.'
            : erp.lastError ?? UiMessages.actionFailed('update this order'),
      );
    } catch (error) {
      UiMessages.report('Reservation shipment status update', error);
      if (mounted) {
        _showMessage(UiMessages.actionFailed('update this order'));
      }
    } finally {
      _updatingOrders.remove(key);
      if (mounted) setState(() {});
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  static String? _nextErpStatus(String status) => switch (status) {
    'confirmed' => 'packed',
    'packed' => 'shipped',
    'shipped' => 'out_for_delivery',
    'out_for_delivery' => 'delivered',
    _ => null,
  };

  static String _erpStatusLabel(String status) => switch (status) {
    'out_for_delivery' => 'Out for delivery',
    'confirmed' => 'Accepted',
    'rejected' => 'Declined',
    'cancelled' => 'Cancelled',
    _ =>
      status.isEmpty
          ? 'Unknown'
          : '${status[0].toUpperCase()}${status.substring(1)}',
  };

  static String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class _OrderList extends StatelessWidget {
  const _OrderList({
    required this.emptyMessage,
    required this.itemCount,
    required this.itemBuilder,
  });

  final String emptyMessage;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    if (itemCount == 0) {
      return Center(child: Text(emptyMessage));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: itemCount,
      itemBuilder: itemBuilder,
    );
  }
}

class _ShipmentCard extends StatelessWidget {
  const _ShipmentCard({
    required this.title,
    required this.customer,
    required this.details,
    required this.total,
    required this.status,
    required this.updating,
    required this.actionLabel,
    required this.onAdvance,
  });

  final String title;
  final String customer;
  final String details;
  final num total;
  final String status;
  final bool updating;
  final String? actionLabel;
  final VoidCallback? onAdvance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(title, style: theme.textTheme.titleMedium),
                ),
                Text(
                  '₹${total.toStringAsFixed(2)}',
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(customer, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 4),
            Text(
              details,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Chip(
                  avatar: Icon(
                    status == 'Delivered'
                        ? Icons.done_all
                        : Icons.local_shipping_outlined,
                    size: 18,
                  ),
                  label: Text(status),
                ),
                const Spacer(),
                if (actionLabel != null)
                  FilledButton(
                    onPressed: updating ? null : onAdvance,
                    child: updating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(actionLabel!),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
