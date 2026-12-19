import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';
import '../widgets/erp_data_table.dart';
import '../widgets/excel_import_export_toolbar.dart';

/// Sales Returns & Credit Notes Screen under Billing Management:
/// Restocks returned jewellery cleanly back to Public Inventory (clearing customer links)
/// OR marks for Workshop Melt / Redesign.
class OwnerSalesReturnsScreen extends StatefulWidget {
  const OwnerSalesReturnsScreen({super.key});

  @override
  State<OwnerSalesReturnsScreen> createState() => _OwnerSalesReturnsScreenState();
}

class _OwnerSalesReturnsScreenState extends State<OwnerSalesReturnsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final erp = context.read<ErpStore>();
      erp.fetchSalesReturns();
      erp.fetchStockRows();
      erp.fetchBillingHistory();
    });
  }

  void _openReturnDialog(BuildContext context, ErpStore erp) {
    final soldStock = erp.stockRows.where((s) => s.stockStatus == 'sold').toList();
    String? productId;
    final invCtrl = TextEditingController();
    final skuCtrl = TextEditingController();
    final itemCtrl = TextEditingController();
    final custCtrl = TextEditingController();
    final amtCtrl = TextEditingController(text: '0');
    final reasonCtrl = TextEditingController();
    String disposition = 'restock';
    String refundMode = 'upi';

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: const Text('Record Sales Return & Credit Note'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SearchableComboBox<String>(
                    label: 'Sold SKU Stock (Optional Quick Select)',
                    selectedValue: productId,
                    items: soldStock
                        .map((s) => ComboBoxItem(value: s.id, label: '${s.sku} — ${s.name}', subtitle: 'INR ${s.price.toStringAsFixed(2)}'))
                        .toList(),
                    onChanged: (v) {
                      final m = soldStock.where((e) => e.id == v).firstOrNull;
                      setDlg(() {
                        productId = v;
                        if (m != null) {
                          skuCtrl.text = m.sku;
                          itemCtrl.text = m.name;
                          amtCtrl.text = m.price.toStringAsFixed(2);
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      SizedBox(width: 250, child: TextField(controller: invCtrl, decoration: const InputDecoration(labelText: 'Original Invoice #', border: OutlineInputBorder(), isDense: true))),
                      SizedBox(width: 250, child: TextField(controller: skuCtrl, decoration: const InputDecoration(labelText: 'SKU', border: OutlineInputBorder(), isDense: true))),
                      SizedBox(width: 250, child: TextField(controller: itemCtrl, decoration: const InputDecoration(labelText: 'Item Name *', border: OutlineInputBorder(), isDense: true))),
                      SizedBox(width: 250, child: TextField(controller: custCtrl, decoration: const InputDecoration(labelText: 'Customer Name', border: OutlineInputBorder(), isDense: true))),
                      SizedBox(width: 250, child: TextField(controller: amtCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Refund / Credit Amount (INR)', border: OutlineInputBorder(), isDense: true))),
                      SizedBox(
                        // 340, not 250: DropdownButton reserves 60px of chrome
                        // (content padding + suffix arrow), leaving 280 for the
                        // widest item ("Store Credit Note" needs ~258). At 250
                        // the content row overflowed by 68px.
                        width: 340,
                        child: DropdownButtonFormField<String>(
                          value: refundMode,
                          decoration: const InputDecoration(labelText: 'Refund Settlement Mode', border: OutlineInputBorder(), isDense: true),
                          items: const [
                            DropdownMenuItem(value: 'upi', child: Text('UPI')),
                            DropdownMenuItem(value: 'cash', child: Text('Cash')),
                            DropdownMenuItem(value: 'bank', child: Text('Bank Transfer')),
                            DropdownMenuItem(value: 'credit_note', child: Text('Store Credit Note')),
                          ],
                          onChanged: (v) => setDlg(() => refundMode = v ?? 'upi'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'restock', label: Text('Restock to Public Inventory')),
                      ButtonSegment(value: 'workshop_redesign', label: Text('Workshop Melt / Redesign')),
                    ],
                    selected: {disposition},
                    onSelectionChanged: (v) => setDlg(() => disposition = v.first),
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Return Reason / Condition Notes', border: OutlineInputBorder(), isDense: true)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                if (itemCtrl.text.trim().isEmpty) return;
                final ok = await erp.createSalesReturn({
                  'invoiceNumber': invCtrl.text.trim(),
                  if (productId != null) 'productId': productId,
                  'sku': skuCtrl.text.trim(),
                  'itemName': itemCtrl.text.trim(),
                  'customerName': custCtrl.text.trim(),
                  'disposition': disposition,
                  'refundMode': refundMode,
                  'refundAmount': double.tryParse(amtCtrl.text.trim()) ?? 0,
                  'reason': reasonCtrl.text.trim(),
                });
                if (!ctx.mounted) return;
                // Only close on success — a failed save keeps the typed data.
                if (ok) Navigator.pop(ctx);
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? UiMessages.saved('Sales return & credit note')
                          : UiMessages.saveFailed('Sales return'),
                    ),
                  ),
                );
              },
              child: const Text('Confirm Return'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    return Scaffold(
      appBar: AppBarWidget(
        title: 'Sales Returns & Credit Notes',
        centerTitle: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: () => _openReturnDialog(context, erp),
              icon: const Icon(Icons.assignment_return_outlined, size: 18),
              label: const Text('+ Process Return'),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcelImportExportToolbar(
              entityKey: 'sales_returns',
              templateFilename: 'sales_returns_template.xlsx',
              exportFilename: 'sales_returns.xlsx',
              sheetName: 'SalesReturns',
              headers: const ['ReturnNo', 'InvoiceNo', 'SKU', 'ItemName', 'Customer', 'Disposition', 'RefundMode', 'RefundAmount', 'Reason', 'Date'],
              exportRowsBuilder: () => erp.salesReturns.map((r) => [
                r.returnNumber, r.invoiceNumber, r.sku, r.itemName, r.customerName,
                r.disposition, r.refundMode, r.refundAmount, r.reason, r.returnedAt.toIso8601String(),
              ]).toList(),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                child: ErpDataTable(
                  emptyMessage: 'No sales returns recorded yet.',
                  columns: const [
                    DataColumn(label: Text('Return #')),
                    DataColumn(label: Text('Invoice #')),
                    DataColumn(label: Text('SKU / Item')),
                    DataColumn(label: Text('Customer')),
                    DataColumn(label: Text('Disposition')),
                    DataColumn(label: Text('Refund Mode')),
                    DataColumn(label: Text('Refund (INR)')),
                    DataColumn(label: Text('Processed By')),
                    DataColumn(label: Text('Date')),
                  ],
                  rows: erp.salesReturns.map((r) => DataRow(cells: [
                    DataCell(SelectableText(r.returnNumber, style: const TextStyle(fontWeight: FontWeight.w700))),
                    DataCell(Text(r.invoiceNumber.isEmpty ? '—' : r.invoiceNumber)),
                    DataCell(Text('${r.sku.isEmpty ? "" : "${r.sku} · "}${r.itemName}')),
                    DataCell(Text(r.customerName.isEmpty ? '—' : r.customerName)),
                    DataCell(Chip(label: Text(r.disposition == 'restock' ? 'Restocked' : 'Workshop Redesign', style: const TextStyle(fontSize: 11)))),
                    DataCell(Text(r.refundMode.toUpperCase())),
                    DataCell(Text(r.refundAmount.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.w600))),
                    DataCell(Text(r.returnedByName)),
                    DataCell(Text(r.returnedAt.toLocal().toString().substring(0, 16))),
                  ])).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
