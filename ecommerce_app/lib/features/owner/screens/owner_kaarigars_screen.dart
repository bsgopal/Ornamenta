import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';
import '../widgets/erp_data_table.dart';
import '../widgets/excel_import_export_toolbar.dart';

/// Kaarigars & Wage Payments Screen (Kaarigars are created strictly inside Workshop Management).
class OwnerKaarigarsScreen extends StatefulWidget {
  const OwnerKaarigarsScreen({super.key});

  @override
  State<OwnerKaarigarsScreen> createState() => _OwnerKaarigarsScreenState();
}

class _OwnerKaarigarsScreenState extends State<OwnerKaarigarsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final erp = context.read<ErpStore>();
      erp.fetchKaarigars();
      erp.fetchKaarigarPayments();
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _openKaarigarDialog(BuildContext context, {ErpKaarigarModel? existing}) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final wsCtrl = TextEditingController(text: existing?.workshopName ?? '');
    final specCtrl = TextEditingController(text: existing?.specialty ?? '');
    final waCtrl = TextEditingController(text: (existing?.wastageAllowancePct ?? 2.0).toString());
    final rateCtrl = TextEditingController(text: (existing?.ratePerGram ?? 0).toString());

    var vis = existing?.visibility ?? const ErpKaarigarVisibility();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(existing == null ? 'Enrol New Kaarigar (OTP Login)' : 'Edit Kaarigar'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Kaarigar Name *', border: OutlineInputBorder(), isDense: true)),
                  const SizedBox(height: 10),
                  TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Mobile Number (OTP Login) *', border: OutlineInputBorder(), isDense: true)),
                  const SizedBox(height: 10),
                  TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email (Optional)', border: OutlineInputBorder(), isDense: true)),
                  const SizedBox(height: 10),
                  TextField(controller: wsCtrl, decoration: const InputDecoration(labelText: 'Workshop / Bench Name', border: OutlineInputBorder(), isDense: true)),
                  const SizedBox(height: 10),
                  TextField(controller: specCtrl, decoration: const InputDecoration(labelText: 'Craft Specialty (e.g. Temple Nakshi, Kundan)', border: OutlineInputBorder(), isDense: true)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: waCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Wastage % Allowance', border: OutlineInputBorder(), isDense: true))),
                      const SizedBox(width: 10),
                      Expanded(child: TextField(controller: rateCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Labour Rate / g (INR)', border: OutlineInputBorder(), isDense: true))),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Kaarigar Portal Permissions',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show Assigned Orders & Queue'),
                    value: vis.orders,
                    onChanged: (v) => setDlg(() => vis = vis.copyWith(orders: v)),
                  ),
                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show Wages & Payment Ledger'),
                    value: vis.payments,
                    onChanged: (v) => setDlg(() => vis = vis.copyWith(payments: v)),
                  ),
                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show Design Photos & Media'),
                    value: vis.designs,
                    onChanged: (v) => setDlg(() => vis = vis.copyWith(designs: v)),
                  ),
                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show Delivery Dates & Status Updates'),
                    value: vis.delivery,
                    onChanged: (v) => setDlg(() => vis = vis.copyWith(delivery: v)),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty) return;
                final ok = await context.read<ErpStore>().saveKaarigar(
                  id: existing?.id,
                  name: nameCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                  email: emailCtrl.text.trim(),
                  workshopName: wsCtrl.text.trim(),
                  specialty: specCtrl.text.trim(),
                  wastageAllowancePct: double.tryParse(waCtrl.text.trim()) ?? 2.0,
                  ratePerGram: double.tryParse(rateCtrl.text.trim()) ?? 0,
                  visibility: vis,
                );
                if (!ctx.mounted) return;
                // Only close on success — a failed save keeps the typed data.
                if (ok) Navigator.pop(ctx);
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? UiMessages.saved('Kaarigar & portal OTP')
                          : UiMessages.saveFailed('Kaarigar'),
                    ),
                  ),
                );
              },
              child: const Text('Save Kaarigar'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteKaarigar(BuildContext context, ErpStore erp, ErpKaarigarModel kaarigar) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Kaarigar'),
        content: Text('Are you sure you want to delete "${kaarigar.name}" (${kaarigar.phone})?\n\nThis will also remove their workshop orders and payment records.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await erp.deleteKaarigar(kaarigar.id);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: ok ? null : Colors.red.shade800,
                  content: Text(
                    ok
                        ? UiMessages.removed('Kaarigar')
                        : (erp.lastError ?? UiMessages.removeFailed('Kaarigar')),
                  ),
                ),
              );
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _openPayDialog(BuildContext context, ErpStore erp, {ErpKaarigarModel? preselect}) {
    String? kaarigarId = preselect?.id ?? erp.kaarigars.firstOrNull?.id;
    final amtCtrl = TextEditingController(text: preselect != null ? preselect.pendingDues.toStringAsFixed(2) : '');
    final refCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String status = 'paid';
    String mode = 'upi';

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: const Text('Record Kaarigar Wage Payment'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
              children: [
                SearchableComboBox<String>(
                  label: 'Kaarigar *',
                  selectedValue: kaarigarId,
                  items: erp.kaarigars
                      .map((k) => ComboBoxItem(value: k.id, label: '${k.name} (Due INR ${k.pendingDues.toStringAsFixed(0)})'))
                      .toList(),
                  onChanged: (v) => setDlg(() => kaarigarId = v),
                ),
                const SizedBox(height: 10),
                TextField(controller: amtCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Amount (INR) *', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: status,
                        decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder(), isDense: true),
                        items: const [
                          DropdownMenuItem(value: 'paid', child: Text('Paid (Settled)')),
                          DropdownMenuItem(value: 'pending', child: Text('Pending Approval')),
                        ],
                        onChanged: (v) => setDlg(() => status = v ?? 'paid'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: mode,
                        decoration: const InputDecoration(labelText: 'Mode', border: OutlineInputBorder(), isDense: true),
                        items: const [
                          DropdownMenuItem(value: 'upi', child: Text('UPI')),
                          DropdownMenuItem(value: 'cash', child: Text('Cash')),
                          DropdownMenuItem(value: 'bank', child: Text('Bank')),
                        ],
                        onChanged: (v) => setDlg(() => mode = v ?? 'upi'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: refCtrl, decoration: const InputDecoration(labelText: 'Ref / UTR #', border: OutlineInputBorder(), isDense: true)),
                const SizedBox(height: 10),
                TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'Notes', border: OutlineInputBorder(), isDense: true)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                if (kaarigarId == null || amt <= 0) return;
                final ok = await erp.recordKaarigarPayment({
                  'kaarigarId': kaarigarId,
                  'amount': amt,
                  'paymentStatus': status,
                  'paymentMode': mode,
                  'referenceNo': refCtrl.text.trim(),
                  'notes': notesCtrl.text.trim(),
                });
                if (!ctx.mounted) return;
                // Only close on success — a failed save keeps the typed data.
                if (ok) Navigator.pop(ctx);
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? UiMessages.saved('Wage entry')
                          : UiMessages.saveFailed('Wage entry'),
                    ),
                  ),
                );
              },
              child: const Text('Save Settlement'),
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
        title: 'Kaarigar Directory & Wage Payments',
        centerTitle: false,
        actions: [
          TextButton.icon(
            onPressed: () => _openPayDialog(context, erp),
            icon: const Icon(Icons.payments_outlined, size: 18),
            label: const Text('Record Payment'),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: () => _openKaarigarDialog(context),
              icon: const Icon(Icons.person_add_outlined, size: 18),
              label: const Text('Add Kaarigar'),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Kaarigar Artisans'),
            Tab(text: 'Wage & Settlement Ledger'),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: TabBarView(
          controller: _tabs,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcelImportExportToolbar(
                  entityKey: 'kaarigars',
                  templateFilename: 'kaarigars_template.xlsx',
                  exportFilename: 'kaarigars_directory.xlsx',
                  sheetName: 'Kaarigars',
                  headers: const ['Name', 'Phone', 'Email', 'WorkshopName', 'Specialty', 'WastageAllowancePct', 'RatePerGram', 'PendingDues'],
                  exportRowsBuilder: () => erp.kaarigars.map((k) => [
                    k.name, k.phone, k.email, k.workshopName, k.specialty, k.wastageAllowancePct, k.ratePerGram, k.pendingDues,
                  ]).toList(),
                  onImported: erp.fetchKaarigars,
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: SingleChildScrollView(
                    child: ErpDataTable(
                      emptyMessage: 'No Kaarigars added yet. Click "+ Add Kaarigar" or import from Excel.',
                      columns: const [
                        DataColumn(label: Text('Kaarigar Name')),
                        DataColumn(label: Text('Mobile (OTP)')),
                        DataColumn(label: Text('Workshop / Specialty')),
                        DataColumn(label: Text('WA %')),
                        DataColumn(label: Text('Rate / g')),
                        DataColumn(label: Text('Pending Dues (INR)')),
                        DataColumn(label: Text('Actions')),
                      ],
                      rows: erp.kaarigars.map((k) => DataRow(cells: [
                        DataCell(Text(k.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                        DataCell(Text(k.phone)),
                        DataCell(Text('${k.workshopName.isEmpty ? "—" : k.workshopName} · ${k.specialty}')),
                        DataCell(Text('${k.wastageAllowancePct}%')),
                        DataCell(Text('INR ${k.ratePerGram.toStringAsFixed(2)}')),
                        DataCell(Text(
                          k.pendingDues.toStringAsFixed(2),
                          style: TextStyle(fontWeight: FontWeight.w700, color: k.pendingDues > 0 ? Colors.red.shade700 : Colors.green.shade800),
                        )),
                        DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(icon: const Icon(Icons.edit_outlined, size: 18), onPressed: () => _openKaarigarDialog(context, existing: k)),
                          IconButton(
                            tooltip: 'Settle Wages',
                            icon: const Icon(Icons.payments_outlined, size: 18, color: Color(0xFF1F2A2E)),
                            onPressed: () => _openPayDialog(context, erp, preselect: k),
                          ),
                          IconButton(
                            tooltip: 'Delete Kaarigar',
                            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                            onPressed: () => _confirmDeleteKaarigar(context, erp, k),
                          ),
                        ])),
                      ])).toList(),
                    ),
                  ),
                ),
              ],
            ),
            SingleChildScrollView(
              child: ErpDataTable(
                emptyMessage: 'No Kaarigar payments recorded yet.',
                columns: const [
                  DataColumn(label: Text('Date')),
                  DataColumn(label: Text('Kaarigar')),
                  DataColumn(label: Text('Order #')),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('Mode')),
                  DataColumn(label: Text('Amount (INR)')),
                  DataColumn(label: Text('Ref #')),
                  DataColumn(label: Text('Logged By')),
                ],
                rows: erp.kaarigarPayments.map((p) => DataRow(cells: [
                  DataCell(Text(p.paidAt.toLocal().toString().substring(0, 16))),
                  DataCell(Text(p.kaarigarName, style: const TextStyle(fontWeight: FontWeight.w600))),
                  DataCell(Text(p.workshopOrderNumber.isEmpty ? '—' : p.workshopOrderNumber)),
                  DataCell(Chip(
                    label: Text(p.paymentStatus.toUpperCase(), style: const TextStyle(fontSize: 10.5)),
                    backgroundColor: p.paymentStatus == 'paid' ? Colors.green.shade50 : Colors.amber.shade100,
                  )),
                  DataCell(Text(p.paymentMode.toUpperCase())),
                  DataCell(Text(p.amount.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.w700))),
                  DataCell(Text(p.referenceNo.isEmpty ? '—' : p.referenceNo)),
                  DataCell(Text(p.createdByName)),
                ])).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
