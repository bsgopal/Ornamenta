import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/services/excel_pdf_service.dart';
import '../../../core/store/erp_store.dart';
import '../widgets/erp_data_table.dart';

/// Unified 9-Tab ERP Report Management Center (Strictly DB-driven, zero fallbacks,
/// Excel .xlsx & Company-Branded PDF export on every tab).
class OwnerReportsScreen extends StatefulWidget {
  const OwnerReportsScreen({super.key});

  @override
  State<OwnerReportsScreen> createState() => _OwnerReportsScreenState();
}

class _OwnerReportsScreenState extends State<OwnerReportsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final Map<String, List<Map<String, dynamic>>> _cache = {};
  bool _loading = false;

  static const _reportDefs = <(String key, String label)>[
    ('sales_gst', '1. Sales & GST'),
    ('customer_order_due', '2. Orders & Due Days'),
    ('stock_inventory', '3. Stock Valuation'),
    ('stock_batch_audit', '4. Batch Audit (User/Count)'),
    ('workshop_kaarigar', '5. Workshop & Kaarigar'),
    ('sales_returns', '6. Sales Returns'),
    ('gold_rate_valuation', '7. Daily Rate Ledger'),
    ('hsn_gst_summary', '8. HSN & GST Summary'),
    ('customer_ledger', '9. Customer Payment Ledger'),
  ];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _reportDefs.length, vsync: this);
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) _loadCurrentTab();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCurrentTab());
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentTab() async {
    final key = _reportDefs[_tabs.index].$1;
    setState(() => _loading = true);
    try {
      final rows = await context.read<ErpStore>().fetchReport(key);
      if (mounted) setState(() => _cache[key] = rows);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<String> _headersFor(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) return const ['No Data'];
    return rows.first.keys.where((k) => k != 'payload' && k != 'id').toList();
  }

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    final current = _reportDefs[_tabs.index];
    final rows = _cache[current.$1] ?? const <Map<String, dynamic>>[];
    final headers = _headersFor(rows);

    return Scaffold(
      appBar: AppBarWidget(
        title: 'Report Management (9 Dashboard Analytics + PDF & Excel)',
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Refresh Data',
            icon: const Icon(Icons.refresh),
            onPressed: _loadCurrentTab,
          ),
          TextButton.icon(
            onPressed: () async {
              await ExcelPdfService.exportRowsToExcel(
                filename: '${current.$1}_report.xlsx',
                sheetName: current.$1,
                headers: headers,
                rows: rows.map((r) => headers.map((h) => r[h]?.toString() ?? '').toList()).toList(),
              );
            },
            icon: const Icon(Icons.table_view_outlined, size: 18),
            label: const Text('Export Excel (.xlsx)'),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: () async {
                await ExcelPdfService.exportTablePdf(
                  filename: '${current.$1}_report.pdf',
                  reportTitle: current.$2,
                  company: erp.companySettings,
                  headers: headers,
                  rows: rows.map((r) => headers.map((h) => (r[h] ?? '').toString()).toList()).toList(),
                );
              },
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('Export PDF'),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: _reportDefs.map((d) => Tab(text: d.$2)).toList(),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: _loading && rows.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                child: ErpDataTable(
                  emptyMessage: 'No records found for "${current.$2}".',
                  columns: headers.map((h) => DataColumn(label: Text(h))).toList(),
                  rows: rows.map((r) => DataRow(
                    cells: headers.map((h) => DataCell(Text((r[h] ?? '—').toString()))).toList(),
                  )).toList(),
                ),
              ),
      ),
    );
  }
}
