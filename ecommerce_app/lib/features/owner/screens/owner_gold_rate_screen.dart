import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';
import '../widgets/erp_data_table.dart';
import '../widgets/excel_import_export_toolbar.dart';

/// Daily Metal + Purity Bullion Rate Matrix (Strict PostgreSQL, zero hardcoded fallbacks).
class OwnerGoldRateScreen extends StatefulWidget {
  const OwnerGoldRateScreen({super.key});

  @override
  State<OwnerGoldRateScreen> createState() => _OwnerGoldRateScreenState();
}

class _OwnerGoldRateScreenState extends State<OwnerGoldRateScreen> {
  String? _selectedMetal;
  String? _selectedPurity;
  final _rateCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CommerceStore>().fetchLiveMasters(force: true);
      context.read<ErpStore>().fetchGoldRates();
    });
  }

  @override
  void dispose() {
    _rateCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveRate() async {
    final rate = double.tryParse(_rateCtrl.text.trim());
    if (_selectedMetal == null || _selectedPurity == null || rate == null || rate <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select Metal, Purity, and enter a Rate per Gram > 0.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final ok = await context.read<ErpStore>().addGoldRate(
        metal: _selectedMetal!,
        karat: _selectedPurity!,
        ratePerGram: rate,
      );
      if (!mounted) return;
      if (ok) {
        _rateCtrl.clear();
        await context.read<CommerceStore>().fetchLiveCatalog(force: true);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? UiMessages.saved('Daily metal rate for $_selectedMetal $_selectedPurity')
                : UiMessages.saveFailed('Daily metal rate'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final erp = context.watch<ErpStore>();

    return Scaffold(
      appBar: AppBarWidget(title: 'Daily Metal + Purity Rates', centerTitle: false),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Publish Today\'s Metal + Purity Rate', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 240,
                          child: SearchableComboBox<String>(
                            label: 'Metal *',
                            selectedValue: _selectedMetal,
                            items: store.metals
                                .map((m) => ComboBoxItem(value: m.name, label: '${m.name} (${m.shortCode})', badge: m.purityKarat))
                                .toList(),
                            onChanged: (v) {
                              final m = store.metals.where((e) => e.name == v).firstOrNull;
                              setState(() {
                                _selectedMetal = v;
                                if (_selectedPurity == null && m != null && m.purityKarat.isNotEmpty) {
                                  _selectedPurity = m.purityKarat;
                                }
                              });
                            },
                          ),
                        ),
                        SizedBox(
                          width: 220,
                          child: SearchableComboBox<String>(
                            label: 'Purity *',
                            selectedValue: _selectedPurity,
                            items: store.purities
                                .map((p) => ComboBoxItem(value: p.karat, label: '${p.name} (${p.karat})', badge: '${p.fineness}'))
                                .toList(),
                            onChanged: (v) => setState(() => _selectedPurity = v),
                          ),
                        ),
                        SizedBox(
                          width: 200,
                          child: TextField(
                            controller: _rateCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Rate per Gram (INR) *',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: _saving ? null : _saveRate,
                          icon: const Icon(Icons.publish_outlined, size: 18),
                          label: const Text('Publish Rate'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            ExcelImportExportToolbar(
              entityKey: 'gold_rates',
              templateFilename: 'daily_rates_template.xlsx',
              exportFilename: 'daily_metal_rates.xlsx',
              sheetName: 'MetalRates',
              headers: const ['Metal', 'Karat', 'RatePerGram', 'RatePer10g', 'Source', 'EffectiveAt'],
              exportRowsBuilder: () => erp.goldRates
                  .map((r) => [r.metal, r.karat, r.ratePerGram, r.ratePer10g, r.source, r.effectiveAt.toIso8601String()])
                  .toList(),
              onImported: erp.fetchGoldRates,
            ),
            const SizedBox(height: 14),
            ErpDataTable(
              emptyMessage: 'No bullion rates recorded yet. Create Metals & Purities in Master Data Hub, then publish today\'s rates above.',
              columns: const [
                DataColumn(label: Text('Metal')),
                DataColumn(label: Text('Purity')),
                DataColumn(label: Text('Rate / Gram (INR)')),
                DataColumn(label: Text('Rate / 10g (INR)')),
                DataColumn(label: Text('Source')),
                DataColumn(label: Text('Effective Timestamp')),
                DataColumn(label: Text('Actions')),
              ],
              rows: erp.goldRates.map((r) => DataRow(cells: [
                DataCell(Text(r.metal, style: const TextStyle(fontWeight: FontWeight.w600))),
                DataCell(Chip(label: Text(r.karat, style: const TextStyle(fontSize: 11)))),
                DataCell(Text(r.ratePerGram.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.w700))),
                DataCell(Text(r.ratePer10g.toStringAsFixed(2))),
                DataCell(Text(r.source)),
                DataCell(Text(r.effectiveAt.toLocal().toString().substring(0, 16))),
                DataCell(
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text('Delete ${r.metal} ${r.karat} Rate?'),
                          content: const Text(
                            'Are you sure you want to delete this rate entry?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.red.shade700,
                              ),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || !context.mounted) return;
                      final ok = await erp.deleteGoldRate(r.id);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: ok ? null : Colors.red.shade800,
                          content: Text(
                            ok
                                ? UiMessages.removed('${r.metal} ${r.karat} rate')
                                : (erp.lastError ??
                                      UiMessages.removeFailed('rate')),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ])).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
