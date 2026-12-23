import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/services/excel_pdf_service.dart';
import '../../../core/store/erp_store.dart';
import '../widgets/erp_data_table.dart';
import '../widgets/order_media_preview.dart';

class _SplitPaymentRow {
  _SplitPaymentRow({this.mode = 'upi', this.amount = 0, this.referenceNo = ''});
  String mode;
  double amount;
  String referenceNo;
}

class _BillLine {
  _BillLine({
    required this.productId,
    required this.sku,
    required this.name,
    required this.metal,
    required this.purity,
    required this.netWeightGrams,
    required this.basePrice,
    required this.ratePerGram,
    this.initialRatePerGram,
    this.discount = 0,
  });

  final String productId;
  final String sku;
  final String name;
  final String metal;
  final String purity;
  final double netWeightGrams;
  final double basePrice;
  double? ratePerGram;
  final double? initialRatePerGram;
  double discount;

  double get lineTotal {
    final gross =
        (ratePerGram != null &&
            ratePerGram != initialRatePerGram &&
            netWeightGrams > 0)
        ? (ratePerGram! * netWeightGrams)
        : basePrice;
    return (gross - discount).clamp(0, double.infinity);
  }
}

/// Main ERP Billing / POS Screen:
/// 1) Customer Order Billing (only orders with ALL workshop items received) +
///    Immediate Restock when removing a reserved line item
/// 2) Single Stock SKU Search Billing
/// + Split Payments (UPI / Cash / Card / Bank / On Credit) & Old Gold Exchange
class OwnerBillingScreen extends StatefulWidget {
  const OwnerBillingScreen({super.key});

  @override
  State<OwnerBillingScreen> createState() => _OwnerBillingScreenState();
}

class _OwnerBillingScreenState extends State<OwnerBillingScreen> {
  String _mode = 'customer_order'; // customer_order | single_stock
  String? _selectedOrderId;
  String? _selectedCustomerId;
  final _walkinNameCtrl = TextEditingController();
  final _walkinPhoneCtrl = TextEditingController();
  final _walkinGstinCtrl = TextEditingController();

  final _oldGoldCtrl = TextEditingController(text: '0');
  final _oldGoldNotesCtrl = TextEditingController();
  final _discountCtrl = TextEditingController(text: '0');
  final _taxPctCtrl = TextEditingController(text: '3.0');
  final _notesCtrl = TextEditingController();

  final List<_BillLine> _lines = [];
  final List<_SplitPaymentRow> _splits = [_SplitPaymentRow(mode: 'upi', amount: 0)];
  String? _addSkuProductId;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final erp = context.read<ErpStore>();
      erp.fetchEligibleBillingOrders();
      erp.fetchErpCustomers();
      erp.fetchStockRows();
      erp.fetchGoldRates();
    });
  }

  @override
  void dispose() {
    for (final c in [_walkinNameCtrl, _walkinPhoneCtrl, _walkinGstinCtrl, _oldGoldCtrl, _oldGoldNotesCtrl, _discountCtrl, _taxPctCtrl, _notesCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  void _selectCustomerOrder(String? orderId, ErpStore erp) {
    setState(() {
      _selectedOrderId = orderId;
      _lines.clear();
      if (orderId == null) return;
      final ord = erp.eligibleBillingOrders.where((o) => o.id == orderId).firstOrNull;
      if (ord == null) return;
      _selectedCustomerId = ord.customerId;
      _walkinNameCtrl.text = ord.customerName;
      _walkinPhoneCtrl.text = ord.customerPhone;
      for (final item in ord.items.where((i) => !i.cancelled)) {
        final rate = ord.rateMode == 'fixed_rate' && ord.lockedRatePerGram > 0
            ? ord.lockedRatePerGram
            : erp.latestRateFor(item.metal, item.purity);
        _lines.add(_BillLine(
          productId: item.productId,
          sku: item.sku,
          name: item.name,
          metal: item.metal,
          purity: item.purity,
          netWeightGrams: item.netWeightGrams,
          basePrice: item.unitPrice,
          ratePerGram: rate,
          initialRatePerGram: rate,
        ));
      }
    });
  }

  void _addSingleSku(String productId, ErpStore erp) {
    final row = erp.stockRows.where((s) => s.id == productId).firstOrNull;
    if (row == null || _lines.any((l) => l.productId == row.id)) return;
    final liveRate = erp.latestRateFor(row.metal, row.purity);
    setState(() {
      _addSkuProductId = null;
      _lines.add(_BillLine(
        productId: row.id,
        sku: row.sku,
        name: row.name,
        metal: row.metal,
        purity: row.purity,
        netWeightGrams: row.netWeightGrams,
        basePrice: row.price,
        ratePerGram: liveRate,
        initialRatePerGram: liveRate,
      ));
    });
  }

  Future<void> _editBillLine(_BillLine line) async {
    final rateCtrl = TextEditingController(
      text: line.ratePerGram?.toStringAsFixed(2) ?? '',
    );
    final discCtrl = TextEditingController(
      text: line.discount.toStringAsFixed(2),
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit Billing Line · ${line.sku}'),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${line.name} · Net ${line.netWeightGrams.toStringAsFixed(3)}g'),
              const SizedBox(height: 12),
              TextField(
                controller: rateCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Override Rate / g (INR)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: discCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Line Discount (INR)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      setState(() {
        final r = double.tryParse(rateCtrl.text.trim());
        if (r != null && r > 0) line.ratePerGram = r;
        line.discount = double.tryParse(discCtrl.text.trim()) ?? line.discount;
      });
    }
  }

  Future<void> _removeLine(_BillLine line, ErpStore erp) async {
    if (_mode == 'customer_order' && _selectedOrderId != null) {
      final ok = await erp.detachReservedItem(_selectedOrderId!, line.productId, reason: 'Removed during billing');
      if (!mounted) return;
      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${line.sku} removed from order & returned to public stock immediately.')),
        );
      }
    }
    setState(() => _lines.removeWhere((l) => l.productId == line.productId));
  }

  Future<void> _completeBilling(ErpStore erp) async {
    if (_lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add at least one SKU line item.')));
      return;
    }
    setState(() => _submitting = true);
    try {
      final invoice = await erp.completeBilling({
        'billingMode': _mode,
        if (_mode == 'customer_order' && _selectedOrderId != null) 'customerOrderId': _selectedOrderId,
        if (_selectedCustomerId != null) 'customerId': _selectedCustomerId,
        'customerName': _walkinNameCtrl.text.trim(),
        'customerPhone': _walkinPhoneCtrl.text.trim(),
        'customerGstin': _walkinGstinCtrl.text.trim().toUpperCase(),
        'items': _lines.map((l) => {
          'productId': l.productId,
          if (l.ratePerGram != null && l.ratePerGram! > 0) 'overrideRatePerGram': l.ratePerGram,
          'discountAmount': l.discount,
        }).toList(),
        'splitPayments': _splits
            .where((s) => s.amount > 0)
            .map((s) => {'mode': s.mode, 'amount': s.amount, 'referenceNo': s.referenceNo})
            .toList(),
        'oldGoldDeduction': double.tryParse(_oldGoldCtrl.text.trim()) ?? 0,
        'oldGoldNotes': _oldGoldNotesCtrl.text.trim(),
        'discountAmount': double.tryParse(_discountCtrl.text.trim()) ?? 0,
        'taxPercent': double.tryParse(_taxPctCtrl.text.trim()) ?? 3.0,
        'notes': _notesCtrl.text.trim(),
      });
      if (!mounted) return;
      if (invoice != null) {
        setState(() {
          _lines.clear();
          _selectedOrderId = null;
          _splits
            ..clear()
            ..add(_SplitPaymentRow(mode: 'upi', amount: 0));
          _oldGoldCtrl.text = '0';
          _discountCtrl.text = '0';
        });
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Billing Complete — ${invoice.invoiceNumber}'),
            content: Text(
              'Party: ${invoice.customerOrPartyName}\n'
              'Grand Total: INR ${invoice.total.toStringAsFixed(2)}\n'
              'Paid: INR ${invoice.paid.toStringAsFixed(2)}\n'
              'Balance Due: INR ${invoice.due.toStringAsFixed(2)}',
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
              FilledButton.icon(
                onPressed: () async {
                  final tpl = erp.invoiceTemplates.where((t) => t.docType == 'billing').firstOrNull;
                  await ExcelPdfService.exportDocumentPdf(
                    invoice: invoice,
                    company: erp.companySettings,
                    template: tpl,
                  );
                },
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                label: const Text('Print / Download Invoice PDF'),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Couldn't save the billing entry — your entries are still here. "
              'Check the order items and permissions, then press Save to retry.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    final selectedOrder = _selectedOrderId == null
        ? null
        : erp.eligibleBillingOrders.where((o) => o.id == _selectedOrderId).firstOrNull;

    final subtotal = _lines.fold<double>(0, (acc, l) => acc + l.lineTotal);
    final billDisc = double.tryParse(_discountCtrl.text.trim()) ?? 0;
    final taxable = (subtotal - billDisc).clamp(0, double.infinity);
    final taxPct = double.tryParse(_taxPctCtrl.text.trim()) ?? 3.0;
    final taxAmt = taxable * (taxPct / 100.0);
    final grandTotal = taxable + taxAmt;
    final advancePaid = selectedOrder?.paidAmount ?? 0;
    final oldGold = double.tryParse(_oldGoldCtrl.text.trim()) ?? 0;
    final splitPaid = _splits.where((s) => s.mode != 'credit').fold<double>(0, (a, s) => a + s.amount);
    final balanceDue = (grandTotal - advancePaid - oldGold - splitPaid).clamp(0, double.infinity);

    final availableSkus = erp.stockRows
        .where((s) => s.stockStatus == 'available' && !_lines.any((l) => l.productId == s.id))
        .toList();
    final canEditBilling =
        erp.isSuperAdmin ||
        erp.canAccess(isOwner: true, screen: 'billing', action: 'edit');
    final canCreateBilling =
        erp.isSuperAdmin ||
        erp.canAccess(isOwner: true, screen: 'billing', action: 'create');

    return Scaffold(
      appBar: AppBarWidget(title: 'Main ERP Billing & Split Settlement POS', centerTitle: false),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left Billing Workspace
            Expanded(
              flex: 3,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(value: 'customer_order', label: Text('Customer Order Billing (Ready Orders)')),
                                ButtonSegment(value: 'single_stock', label: Text('Single Stock SKU Billing')),
                              ],
                              selected: {_mode},
                              onSelectionChanged: (v) => setState(() {
                                _mode = v.first;
                                _lines.clear();
                                _selectedOrderId = null;
                              }),
                            ),
                            const SizedBox(height: 14),
                            if (_mode == 'customer_order') ...[
                              SearchableComboBox<String>(
                                label: 'Select Ready Customer Order (All Workshop Items Received) *',
                                selectedValue: _selectedOrderId,
                                items: erp.eligibleBillingOrders
                                    .map((o) => ComboBoxItem(
                                          value: o.id,
                                          label: '${o.orderNumber} — ${o.customerName}',
                                          subtitle: '${o.rateMode == "fixed_rate" ? "Fixed Rate" : "Custom Rate"} · Adv Paid INR ${o.paidAmount.toStringAsFixed(0)}',
                                        ))
                                    .toList(),
                                onChanged: (v) => _selectCustomerOrder(v, erp),
                              ),
                              if (selectedOrder != null) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                      Chip(label: Text('Customer: ${selectedOrder.customerName}')),
                                      if (selectedOrder.erpOrderNumber.isNotEmpty ||
                                          selectedOrder.linkedWorkshopOrderNumbers.isNotEmpty)
                                        OrderLinkBadges(
                                          erpOrderNumber: selectedOrder.erpOrderNumber,
                                          customerOrderNumber: selectedOrder.orderNumber,
                                          kaarigarOrderNumber: selectedOrder.linkedWorkshopOrderNumbers,
                                        ),
                                    Chip(
                                      label: Text(
                                        selectedOrder.rateMode == 'fixed_rate'
                                            ? 'Booking Rate Locked @ INR ${selectedOrder.lockedRatePerGram.toStringAsFixed(0)}/g'
                                            : 'Custom Rate: Applying Today\'s Bullion Rate',
                                      ),
                                    ),
                                    Chip(label: Text('Advance Paid: INR ${selectedOrder.paidAmount.toStringAsFixed(2)}')),
                                  ],
                                ),
                              ],
                            ] else ...[
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: [
                                  SizedBox(
                                    width: 280,
                                    child: SearchableComboBox<String>(
                                      label: 'Existing Customer (Optional)',
                                      selectedValue: _selectedCustomerId,
                                      items: erp.erpCustomers
                                          .map((c) => ComboBoxItem(value: c.id, label: '${c.name} (${c.phone})'))
                                          .toList(),
                                      onChanged: (v) {
                                        final c = erp.erpCustomers.where((e) => e.id == v).firstOrNull;
                                        setState(() {
                                          _selectedCustomerId = v;
                                          if (c != null) {
                                            _walkinNameCtrl.text = c.name;
                                            _walkinPhoneCtrl.text = c.phone;
                                            _walkinGstinCtrl.text = c.gstin;
                                          }
                                        });
                                      },
                                    ),
                                  ),
                                  SizedBox(width: 220, child: TextField(controller: _walkinNameCtrl, decoration: const InputDecoration(labelText: 'Customer Name', border: OutlineInputBorder(), isDense: true))),
                                  SizedBox(width: 180, child: TextField(controller: _walkinPhoneCtrl, enabled: canEditBilling, decoration: const InputDecoration(labelText: 'Mobile', border: OutlineInputBorder(), isDense: true))),
                                  SizedBox(width: 180, child: TextField(controller: _walkinGstinCtrl, enabled: canEditBilling, decoration: const InputDecoration(labelText: 'GSTIN (Optional)', border: OutlineInputBorder(), isDense: true))),
                                ],
                              ),
                            ],
                            if (canEditBilling && (_mode == 'single_stock' || selectedOrder != null)) ...[
                              const SizedBox(height: 12),
                              SearchableComboBox<String>(
                                label: '+ Search Available SKU to Add to Bill',
                                selectedValue: _addSkuProductId,
                                items: availableSkus
                                    .map((s) => ComboBoxItem(
                                          value: s.id,
                                          label: '${s.sku} — ${s.name}',
                                          subtitle: '${s.metal} ${s.purity} · Net ${s.netWeightGrams.toStringAsFixed(3)}g · INR ${s.price.toStringAsFixed(2)}',
                                        ))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) _addSingleSku(v, erp);
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ErpDataTable(
                      emptyMessage: 'No items in current bill. Select a Customer Order or search by SKU ID above.',
                      columns: const [
                        DataColumn(label: Text('SKU')),
                        DataColumn(label: Text('Item')),
                        DataColumn(label: Text('Metal · Purity')),
                        DataColumn(label: Text('Net Wt (g)')),
                        DataColumn(label: Text('Rate / g')),
                        DataColumn(label: Text('Amount (INR)')),
                        DataColumn(label: Text('Actions')),
                      ],
                      rows: _lines.map((l) => DataRow(cells: [
                        DataCell(Text(l.sku, style: const TextStyle(fontWeight: FontWeight.w700))),
                        DataCell(Text(l.name)),
                        DataCell(Text('${l.metal} · ${l.purity}')),
                        DataCell(Text(l.netWeightGrams.toStringAsFixed(3))),
                        DataCell(Text(l.ratePerGram?.toStringAsFixed(2) ?? 'Catalog')),
                        DataCell(Text(l.lineTotal.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.w600))),
                        DataCell(
                          canEditBilling
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Edit rate / discount',
                                      icon: const Icon(Icons.edit_outlined, size: 17),
                                      onPressed: () => _editBillLine(l),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _removeLine(l, erp),
                                      icon: const Icon(Icons.undo, size: 16, color: Colors.red),
                                      label: Text(
                                        _mode == 'customer_order' ? 'Remove (Restock)' : 'Remove',
                                        style: const TextStyle(color: Colors.red, fontSize: 12),
                                      ),
                                    ),
                                  ],
                                )
                              : const Text('Read-only (No Edit RBAC)', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        ),
                      ])).toList(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 20),
            // Right Settlement & Split Payment Panel
            SizedBox(
              width: 390,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Tax & Split Payment Settlement', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        const Divider(height: 20),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          const Expanded(child: Text('Subtotal', overflow: TextOverflow.ellipsis)),
                          Text('INR ${subtotal.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                        ]),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: TextField(controller: _discountCtrl, enabled: canEditBilling, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Discount (INR)', border: OutlineInputBorder(), isDense: true))),
                            const SizedBox(width: 8),
                            Expanded(child: TextField(controller: _taxPctCtrl, enabled: canEditBilling, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'GST %', border: OutlineInputBorder(), isDense: true))),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          const Expanded(child: Text('GST Tax', overflow: TextOverflow.ellipsis)),
                          Text('INR ${taxAmt.toStringAsFixed(2)}'),
                        ]),
                        const SizedBox(height: 6),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          const Expanded(child: Text('Grand Total', overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                          Text('INR ${grandTotal.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Color(0xFF141A1A))),
                        ]),
                        if (advancePaid > 0) ...[
                          const SizedBox(height: 6),
                          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            const Expanded(child: Text('Advance Paid', overflow: TextOverflow.ellipsis)),
                            Text('- INR ${advancePaid.toStringAsFixed(2)}', style: TextStyle(color: Colors.green.shade800)),
                          ]),
                        ],
                        const SizedBox(height: 12),
                        TextField(
                          controller: _oldGoldCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'Old Gold Exchange Value (INR)', border: OutlineInputBorder(), isDense: true),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _oldGoldNotesCtrl,
                          decoration: const InputDecoration(labelText: 'Old Gold Wt / Purity Notes', border: OutlineInputBorder(), isDense: true),
                        ),
                        const Divider(height: 22),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text('Split Payments', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                            TextButton(
                              onPressed: () => setState(() => _splits.add(_SplitPaymentRow())),
                              child: const Text('+ Split Row'),
                            ),
                          ],
                        ),
                        for (int i = 0; i < _splits.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 115,
                                  child: DropdownButtonFormField<String>(
                                    isExpanded: true,
                                    value: _splits[i].mode,
                                    decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                                    items: const [
                                      DropdownMenuItem(value: 'upi', child: Text('UPI')),
                                      DropdownMenuItem(value: 'cash', child: Text('Cash')),
                                      DropdownMenuItem(value: 'card', child: Text('Card')),
                                      DropdownMenuItem(value: 'bank', child: Text('Bank')),
                                    ],
                                    onChanged: (v) => setState(() => _splits[i].mode = v ?? 'upi'),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: TextFormField(
                                    initialValue: _splits[i].amount == 0 ? '' : _splits[i].amount.toString(),
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    onChanged: (v) => setState(() => _splits[i].amount = double.tryParse(v) ?? 0),
                                    decoration: const InputDecoration(hintText: 'Amount', border: OutlineInputBorder(), isDense: true),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 16),
                                  onPressed: _splits.length == 1 ? null : () => setState(() => _splits.removeAt(i)),
                                ),
                              ],
                            ),
                          ),
                        const Divider(height: 18),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          const Expanded(child: Text('Balance Due', overflow: TextOverflow.ellipsis)),
                          Text(
                            'INR ${balanceDue.toStringAsFixed(2)}',
                            style: TextStyle(fontWeight: FontWeight.w700, color: balanceDue > 0 ? Colors.red.shade700 : Colors.green.shade800),
                          ),
                        ]),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: FilledButton.icon(
                            onPressed: (_submitting || !canCreateBilling) ? null : () => _completeBilling(erp),
                            icon: const Icon(Icons.receipt_long_outlined, size: 18),
                            label: Text(canCreateBilling ? 'Complete Billing & Print Invoice' : 'Billing Permission Required'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
