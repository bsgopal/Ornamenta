import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/services/excel_pdf_service.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';
import '../widgets/erp_data_table.dart';

/// Universal Invoice Creation & Template Studio (Zero-Fallback Data Policy).
/// Supports Tax Invoices, Advance Receipts, Workshop Memos, Kaarigar Wage Slips,
/// Credit Notes & Custom Quotations using Company Settings Branding & Terms.
class OwnerInvoicesScreen extends StatefulWidget {
  const OwnerInvoicesScreen({super.key});

  @override
  State<OwnerInvoicesScreen> createState() => _OwnerInvoicesScreenState();
}

class _OwnerInvoicesScreenState extends State<OwnerInvoicesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  static const _docTypes = <(String key, String label)>[
    ('billing', 'Sales / Tax Invoice'),
    ('advance', 'Customer Advance Receipt'),
    ('workshop', 'Workshop Material Memo'),
    ('kaarigar', 'Kaarigar Wage Slip'),
    ('credit_note', 'Sales Return Credit Note'),
    ('custom', 'Custom Estimate / Quotation'),
  ];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final erp = context.read<ErpStore>();
      erp.fetchCustomInvoices();
      erp.fetchInvoiceTemplates();
      erp.fetchCompanySettings();
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _openCreateInvoiceDialog(BuildContext context, ErpStore erp) {
    String docType = 'billing';
    final partyCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final gstinCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final itemCtrl = TextEditingController();
    final skuCtrl = TextEditingController();
    final hsnCtrl = TextEditingController();
    final wtCtrl = TextEditingController();
    final totCtrl = TextEditingController(text: '0');
    final paidCtrl = TextEditingController(text: '0');

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: const Text('Create Invoice / Memo (Strict Zero-Fallback)'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SearchableComboBox<String>(
                    label: 'Document Type *',
                    selectedValue: docType,
                    items: _docTypes
                        .map((d) => ComboBoxItem(value: d.$1, label: d.$2))
                        .toList(),
                    onChanged: (v) => setDlg(() => docType = v ?? 'billing'),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      SizedBox(width: 270, child: TextField(controller: partyCtrl, decoration: const InputDecoration(labelText: 'Party / Customer Name *', border: OutlineInputBorder(), isDense: true))),
                      SizedBox(width: 270, child: TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone', border: OutlineInputBorder(), isDense: true))),
                      SizedBox(width: 270, child: TextField(controller: gstinCtrl, decoration: const InputDecoration(labelText: 'Party GSTIN', border: OutlineInputBorder(), isDense: true))),
                      SizedBox(width: 270, child: TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'Party Address', border: OutlineInputBorder(), isDense: true))),
                      SizedBox(width: 180, child: TextField(controller: skuCtrl, decoration: const InputDecoration(labelText: 'SKU / Ref Code', border: OutlineInputBorder(), isDense: true))),
                      SizedBox(width: 230, child: TextField(controller: itemCtrl, decoration: const InputDecoration(labelText: 'Particulars / Item', border: OutlineInputBorder(), isDense: true))),
                      SizedBox(width: 130, child: TextField(controller: hsnCtrl, decoration: const InputDecoration(labelText: 'HSN', border: OutlineInputBorder(), isDense: true))),
                      SizedBox(width: 180, child: TextField(controller: wtCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Net Weight (g)', border: OutlineInputBorder(), isDense: true))),
                      SizedBox(width: 180, child: TextField(controller: totCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Total Amount (INR)', border: OutlineInputBorder(), isDense: true))),
                      SizedBox(width: 180, child: TextField(controller: paidCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Paid Amount (INR)', border: OutlineInputBorder(), isDense: true))),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                if (partyCtrl.text.trim().isEmpty) return;
                final tot = double.tryParse(totCtrl.text.trim()) ?? 0;
                final paid = double.tryParse(paidCtrl.text.trim()) ?? 0;
                final inv = await erp.createCustomInvoice({
                  'docType': docType,
                  'customerOrPartyName': partyCtrl.text.trim(),
                  'partyPhone': phoneCtrl.text.trim(),
                  'partyGstin': gstinCtrl.text.trim().toUpperCase(),
                  'partyAddress': addrCtrl.text.trim(),
                  'total': tot,
                  'paid': paid,
                  'payload': {
                    if (itemCtrl.text.trim().isNotEmpty)
                      'lines': [
                        {
                          'sku': skuCtrl.text.trim(),
                          'name': itemCtrl.text.trim(),
                          'hsnCode': hsnCtrl.text.trim(),
                          'netWeightGrams': wtCtrl.text.trim(),
                          'lineTotal': tot.toStringAsFixed(2),
                        },
                      ],
                  },
                });
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (inv != null) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text('Invoice ${inv.invoiceNumber} created.')),
                  );
                }
              },
              child: const Text('Create Invoice'),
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
        title: 'Universal Invoice Creation & Template Studio',
        centerTitle: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: () => _openCreateInvoiceDialog(context, erp),
              icon: const Icon(Icons.note_add_outlined, size: 18),
              label: const Text('Create Invoice'),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Generated Invoices & Receipts'),
            Tab(text: 'Template & Paper Settings'),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: TabBarView(
          controller: _tabs,
          children: [
            SingleChildScrollView(
              child: ErpDataTable(
                emptyMessage: 'No invoices created yet. Invoices leave Company Profile / Terms completely empty unless saved in Settings.',
                columns: const [
                  DataColumn(label: Text('Invoice #')),
                  DataColumn(label: Text('Doc Type')),
                  DataColumn(label: Text('Party / Customer')),
                  DataColumn(label: Text('Total (INR)')),
                  DataColumn(label: Text('Paid (INR)')),
                  DataColumn(label: Text('Due (INR)')),
                  DataColumn(label: Text('Created By')),
                  DataColumn(label: Text('Date')),
                  DataColumn(label: Text('PDF')),
                ],
                rows: erp.customInvoices.map((inv) => DataRow(cells: [
                  DataCell(SelectableText(inv.invoiceNumber, style: const TextStyle(fontWeight: FontWeight.w700))),
                  DataCell(Chip(label: Text(inv.docType.toUpperCase(), style: const TextStyle(fontSize: 10.5)))),
                  DataCell(Text(inv.customerOrPartyName)),
                  DataCell(Text(inv.total.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.w600))),
                  DataCell(Text(inv.paid.toStringAsFixed(2))),
                  DataCell(Text(inv.due.toStringAsFixed(2))),
                  DataCell(Text(inv.createdByName)),
                  DataCell(Text(inv.createdAt.toLocal().toString().substring(0, 16))),
                  DataCell(
                    IconButton(
                      tooltip: 'Export PDF',
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      onPressed: () {
                        final tpl = erp.invoiceTemplates.where((t) => t.docType == inv.docType).firstOrNull;
                        ExcelPdfService.exportDocumentPdf(
                          invoice: inv,
                          company: erp.companySettings,
                          template: tpl,
                        );
                      },
                    ),
                  ),
                ])).toList(),
              ),
            ),
            ListView(
              children: _docTypes.map((dt) {
                final existing = erp.invoiceTemplates.where((t) => t.docType == dt.$1).firstOrNull ??
                    InvoiceTemplateConfigModel(docType: dt.$1, title: dt.$2);
                return _TemplateCard(config: existing);
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplateCard extends StatefulWidget {
  const _TemplateCard({required this.config});
  final InvoiceTemplateConfigModel config;

  @override
  State<_TemplateCard> createState() => _TemplateCardState();
}

class _TemplateCardState extends State<_TemplateCard> {
  late TextEditingController _titleCtrl;
  late String _paper;
  late bool _logo, _gstin, _terms, _tare, _stone, _waMc, _huid, _dues;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.config.title);
    _paper = widget.config.paperFormat;
    _logo = widget.config.showLogo;
    _gstin = widget.config.showGstin;
    _terms = widget.config.showTerms;
    _tare = widget.config.showTare;
    _stone = widget.config.showStoneRate;
    _waMc = widget.config.showWaMc;
    _huid = widget.config.showHuid;
    _dues = widget.config.showDues;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(widget.config.docType.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(
                  width: 260,
                  child: TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Header Title', border: OutlineInputBorder(), isDense: true)),
                ),
                SizedBox(
                  width: 170,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: _paper,
                    decoration: const InputDecoration(labelText: 'Paper Format', border: OutlineInputBorder(), isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'A4', child: Text('A4 Portrait')),
                      DropdownMenuItem(value: 'A5', child: Text('A5 Compact')),
                      DropdownMenuItem(value: 'Thermal 80mm', child: Text('Thermal 80mm')),
                    ],
                    onChanged: (v) => setState(() => _paper = v ?? 'A4'),
                  ),
                ),
                FilledButton.tonal(
                  onPressed: () async {
                    final ok = await context.read<ErpStore>().saveInvoiceTemplate(
                      InvoiceTemplateConfigModel(
                        docType: widget.config.docType,
                        title: _titleCtrl.text.trim(),
                        paperFormat: _paper,
                        showLogo: _logo,
                        showGstin: _gstin,
                        showTerms: _terms,
                        showTare: _tare,
                        showStoneRate: _stone,
                        showWaMc: _waMc,
                        showHuid: _huid,
                        showDues: _dues,
                      ),
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok
                              ? UiMessages.saved(
                                  'Invoice template for ${widget.config.docType}',
                                )
                              : UiMessages.saveFailed('Invoice template'),
                        ),
                      ),
                    );
                  },
                  child: const Text('Save Template'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              children: [
                FilterChip(label: const Text('Show Logo'), selected: _logo, onSelected: (v) => setState(() => _logo = v)),
                FilterChip(label: const Text('Show GSTIN'), selected: _gstin, onSelected: (v) => setState(() => _gstin = v)),
                FilterChip(label: const Text('Show Terms & Conditions'), selected: _terms, onSelected: (v) => setState(() => _terms = v)),
                FilterChip(label: const Text('Show Tare 1 & 2'), selected: _tare, onSelected: (v) => setState(() => _tare = v)),
                FilterChip(label: const Text('Show Stone Rate'), selected: _stone, onSelected: (v) => setState(() => _stone = v)),
                FilterChip(label: const Text('Show WA / MC'), selected: _waMc, onSelected: (v) => setState(() => _waMc = v)),
                FilterChip(label: const Text('Show HUID'), selected: _huid, onSelected: (v) => setState(() => _huid = v)),
                FilterChip(label: const Text('Show Balance Dues'), selected: _dues, onSelected: (v) => setState(() => _dues = v)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
