import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:common_widgets/common_widgets.dart';

import '../../../core/services/excel_pdf_service.dart';
import '../../../core/store/erp_store.dart';
import '../widgets/erp_data_table.dart';
import '../widgets/excel_import_export_toolbar.dart';

class OwnerBillingHistoryScreen extends StatefulWidget {
  const OwnerBillingHistoryScreen({super.key});

  @override
  State<OwnerBillingHistoryScreen> createState() => _OwnerBillingHistoryScreenState();
}

class _OwnerBillingHistoryScreenState extends State<OwnerBillingHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ErpStore>().fetchBillingHistory();
    });
  }

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    return Scaffold(
      appBar: AppBarWidget(title: 'Billing Invoices History', centerTitle: false),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcelImportExportToolbar(
              entityKey: 'billing_history',
              templateFilename: 'billing_invoices_template.xlsx',
              exportFilename: 'billing_invoices_history.xlsx',
              sheetName: 'BillingHistory',
              headers: const ['InvoiceNo', 'Customer', 'Phone', 'GSTIN', 'Total', 'Paid', 'Due', 'BilledBy', 'Date'],
              exportRowsBuilder: () => erp.billingHistory.map((i) => [
                i.invoiceNumber, i.customerOrPartyName, i.partyPhone, i.partyGstin,
                i.total, i.paid, i.due, i.createdByName, i.createdAt.toIso8601String(),
              ]).toList(),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                child: ErpDataTable(
                  emptyMessage: 'No billed tax invoices yet.',
                  columns: const [
                    DataColumn(label: Text('Invoice #')),
                    DataColumn(label: Text('Customer')),
                    DataColumn(label: Text('Phone')),
                    DataColumn(label: Text('GSTIN')),
                    DataColumn(label: Text('Total (INR)')),
                    DataColumn(label: Text('Paid (INR)')),
                    DataColumn(label: Text('Due (INR)')),
                    DataColumn(label: Text('Billed By')),
                    DataColumn(label: Text('Date')),
                    DataColumn(label: Text('PDF')),
                  ],
                  rows: erp.billingHistory.map((inv) => DataRow(cells: [
                    DataCell(SelectableText(inv.invoiceNumber, style: const TextStyle(fontWeight: FontWeight.w700))),
                    DataCell(Text(inv.customerOrPartyName)),
                    DataCell(Text(inv.partyPhone.isEmpty ? '—' : inv.partyPhone)),
                    DataCell(Text(inv.partyGstin.isEmpty ? '—' : inv.partyGstin)),
                    DataCell(Text(inv.total.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.w600))),
                    DataCell(Text(inv.paid.toStringAsFixed(2))),
                    DataCell(Text(inv.due.toStringAsFixed(2), style: TextStyle(color: inv.due > 0 ? Colors.red.shade700 : Colors.black87))),
                    DataCell(Text(inv.createdByName)),
                    DataCell(Text(inv.createdAt.toLocal().toString().substring(0, 16))),
                    DataCell(
                      IconButton(
                        tooltip: 'Download Invoice PDF',
                        icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                        onPressed: () {
                          final tpl = erp.invoiceTemplates.where((t) => t.docType == 'billing').firstOrNull;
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
            ),
          ],
        ),
      ),
    );
  }
}
