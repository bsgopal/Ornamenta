import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../constants/api_constants.dart';
import '../../../core/models/erp_models.dart';
import '../../../core/services/binary_media_service.dart';
import '../../../core/services/universal_media_picker.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';
import '../widgets/erp_data_table.dart';
import '../widgets/excel_import_export_toolbar.dart';
import '../widgets/order_media_preview.dart';

/// Workshop Orders Screen: Issue raw metal bars/biscuits & raw stones to Kaarigars,
/// link optional Customer Custom Orders, and track real-time consumption & unstocked status.
class OwnerWorkshopScreen extends StatefulWidget {
  const OwnerWorkshopScreen({super.key});

  @override
  State<OwnerWorkshopScreen> createState() => _OwnerWorkshopScreenState();
}

class _OwnerWorkshopScreenState extends State<OwnerWorkshopScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final erp = context.read<ErpStore>();
      erp.fetchWorkshopOrders();
      erp.fetchKaarigars();
      erp.fetchCustomerOrders();
    });
  }

  Future<List<String>> _uploadMediaItems(List<PickedMediaItem> items) async {
    final urls = <String>[];
    for (final item in items) {
      final url = await BinaryMediaService.uploadBytes(
        item.bytes,
        item.name,
        contentType: item.contentType,
        isVideo: item.isVideo,
      );
      if (url.isNotEmpty) urls.add(url);
    }
    return urls;
  }

  void _openCreateWorkshopOrder(BuildContext context) {
    final erp = context.read<ErpStore>();
    final store = context.read<CommerceStore>();

    String? linkedSelectionKey;
    String? customerOrderId;
    String? customOrderId;
    CustomOrderModel? selectedCustomOrder;
    ErpCustomerOrderModel? selectedCustomerOrder;
    String customerName = '';
    String? kaarigarId = erp.kaarigars.firstOrNull?.id;
    String? metal = store.metals.firstOrNull?.name;
    String? purity = store.purities.firstOrNull?.karat;
    String? hsn = store.hsnCodes.firstOrNull?.code;
    final notesCtrl = TextEditingController();
    final materials = <WorkshopMaterialModel>[];
    final List<String> inheritedImages = [];
    final List<String> inheritedVideos = [];
    final List<PickedMediaItem> pickedImages = [];
    final List<PickedMediaItem> pickedVideos = [];
    bool submitting = false;
    DateTime? expectedDate;
    DateTime? revisedDate;

    final eligibleCustom = erp.convertibleCustomOrders;
    final eligibleCustomerOrders = erp.convertibleCustomerOrders;
    final linkItems = <ComboBoxItem<String>>[
      for (final co in eligibleCustom)
        ComboBoxItem(
          value: 'custom:${co.id}',
          label: '${co.customOrderNumber} — ${co.customerName}',
          badge: 'Custom',
        ),
      for (final o in eligibleCustomerOrders)
        ComboBoxItem(
          value: 'order:${o.id}',
          label: '${o.orderNumber} — ${o.customerName}',
          badge: o.orderKind,
        ),
    ];

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: const Text('Issue New Workshop Order'),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          actionsPadding: const EdgeInsets.fromLTRB(16, 8, 24, 16),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SectionHeader('Assignment'),
                  const SizedBox(height: 12),
                  SearchableComboBox<String>(
                    label: 'Kaarigar / Artisan *',
                    selectedValue: kaarigarId,
                    hint: 'Select kaarigar',
                    items: erp.kaarigars
                        .map((k) => ComboBoxItem(value: k.id, label: '${k.name} (${k.phone})', badge: k.specialty))
                        .toList(),
                    onChanged: (v) => setDlg(() => kaarigarId = v),
                  ),
                  const SizedBox(height: 16),
                  SearchableComboBox<String>(
                    label: 'Link Customer Custom Order (Optional)',
                    hint: linkItems.isEmpty
                        ? 'No pending unconverted customer orders'
                        : 'Select unconverted custom or customer order',
                    selectedValue: linkedSelectionKey,
                    items: linkItems,
                    onChanged: (v) {
                      setDlg(() {
                        linkedSelectionKey = v;
                        customerOrderId = null;
                        customOrderId = null;
                        selectedCustomOrder = null;
                        selectedCustomerOrder = null;
                        customerName = '';
                        inheritedImages.clear();
                        inheritedVideos.clear();
                        if (v != null && v.startsWith('custom:')) {
                          final cid = v.substring('custom:'.length);
                          final co = eligibleCustom.where((e) => e.id == cid).firstOrNull;
                          if (co != null) {
                            selectedCustomOrder = co;
                            customOrderId = co.id;
                            customerName = co.customerName;
                            final firstItem = co.items.firstOrNull;
                            if ((firstItem?.metal ?? '').isNotEmpty) {
                              metal = firstItem!.metal;
                            }
                            if ((firstItem?.purity ?? '').isNotEmpty) {
                              purity = firstItem!.purity;
                            }
                            expectedDate ??= co.expectedDeliveryDate;
                            revisedDate ??= co.revisedDeliveryDate;
                            inheritedImages.addAll(
                              co.items
                                  .expand((i) => i.designImages)
                                  .where((s) => s.trim().isNotEmpty),
                            );
                            inheritedVideos.addAll(
                              co.items
                                  .expand((i) => i.designVideos)
                                  .where((s) => s.trim().isNotEmpty),
                            );
                          }
                        } else if (v != null && v.startsWith('order:')) {
                          final oid = v.substring('order:'.length);
                          final m = eligibleCustomerOrders.where((e) => e.id == oid).firstOrNull;
                          if (m != null) {
                            selectedCustomerOrder = m;
                            customerOrderId = m.id;
                            customerName = m.customerName;
                            expectedDate ??= m.expectedDeliveryDate;
                            revisedDate ??= m.revisedDeliveryDate;
                          }
                        }
                      });
                    },
                  ),
                  if (selectedCustomOrder != null) ...[
                    const SizedBox(height: 14),
                    CustomOrderAssignmentPreviewCard(order: selectedCustomOrder!),
                  ] else if (selectedCustomerOrder != null) ...[
                    const SizedBox(height: 14),
                    CustomerOrderAssignmentPreviewCard(order: selectedCustomerOrder!),
                  ],
                  const SizedBox(height: 24),
                  _SectionHeader('Material Specification'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SearchableComboBox<String>(
                          label: 'Metal',
                          hint: 'Select metal',
                          selectedValue: metal,
                          items: store.metals.map((m) => ComboBoxItem(value: m.name, label: m.name)).toList(),
                          onChanged: (v) => setDlg(() => metal = v),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: SearchableComboBox<String>(
                          label: 'Purity',
                          hint: 'Select purity',
                          selectedValue: purity,
                          items: store.purities.map((p) => ComboBoxItem(value: p.karat, label: '${p.name} (${p.karat})')).toList(),
                          onChanged: (v) => setDlg(() => purity = v),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: SearchableComboBox<String>(
                          label: 'HSN Code',
                          hint: 'Select HSN',
                          selectedValue: hsn,
                          items: store.hsnCodes.map((h) => ComboBoxItem(value: h.code, label: '${h.code} (${h.gstPercent}%)')).toList(),
                          onChanged: (v) => setDlg(() => hsn = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _SectionHeader('Raw Materials Issued'),
                  const SizedBox(height: 8),
                  _MaterialList(
                    materials: materials,
                    onAdd: () => _showAddMaterialDialog(ctx, setDlg, materials, purity),
                    onRemove: (index) => setDlg(() => materials.removeAt(index)),
                  ),
                  const SizedBox(height: 24),
                  _SectionHeader('Delivery Schedule (Optional)'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _DatePickerButton(
                        label: expectedDate == null ? 'Expected date' : 'Expected ${_dateLabel(expectedDate!)}',
                        icon: Icons.event_outlined,
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 730)),
                            initialDate: expectedDate ?? DateTime.now().add(const Duration(days: 14)),
                          );
                          if (picked != null) setDlg(() => expectedDate = picked);
                        },
                      )),
                      const SizedBox(width: 16),
                      Expanded(child: _DatePickerButton(
                        label: revisedDate == null ? 'Revised date' : 'Revised ${_dateLabel(revisedDate!)}',
                        icon: Icons.update_outlined,
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 730)),
                            initialDate: revisedDate ?? expectedDate ?? DateTime.now().add(const Duration(days: 21)),
                          );
                          if (picked != null) setDlg(() => revisedDate = picked);
                        },
                      )),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _SectionHeader('Job Instructions'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Reference notes for kaarigar',
                      hintText: 'Special instructions, design references, quality notes...',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _SectionHeader('Reference Images & Videos (Optional)'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                          label: const Text('Add Images / GIFs'),
                          onPressed: () async {
                            final images = await UniversalMediaPicker.pick(
                              allowMultiple: true,
                              allowImages: true,
                              allowVideos: false,
                            );
                            if (images.isNotEmpty) {
                              setDlg(() => pickedImages.addAll(images));
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.videocam_outlined, size: 18),
                          label: const Text('Add Videos'),
                          onPressed: () async {
                            final videos = await UniversalMediaPicker.pick(
                              allowMultiple: true,
                              allowImages: false,
                              allowVideos: true,
                            );
                            if (videos.isNotEmpty) {
                              setDlg(() => pickedVideos.addAll(videos));
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  if (pickedImages.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: pickedImages.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final img = entry.value;
                        return Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(
                                img.bytes,
                                width: 80,
                                height: 80,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 2,
                              right: 2,
                              child: GestureDetector(
                                onTap: () => setDlg(() => pickedImages.removeAt(idx)),
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                                  child: const Icon(Icons.close, size: 14, color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ],
                  if (pickedVideos.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: pickedVideos.asMap().entries.map((entry) {
                        final idx = entry.key;
                        return Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                width: 80,
                                height: 80,
                                color: Colors.grey.shade200,
                                child: const Center(child: Icon(Icons.videocam, size: 30, color: Colors.grey)),
                              ),
                            ),
                            Positioned(
                              top: 2,
                              right: 2,
                              child: GestureDetector(
                                onTap: () => setDlg(() => pickedVideos.removeAt(idx)),
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                                  child: const Icon(Icons.close, size: 14, color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: submitting ? null : () async {
                if (kaarigarId == null || kaarigarId!.isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Please select a kaarigar')),
                  );
                  return;
                }
                if (materials.isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Add at least one material')),
                  );
                  return;
                }
                setDlg(() => submitting = true);
                final uploadedImages = await _uploadMediaItems(pickedImages);
                final uploadedVideos = await _uploadMediaItems(pickedVideos);
                final allImgs = [...inheritedImages, ...uploadedImages];
                final allVids = [...inheritedVideos, ...uploadedVideos];
                final k = erp.kaarigars.where((e) => e.id == kaarigarId).firstOrNull;
                final created = customOrderId != null
                    ? await erp.createWorkshopOrderFromCustomOrder(
                        customOrderId: customOrderId!,
                        kaarigarId: kaarigarId!,
                        kaarigarName: k?.name ?? '',
                        metal: metal ?? '',
                        purity: purity ?? '',
                        hsnCode: hsn ?? '',
                        dueDate: expectedDate,
                        revisedDate: revisedDate,
                        notes: notesCtrl.text.trim(),
                        materials: materials,
                        images: allImgs,
                        videos: allVids,
                      )
                    : await erp.createWorkshopOrder(
                        customerOrderId: customerOrderId,
                        customerName: customerName,
                        kaarigarId: kaarigarId!,
                        kaarigarName: k?.name ?? '',
                        metal: metal ?? '',
                        purity: purity ?? '',
                        hsnCode: hsn ?? '',
                        dueDate: expectedDate,
                        revisedDate: revisedDate,
                        notes: notesCtrl.text.trim(),
                        materials: materials,
                        images: allImgs,
                        videos: allVids,
                      );
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content: Text(
                      created != null
                          ? UiMessages.created('Workshop order ${created.orderNumber}')
                          : UiMessages.createFailed('Workshop order'),
                    ),
                  ),
                );
              },
              child: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Issue Workshop Order'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddMaterialDialog(BuildContext context, StateSetter setDlg, List<WorkshopMaterialModel> materials, String? purity) {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final wtCtrl = TextEditingController();
    String kind = 'metal_bar';

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setInner) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: const Text('Add Raw Material'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: kind,
                  decoration: const InputDecoration(labelText: 'Material Type', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'metal_bar', child: Text('Metal Bar / Biscuit')),
                    DropdownMenuItem(value: 'raw_stone', child: Text('Raw Stones / Gems')),
                  ],
                  onChanged: (v) => setInner(() => kind = v ?? 'metal_bar'),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Material Label *', border: OutlineInputBorder(), hintText: 'e.g., 22K Gold Biscuit, Uncut Diamond Lot'),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Pcs/Bars *', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextField(
                        controller: wtCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Weight (g) *', border: OutlineInputBorder(), hintText: 'e.g., 25.000'),
                      ),
                    ),
                  ],
                ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final wt = double.tryParse(wtCtrl.text.trim()) ?? 0;
                final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
                if (nameCtrl.text.trim().isEmpty || wt <= 0 || qty <= 0) return;
                setDlg(() {
                  materials.add(WorkshopMaterialModel(
                    kind: kind,
                    materialName: nameCtrl.text.trim(),
                    purity: purity ?? '',
                    qtyCount: qty,
                    weightGrams: wt,
                  ));
                });
                Navigator.pop(ctx);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  String _dateLabel(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  Future<void> _editSchedule(
    BuildContext context,
    WorkshopOrderModel order,
  ) async {
    DateTime? expectedDate = order.dueDate;
    DateTime? revisedDate = order.revisedDate;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Delivery dates · ${order.orderNumber}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _DatePickerButton(
                label: expectedDate == null ? 'Expected date (optional)' : 'Expected ${_dateLabel(expectedDate!)}',
                icon: Icons.event_outlined,
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                    initialDate: expectedDate ?? DateTime.now(),
                  );
                  if (picked != null) setDlg(() => expectedDate = picked);
                },
              ),
              const SizedBox(height: 12),
              _DatePickerButton(
                label: revisedDate == null ? 'Revised date (optional)' : 'Revised ${_dateLabel(revisedDate!)}',
                icon: Icons.update_outlined,
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                    initialDate: revisedDate ?? expectedDate ?? DateTime.now(),
                  );
                  if (picked != null) setDlg(() => revisedDate = picked);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save dates'),
            ),
          ],
        ),
      ),
    );
    if (saved != true || !context.mounted) return;
    final ok = await context.read<ErpStore>().updateWorkshopSchedule(
      orderId: order.id,
      expectedDate: expectedDate,
      revisedDate: revisedDate,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? UiMessages.updated('Delivery schedule')
              : UiMessages.updateFailed('Delivery schedule'),
        ),
      ),
    );
  }

  Future<void> _editWorkshopOrder(
    BuildContext context,
    WorkshopOrderModel order,
  ) async {
    final erp = context.read<ErpStore>();
    final store = context.read<CommerceStore>();

    WorkshopOrderStatus? status = WorkshopOrderStatus.fromName(order.status);
    String? kaarigarId = order.kaarigarId.isNotEmpty
        ? order.kaarigarId
        : erp.kaarigars.firstOrNull?.id;
    String? linkedSelectionKey;
    String? customerOrderId = order.customerOrderId;
    String? customOrderId = order.customOrderId;
    if ((customOrderId ?? '').isNotEmpty) {
      linkedSelectionKey = 'custom:$customOrderId';
    } else if ((customerOrderId ?? '').isNotEmpty) {
      linkedSelectionKey = 'order:$customerOrderId';
    }
    String customerName = order.customerName;
    String? metal = order.metal.isNotEmpty
        ? order.metal
        : store.metals.firstOrNull?.name;
    String? purity = order.purity.isNotEmpty
        ? order.purity
        : store.purities.firstOrNull?.karat;
    String? hsn = order.hsnCode.isNotEmpty
        ? order.hsnCode
        : store.hsnCodes.firstOrNull?.code;
    final materials = List<WorkshopMaterialModel>.from(order.materials);
    DateTime? dueDate = order.dueDate;
    DateTime? revisedDate = order.revisedDate;
    final notesCtrl = TextEditingController(text: order.notes);
    final List<String> existingImages = List<String>.from(order.images);
    final List<String> existingVideos = List<String>.from(order.videos);
    final List<PickedMediaItem> pickedImages = [];
    final List<PickedMediaItem> pickedVideos = [];

    final currentCustom = (customOrderId ?? '').isNotEmpty
        ? erp.customOrders.where((e) => e.id == customOrderId).firstOrNull
        : null;
    final currentCustomerOrder = (customerOrderId ?? '').isNotEmpty
        ? erp.customerOrders.where((e) => e.id == customerOrderId).firstOrNull
        : null;

    final linkItems = <ComboBoxItem<String>>[
      if (currentCustom != null)
        ComboBoxItem(
          value: 'custom:${currentCustom.id}',
          label: '${currentCustom.customOrderNumber} — ${currentCustom.customerName}',
          badge: 'Linked Custom',
        ),
      for (final co in erp.convertibleCustomOrders)
        if (co.id != currentCustom?.id)
          ComboBoxItem(
            value: 'custom:${co.id}',
            label: '${co.customOrderNumber} — ${co.customerName}',
            badge: 'Custom',
          ),
      if (currentCustomerOrder != null)
        ComboBoxItem(
          value: 'order:${currentCustomerOrder.id}',
          label: '${currentCustomerOrder.orderNumber} — ${currentCustomerOrder.customerName}',
          badge: 'Linked',
        ),
      for (final o in erp.convertibleCustomerOrders)
        if (o.id != currentCustomerOrder?.id)
          ComboBoxItem(
            value: 'order:${o.id}',
            label: '${o.orderNumber} — ${o.customerName}',
            badge: o.orderKind,
          ),
    ];

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final linkedLabel = order.customOrderNumber.isNotEmpty
              ? order.customOrderNumber
              : order.customerOrderNumber;
          final activeCustomPreview = customOrderId != null
              ? erp.customOrders.where((e) => e.id == customOrderId).firstOrNull
              : null;
          final activeOrderPreview = customerOrderId != null
              ? erp.customerOrders.where((e) => e.id == customerOrderId).firstOrNull
              : null;

          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Edit Workshop Order · ${order.orderNumber}'),
                if (order.erpOrderNumber.isNotEmpty || linkedLabel.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  OrderLinkBadges(
                    erpOrderNumber: order.erpOrderNumber,
                    customerOrderNumber: linkedLabel,
                  ),
                ],
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SectionHeader('Assignment & Status'),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: SearchableComboBox<String>(
                            label: 'Kaarigar / Artisan *',
                            selectedValue: kaarigarId,
                            hint: 'Select kaarigar',
                            items: erp.kaarigars
                                .map((k) => ComboBoxItem(value: k.id, label: '${k.name} (${k.phone})', badge: k.specialty))
                                .toList(),
                            onChanged: (v) => setDlg(() => kaarigarId = v),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: DropdownButtonFormField<WorkshopOrderStatus>(
                            value: status,
                            decoration: const InputDecoration(labelText: 'Order Status', border: OutlineInputBorder()),
                            items: WorkshopOrderStatus.values
                                .map((s) => DropdownMenuItem(value: s, child: Text(s.label)))
                                .toList(),
                            onChanged: (v) => setDlg(() => status = v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SearchableComboBox<String>(
                      label: 'Link Customer / Custom Order (Optional)',
                      hint: linkItems.isEmpty
                          ? 'No unconverted orders available'
                          : 'Select linked customer/custom order',
                      selectedValue: linkedSelectionKey,
                      items: linkItems,
                      onChanged: (v) {
                        setDlg(() {
                          linkedSelectionKey = v;
                          customerOrderId = null;
                          customOrderId = null;
                          if (v == null) {
                            customerName = '';
                          } else if (v.startsWith('custom:')) {
                            final cid = v.substring('custom:'.length);
                            final co = erp.customOrders.where((e) => e.id == cid).firstOrNull;
                            if (co != null) {
                              customOrderId = co.id;
                              customerName = co.customerName;
                            }
                          } else if (v.startsWith('order:')) {
                            final oid = v.substring('order:'.length);
                            final mo = erp.customerOrders.where((e) => e.id == oid).firstOrNull;
                            if (mo != null) {
                              customerOrderId = mo.id;
                              customerName = mo.customerName;
                            }
                          }
                        });
                      },
                    ),
                    if (activeCustomPreview != null) ...[
                      const SizedBox(height: 12),
                      CustomOrderAssignmentPreviewCard(order: activeCustomPreview),
                    ] else if (activeOrderPreview != null) ...[
                      const SizedBox(height: 12),
                      CustomerOrderAssignmentPreviewCard(order: activeOrderPreview),
                    ],
                    const SizedBox(height: 20),
                    _SectionHeader('Material Specification'),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: SearchableComboBox<String>(
                            label: 'Metal',
                            hint: 'Select metal',
                            selectedValue: metal,
                            items: store.metals.map((m) => ComboBoxItem(value: m.name, label: m.name)).toList(),
                            onChanged: (v) => setDlg(() => metal = v),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SearchableComboBox<String>(
                            label: 'Purity',
                            hint: 'Select purity',
                            selectedValue: purity,
                            items: store.purities.map((p) => ComboBoxItem(value: p.karat, label: '${p.name} (${p.karat})')).toList(),
                            onChanged: (v) => setDlg(() => purity = v),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SearchableComboBox<String>(
                            label: 'HSN Code',
                            hint: 'Select HSN',
                            selectedValue: hsn,
                            items: store.hsnCodes.map((h) => ComboBoxItem(value: h.code, label: '${h.code} (${h.gstPercent}%)')).toList(),
                            onChanged: (v) => setDlg(() => hsn = v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _SectionHeader('Raw Materials Issued (${materials.length})'),
                    const SizedBox(height: 8),
                    _MaterialList(
                      materials: materials,
                      onAdd: () => _showAddMaterialDialog(ctx, setDlg, materials, purity),
                      onRemove: (index) => setDlg(() => materials.removeAt(index)),
                    ),
                    const SizedBox(height: 20),
                    _SectionHeader('Delivery Schedule'),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _DatePickerButton(
                            label: dueDate == null ? 'Expected date (optional)' : 'Expected ${_dateLabel(dueDate!)}',
                            icon: Icons.event_outlined,
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                firstDate: DateTime(2020),
                                lastDate: DateTime.now().add(const Duration(days: 730)),
                                initialDate: dueDate ?? DateTime.now(),
                              );
                              if (picked != null) setDlg(() => dueDate = picked);
                            },
                          ),
                        ),
                        if (dueDate != null)
                          IconButton(
                            tooltip: 'Clear expected date',
                            icon: const Icon(Icons.clear),
                            onPressed: () => setDlg(() => dueDate = null),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _DatePickerButton(
                            label: revisedDate == null ? 'Revised date (optional)' : 'Revised ${_dateLabel(revisedDate!)}',
                            icon: Icons.update_outlined,
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                firstDate: DateTime(2020),
                                lastDate: DateTime.now().add(const Duration(days: 730)),
                                initialDate: revisedDate ?? dueDate ?? DateTime.now(),
                              );
                              if (picked != null) setDlg(() => revisedDate = picked);
                            },
                          ),
                        ),
                        if (revisedDate != null)
                          IconButton(
                            tooltip: 'Clear revised date',
                            icon: const Icon(Icons.clear),
                            onPressed: () => setDlg(() => revisedDate = null),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _SectionHeader('Notes'),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Workshop instructions / notes',
                        border: OutlineInputBorder(),
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _SectionHeader('Reference Images & Videos (Optional)'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                            label: const Text('Add Images / GIFs'),
                            onPressed: () async {
                              final images = await UniversalMediaPicker.pick(
                                allowMultiple: true,
                                allowImages: true,
                                allowVideos: false,
                              );
                              if (images.isNotEmpty) {
                                setDlg(() => pickedImages.addAll(images));
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.videocam_outlined, size: 18),
                            label: const Text('Add Videos'),
                            onPressed: () async {
                              final videos = await UniversalMediaPicker.pick(
                                allowMultiple: true,
                                allowImages: false,
                                allowVideos: true,
                              );
                              if (videos.isNotEmpty) {
                                setDlg(() => pickedVideos.addAll(videos));
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    if (existingImages.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('Existing Images:', style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: existingImages.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final imgUrl = ApiConstants.resolveMediaUrl(entry.value);
                          return Stack(
                            children: [
                              InkWell(
                                onTap: () => openOrderImageLightbox(
                                  ctx,
                                  existingImages,
                                  idx,
                                  title: order.orderNumber,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    imgUrl,
                                    width: 80,
                                    height: 80,
                                    filterQuality: FilterQuality.high,
                                    cacheWidth: BinaryMediaService.isAnimatedOrVector(imgUrl)
                                        ? null
                                        : 200,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      width: 80,
                                      height: 80,
                                      color: Colors.grey.shade200,
                                      child: const Icon(Icons.broken_image, color: Colors.grey),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: GestureDetector(
                                  onTap: () => setDlg(() => existingImages.removeAt(idx)),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                                    child: const Icon(Icons.close, size: 14, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ],
                    if (pickedImages.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('New Images:', style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: pickedImages.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final img = entry.value;
                          return Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.memory(
                                  img.bytes,
                                  width: 80,
                                  height: 80,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: GestureDetector(
                                  onTap: () => setDlg(() => pickedImages.removeAt(idx)),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                                    child: const Icon(Icons.close, size: 14, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ],
                    if (existingVideos.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('Existing Videos:', style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: existingVideos.asMap().entries.map((entry) {
                          final idx = entry.key;
                          return InputChip(
                            avatar: const Icon(Icons.play_circle_outline, size: 18),
                            label: Text('Video ${idx + 1}'),
                            onPressed: () => openOrderVideoDialog(
                              ctx,
                              existingVideos[idx],
                              title: '${order.orderNumber} · Video ${idx + 1}',
                            ),
                            onDeleted: () => setDlg(() => existingVideos.removeAt(idx)),
                          );
                        }).toList(),
                      ),
                    ],
                    if (pickedVideos.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('New Videos:', style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: pickedVideos.asMap().entries.map((entry) {
                          final idx = entry.key;
                          return Chip(
                            avatar: const Icon(Icons.videocam_outlined, size: 16),
                            label: Text(entry.value.name),
                            onDeleted: () => setDlg(() => pickedVideos.removeAt(idx)),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(
                onPressed: kaarigarId == null ? null : () => Navigator.pop(ctx, true),
                child: const Text('Save changes'),
              ),
            ],
          );
        },
      ),
    );

    if (saved != true || !context.mounted || kaarigarId == null) return;
    final uploadedImages = await _uploadMediaItems(pickedImages);
    final uploadedVideos = await _uploadMediaItems(pickedVideos);
    if (!context.mounted) return;
    final k = erp.kaarigars.where((e) => e.id == kaarigarId).firstOrNull;
    final ok = await erp.updateWorkshopOrder(
      orderId: order.id,
      status: status ?? WorkshopOrderStatus.fromName(order.status),
      kaarigarId: kaarigarId!,
      kaarigarName: k?.name,
      customerOrderId: customerOrderId,
      customOrderId: customOrderId,
      clearCustomerOrderLink: customerOrderId == null && order.customerOrderId != null,
      clearCustomOrderLink: customOrderId == null && order.customOrderId != null,
      customerName: customerName,
      metal: metal ?? '',
      purity: purity ?? '',
      hsnCode: hsn ?? '',
      dueDate: dueDate,
      revisedDate: revisedDate,
      clearDueDate: dueDate == null && order.dueDate != null,
      clearRevisedDate: revisedDate == null && order.revisedDate != null,
      notes: notesCtrl.text.trim(),
      materials: materials,
      images: [...existingImages, ...uploadedImages],
      videos: [...existingVideos, ...uploadedVideos],
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? UiMessages.updated('Workshop order')
              : (erp.lastError ?? UiMessages.updateFailed('Workshop order')),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    final canCreate =
        erp.isSuperAdmin ||
        erp.canAccess(isOwner: true, screen: 'workshop', action: 'create');
    final canEdit =
        erp.isSuperAdmin ||
        erp.canAccess(isOwner: true, screen: 'workshop', action: 'edit');
    return Scaffold(
      appBar: AppBarWidget(
        title: 'Workshop Orders & Raw Material Issuance',
        centerTitle: false,
        actions: [
          if (canCreate)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: FilledButton.icon(
                onPressed: () => _openCreateWorkshopOrder(context),
                icon: const Icon(Icons.add_task_outlined, size: 18),
                label: const Text('+ Issue Workshop Order'),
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
              entityKey: 'workshop_orders',
              templateFilename: 'workshop_orders_template.xlsx',
              exportFilename: 'workshop_orders.xlsx',
              sheetName: 'WorkshopOrders',
              headers: const ['KaarigarOrderNumber', 'ErpOrderNumber', 'CustomerOrderNumber', 'CustomerName', 'KaarigarName', 'Status', 'Metal', 'Purity', 'IssuedWtG', 'ConsumedWtG', 'ReturnedWtG', 'UnstockedItems'],
              exportRowsBuilder: () => erp.workshopOrders.map((o) => [
                o.orderNumber,
                o.erpOrderNumber,
                o.customOrderNumber.isNotEmpty ? o.customOrderNumber : o.customerOrderNumber,
                o.customerName, o.kaarigarName, o.status, o.metal, o.purity,
                o.issuedWeightGrams, o.consumedWeightGrams, o.returnedWeightGrams, o.unstockedCount,
              ]).toList(),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                child: ErpDataTable(
                  emptyMessage: 'No workshop orders issued yet. Create a Kaarigar first, then click "+ Issue Workshop Order".',
                  columns: const [
                    DataColumn(label: Text('ERP WO #')),
                    DataColumn(label: Text('Customer / Linked Order #')),
                    DataColumn(label: Text('Kaarigar')),
                    DataColumn(label: Text('Metal · Purity')),
                    DataColumn(label: Text('Issued (g)')),
                    DataColumn(label: Text('Consumed (g)')),
                    DataColumn(label: Text('Returned (g)')),
                    DataColumn(label: Text('Unstocked Items')),
                    DataColumn(label: Text('Expected')),
                    DataColumn(label: Text('Revised')),
                    DataColumn(label: Text('Status')),
                    DataColumn(label: Text('Actions')),
                  ],
                  rows: erp.workshopOrders.map((o) {
                    final linkedNo = o.customOrderNumber.isNotEmpty
                        ? o.customOrderNumber
                        : o.customerOrderNumber;
                    return DataRow(cells: [
                      DataCell(
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SelectableText(
                              o.orderNumber,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            if (o.erpOrderNumber.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              OrderLinkBadges(
                                erpOrderNumber: o.erpOrderNumber,
                              ),
                            ],
                          ],
                        ),
                      ),
                      DataCell(
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              o.customerName.isEmpty ? 'Stock Lot' : o.customerName,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                            ),
                            if (linkedNo.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              OrderLinkBadges(
                                customerOrderNumber: linkedNo,
                              ),
                            ],
                          ],
                        ),
                      ),
                      DataCell(Text(o.kaarigarName)),
                      DataCell(Text('${o.metal} · ${o.purity}')),
                      DataCell(Text(o.issuedWeightGrams.toStringAsFixed(3))),
                      DataCell(Text(o.consumedWeightGrams.toStringAsFixed(3))),
                      DataCell(Text(o.returnedWeightGrams.toStringAsFixed(3))),
                      DataCell(Chip(
                        label: Text('${o.unstockedCount} waiting for Stock', style: const TextStyle(fontSize: 11)),
                        backgroundColor: o.unstockedCount > 0 ? Colors.amber.shade100 : Colors.grey.shade100,
                      )),
                      DataCell(Text(o.dueDate == null ? '—' : _dateLabel(o.dueDate!.toLocal()))),
                      DataCell(Text(o.revisedDate == null ? '—' : _dateLabel(o.revisedDate!.toLocal()))),
                      DataCell(Chip(label: Text(o.status.toUpperCase(), style: const TextStyle(fontSize: 11)))),
                      DataCell(Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (canEdit) ...[
                            IconButton(
                              tooltip: 'Edit all workshop order fields',
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              onPressed: () => _editWorkshopOrder(context, o),
                            ),
                            IconButton(
                              tooltip: 'Edit expected and revised dates',
                              icon: const Icon(Icons.edit_calendar_outlined, size: 18),
                              onPressed: () => _editSchedule(context, o),
                            ),
                          ],
                        ],
                      )),
                    ]);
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary));
  }
}

class _DatePickerButton extends StatelessWidget {
  const _DatePickerButton({required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}

class _MaterialList extends StatelessWidget {
  const _MaterialList({required this.materials, required this.onAdd, required this.onRemove});
  final List<WorkshopMaterialModel> materials;
  final VoidCallback onAdd;
  final void Function(int) onRemove;

  @override
  Widget build(BuildContext context) {
    if (materials.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('No materials added yet', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: onAdd, icon: const Icon(Icons.add, size: 18), label: const Text('Add First Material')),
        ],
      );
    }
    return Column(
      children: [
        for (int i = 0; i < materials.length; i++)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              dense: true,
              leading: CircleAvatar(radius: 14, child: Text('${i + 1}', style: const TextStyle(fontSize: 11))),
              title: Text(materials[i].materialName, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${materials[i].kind == 'metal_bar' ? 'Metal' : 'Stone'} · Qty: ${materials[i].qtyCount} · ${materials[i].weightGrams.toStringAsFixed(3)} g'),
              trailing: IconButton(icon: const Icon(Icons.delete_outline, size: 18), onPressed: () => onRemove(i), tooltip: 'Remove'),
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: onAdd, icon: const Icon(Icons.add, size: 18), label: const Text('Add Another Material')),
      ],
    );
  }
}
