import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';
import '../widgets/erp_data_table.dart';
import '../widgets/excel_import_export_toolbar.dart';

class OwnerStaffScreen extends StatefulWidget {
  const OwnerStaffScreen({super.key});

  @override
  State<OwnerStaffScreen> createState() => _OwnerStaffScreenState();
}

class _OwnerStaffScreenState extends State<OwnerStaffScreen> {
  static const _screens = <(String key, String label)>[
    ('storefront', 'Customer Storefront'),
    ('masters', 'Master Data Hub'),
    ('products', 'Stock / Inventory & Add'),
    ('gold_rate', 'Daily Metal Rates'),
    ('orders', 'Customer Orders & Reservations'),
    ('custom_orders', 'Custom Design Orders'),
    ('customers', 'Customer Directory'),
    ('billing', 'Billing / POS'),
    ('returns', 'Sales Returns'),
    ('workshop', 'Workshop & Kaarigars'),
    ('reports', 'Analytics & Reports'),
    ('company', 'Company Settings'),
    ('sku_settings', 'SKU & Batch Rules'),
    ('staff', 'Staff & RBAC'),
    ('invoices', 'Invoice Studio'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ErpStore>().fetchStaffPermissions();
    });
  }

  Map<String, Map<String, bool>> _defaultPerms({bool full = false}) {
    return {
      for (final s in _screens)
        s.$1: {
          'view': full,
          'create': full && s.$1 != 'storefront',
          'edit': full && s.$1 != 'storefront',
          'delete': false,
        },
    };
  }

  void _openStaffEditor(
    BuildContext context, {
    StaffPermissionProfileModel? existing,
  }) {
    final nameCtrl = TextEditingController(text: existing?.userName ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final branchCtrl = TextEditingController(text: existing?.branchFloor ?? '');
    String roleLabel = existing?.roleLabel.isNotEmpty == true
        ? existing!.roleLabel
        : 'Sales Staff';
    bool isActive = existing?.isActive ?? true;
    final perms = _defaultPerms();
    if (existing != null) {
      for (final e in existing.permissions.entries) {
        perms[e.key] = Map<String, bool>.from(e.value);
      }
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(
            existing == null
                ? 'Enrol Staff & Assign Permissions'
                : 'Edit Staff: ${existing.userName}',
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780, maxHeight: 540),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: 220,
                        child: TextField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Staff Name *',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 200,
                        child: TextField(
                          controller: phoneCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Mobile (OTP Login) *',
                            hintText: '+91...',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 220,
                        child: TextField(
                          controller: emailCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Email (Optional)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 180,
                        child: Builder(
                          builder: (context) {
                            final colors = Theme.of(context).colorScheme;
                            return Theme(
                              data: Theme.of(context).copyWith(
                                hoverColor: colors.secondaryContainer,
                                highlightColor: colors.secondaryContainer,
                              ),
                              child: DropdownButtonFormField<String>(
                                value: roleLabel,
                                style: TextStyle(color: colors.onSurface),
                                dropdownColor: colors.surface,
                                decoration: const InputDecoration(
                                  labelText: 'Role Title',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'Store Manager',
                                    child: Text('Store Manager'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Accountant',
                                    child: Text('Accountant'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Sales Staff',
                                    child: Text('Sales Staff'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Inventory Clerk',
                                    child: Text('Inventory Clerk'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Workshop Supervisor',
                                    child: Text('Workshop Supervisor'),
                                  ),
                                ],
                                onChanged: (v) => setDlg(
                                  () => roleLabel = v ?? 'Sales Staff',
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      SizedBox(
                        width: 200,
                        child: TextField(
                          controller: branchCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Assigned Floor / Branch',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Checkbox(
                            value: isActive,
                            onChanged: (v) =>
                                setDlg(() => isActive = v ?? true),
                          ),
                          const Text('Active Login'),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Per-Screen CRUD Permission Matrix',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: () => setDlg(() {
                              for (final k in perms.keys) {
                                perms[k] = {
                                  'view': true,
                                  'create': true,
                                  'edit': true,
                                  'delete': true,
                                };
                              }
                            }),
                            child: const Text('Grant All'),
                          ),
                          TextButton(
                            onPressed: () => setDlg(() {
                              for (final k in perms.keys) {
                                perms[k] = {
                                  'view': false,
                                  'create': false,
                                  'edit': false,
                                  'delete': false,
                                };
                              }
                            }),
                            child: const Text('Clear All'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Divider(),
                  Table(
                    border: TableBorder.all(color: Colors.grey.shade200),
                    columnWidths: const {
                      0: FlexColumnWidth(2.6),
                      1: FixedColumnWidth(72),
                      2: FixedColumnWidth(72),
                      3: FixedColumnWidth(72),
                      4: FixedColumnWidth(72),
                    },
                    children: [
                      const TableRow(
                        decoration: BoxDecoration(color: Color(0xFFF6F4F0)),
                        children: [
                          Padding(
                            padding: EdgeInsets.all(8),
                            child: Text(
                              'ERP Screen',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          Center(
                            child: Padding(
                              padding: EdgeInsets.all(8),
                              child: Text(
                                'View',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                          Center(
                            child: Padding(
                              padding: EdgeInsets.all(8),
                              child: Text(
                                'Create',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                          Center(
                            child: Padding(
                              padding: EdgeInsets.all(8),
                              child: Text(
                                'Edit',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                          Center(
                            child: Padding(
                              padding: EdgeInsets.all(8),
                              child: Text(
                                'Delete',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      for (final scr in _screens)
                        TableRow(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 10,
                              ),
                              child: Text(
                                scr.$2,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            for (final act in const [
                              'view',
                              'create',
                              'edit',
                              'delete',
                            ])
                              Center(
                                child: Checkbox(
                                  value: perms[scr.$1]?[act] == true,
                                  onChanged: (v) => setDlg(() {
                                    perms[scr.$1] ??= {};
                                    perms[scr.$1]![act] = v ?? false;
                                  }),
                                ),
                              ),
                          ],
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
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    phoneCtrl.text.trim().isEmpty)
                  return;
                final ok = await context.read<ErpStore>().upsertStaffProfile(
                  userId: existing?.userId,
                  userName: nameCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                  email: emailCtrl.text.trim(),
                  roleLabel: roleLabel,
                  branchFloor: branchCtrl.text.trim(),
                  isActive: isActive,
                  permissions: perms,
                );
                if (!ctx.mounted) return;
                // Keep the dialog (and every typed field) open when the save
                // fails so nothing the user entered is lost.
                if (ok) Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? UiMessages.saved('Staff account & permissions')
                          : UiMessages.saveFailed('Staff account'),
                    ),
                  ),
                );
              },
              child: const Text('Save Staff'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    final canManageStaff =
        erp.isSuperAdmin ||
        erp.canAccess(isOwner: true, screen: 'staff', action: 'edit');
    return Scaffold(
      appBar: AppBarWidget(
        title: 'Staff Management & Per-Screen CRUD RBAC',
        centerTitle: false,
        actions: [
          if (canManageStaff)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: FilledButton.icon(
                onPressed: () => _openStaffEditor(context),
                icon: const Icon(Icons.person_add_outlined, size: 18),
                label: const Text('+ Enrol Staff'),
              ),
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF6EE),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE0D1B8)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.admin_panel_settings_outlined, size: 18, color: Color(0xFF4A0E17)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      erp.isSuperAdmin
                          ? 'Super Admin Access Active — you hold unrestricted access across all ERP, Orders, Workshop, Billing & Master modules and control staff CRUD grants below.'
                          : 'Role-Based Access Control — Super Admin grants explicit View / Create / Edit / Delete permissions per screen.',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF380B13)),
                    ),
                  ),
                ],
              ),
            ),
            ExcelImportExportToolbar(
              entityKey: 'staff',
              templateFilename: 'staff_template.xlsx',
              exportFilename: 'staff_directory.xlsx',
              sheetName: 'Staff',
              headers: const [
                'Name',
                'Phone',
                'Email',
                'RoleLabel',
                'BranchFloor',
              ],
              exportRowsBuilder: () => erp.staffProfiles
                  .map(
                    (s) => [
                      s.userName,
                      s.phone,
                      s.email,
                      s.roleLabel,
                      s.branchFloor,
                    ],
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                child: ErpDataTable(
                  emptyMessage:
                      'No staff members created yet. Click "+ Enrol Staff" to provision OTP login + CRUD permissions.',
                  columns: const [
                    DataColumn(label: Text('Name')),
                    DataColumn(label: Text('Mobile (OTP)')),
                    DataColumn(label: Text('Role')),
                    DataColumn(label: Text('Floor / Branch')),
                    DataColumn(label: Text('Permissions')),
                    DataColumn(label: Text('Status')),
                    DataColumn(label: Text('Actions')),
                  ],
                  rows: erp.staffProfiles.map((s) {
                    final viewCount = s.permissions.values
                        .where((m) => m['view'] == true)
                        .length;
                    return DataRow(
                      cells: [
                        DataCell(
                          Text(
                            s.userName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(Text(s.phone)),
                        DataCell(Text(s.roleLabel)),
                        DataCell(
                          Text(s.branchFloor.isEmpty ? '—' : s.branchFloor),
                        ),
                        DataCell(Text('$viewCount/${_screens.length} screens')),
                        DataCell(
                          Chip(
                            label: Text(
                              s.isActive ? 'Active' : 'Disabled',
                              style: const TextStyle(fontSize: 11),
                            ),
                            backgroundColor: s.isActive
                                ? Colors.green.shade50
                                : Colors.red.shade50,
                          ),
                        ),
                        DataCell(
                          canManageStaff
                              ? IconButton(
                                  tooltip: 'Edit Permissions',
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  onPressed: () =>
                                      _openStaffEditor(context, existing: s),
                                )
                              : const Text('—'),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
