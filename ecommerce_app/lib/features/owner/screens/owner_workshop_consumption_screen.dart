import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';
import '../widgets/erp_data_table.dart';

/// Workshop Order Consumption Screen:
/// Log received finished jewellery pieces (Partial or Full Complete) with Dual Tare Weights,
/// Stone used/returned, Net Weight, Wastage %, MC & Kaarigar Wage Payable.
/// Logged items immediately enter the Stock Add "Shop / Workshop Order" ComboBox!
class OwnerWorkshopConsumptionScreen extends StatefulWidget {
  const OwnerWorkshopConsumptionScreen({super.key});

  @override
  State<OwnerWorkshopConsumptionScreen> createState() => _OwnerWorkshopConsumptionScreenState();
}

class _OwnerWorkshopConsumptionScreenState extends State<OwnerWorkshopConsumptionScreen> {
  String? _selectedWoId;
  String _consumptionType = 'partial';
  final _itemNameCtrl = TextEditingController();
  String? _design;
  final _grossCtrl = TextEditingController();
  final _tare1Ctrl = TextEditingController(text: '0');
  final _tare2Ctrl = TextEditingController(text: '0');
  String? _stoneName;
  final _stoneCountUsedCtrl = TextEditingController(text: '0');
  final _stoneWtCtrl = TextEditingController(text: '0');
  final _stoneRateCtrl = TextEditingController(text: '0');
  final _stoneCountRetCtrl = TextEditingController(text: '0');
  final _stoneWtRetCtrl = TextEditingController(text: '0');
  final _waCtrl = TextEditingController(text: '0');
  String _mcKind = 'per_gram';
  final _mcValCtrl = TextEditingController(text: '0');
  final _labourCtrl = TextEditingController(text: '0');
  final _metalRetCtrl = TextEditingController(text: '0');
  final _notesCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final erp = context.read<ErpStore>();
      erp.fetchWorkshopOrders();
      erp.fetchConsumptionLogs();
      context.read<CommerceStore>().fetchLiveMasters(force: true);
    });
  }

  @override
  void dispose() {
    for (final c in [
      _itemNameCtrl, _grossCtrl, _tare1Ctrl, _tare2Ctrl,
      _stoneCountUsedCtrl, _stoneWtCtrl, _stoneRateCtrl, _stoneCountRetCtrl,
      _stoneWtRetCtrl, _waCtrl, _mcValCtrl, _labourCtrl, _metalRetCtrl, _notesCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double get _netGrams {
    final g = double.tryParse(_grossCtrl.text.trim()) ?? 0;
    final t1 = double.tryParse(_tare1Ctrl.text.trim()) ?? 0;
    final t2 = double.tryParse(_tare2Ctrl.text.trim()) ?? 0;
    final sw = double.tryParse(_stoneWtCtrl.text.trim()) ?? 0;
    return (g - t1 - t2 - sw).clamp(0, double.infinity);
  }

  Future<void> _submit(ErpStore erp) async {
    final wo = erp.workshopOrders.where((o) => o.id == _selectedWoId).firstOrNull;
    if (wo == null || _itemNameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a Workshop Order and enter the Received Item name.')),
      );
      return;
    }
    final metalRet = double.tryParse(_metalRetCtrl.text.trim()) ?? 0;
    final totalAccounted = _netGrams + metalRet;
    if (totalAccounted > wo.remainingWeightGrams + 0.001) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Consumed + returned (${totalAccounted.toStringAsFixed(3)} g) exceeds remaining bench gold (${wo.remainingWeightGrams.toStringAsFixed(3)} g).',
          ),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final ok = await erp.consumeWorkshopOrder(
        workshopOrderId: wo.id,
        payload: {
          'consumptionType': _consumptionType,
          'itemName': _itemNameCtrl.text.trim(),
          'metal': wo.metal,
          'itemCategory': _itemNameCtrl.text.trim(),
          'design': _design ?? '',
          'purity': wo.purity,
          'hsnCode': wo.hsnCode,
          'grossWeightGrams': double.tryParse(_grossCtrl.text.trim()) ?? 0,
          'tareWeight1Grams': double.tryParse(_tare1Ctrl.text.trim()) ?? 0,
          'tareWeight2Grams': double.tryParse(_tare2Ctrl.text.trim()) ?? 0,
          'stoneName': _stoneName ?? '',
          'stoneCountUsed': int.tryParse(_stoneCountUsedCtrl.text.trim()) ?? 0,
          'stoneWeightGrams': double.tryParse(_stoneWtCtrl.text.trim()) ?? 0,
          'stoneRate': double.tryParse(_stoneRateCtrl.text.trim()) ?? 0,
          'stoneCountReturned': int.tryParse(_stoneCountRetCtrl.text.trim()) ?? 0,
          'stoneWeightReturnedGrams': double.tryParse(_stoneWtRetCtrl.text.trim()) ?? 0,
          'wastagePercent': double.tryParse(_waCtrl.text.trim()) ?? 0,
          'makingChargeKind': _mcKind,
          'makingChargeValue': double.tryParse(_mcValCtrl.text.trim()) ?? 0,
          'labourPayable': double.tryParse(_labourCtrl.text.trim()) ?? 0,
          'metalReturnedGrams': double.tryParse(_metalRetCtrl.text.trim()) ?? 0,
          'notes': _notesCtrl.text.trim(),
        },
      );
      if (!mounted) return;
      if (ok) {
        _itemNameCtrl.clear();
        _grossCtrl.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${UiMessages.saved('Consumption log')} It is now selectable under Add Stock → Workshop Order Stock.',
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(UiMessages.saveFailed('Consumption log'))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    final store = context.watch<CommerceStore>();
    final activeOrders = erp.workshopOrders.where((o) => o.status != 'cancelled' && o.status != 'settled').toList();

    return Scaffold(
      appBar: AppBarWidget(
        title: 'Workshop Order Consumption & Receipt',
        centerTitle: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.tonalIcon(
              onPressed: () => context.go('/owner/products/new'),
              icon: const Icon(Icons.add_box_outlined, size: 18),
              label: const Text('Push to Stock Add ->'),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Log Received Finished Jewellery from Kaarigar', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: 340,
                            child: SearchableComboBox<String>(
                              label: 'Workshop Order *',
                              selectedValue: _selectedWoId,
                              items: activeOrders
                                  .map((o) => ComboBoxItem(
                                        value: o.id,
                                        label: '${o.orderNumber} — ${o.kaarigarName}',
                                        subtitle: '${o.customerName.isEmpty ? "Stock Lot" : o.customerName} · Issued ${o.issuedWeightGrams.toStringAsFixed(2)}g',
                                      ))
                                  .toList(),
                              onChanged: (v) => setState(() => _selectedWoId = v),
                            ),
                          ),
                          SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(value: 'partial', label: Text('Partial Piece Received')),
                              ButtonSegment(value: 'full_complete', label: Text('Full Order Complete')),
                            ],
                            selected: {_consumptionType},
                            onSelectionChanged: (v) => setState(() => _consumptionType = v.first),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          SizedBox(width: 240, child: TextField(controller: _itemNameCtrl, decoration: const InputDecoration(labelText: 'Finished Piece Name *', border: OutlineInputBorder(), isDense: true))),
                          SizedBox(
                            width: 210,
                            child: SearchableComboBox<String>(
                              label: 'Design',
                              selectedValue: _design,
                              items: store.categoriesMaster.map((c) => ComboBoxItem(value: c.name, label: c.name)).toList(),
                              onChanged: (v) => setState(() => _design = v),
                            ),
                          ),
                          SizedBox(width: 130, child: TextField(controller: _grossCtrl, onChanged: (_) => setState(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Gross Wt (g) *', border: OutlineInputBorder(), isDense: true))),
                          SizedBox(width: 110, child: TextField(controller: _tare1Ctrl, onChanged: (_) => setState(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Tare 1 (g)', border: OutlineInputBorder(), isDense: true))),
                          SizedBox(width: 110, child: TextField(controller: _tare2Ctrl, onChanged: (_) => setState(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Tare 2 (g)', border: OutlineInputBorder(), isDense: true))),
                          SizedBox(
                            width: 200,
                            child: SearchableComboBox<String>(
                              label: 'Stone Used',
                              selectedValue: _stoneName,
                              items: store.stones.map((s) => ComboBoxItem(value: s.stoneType, label: s.displayLabel)).toList(),
                              onChanged: (v) => setState(() => _stoneName = v),
                            ),
                          ),
                          SizedBox(width: 110, child: TextField(controller: _stoneCountUsedCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stone Qty', border: OutlineInputBorder(), isDense: true))),
                          SizedBox(width: 120, child: TextField(controller: _stoneWtCtrl, onChanged: (_) => setState(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Stone Wt (g)', border: OutlineInputBorder(), isDense: true))),
                          SizedBox(width: 120, child: TextField(controller: _stoneRateCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Stone Rate', border: OutlineInputBorder(), isDense: true))),
                          SizedBox(width: 110, child: TextField(controller: _waCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'WA %', border: OutlineInputBorder(), isDense: true))),
                          SizedBox(
                            width: 155,
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: _mcKind,
                              decoration: const InputDecoration(labelText: 'MC Type', border: OutlineInputBorder(), isDense: true),
                              items: const [
                                DropdownMenuItem(value: 'per_gram', child: Text('Per Gram')),
                                DropdownMenuItem(value: 'percent', child: Text('% of Metal')),
                                DropdownMenuItem(value: 'flat', child: Text('Flat')),
                              ],
                              onChanged: (v) => setState(() => _mcKind = v ?? 'per_gram'),
                            ),
                          ),
                          SizedBox(width: 120, child: TextField(controller: _mcValCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'MC Value', border: OutlineInputBorder(), isDense: true))),
                          SizedBox(width: 140, child: TextField(controller: _labourCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Kaarigar Wage (INR)', border: OutlineInputBorder(), isDense: true))),
                          SizedBox(width: 140, child: TextField(controller: _metalRetCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Scrap Ret. (g)', border: OutlineInputBorder(), isDense: true))),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Chip(
                            label: Text('Calculated Net Metal Weight: ${_netGrams.toStringAsFixed(3)} g', style: const TextStyle(fontWeight: FontWeight.w700)),
                            backgroundColor: const Color(0xFFF4FAF9),
                          ),
                          FilledButton.icon(
                            onPressed: _saving ? null : () => _submit(erp),
                            icon: const Icon(Icons.check_circle_outline, size: 18),
                            label: const Text('Log Received Item'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text('Workshop Consumption History', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              ErpDataTable(
                emptyMessage: 'No workshop consumption items logged yet.',
                columns: const [
                  DataColumn(label: Text('Date')),
                  DataColumn(label: Text('WO #')),
                  DataColumn(label: Text('Customer')),
                  DataColumn(label: Text('Item')),
                  DataColumn(label: Text('Gross / Net (g)')),
                  DataColumn(label: Text('Stone Wt (g)')),
                  DataColumn(label: Text('Wage (INR)')),
                  DataColumn(label: Text('Stock Status')),
                ],
                rows: erp.consumptionLogs.map((c) => DataRow(cells: [
                  DataCell(Text(c.consumedAt.toLocal().toString().substring(0, 16))),
                  DataCell(Text(c.workshopOrderNumber, style: const TextStyle(fontWeight: FontWeight.w700))),
                  DataCell(Text(c.customerName.isEmpty ? 'Stock Lot' : c.customerName)),
                  DataCell(Text('${c.itemName} (${c.design})')),
                  DataCell(Text('${c.grossWeightGrams.toStringAsFixed(3)} / ${c.netWeightGrams.toStringAsFixed(3)}')),
                  DataCell(Text(c.stoneWeightGrams.toStringAsFixed(3))),
                  DataCell(Text(c.labourPayable.toStringAsFixed(2))),
                  DataCell(Chip(
                    label: Text(c.pushedToStockProductId != null ? 'Added to Stock' : 'Ready for Stock Add', style: const TextStyle(fontSize: 11)),
                    backgroundColor: c.pushedToStockProductId != null ? Colors.green.shade50 : Colors.amber.shade100,
                  )),
                ])).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
