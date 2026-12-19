import 'dart:async';
import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';
import '../../../services/realtime_socket_service.dart';
import '../widgets/excel_import_export_toolbar.dart';

/// Due Payments Management Screen - Shows all orders with balance due
/// Includes audit trail for payment updates
class OwnerDuePaymentsScreen extends StatefulWidget {
  const OwnerDuePaymentsScreen({super.key});

  @override
  State<OwnerDuePaymentsScreen> createState() => _OwnerDuePaymentsScreenState();
}

class _OwnerDuePaymentsScreenState extends State<OwnerDuePaymentsScreen> {
  String _filterStatus = 'all'; // 'all', 'unpaid', 'partial', 'overdue'
  String _searchQuery = '';
  bool _isRefreshing = false;
  StreamSubscription<Map<String, dynamic>>? _webSocketSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshData();
      _setupWebSocketListener();
    });
  }

  @override
  void dispose() {
    _webSocketSubscription?.cancel();
    super.dispose();
  }

  /// Setup WebSocket listener for payment events
  void _setupWebSocketListener() {
    final realtime = context.read<RealtimeSocketService>();
    
    _webSocketSubscription = realtime.events.listen((event) {
      final type = event['type'] as String?;
      
      // Listen for payment recorded events
      if (type == 'erp.customer_order.payment.recorded') {
        // Refresh data when payment is recorded
        if (mounted) {
          _refreshData();
          
          // Show notification for super admin
          final payload = event['payload'] as Map<String, dynamic>?;
          if (payload != null) {
            final order = payload['order'] as Map<String, dynamic>?;
            if (order != null) {
              final customerName = order['customerName'] as String? ?? 'Customer';
              final amount = (order['paidAmount'] as num?)?.toDouble() ?? 0.0;
              final previousPaid = (order['previousPaidAmount'] as num?)?.toDouble() ?? 0.0;
              final paymentAmount = amount - previousPaid;
              
              if (paymentAmount > 0) {
                _showPaymentNotification(context, paymentAmount, customerName);
              }
            }
          }
        }
      }
    });
  }

  /// Refresh all data
  Future<void> _refreshData() async {
    if (_isRefreshing) return;
    
    setState(() => _isRefreshing = true);
    try {
      final erp = context.read<ErpStore>();
      final store = context.read<CommerceStore>();
      
      await Future.wait([
        erp.fetchCustomerOrders(),
        erp.fetchBillingHistory(),
        store.fetchLiveOrders(isOwner: true, force: true),
      ]);
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  /// Show notification for payment collection
  void _showPaymentNotification(BuildContext context, double amount, String customerName) {
    // Check if there's a notification system
    final erp = context.read<ErpStore>();
    
    // Create a local notification
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.notifications_active_outlined, size: 16),
                SizedBox(width: 8),
                Text(
                  'Payment Notification',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('₹${amount.toStringAsFixed(2)} collected from $customerName'),
            Text(
              'Time: ${DateTime.now().toLocal().toString().substring(11, 16)}',
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
        backgroundColor: Colors.blue.shade700,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'View Details',
          textColor: Colors.white,
          onPressed: () {
            // Could navigate to order details
          },
        ),
      ),
    );
    
    // Log the notification for super admin
    debugPrint('Payment Notification: ₹${amount.toStringAsFixed(2)} collected from $customerName at ${DateTime.now().toLocal()}');
  }

  void _openPaymentLedgerDialog(
    BuildContext context,
    ErpCustomerOrderModel order,
  ) {
    final amtCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String payMode = 'upi';
    String payType = 'partial_installment';

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(
            'Collect Due Payment — ${order.orderNumber} (${order.customerName})',
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Order summary
                  Wrap(
                    spacing: 14,
                    runSpacing: 8,
                    children: [
                      Chip(
                        label: Text(
                          'Order: ${order.orderNumber}',
                        ),
                      ),
                      Chip(
                        label: Text(
                          'Total: INR ${order.total.toStringAsFixed(2)}',
                        ),
                      ),
                      Chip(
                        label: Text(
                          'Paid: INR ${order.paidAmount.toStringAsFixed(2)}',
                        ),
                        backgroundColor: Colors.green.shade50,
                      ),
                      Chip(
                        label: Text(
                          'Balance Due: INR ${order.balanceDue.toStringAsFixed(2)}',
                        ),
                        backgroundColor: order.balanceDue > 0
                            ? Colors.red.shade50
                            : Colors.grey.shade100,
                      ),
                      if (order.balanceDue > 0)
                        Chip(
                          label: Text('Due From: ${order.dueDays} Days'),
                          backgroundColor: Colors.orange.shade50,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  
                  // Payment history audit trail
                  if (order.payments.isNotEmpty) ...[
                    const Text(
                      'Payment History (Audit Trail)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('Date')),
                          DataColumn(label: Text('Receipt #')),
                          DataColumn(label: Text('Type')),
                          DataColumn(label: Text('Mode')),
                          DataColumn(label: Text('Amount')),
                          DataColumn(label: Text('Updated By')),
                          DataColumn(label: Text('Time')),
                        ],
                        rows: order.payments
                            .map(
                              (p) => DataRow(
                                cells: [
                                  DataCell(
                                    Text(
                                      p.paidAt.toLocal().toString().substring(0, 10),
                                    ),
                                  ),
                                  DataCell(Text(p.receiptNo)),
                                  DataCell(Text(p.paymentType)),
                                  DataCell(Text(p.paymentMode.toUpperCase())),
                                  DataCell(
                                    Text(
                                      p.amount.toStringAsFixed(2),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  DataCell(Text(p.collectedByName)),
                                  DataCell(
                                    Text(
                                      p.paidAt.toLocal().toString().substring(11, 19),
                                    ),
                                  ),
                                ],
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    const Divider(height: 24),
                  ],
                  
                  // Collect new payment
                  const Text(
                    'Collect New Payment',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    'Balance Due: INR ${order.balanceDue.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(ctx).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      SizedBox(
                        width: 180,
                        child: TextField(
                          controller: amtCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Amount (INR) *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 200,
                        child: DropdownButtonFormField<String>(
                          initialValue: payType,
                          decoration: const InputDecoration(
                            labelText: 'Payment Type',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'partial_installment',
                              child: Text('Partial Installment'),
                            ),
                            DropdownMenuItem(
                              value: 'final_settlement',
                              child: Text('Final Settlement'),
                            ),
                            DropdownMenuItem(
                              value: 'old_gold_exchange',
                              child: Text('Old Gold Exchange'),
                            ),
                          ],
                          onChanged: (v) => setDlg(
                            () => payType = v ?? 'partial_installment',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 150,
                        child: DropdownButtonFormField<String>(
                          initialValue: payMode,
                          decoration: const InputDecoration(
                            labelText: 'Payment Mode',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'upi',
                              child: Text('UPI'),
                            ),
                            DropdownMenuItem(
                              value: 'cash',
                              child: Text('Cash'),
                            ),
                            DropdownMenuItem(
                              value: 'card',
                              child: Text('Card'),
                            ),
                            DropdownMenuItem(
                              value: 'bank',
                              child: Text('Bank / NEFT'),
                            ),
                          ],
                          onChanged: (v) =>
                              setDlg(() => payMode = v ?? 'upi'),
                        ),
                      ),
                      SizedBox(
                        width: 180,
                        child: TextField(
                          controller: refCtrl,
                          decoration: const InputDecoration(
                            labelText: 'UTR / Reference #',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 240,
                        child: TextField(
                          controller: noteCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Notes',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () async {
                      final amt =
                          double.tryParse(amtCtrl.text.trim()) ?? 0;
                      if (amt <= 0) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                            content: Text('Please enter a valid payment amount'),
                          ),
                        );
                        return;
                      }
                      if (amt > order.balanceDue) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text('Amount cannot exceed due balance of INR ${order.balanceDue.toStringAsFixed(2)}'),
                          ),
                        );
                        return;
                      }
                      final ok = await context
                          .read<ErpStore>()
                          .recordCustomerPayment(order.id, {
                            'amount': amt,
                            'paymentType': payType,
                            'paymentMode': payMode,
                            'referenceNo': refCtrl.text.trim(),
                            'notes': noteCtrl.text.trim(),
                          });
                      if (!ctx.mounted) return;
                      if (ok) {
                        // Show success message with details
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Payment Collected Successfully!',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Amount: ₹${amt.toStringAsFixed(2)}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                Text(
                                  'New Balance: ₹${(order.balanceDue - amt).toStringAsFixed(2)}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                            backgroundColor: Colors.green.shade600,
                            duration: const Duration(seconds: 3),
                          ),
                        );
                        
                        // Close dialog
                        Navigator.pop(ctx);
                        
                        // Force refresh of data
                        final erpStore = context.read<ErpStore>();
                        erpStore.fetchCustomerOrders();
                        erpStore.fetchBillingHistory();
                        
                        // Show notification to user
                        _showPaymentNotification(context, amt, order.customerName);
                      } else {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text(UiMessages.saveFailed('Payment')),
                            backgroundColor: Colors.red.shade600,
                          ),
                        );
                      }
                    },
                    child: const Text('Collect Payment'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    final commerce = context.watch<CommerceStore>();
    
    // Combine customer orders and billing invoices with due amounts
    final allDueItems = <Map<String, dynamic>>[];
    
    // Add customer orders with balance due
    for (final order in erp.customerOrders) {
      if (order.balanceDue > 0) {
        allDueItems.add({
          'type': 'customer_order',
          'order': order,
          'orderNumber': order.orderNumber,
          'customerName': order.customerName,
          'total': order.total,
          'paid': order.paidAmount,
          'due': order.balanceDue,
          'dueDays': order.dueDays,
          'billedAt': order.billedAt,
          'placedAt': order.placedAt,
        });
      }
    }
    
    // Add billing invoices with due amounts
    for (final invoice in erp.billingHistory) {
      if (invoice.due > 0) {
        allDueItems.add({
          'type': 'billing_invoice',
          'invoice': invoice,
          'orderNumber': invoice.invoiceNumber,
          'customerName': invoice.customerOrPartyName,
          'total': invoice.total,
          'paid': invoice.paid,
          'due': invoice.due,
          'dueDays': 0, // Calculate based on invoice date
          'billedAt': invoice.createdAt,
          'placedAt': invoice.createdAt,
        });
      }
    }
    
    // Apply filters
    List<Map<String, dynamic>> filteredItems = allDueItems;
    
    if (_filterStatus == 'overdue') {
      filteredItems = filteredItems.where((item) => item['dueDays'] > 30).toList();
    } else if (_filterStatus == 'partial') {
      filteredItems = filteredItems.where((item) => item['paid'] > 0).toList();
    } else if (_filterStatus == 'unpaid') {
      filteredItems = filteredItems.where((item) => item['paid'] == 0).toList();
    }
    
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filteredItems = filteredItems.where((item) {
        return item['orderNumber'].toLowerCase().contains(query) ||
               item['customerName'].toLowerCase().contains(query);
      }).toList();
    }
    
    // Sort by due amount (highest first)
    filteredItems.sort((a, b) => b['due'].compareTo(a['due']));
    
    final canCollectPayments = erp.isSuperAdmin ||
        erp.canAccess(isOwner: true, screen: 'orders', action: 'edit');

    return Scaffold(
      appBar: AppBarWidget(
        title: 'Due Payments Management',
        centerTitle: false,
        actions: [
          if (_isRefreshing)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Theme.of(context).colorScheme.onPrimary,
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.refresh_outlined),
              tooltip: 'Refresh due payments',
              onPressed: _refreshData,
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Filters and search
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Filter Due Payments',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: 'all',
                              label: Text('All Due'),
                            ),
                            ButtonSegment(
                              value: 'overdue',
                              label: Text('Overdue (>30 days)'),
                            ),
                            ButtonSegment(
                              value: 'partial',
                              label: Text('Partially Paid'),
                            ),
                            ButtonSegment(
                              value: 'unpaid',
                              label: Text('Unpaid'),
                            ),
                          ],
                          selected: {_filterStatus},
                          onSelectionChanged: (v) =>
                              setState(() => _filterStatus = v.first),
                        ),
                        SizedBox(
                          width: 300,
                          child: TextField(
                            decoration: const InputDecoration(
                              labelText: 'Search by Order# or Customer',
                              border: OutlineInputBorder(),
                              isDense: true,
                              prefixIcon: Icon(Icons.search),
                            ),
                            onChanged: (v) => setState(() => _searchQuery = v),
                          ),
                        ),
                        Chip(
                          label: Text(
                            'Total Due: INR ${filteredItems.fold<double>(0, (sum, item) => sum + item['due']).toStringAsFixed(2)}',
                          ),
                          backgroundColor: Colors.red.shade50,
                        ),
                        Chip(
                          label: Text('${filteredItems.length} items'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            // Export toolbar
            ExcelImportExportToolbar(
              entityKey: 'due_payments',
              templateFilename: 'due_payments_template.xlsx',
              exportFilename: 'due_payments_report.xlsx',
              sheetName: 'DuePayments',
              headers: const [
                'Order Number',
                'Customer Name',
                'Type',
                'Total Amount',
                'Paid Amount',
                'Due Amount',
                'Days Overdue',
                'Billed',
                'Order Date',
              ],
              exportRowsBuilder: () => filteredItems.map((item) => [
                item['orderNumber'],
                item['customerName'],
                item['type'] == 'customer_order' ? 'Customer Order' : 'Billing Invoice',
                item['total'].toStringAsFixed(2),
                item['paid'].toStringAsFixed(2),
                item['due'].toStringAsFixed(2),
                item['dueDays'].toString(),
                item['billedAt'] != null ? 'Yes' : 'No',
                item['placedAt'].toLocal().toString().substring(0, 10),
              ]).toList(),
            ),
            const SizedBox(height: 16),
            
            // Due payments list
            Expanded(
              child: filteredItems.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.payments_outlined,
                            size: 64,
                            color: Theme.of(context).colorScheme.outline,
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'No due payments found',
                            style: TextStyle(fontSize: 16),
                          ),
                          Text(
                            _filterStatus != 'all'
                                ? 'Try changing the filter'
                                : 'All payments are cleared',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      itemCount: filteredItems.length,
                      itemBuilder: (context, index) {
                        final item = filteredItems[index];
                        final isOverdue = item['dueDays'] > 30;
                        
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item['orderNumber'],
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 16,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          item['customerName'],
                                          style: TextStyle(
                                            color: Theme.of(context).colorScheme.onSurface,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        if (isOverdue)
                                          Chip(
                                            label: const Text('OVERDUE'),
                                            backgroundColor: Colors.red.shade50,
                                            labelStyle: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: Colors.red,
                                            ),
                                          ),
                                        const SizedBox(width: 8),
                                        Chip(
                                          label: Text(
                                            item['type'] == 'customer_order'
                                                ? 'Customer Order'
                                                : 'Billing Invoice',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 8,
                                  children: [
                                    Chip(
                                      label: Text(
                                        'Total: INR ${item['total'].toStringAsFixed(2)}',
                                      ),
                                    ),
                                    Chip(
                                      label: Text(
                                        'Paid: INR ${item['paid'].toStringAsFixed(2)}',
                                      ),
                                      backgroundColor: Colors.green.shade50,
                                    ),
                                    Chip(
                                      label: Text(
                                        'Due: INR ${item['due'].toStringAsFixed(2)}',
                                      ),
                                      backgroundColor: Colors.red.shade50,
                                    ),
                                    if (item['dueDays'] > 0)
                                      Chip(
                                        label: Text('Due From: ${item['dueDays']} Days'),
                                        backgroundColor: Colors.orange.shade50,
                                      ),
                                    if (item['billedAt'] != null)
                                      Chip(
                                        label: const Text('Billed'),
                                        backgroundColor: Colors.blue.shade50,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    if (item['type'] == 'customer_order' && canCollectPayments)
                                      FilledButton.icon(
                                        onPressed: () => _openPaymentLedgerDialog(
                                          context,
                                          item['order'],
                                        ),
                                        icon: const Icon(Icons.payments_outlined, size: 16),
                                        label: const Text('Collect Payment'),
                                      ),
                                    if (item['type'] == 'billing_invoice')
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          // Navigate to billing details
                                          context.go('/owner/billing/history');
                                        },
                                        icon: const Icon(Icons.receipt_outlined, size: 16),
                                        label: const Text('View Invoice'),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}