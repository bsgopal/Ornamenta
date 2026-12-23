import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/models/order.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';
import '../widgets/erp_data_table.dart';
import '../widgets/excel_import_export_toolbar.dart';
import '../widgets/order_media_preview.dart';

/// Customer Order Management: Reservations & Custom Made-to-Order studio with
/// Fixed Rate (locks booking-day rate) vs Custom Rate (purchasing-day rate),
/// Due Payment History, and "Due From X Days" aging metrics.
class OwnerOrdersScreen extends StatefulWidget {
  const OwnerOrdersScreen({super.key});

  @override
  State<OwnerOrdersScreen> createState() => _OwnerOrdersScreenState();
}

class _OwnerOrdersScreenState extends State<OwnerOrdersScreen> {
  String _filterKind = '';

  String _shortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  // Helper method to build empty state for combo boxes
  Widget _buildEmptyState(BuildContext context, String type) {
    final typeNames = {
      'metals': 'Metals',
      'purities': 'Purities',
      'items': 'Items',
      'customers': 'Customers',
    };
    
    final iconMap = {
      'metals': Icons.diamond_outlined,
      'purities': Icons.workspace_premium_outlined,
      'items': Icons.inventory_2_outlined,
      'customers': Icons.people_outline,
    };
    
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            iconMap[type] ?? Icons.error_outline,
            size: 32,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 8),
          Text(
            'No ${typeNames[type] ?? type} available',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Add ${typeNames[type] ?? type} in settings first',
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }

  Color _getPaymentTypeColor(String type) {
    switch (type) {
      case 'final_settlement':
        return Colors.green.shade600;
      case 'partial_installment':
        return Colors.blue.shade600;
      case 'old_gold_exchange':
        return Colors.orange.shade600;
      case 'advance':
        return Colors.purple.shade600;
      default:
        return Colors.grey.shade600;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final erp = context.read<ErpStore>();
      final store = context.read<CommerceStore>();
      
      // Fetch master data (metals, purities, items, etc.)
      store.fetchLiveMasters(force: true);
      
      // Fetch ERP data
      erp.fetchErpCustomers();
      erp.fetchCustomerOrders();
      erp.fetchGoldRates();
      erp.fetchStockRows();
      
      // Fetch orders
      store.fetchLiveOrders(isOwner: true, force: true);
    });
  }

  void _openCreateOrderDialog(BuildContext context) {
    final erp = context.read<ErpStore>();
    final store = context.read<CommerceStore>();

    String? customerId;
    String customerEntryMode = 'saved'; // 'saved' | 'walk_in'
    final walkInNameCtrl = TextEditingController();
    final walkInPhoneCtrl = TextEditingController();
    String walkInType = 'Retail Customer';
    String orderKind = 'reservation';
    String rateMode = 'fixed_rate';
    String? selectedMetal = store.metals.firstOrNull?.name;
    String? selectedPurity = store.purities.firstOrNull?.karat;
    String? selectedItem = store.itemsMaster.firstOrNull?.name;
    final selectedProductIds = <String>{};
    final estTotalCtrl = TextEditingController(text: '0');
    final advCtrl = TextEditingController(text: '0');
    final rateCtrl = TextEditingController(
      text: (selectedMetal != null && selectedPurity != null)
          ? (erp
                    .latestRateFor(selectedMetal, selectedPurity)
                    ?.toStringAsFixed(2) ??
                '0')
          : '0',
    );
    final refCtrl = TextEditingController();
    final specNotesCtrl = TextEditingController();
    String payMode = 'upi';
    DateTime? dueDate;
    DateTime? expectedDeliveryDate;
    DateTime? revisedDeliveryDate;
    bool saving = false;

    final availableStock = erp.stockRows
        .where((s) => s.stockStatus == 'available')
        .toList();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          void recalcSelected() {
            if (selectedProductIds.isEmpty) return;
            final sum = availableStock
                .where((s) => selectedProductIds.contains(s.id))
                .fold<double>(0, (acc, s) => acc + s.price);
            estTotalCtrl.text = sum.toStringAsFixed(2);
          }

          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            title: const Text('Create Customer Order / Stock Reservation'),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // SegmentedButton needs constraints to compute layout properly
                    // Use ConstrainedBox to ensure it has min/max width
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 200,
                        maxWidth: 560,
                      ),
                      child: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'saved',
                            label: Text('Saved Customer / B2B'),
                          ),
                          ButtonSegment(
                            value: 'walk_in',
                            label: Text('Normal / Walk-In Customer'),
                          ),
                        ],
                        selected: {customerEntryMode},
                        onSelectionChanged: (v) =>
                            setDlg(() => customerEntryMode = v.first),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (customerEntryMode == 'saved')
                      SearchableComboBox<String>(
                        label: 'Select Saved Customer (Retail / VIP / B2B) *',
                        selectedValue: customerId,
                        items: erp.erpCustomers
                            .map(
                              (c) => ComboBoxItem(
                                value: c.id,
                                label: c.phone.isEmpty
                                    ? c.name
                                    : '${c.name} (${c.phone})',
                                badge: c.customerType,
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setDlg(() => customerId = v),
                      )
                    else
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: 240,
                            child: TextField(
                              controller: walkInNameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Customer Name *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 210,
                            child: TextField(
                              controller: walkInPhoneCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'Mobile (Optional)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 300,
                            child: DropdownButtonFormField<String>(
                              initialValue: walkInType,
                              decoration: const InputDecoration(
                                labelText: 'Customer Type',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'Retail Customer',
                                  child: Text('Retail Customer'),
                                ),
                                DropdownMenuItem(
                                  value: 'VIP Bridal',
                                  child: Text('VIP Bridal'),
                                ),
                                DropdownMenuItem(
                                  value: 'B2B Retailer',
                                  child: Text('B2B Retailer'),
                                ),
                              ],
                              onChanged: (v) => setDlg(
                                () => walkInType = v ?? 'Retail Customer',
                              ),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 12),
                    // NOT a Wrap: RenderWrap implements all four intrinsics
                    // via getDryLayout (wrap.dart:516/532/540/556), and
                    // AlertDialog measures its content with IntrinsicWidth.
                    // That combination dry-layouts these children before their
                    // Use ConstrainedBox instead of SizedBox for SegmentedButton
                    // to ensure proper constraints during layout computation
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 200,
                            maxWidth: 540,
                          ),
                          child: SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(
                                value: 'reservation',
                                label: Text('Reserve Showroom Stock'),
                              ),
                              ButtonSegment(
                                value: 'custom_order',
                                label: Text('Custom Made-to-Order'),
                              ),
                            ],
                            selected: {orderKind},
                            onSelectionChanged: (v) =>
                                setDlg(() => orderKind = v.first),
                          ),
                        ),
                        const SizedBox(height: 12),
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 200,
                            maxWidth: 560,
                          ),
                          child: SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(
                                value: 'fixed_rate',
                                label: Text('Fixed Rate (Lock Today)'),
                              ),
                              ButtonSegment(
                                value: 'custom_rate',
                                label: Text('Custom Rate (Billing Day)'),
                              ),
                            ],
                            selected: {rateMode},
                            onSelectionChanged: (v) =>
                                setDlg(() => rateMode = v.first),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4FAF9),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFD4AF37)),
                      ),
                      child: Text(
                        rateMode == 'fixed_rate'
                            ? 'FIXED RATE: Locks today\'s Metal+Purity rate right now. That locked booking-day rate applies when billed later.'
                            : 'CUSTOM RATE: No rate locked now. Today\'s live rate on the purchasing/billing date applies at settlement.',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                          width: 200,
                          child: SearchableComboBox<String>(
                            label: 'Metal',
                            selectedValue: selectedMetal,
                            items: store.metals
                                .map(
                                  (m) => ComboBoxItem(
                                    value: m.name,
                                    label: m.name,
                                  ),
                                )
                                .toList(),
                            onChanged: (v) => setDlg(() {
                              selectedMetal = v;
                              final r = (v != null && selectedPurity != null)
                                  ? erp.latestRateFor(v, selectedPurity!)
                                  : null;
                              if (r != null) {
                                rateCtrl.text = r.toStringAsFixed(2);
                              }
                            }),
                          ),
                        ),
                        SizedBox(
                          width: 200,
                          child: SearchableComboBox<String>(
                            label: 'Purity',
                            selectedValue: selectedPurity,
                            items: store.purities
                                .map(
                                  (p) => ComboBoxItem(
                                    value: p.karat,
                                    label: '${p.name} (${p.karat})',
                                  ),
                                )
                                .toList(),
                            onChanged: (v) => setDlg(() {
                              selectedPurity = v;
                              final r = (selectedMetal != null && v != null)
                                  ? erp.latestRateFor(selectedMetal!, v)
                                  : null;
                              if (r != null) {
                                rateCtrl.text = r.toStringAsFixed(2);
                              }
                            }),
                          ),
                        ),
                        if (rateMode == 'fixed_rate')
                          SizedBox(
                            width: 210,
                            child: TextField(
                              controller: rateCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Locked Rate / g (INR) *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (orderKind == 'reservation')
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Select Stock Pieces to Reserve (Hidden from Storefront)',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: Theme.of(ctx).colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            constraints: const BoxConstraints(
                              maxHeight: 300, // Show ~5-6 rows by default
                            ),
                            child: SearchableComboBox<String>(
                              label: '',
                              isMultiSelect: true,
                              selectedValues: selectedProductIds,
                              items: availableStock
                                  .map(
                                    (s) => ComboBoxItem(
                                      value: s.id,
                                      label: '${s.sku} — ${s.name}',
                                      subtitle:
                                          '${s.metal} ${s.purity} · Net ${s.netWeightGrams.toStringAsFixed(3)}g · Gross ${s.grossWeightGrams.toStringAsFixed(3)}g · INR ${s.price.toStringAsFixed(0)}',
                                    ),
                                  )
                                  .toList(),
                              onMultiChanged: (set) => setDlg(() {
                                selectedProductIds
                                  ..clear()
                                  ..addAll(set);
                                recalcSelected();
                              }),
                            ),
                          ),
                        ],
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              SizedBox(
                                width: 240,
                                child: Container(
                                  constraints: const BoxConstraints(
                                    maxHeight: 250, // Show ~5 rows by default
                                  ),
                                  child: store.itemsMaster.isEmpty
                                      ? _buildEmptyState(ctx, 'items')
                                      : SearchableComboBox<String>(
                                          label: 'Custom Item',
                                          selectedValue: selectedItem,
                                          items: store.itemsMaster
                                              .map(
                                                (i) => ComboBoxItem(
                                                  value: i.name,
                                                  label: i.name,
                                                  subtitle: i.description,
                                                ),
                                              )
                                              .toList(),
                                          onChanged: (v) => setDlg(() => selectedItem = v),
                                        ),
                                ),
                              ),
                              SizedBox(
                                width: 390,
                                child: TextField(
                                  controller: specNotesCtrl,
                                  maxLines: 3,
                                  decoration: const InputDecoration(
                                    labelText:
                                        'Custom Spec / Engraving / Delivery Instructions',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                    alignLabelWithHint: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Additional custom order details
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              SizedBox(
                                width: 180,
                                child: TextField(
                                  decoration: const InputDecoration(
                                    labelText: 'Gross Weight (g)',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 180,
                                child: TextField(
                                  decoration: const InputDecoration(
                                    labelText: 'Net Weight (g)',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 180,
                                child: TextField(
                                  decoration: const InputDecoration(
                                    labelText: 'Stone Weight (g)',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 180,
                                child: TextField(
                                  decoration: const InputDecoration(
                                    labelText: 'Making Charges (%)',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                          width: 200,
                          child: TextField(
                            controller: estTotalCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Order Total / Est. (INR)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 200,
                          child: TextField(
                            controller: advCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Booking Advance (INR)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 240,
                          child: DropdownButtonFormField<String>(
                            initialValue: payMode,
                            decoration: const InputDecoration(
                              labelText: 'Advance Mode',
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
                          width: 200,
                          child: TextField(
                            controller: refCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Ref / UTR #',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(
                                const Duration(days: 365),
                              ),
                              initialDate: DateTime.now().add(
                                const Duration(days: 7),
                              ),
                            );
                            if (picked != null) setDlg(() => dueDate = picked);
                          },
                          icon: const Icon(Icons.event_outlined, size: 16),
                          label: Text(
                            dueDate == null
                                ? 'Set Promise Due Date'
                                : dueDate!.toIso8601String().substring(0, 10),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(
                                const Duration(days: 730),
                              ),
                              initialDate:
                                  expectedDeliveryDate ??
                                  DateTime.now().add(const Duration(days: 14)),
                            );
                            if (picked != null) {
                              setDlg(() => expectedDeliveryDate = picked);
                            }
                          },
                          icon: const Icon(
                            Icons.local_shipping_outlined,
                            size: 16,
                          ),
                          label: Text(
                            expectedDeliveryDate == null
                                ? 'Expected delivery (optional)'
                                : 'Expected ${_shortDate(expectedDeliveryDate!)}',
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(
                                const Duration(days: 730),
                              ),
                              initialDate:
                                  revisedDeliveryDate ??
                                  expectedDeliveryDate ??
                                  DateTime.now().add(const Duration(days: 21)),
                            );
                            if (picked != null) {
                              setDlg(() => revisedDeliveryDate = picked);
                            }
                          },
                          icon: const Icon(Icons.update_outlined, size: 16),
                          label: Text(
                            revisedDeliveryDate == null
                                ? 'Revised delivery (optional)'
                                : 'Revised ${_shortDate(revisedDeliveryDate!)}',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (customerEntryMode == 'saved' &&
                            (customerId == null || customerId!.isEmpty)) {
                          return;
                        }
                        if (customerEntryMode == 'walk_in' &&
                            walkInNameCtrl.text.trim().isEmpty) {
                          return;
                        }
                        setDlg(() => saving = true);
                        final created = await erp.createCustomerOrder({
                          if (customerEntryMode == 'saved')
                            'customerId': customerId,
                          if (customerEntryMode == 'walk_in') ...{
                            'walkInName': walkInNameCtrl.text.trim(),
                            'walkInPhone': walkInPhoneCtrl.text.trim(),
                            'customerType': walkInType,
                          },
                          'orderKind': orderKind,
                          'rateMode': rateMode,
                          'lockedRatePerGram': rateMode == 'fixed_rate'
                              ? (double.tryParse(rateCtrl.text.trim()) ?? 0)
                              : 0,
                          'reservedProductIds': selectedProductIds.toList(),
                          'customSpec': {
                            'metal': selectedMetal ?? '',
                            'purity': selectedPurity ?? '',
                            'item': selectedItem ?? '',
                            'notes': specNotesCtrl.text.trim(),
                          },
                          'estimatedTotal':
                              double.tryParse(estTotalCtrl.text.trim()) ?? 0,
                          'advanceAmount':
                              double.tryParse(advCtrl.text.trim()) ?? 0,
                          'paymentMode': payMode,
                          'referenceNo': refCtrl.text.trim(),
                          if (dueDate != null)
                            'dueDate': dueDate!.toUtc().toIso8601String(),
                          if (expectedDeliveryDate != null)
                            'expectedDeliveryDate': expectedDeliveryDate!
                                .toUtc()
                                .toIso8601String(),
                          if (revisedDeliveryDate != null)
                            'revisedDeliveryDate': revisedDeliveryDate!
                                .toUtc()
                                .toIso8601String(),
                          'notes': specNotesCtrl.text.trim(),
                        });
                        if (customerEntryMode == 'walk_in' && created != null) {
                          await erp.fetchErpCustomers();
                        }
                        if (!ctx.mounted) {
                          return;
                        }
                        // Only close when the order really exists — a failed
                        // create must not discard what was entered.
                        if (created != null) {
                          Navigator.pop(ctx);
                        }
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text(
                              created != null
                                  ? UiMessages.created(
                                      '${created.orderNumber} (${created.rateMode == "fixed_rate" ? "Rate Locked" : "Custom Rate"})',
                                    )
                                  : UiMessages.createFailed('Order'),
                            ),
                          ),
                        );
                      },
                child: const Text('Create Order'),
              ),
            ],
          );
        },
      ),
    );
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
            'Payment History & Dues — ${order.orderNumber} (${order.customerName})',
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 14,
                    runSpacing: 8,
                    children: [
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
                  
                  // Payment history audit trail with detailed information
                  if (order.payments.isNotEmpty) ...[
                    const Divider(height: 24),
                    const Text(
                      'Payment History Audit Trail',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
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
                          DataColumn(label: Text('Time')),
                          DataColumn(label: Text('Receipt #')),
                          DataColumn(label: Text('Type')),
                          DataColumn(label: Text('Mode')),
                          DataColumn(label: Text('Amount')),
                          DataColumn(label: Text('Updated By')),
                          DataColumn(label: Text('Status')),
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
                                  DataCell(
                                    Text(
                                      p.paidAt.toLocal().toString().substring(11, 19),
                                    ),
                                  ),
                                  DataCell(Text(p.receiptNo)),
                                  DataCell(
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: _getPaymentTypeColor(p.paymentType),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        p.paymentType.replaceAll('_', ' ').toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Chip(
                                      label: Text(
                                        p.paymentMode.toUpperCase(),
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                      backgroundColor: Colors.grey.shade100,
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      '₹${p.amount.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Tooltip(
                                      message: 'Collected by: ${p.collectedByName}',
                                      child: Text(
                                        p.collectedByName,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Icon(
                                      Icons.check_circle,
                                      color: Colors.green.shade600,
                                      size: 18,
                                    ),
                                  ),
                                ],
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Total Payments: ${order.payments.length} | '
                      'First Payment: ${order.payments.isNotEmpty ? order.payments.last.paidAt.toLocal().toString().substring(0, 10) : "N/A"} | '
                      'Last Payment: ${order.payments.isNotEmpty ? order.payments.first.paidAt.toLocal().toString().substring(0, 10) : "N/A"}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(ctx).colorScheme.onSurface.withOpacity(0.7),
                      ),
                    ),
                    const Divider(height: 24),
                  ],
                  if (order.balanceDue > 0) ...[
                    const Text(
                      'Collect New Payment',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      'Balance Due: INR ${order.balanceDue.toStringAsFixed(2)} - Enter amount to collect',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(ctx).colorScheme.onSurface.withOpacity(0.7),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        SizedBox(
                          width: 150,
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
                          width: 170,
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
                          width: 130,
                          child: DropdownButtonFormField<String>(
                            initialValue: payMode,
                            decoration: const InputDecoration(
                              labelText: 'Mode',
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
                                child: Text('Bank'),
                              ),
                            ],
                            onChanged: (v) =>
                                setDlg(() => payMode = v ?? 'upi'),
                          ),
                        ),
                        SizedBox(
                          width: 140,
                          child: TextField(
                            controller: refCtrl,
                            decoration: const InputDecoration(
                              labelText: 'UTR / Ref #',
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
                            // Only close on success — a failed save keeps the
                            // typed amount/reference/notes intact.
                            if (ok) Navigator.pop(ctx);
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                content: Text(
                                  ok
                                      ? UiMessages.saved('Payment & receipt')
                                      : UiMessages.saveFailed('Payment'),
                                ),
                              ),
                            );
                          },
                          child: const Text('Collect Payment'),
                        ),
                      ],
                    ),
                  ],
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

  void _openDeliveryDialog(BuildContext context, ErpCustomerOrderModel order) {
    final erp = context.read<ErpStore>();
    DateTime? expected = order.expectedDeliveryDate?.toLocal();
    DateTime? revised = order.revisedDeliveryDate?.toLocal();
    final delivered = <String, int>{
      for (final item in order.items) item.id: item.deliveredQuantity,
    };
    var saving = false;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text('Delivery tracking · ${order.orderNumber}'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Dates are optional. A revised date replaces the expected date for overdue alerts.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: dialogContext,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now().add(
                              const Duration(days: 3650),
                            ),
                            initialDate: expected ?? DateTime.now(),
                          );
                          if (picked != null) {
                            setDialogState(() => expected = picked);
                          }
                        },
                        icon: const Icon(Icons.event_outlined, size: 16),
                        label: Text(
                          expected == null
                              ? 'Expected date (optional)'
                              : 'Expected ${_shortDate(expected!)}',
                        ),
                      ),
                      if (expected != null)
                        IconButton(
                          tooltip: 'Clear expected date',
                          onPressed: () =>
                              setDialogState(() => expected = null),
                          icon: const Icon(Icons.clear),
                        ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: dialogContext,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now().add(
                              const Duration(days: 3650),
                            ),
                            initialDate: revised ?? expected ?? DateTime.now(),
                          );
                          if (picked != null) {
                            setDialogState(() => revised = picked);
                          }
                        },
                        icon: const Icon(Icons.update_outlined, size: 16),
                        label: Text(
                          revised == null
                              ? 'Revised date (optional)'
                              : 'Revised ${_shortDate(revised!)}',
                        ),
                      ),
                      if (revised != null)
                        IconButton(
                          tooltip: 'Clear revised date',
                          onPressed: () => setDialogState(() => revised = null),
                          icon: const Icon(Icons.clear),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Delivered quantities · ${order.deliveredQuantity}/${order.totalQuantity} total',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  for (final item in order.items.where(
                    (item) => !item.cancelled,
                  ))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${item.name} · ${item.deliveredQuantity}/${item.quantity} delivered',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          SizedBox(
                            width: 110,
                            child: TextFormField(
                              key: ValueKey('${order.id}-${item.id}'),
                              initialValue:
                                  '${delivered[item.id] ?? item.deliveredQuantity}',
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Qty / ${item.quantity}',
                                isDense: true,
                                border: const OutlineInputBorder(),
                                errorText:
                                    (delivered[item.id] ?? 0) > item.quantity
                                    ? 'Max ${item.quantity}'
                                    : null,
                              ),
                              onChanged: (value) => setDialogState(() {
                                delivered[item.id] = int.tryParse(value) ?? 0;
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed:
                  saving ||
                      delivered.values.any((quantity) => quantity < 0) ||
                      order.items.any(
                        (item) =>
                            !item.cancelled &&
                            (delivered[item.id] ?? 0) > item.quantity,
                      )
                  ? null
                  : () async {
                      setDialogState(() => saving = true);
                      final updated = await erp.updateCustomerOrderDelivery(
                        order: order,
                        expectedDeliveryDate: expected,
                        revisedDeliveryDate: revised,
                        items: [
                          for (final item in order.items.where(
                            (item) => !item.cancelled,
                          ))
                            (
                              itemId: item.id,
                              deliveredQuantity:
                                  delivered[item.id] ?? item.deliveredQuantity,
                            ),
                        ],
                      );
                      if (!dialogContext.mounted) return;
                      if (updated != null) {
                        Navigator.pop(dialogContext);
                      } else {
                        setDialogState(() => saving = false);
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            updated == null
                                ? UiMessages.updateFailedWhy(
                                    'Delivery tracking',
                                    detail: UiMessages.safeDetail(
                                      erp.lastError,
                                    ),
                                  )
                                : UiMessages.updated('Delivery tracking'),
                          ),
                        ),
                      );
                    },
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save delivery'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openEditReservedOrderDialog(
    BuildContext context,
    ErpCustomerOrderModel order,
  ) async {
    final erp = context.read<ErpStore>();
    String rateMode = order.rateMode;
    final rateCtrl = TextEditingController(
      text: order.lockedRatePerGram > 0
          ? order.lockedRatePerGram.toStringAsFixed(2)
          : '',
    );
    final estTotalCtrl = TextEditingController(
      text: order.subtotal.toStringAsFixed(2),
    );
    final notesCtrl = TextEditingController(
      text: (order.customSpec['notes'] ?? '').toString(),
    );
    DateTime? dueDate = order.dueDate;
    DateTime? expectedDate = order.expectedDeliveryDate;
    DateTime? revisedDate = order.revisedDeliveryDate;
    final removeProductIds = <String>{};
    final addProductIds = <String>{};
    bool clearDue = false;
    bool clearExpected = false;
    bool clearRevised = false;
    bool saving = false;

    final availableStock = erp.stockRows
        .where((s) => s.stockStatus == 'available')
        .toList();
    final activeItems = order.items.where((i) => !i.cancelled).toList();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Edit Reserved / Customer Order · ${order.orderNumber}'),
              if (order.erpOrderNumber.isNotEmpty ||
                  order.linkedWorkshopOrderNumbers.isNotEmpty) ...[
                const SizedBox(height: 6),
                OrderLinkBadges(
                  erpOrderNumber: order.erpOrderNumber,
                  kaarigarOrderNumber: order.linkedWorkshopOrderNumbers,
                ),
              ],
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Customer: ${order.customerName} (${order.customerPhone}) · Kind: ${order.orderKind}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 14),
                  // Use ConstrainedBox to provide proper constraints for SegmentedButton
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 200,
                      maxWidth: 520,
                    ),
                    child: SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'fixed_rate', label: Text('Fixed Rate Lock')),
                        ButtonSegment(value: 'custom_rate', label: Text('Custom (Billing Day Rate)')),
                      ],
                      selected: {rateMode},
                      onSelectionChanged: (v) => setDlg(() => rateMode = v.first),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (rateMode == 'fixed_rate') ...[
                        Expanded(
                          child: TextField(
                            controller: rateCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Locked Rate / g (INR)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: TextField(
                          controller: estTotalCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Estimated Subtotal (INR)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.event_outlined, size: 16),
                        label: Text(
                          dueDate == null ? 'Due date' : 'Due ${_shortDate(dueDate!.toLocal())}',
                        ),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now().add(const Duration(days: 730)),
                            initialDate: dueDate ?? DateTime.now().add(const Duration(days: 7)),
                          );
                          if (picked != null) {
                            setDlg(() {
                              dueDate = picked;
                              clearDue = false;
                            });
                          }
                        },
                      ),
                      if (dueDate != null)
                        IconButton(
                          tooltip: 'Clear due date',
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () => setDlg(() {
                            dueDate = null;
                            clearDue = true;
                          }),
                        ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.local_shipping_outlined, size: 16),
                        label: Text(
                          expectedDate == null
                              ? 'Expected delivery'
                              : 'Expected ${_shortDate(expectedDate!.toLocal())}',
                        ),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now().add(const Duration(days: 730)),
                            initialDate: expectedDate ?? DateTime.now().add(const Duration(days: 14)),
                          );
                          if (picked != null) {
                            setDlg(() {
                              expectedDate = picked;
                              clearExpected = false;
                            });
                          }
                        },
                      ),
                      if (expectedDate != null)
                        IconButton(
                          tooltip: 'Clear expected date',
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () => setDlg(() {
                            expectedDate = null;
                            clearExpected = true;
                          }),
                        ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.update_outlined, size: 16),
                        label: Text(
                          revisedDate == null
                              ? 'Revised delivery'
                              : 'Revised ${_shortDate(revisedDate!.toLocal())}',
                        ),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now().add(const Duration(days: 730)),
                            initialDate: revisedDate ?? expectedDate ?? DateTime.now().add(const Duration(days: 21)),
                          );
                          if (picked != null) {
                            setDlg(() {
                              revisedDate = picked;
                              clearRevised = false;
                            });
                          }
                        },
                      ),
                      if (revisedDate != null)
                        IconButton(
                          tooltip: 'Clear revised date',
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () => setDlg(() {
                            revisedDate = null;
                            clearRevised = true;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (activeItems.isNotEmpty) ...[
                    const Text(
                      'Reserved SKU Items (toggle to remove & restock):',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    for (final item in activeItems)
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('${item.sku} — ${item.name}'),
                        subtitle: Text('Net ${item.netWeightGrams.toStringAsFixed(3)}g · INR ${item.lineNet.toStringAsFixed(2)}'),
                        value: !removeProductIds.contains(item.productId),
                        onChanged: (keep) => setDlg(() {
                          if (keep == false) {
                            removeProductIds.add(item.productId);
                          } else {
                            removeProductIds.remove(item.productId);
                          }
                        }),
                      ),
                    const SizedBox(height: 10),
                  ],
                  SearchableComboBox<String>(
                    label: 'Add Available Stock SKU to Order (Optional)',
                    hint: availableStock.isEmpty
                        ? 'No available SKUs'
                        : 'Pick available SKU to reserve for this order',
                    selectedValue: null,
                    items: availableStock
                        .where((s) => !addProductIds.contains(s.id))
                        .map((s) => ComboBoxItem(
                              value: s.id,
                              label: '${s.sku} — ${s.name}',
                              subtitle: '${s.metal} ${s.purity} · INR ${s.price.toStringAsFixed(2)}',
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDlg(() => addProductIds.add(v));
                    },
                  ),
                  if (addProductIds.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: addProductIds.map((pid) {
                        final row = availableStock.where((s) => s.id == pid).firstOrNull;
                        return InputChip(
                          label: Text(row == null ? pid : '${row.sku} — ${row.name}'),
                          onDeleted: () => setDlg(() => addProductIds.remove(pid)),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Order / Reservation Notes',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDlg(() => saving = true);
                      final ok = await erp.updateCustomerOrder(
                        orderId: order.id,
                        rateMode: rateMode,
                        lockedRatePerGram: rateMode == 'fixed_rate'
                            ? (double.tryParse(rateCtrl.text.trim()) ?? 0)
                            : 0,
                        estimatedTotal: double.tryParse(estTotalCtrl.text.trim()),
                        dueDate: dueDate,
                        expectedDeliveryDate: expectedDate,
                        revisedDeliveryDate: revisedDate,
                        clearDueDate: clearDue,
                        clearExpectedDeliveryDate: clearExpected,
                        clearRevisedDeliveryDate: clearRevised,
                        notes: notesCtrl.text.trim(),
                        addProductIds: addProductIds.toList(),
                        removeProductIds: removeProductIds.toList(),
                      );
                      if (!ctx.mounted) return;
                      if (ok) Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? UiMessages.updated('Reserved order ${order.orderNumber}')
                                : (erp.lastError ?? UiMessages.updateFailed('Reserved order')),
                          ),
                        ),
                      );
                    },
              child: Text(saving ? 'Saving…' : 'Save Changes'),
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
    final canCreateOrder =
        erp.isSuperAdmin ||
        erp.canAccess(isOwner: true, screen: 'orders', action: 'create');
    final canEditOrder =
        erp.isSuperAdmin ||
        erp.canAccess(isOwner: true, screen: 'orders', action: 'edit');
    final canAccessBilling =
        erp.isSuperAdmin ||
        erp.canAccess(isOwner: true, screen: 'billing', action: 'view');
    final canCreateWorkshop =
        erp.isSuperAdmin ||
        erp.canAccess(isOwner: true, screen: 'workshop', action: 'create');
    final onlineOrders =
        commerce.allOrders.where((order) => order.backendId != null).toList()
          ..sort((a, b) => b.placedAt.compareTo(a.placedAt));
    final orders = erp.customerOrders.where((o) {
      if (_filterKind.isNotEmpty && o.orderKind != _filterKind) return false;
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBarWidget(
        title: 'Customer Orders',
        centerTitle: false,
        actions: [
          if (canCreateOrder)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                onPressed: () => _openCreateOrderDialog(context),
                icon: const Icon(Icons.add_shopping_cart_outlined, size: 16),
                label: const Text('+ New'),
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Online Store Orders',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Card(
              clipBehavior: Clip.antiAlias,
              child: onlineOrders.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('No online store orders yet.'),
                    )
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('Order #')),
                          DataColumn(label: Text('Customer')),
                          DataColumn(label: Text('Items')),
                          DataColumn(label: Text('Total')),
                          DataColumn(label: Text('Payment')),
                          DataColumn(label: Text('Status')),
                          DataColumn(label: Text('Placed')),
                          DataColumn(label: Text('Actions')),
                        ],
                        rows: onlineOrders.map((Order order) {
                          final itemSummary = order.items
                              .map((item) => '${item.name} × ${item.quantity}')
                              .join(', ');
                          return DataRow(
                            cells: [
                              DataCell(SelectableText(order.id)),
                              DataCell(Text(order.customerName)),
                              DataCell(
                                SizedBox(
                                  width: 240,
                                  child: Text(
                                    itemSummary,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              DataCell(Text(order.total.toString())),
                              DataCell(
                                Text(
                                  order.paymentStatus.isEmpty
                                      ? order.paymentMethod
                                      : '${order.paymentMethod} · ${order.paymentStatus}',
                                ),
                              ),
                              DataCell(Chip(label: Text(order.status.label))),
                              DataCell(
                                Text(
                                  order.placedAt.toLocal().toString().substring(
                                    0,
                                    16,
                                  ),
                                ),
                              ),
                              DataCell(
                                TextButton.icon(
                                  onPressed: () => context.push(
                                    '/owner/orders/${Uri.encodeComponent(order.id)}',
                                  ),
                                  icon: const Icon(Icons.manage_search),
                                  label: const Text('Manage'),
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _filterKind.isEmpty,
                  onSelected: (_) => setState(() => _filterKind = ''),
                ),
                ChoiceChip(
                  label: const Text('Reservations'),
                  selected: _filterKind == 'reservation',
                  onSelected: (_) =>
                      setState(() => _filterKind = 'reservation'),
                ),
                ChoiceChip(
                  label: const Text('Custom Orders'),
                  selected: _filterKind == 'custom_order',
                  onSelected: (_) =>
                      setState(() => _filterKind = 'custom_order'),
                ),
                ExcelImportExportToolbar(
                  entityKey: 'customer_orders',
                  templateFilename: 'orders_export_template.xlsx',
                  exportFilename: 'customer_orders_dues.xlsx',
                  sheetName: 'CustomerOrders',
                  headers: const [
                    'OrderNumber',
                    'ErpOrderNumber',
                    'KaarigarOrderNumber',
                    'Customer',
                    'Phone',
                    'Kind',
                    'RateMode',
                    'LockedRate',
                    'Total',
                    'Paid',
                    'Due',
                    'DueFromDays',
                    'WorkshopReady',
                    'InvoiceNo',
                  ],
                  exportRowsBuilder: () => orders
                      .map(
                        (o) => [
                          o.orderNumber,
                          o.erpOrderNumber,
                          o.linkedWorkshopOrderNumbers,
                          o.customerName,
                          o.customerPhone,
                          o.orderKind,
                          o.rateMode,
                          o.lockedRatePerGram,
                          o.total,
                          o.paidAmount,
                          o.balanceDue,
                          o.dueDays,
                          o.allItemsReceived ? 'Yes' : 'Pending',
                          o.invoiceNumber,
                        ],
                      )
                      .toList(),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ErpDataTable(
              emptyMessage:
                  'No reservations or customer orders yet. Click "+ New" to begin.',
              columns: const [
                DataColumn(label: Text('Order #')),
                DataColumn(label: Text('Customer')),
                DataColumn(label: Text('Kind')),
                DataColumn(label: Text('Rate Lock')),
                DataColumn(label: Text('Total (INR)')),
                DataColumn(label: Text('Paid (INR)')),
                DataColumn(label: Text('Balance Due')),
                DataColumn(label: Text('Due From (Days)')),
                DataColumn(label: Text('Workshop / Ready')),
                DataColumn(label: Text('Delivery tracking')),
                DataColumn(label: Text('Actions')),
              ],
              rows: orders
                  .map(
                    (o) => DataRow(
                      cells: [
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SelectableText(
                                o.orderNumber,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              if (o.erpOrderNumber.isNotEmpty ||
                                  o.linkedWorkshopOrderNumbers.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                OrderLinkBadges(
                                  erpOrderNumber: o.erpOrderNumber,
                                  kaarigarOrderNumber:
                                      o.linkedWorkshopOrderNumbers,
                                ),
                              ],
                            ],
                          ),
                        ),
                        DataCell(
                          Text(
                            '${o.customerName}\n${o.customerPhone}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        DataCell(
                          Chip(
                            label: Text(
                              o.orderKind == 'custom_order'
                                  ? 'Custom'
                                  : 'Reservation',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            o.rateMode == 'fixed_rate'
                                ? 'Fixed @ ${o.lockedRatePerGram.toStringAsFixed(0)}/g'
                                : 'Custom (Bill Day)',
                          ),
                        ),
                        DataCell(Text(o.total.toStringAsFixed(2))),
                        DataCell(
                          Text(
                            o.paidAmount.toStringAsFixed(2),
                            style: TextStyle(
                              color: Colors.green.shade800,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            o.balanceDue.toStringAsFixed(2),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: o.balanceDue > 0
                                  ? Colors.red.shade700
                                  : Colors.black87,
                            ),
                          ),
                        ),
                        DataCell(
                          Text(
                            o.balanceDue > 0
                                ? '${o.dueDays} day(s)'
                                : 'Cleared',
                          ),
                        ),
                        DataCell(
                          Chip(
                            label: Text(
                              o.billedAt != null
                                  ? 'Billed'
                                  : (o.allItemsReceived
                                        ? 'Ready'
                                        : 'In Workshop'),
                              style: const TextStyle(fontSize: 11),
                            ),
                            backgroundColor: o.allItemsReceived
                                ? Colors.green.shade50
                                : Colors.orange.shade50,
                          ),
                        ),
                        DataCell(
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                o.deliveryStatus.replaceAll('_', ' '),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${o.deliveredQuantity}/${o.totalQuantity} items'
                                '${o.effectiveDeliveryDate == null ? '' : ' · ${_shortDate(o.effectiveDeliveryDate!.toLocal())}'}',
                                style: const TextStyle(fontSize: 11),
                              ),
                              if (o.id.trim().isEmpty)
                                const Text(
                                  'Order ID unavailable; refresh to retry',
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontSize: 10,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (canEditOrder && o.billedAt == null)
                                IconButton(
                                  tooltip: 'Edit reserved order details & SKUs',
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  onPressed: () =>
                                      _openEditReservedOrderDialog(context, o),
                                ),
                              if (canEditOrder)
                                IconButton(
                                  tooltip: o.id.trim().isEmpty
                                      ? 'Order ID unavailable; refresh the list'
                                      : 'Update delivery quantities and dates',
                                  icon: const Icon(
                                    Icons.local_shipping_outlined,
                                    size: 18,
                                  ),
                                  onPressed: o.id.trim().isEmpty
                                      ? null
                                      : () => _openDeliveryDialog(context, o),
                                ),
                              if (canEditOrder)
                                IconButton(
                                  tooltip: 'Payment History & Collect Due',
                                  icon: const Icon(
                                    Icons.payments_outlined,
                                    size: 18,
                                  ),
                                  onPressed: () =>
                                      _openPaymentLedgerDialog(context, o),
                                ),
                              if (canCreateWorkshop &&
                                  o.orderKind == 'custom_order' &&
                                  o.linkedWorkshopOrderNumbers.isEmpty &&
                                  o.billedAt == null)
                                IconButton(
                                  tooltip: 'Direct Convert to Shop Order',
                                  icon: const Icon(
                                    Icons.factory_outlined,
                                    size: 18,
                                    color: Color(0xFF0D5C58),
                                  ),
                                  onPressed: () =>
                                      openDirectShopOrderFromCustomerOrderDialog(
                                        context,
                                        o,
                                      ),
                                ),
                              if (canAccessBilling && o.allItemsReceived && o.billedAt == null)
                                IconButton(
                                  tooltip: 'Open in Billing',
                                  icon: const Icon(
                                    Icons.point_of_sale_outlined,
                                    size: 18,
                                    color: Color(0xFF141A1A),
                                  ),
                                  onPressed: () => context.go('/owner/billing'),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}
