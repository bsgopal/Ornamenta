import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';
import '../widgets/erp_data_table.dart';
import '../widgets/excel_import_export_toolbar.dart';

/// Customer / B2B Retailer Directory (Created & managed strictly under Customer Order Management).
class OwnerCustomersScreen extends StatefulWidget {
  const OwnerCustomersScreen({super.key});

  @override
  State<OwnerCustomersScreen> createState() => _OwnerCustomersScreenState();
}

class _OwnerCustomersScreenState extends State<OwnerCustomersScreen> {
  String _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ErpStore>().fetchErpCustomers();
    });
  }

  void _openCustomerDialog(BuildContext context, {ErpCustomerModel? existing}) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final firmCtrl = TextEditingController(text: existing?.firmName ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final gstinCtrl = TextEditingController(text: existing?.gstin ?? '');
    final addrCtrl = TextEditingController(text: existing?.address ?? '');
    final stateCtrl = TextEditingController(text: existing?.state ?? '');
    final pinCtrl = TextEditingController(text: existing?.pincode ?? '');
    final clCtrl = TextEditingController(
      text: existing?.creditLimit.toString() ?? '0',
    );
    String custType = existing?.customerType.isNotEmpty == true
        ? existing!.customerType
        : 'Retail Customer';

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(
            existing == null
                ? 'Add Customer (Normal / Retail / VIP / B2B)'
                : 'Edit ${existing.name}',
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  SizedBox(
                    width: 260,
                    child: TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Customer Name *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 260,
                    child: TextField(
                      controller: phoneCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Mobile Number (Optional for Walk-In)',
                        hintText: '+91... for OTP Login',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 260,
                    child: TextField(
                      controller: firmCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Firm / Showroom Name',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 260,
                    child: TextField(
                      controller: emailCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Email Address',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 260,
                    child: SearchableComboBox<String>(
                      label: 'Customer Type',
                      selectedValue: custType,
                      items: const [
                        ComboBoxItem(
                          value: 'Retail Customer',
                          label: 'Retail Customer',
                        ),
                        ComboBoxItem(
                          value: 'B2B Retailer',
                          label: 'B2B Retailer',
                        ),
                        ComboBoxItem(value: 'VIP Bridal', label: 'VIP Bridal'),
                      ],
                      onChanged: (v) =>
                          setDlg(() => custType = v ?? 'Retail Customer'),
                    ),
                  ),
                  SizedBox(
                    width: 260,
                    child: TextField(
                      controller: gstinCtrl,
                      decoration: const InputDecoration(
                        labelText: 'GSTIN (B2B)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 532),
                    child: TextField(
                      controller: addrCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Address',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 170,
                    child: TextField(
                      controller: stateCtrl,
                      decoration: const InputDecoration(
                        labelText: 'State',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 170,
                    child: TextField(
                      controller: pinCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Pincode',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 170,
                    child: TextField(
                      controller: clCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Credit Limit (INR)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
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
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final erp = context.read<ErpStore>();
                final messenger = ScaffoldMessenger.of(ctx);
                final ok = await erp.saveErpCustomer({
                  if (existing != null) 'id': existing.id,
                  'name': nameCtrl.text.trim(),
                  'firmName': firmCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'email': emailCtrl.text.trim(),
                  'gstin': gstinCtrl.text.trim().toUpperCase(),
                  'customerType': custType,
                  'address': addrCtrl.text.trim(),
                  'state': stateCtrl.text.trim(),
                  'pincode': pinCtrl.text.trim(),
                  'creditLimit': double.tryParse(clCtrl.text.trim()) ?? 0,
                });
                if (!ctx.mounted) return;
                // Only close on success — a failed save must leave every
                // typed field exactly as the user entered it.
                if (ok) Navigator.pop(ctx);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? UiMessages.saved('Customer & OTP account')
                          : UiMessages.saveFailedWhy(
                              'Customer',
                              detail: UiMessages.safeDetail(erp.lastError),
                            ),
                    ),
                  ),
                );
              },
              child: const Text('Save Customer'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    final rows = erp.erpCustomers.where((c) {
      if (_search.trim().isEmpty) return true;
      final q = _search.trim().toLowerCase();
      return c.name.toLowerCase().contains(q) ||
          c.phone.toLowerCase().contains(q) ||
          c.firmName.toLowerCase().contains(q) ||
          c.gstin.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBarWidget(
        title: 'Customers & B2B Retailers',
        centerTitle: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: () => _openCustomerDialog(context),
              icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
              label: const Text('+ Add Customer'),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 300,
                  child: TextField(
                    onChanged: (v) => setState(() => _search = v),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search, size: 18),
                      hintText:
                          'Search by customer name, firm, phone, or GSTIN...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                ExcelImportExportToolbar(
                  entityKey: 'erp_customers',
                  templateFilename: 'customers_template.xlsx',
                  exportFilename: 'customers_directory.xlsx',
                  sheetName: 'Customers',
                  headers: const [
                    'Name',
                    'Phone',
                    'Email',
                    'FirmName',
                    'GSTIN',
                    'CustomerType',
                    'Address',
                    'State',
                    'Pincode',
                  ],
                  exportRowsBuilder: () => rows
                      .map(
                        (c) => [
                          c.name,
                          c.phone,
                          c.email,
                          c.firmName,
                          c.gstin,
                          c.customerType,
                          c.address,
                          c.state,
                          c.pincode,
                        ],
                      )
                      .toList(),
                  onImported: erp.fetchErpCustomers,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                child: ErpDataTable(
                  emptyMessage:
                      'No customers added yet. Click "+ Add Customer" or import from Excel.',
                  columns: const [
                    DataColumn(label: Text('Name')),
                    DataColumn(label: Text('Mobile (OTP)')),
                    DataColumn(label: Text('Firm / Type')),
                    DataColumn(label: Text('GSTIN')),
                    DataColumn(label: Text('State / City')),
                    DataColumn(label: Text('Credit Limit')),
                    DataColumn(label: Text('Actions')),
                  ],
                  rows: rows
                      .map(
                        (c) => DataRow(
                          cells: [
                            DataCell(
                              Text(
                                c.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            DataCell(Text(c.phone)),
                            DataCell(
                              Text(
                                '${c.firmName.isEmpty ? "—" : c.firmName} (${c.customerType})',
                              ),
                            ),
                            DataCell(Text(c.gstin.isEmpty ? '—' : c.gstin)),
                            DataCell(
                              Text(
                                c.state.isEmpty
                                    ? '—'
                                    : '${c.state} ${c.pincode}',
                              ),
                            ),
                            DataCell(
                              Text('INR ${c.creditLimit.toStringAsFixed(0)}'),
                            ),
                            DataCell(
                              IconButton(
                                tooltip: 'Edit',
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                onPressed: () =>
                                    _openCustomerDialog(context, existing: c),
                              ),
                            ),
                          ],
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
