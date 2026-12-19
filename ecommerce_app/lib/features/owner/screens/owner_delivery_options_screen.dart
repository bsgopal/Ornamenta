import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';
import '../widgets/erp_data_table.dart';

/// Delivery Options Management Screen: Owner can create, edit, delete delivery options
class OwnerDeliveryOptionsScreen extends StatefulWidget {
  const OwnerDeliveryOptionsScreen({super.key});

  @override
  State<OwnerDeliveryOptionsScreen> createState() => _OwnerDeliveryOptionsScreenState();
}

class _OwnerDeliveryOptionsScreenState extends State<OwnerDeliveryOptionsScreen> {
  final _iconOptions = [
    'local_shipping',
    'delivery_dining',
    'airport_shuttle',
    'two_wheeler',
    'pedal_bike',
    'electric_bike',
    'local_shipping_outlined',
    'delivery_dining_outlined',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ErpStore>().fetchDeliveryOptions();
    });
  }

  void _openDialog({DeliveryOptionModel? existing}) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final daysMinCtrl = TextEditingController(text: existing?.daysMin.toString() ?? '1');
    final daysMaxCtrl = TextEditingController(text: existing?.daysMax.toString() ?? '3');
    final feeCtrl = TextEditingController(text: existing?.baseFee.toString() ?? '0');
    final freeThresholdCtrl = TextEditingController(text: existing?.freeShippingThreshold.toString() ?? '5000');
    final sortOrderCtrl = TextEditingController(text: existing?.sortOrder.toString() ?? '0');
    String selectedIcon = existing?.iconName ?? 'local_shipping';
    bool isActive = existing?.isActive ?? true;
    bool isDefault = existing?.isDefault ?? false;
    bool saving = false;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(existing == null ? 'Create Delivery Option' : 'Edit Delivery Option: ${existing.name}'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name *', border: OutlineInputBorder(), hintText: 'e.g., Standard Delivery')),
                  const SizedBox(height: 12),
                  TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description *', border: OutlineInputBorder(), hintText: 'e.g., Insured vault courier · In 3-5 business days'), maxLines: 2),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: daysMinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Min Days *', border: OutlineInputBorder()))),
                      const SizedBox(width: 12),
                      Expanded(child: TextField(controller: daysMaxCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Max Days *', border: OutlineInputBorder()))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: feeCtrl, keyboardType: TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Base Fee (₹) *', border: OutlineInputBorder(), hintText: '0 for free'))),
                      const SizedBox(width: 12),
                      Expanded(child: TextField(controller: freeThresholdCtrl, keyboardType: TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Free Shipping Threshold (₹) *', border: OutlineInputBorder(), hintText: 'Order value for free shipping'))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: sortOrderCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sort Order', border: OutlineInputBorder()))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Icon Selector
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Icon', style: TextStyle(fontWeight: FontWeight.w500)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _iconOptions.map((icon) => GestureDetector(
                          onTap: () => setDlg(() => selectedIcon = icon),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border.all(color: selectedIcon == icon ? Theme.of(ctx).colorScheme.primary : Theme.of(ctx).colorScheme.outline, width: selectedIcon == icon ? 2 : 1),
                              borderRadius: BorderRadius.circular(8),
                              color: selectedIcon == icon ? Theme.of(ctx).colorScheme.primaryContainer : null,
                            ),
                            child: Icon(
                              _getIconData(icon),
                              color: selectedIcon == icon ? Theme.of(ctx).colorScheme.primary : Theme.of(ctx).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        )).toList(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    value: isActive,
                    onChanged: (v) => setDlg(() => isActive = v ?? true),
                    title: const Text('Active'),
                    contentPadding: EdgeInsets.zero,
                  ),
                  CheckboxListTile(
                    value: isDefault,
                    onChanged: (v) => setDlg(() => isDefault = v ?? false),
                    title: const Text('Default (selected by default at checkout)'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: saving ? null : () async {
                if (nameCtrl.text.trim().isEmpty || descCtrl.text.trim().isEmpty) return;
                final daysMin = int.tryParse(daysMinCtrl.text.trim()) ?? 1;
                final daysMax = int.tryParse(daysMaxCtrl.text.trim()) ?? 3;
                final fee = double.tryParse(feeCtrl.text.trim()) ?? 0;
                final freeThreshold = double.tryParse(freeThresholdCtrl.text.trim()) ?? 0;
                final sortOrder = int.tryParse(sortOrderCtrl.text.trim()) ?? 0;
                if (daysMin < 0 || daysMax < daysMin || fee < 0 || freeThreshold < 0) return;

                setDlg(() => saving = true);
                try {
                  final result = await context.read<ErpStore>().saveDeliveryOption(
                    id: existing?.id,
                    name: nameCtrl.text.trim(),
                    description: descCtrl.text.trim(),
                    daysMin: daysMin,
                    daysMax: daysMax,
                    baseFee: fee,
                    freeShippingThreshold: freeThreshold,
                    isActive: isActive,
                    isDefault: isDefault,
                    sortOrder: sortOrder,
                    iconName: selectedIcon,
                  );
                  if (!ctx.mounted) return;
                  if (result != null) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(existing == null ? UiMessages.created('Delivery option') : UiMessages.saved('Delivery option'))),
                    );
                  } else {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text(existing == null ? UiMessages.createFailed('Delivery option') : UiMessages.saveFailed('Delivery option'))),
                    );
                  }
                } catch (e) {
                  if (!ctx.mounted) return;
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Error: $e')));
                } finally {
                  if (ctx.mounted) setDlg(() => saving = false);
                }
              },
              child: saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(existing == null ? 'Create' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(ErpStore erp, DeliveryOptionModel option) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Delivery Option'),
        content: Text('Are you sure you want to delete "${option.name}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await erp.deleteDeliveryOption(option.id);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: ok ? null : Colors.red.shade800,
                  content: Text(
                    ok
                        ? UiMessages.removed('Delivery option')
                        : (erp.lastError ?? UiMessages.removeFailed('Delivery option')),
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

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    final scheme = Theme.of(context).colorScheme;

    final activeOptions = erp.deliveryOptions.where((o) => o.isActive).toList();
    final inactiveOptions = erp.deliveryOptions.where((o) => !o.isActive).toList();

    return Scaffold(
      appBar: AppBarWidget(
        title: 'Delivery Options',
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: _openDialog,
            tooltip: 'Add Delivery Option',
          ),
        ],
      ),
      body: erp.deliveryOptions.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.local_shipping_outlined, size: 64, color: scheme.onSurfaceVariant),
                  const SizedBox(height: 16),
                  Text('No Delivery Options', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Text('Create delivery options for customer checkout', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Create Delivery Option'),
                    onPressed: _openDialog,
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (activeOptions.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('Active Options', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: scheme.primary)),
                  ),
                  ...activeOptions.map((option) => _DeliveryOptionCard(
                    option: option,
                    onEdit: () => _openDialog(existing: option),
                    onDelete: () => _confirmDelete(erp, option),
                  )),
                  const SizedBox(height: 16),
                ],
                if (inactiveOptions.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('Inactive Options', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: scheme.onSurfaceVariant)),
                  ),
                  ...inactiveOptions.map((option) => _DeliveryOptionCard(
                    option: option,
                    onEdit: () => _openDialog(existing: option),
                    onDelete: () => _confirmDelete(erp, option),
                  )),
                ],
              ],
            ),
    );
  }
}

class _DeliveryOptionCard extends StatelessWidget {
  const _DeliveryOptionCard({
    required this.option,
    required this.onEdit,
    required this.onDelete,
  });

  final DeliveryOptionModel option;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: option.isDefault ? scheme.primaryContainer : scheme.surfaceContainerHighest,
          child: Icon(
            _getIconData(option.iconName),
            color: option.isDefault ? scheme.primary : scheme.onSurfaceVariant,
          ),
        ),
        title: Row(
          children: [
            Expanded(child: Text(option.name, style: const TextStyle(fontWeight: FontWeight.w600))),
            if (option.isDefault)
              Chip(
                label: const Text('DEFAULT', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700)),
                backgroundColor: scheme.primaryContainer,
                labelStyle: TextStyle(color: scheme.primary),
                visualDensity: VisualDensity.compact,
              ),
            if (!option.isActive)
              Chip(
                label: const Text('INACTIVE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white)),
                backgroundColor: Colors.grey,
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(option.description, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.access_time, size: 12, color: scheme.onSurfaceVariant),
                const SizedBox(width: 4),
                Text(option.etaLabel, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                const SizedBox(width: 16),
                Icon(Icons.payments, size: 12, color: scheme.onSurfaceVariant),
                const SizedBox(width: 4),
                Text(option.feeLabel, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                if (option.freeShippingThreshold > 0) ...[
                  const SizedBox(width: 16),
                  Icon(Icons.celebration, size: 12, color: Colors.green),
                  const SizedBox(width: 4),
                  Text('Free over ₹${option.freeShippingThreshold.toStringAsFixed(0)}', style: const TextStyle(fontSize: 12, color: Colors.green)),
                ],
              ],
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(icon: const Icon(Icons.edit_outlined), onPressed: onEdit, tooltip: 'Edit'),
            IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: onDelete, tooltip: 'Delete'),
          ],
        ),
        onTap: onEdit,
      ),
    );
  }
}

IconData _getIconData(String name) {
  switch (name) {
    case 'local_shipping': return Icons.local_shipping;
    case 'delivery_dining': return Icons.delivery_dining;
    case 'airport_shuttle': return Icons.airport_shuttle;
    case 'two_wheeler': return Icons.two_wheeler;
    case 'pedal_bike': return Icons.pedal_bike;
    case 'electric_bike': return Icons.electric_bike;
    case 'local_shipping_outlined': return Icons.local_shipping_outlined;
    case 'delivery_dining_outlined': return Icons.delivery_dining_outlined;
    default: return Icons.local_shipping;
  }
}