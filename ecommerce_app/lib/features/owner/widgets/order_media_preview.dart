import 'dart:math' as math;

import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../constants/api_constants.dart';
import '../../../core/models/erp_models.dart';
import '../../../core/services/binary_media_service.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';
import '../../../widgets/web_video_player.dart';

/// Opens a full-clarity zoomable gallery dialog for images and animated GIFs.
Future<void> openOrderImageLightbox(
  BuildContext context,
  List<String> rawUrls,
  int initialIndex, {
  String? title,
}) async {
  final urls = rawUrls
      .map(ApiConstants.resolveMediaUrl)
      .where((u) => u.isNotEmpty)
      .toList();
  if (urls.isEmpty) return;
  var index = initialIndex.clamp(0, urls.length - 1);

  await showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) => Dialog(
        backgroundColor: const Color(0xFF14110F),
        insetPadding: const EdgeInsets.all(16),
        child: SizedBox(
          width: math.min(1040.0, MediaQuery.sizeOf(ctx).width * 0.94),
          height: math.min(760.0, MediaQuery.sizeOf(ctx).height * 0.9),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                color: const Color(0xFF1D1613),
                child: Row(
                  children: [
                    const Icon(
                      Icons.photo_library_outlined,
                      color: Color(0xFFF3DFA2),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${title ?? 'Reference Media'} · ${index + 1} of ${urls.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (urls.length > 1) ...[
                      IconButton(
                        tooltip: 'Previous image',
                        color: Colors.white,
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () => setDlg(
                          () => index = (index - 1 + urls.length) % urls.length,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next image',
                        color: Colors.white,
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () => setDlg(
                          () => index = (index + 1) % urls.length,
                        ),
                      ),
                    ],
                    IconButton(
                      tooltip: 'Close',
                      color: Colors.white,
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 5.0,
                  child: Center(
                    child: Image.network(
                      urls[index],
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      loadingBuilder: (_, child, progress) => progress == null
                          ? child
                          : const Center(
                              child: CircularProgressIndicator(
                                color: Color(0xFFF3DFA2),
                              ),
                            ),
                      errorBuilder: (_, _, _) => const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.broken_image_outlined,
                            size: 56,
                            color: Colors.white54,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Could not load image',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (urls.length > 1)
                Container(
                  height: 82,
                  color: const Color(0xFF1D1613),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: urls.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => GestureDetector(
                      onTap: () => setDlg(() => index = i),
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: i == index
                                ? const Color(0xFFF3DFA2)
                                : Colors.white24,
                            width: i == index ? 2 : 1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.network(
                            urls[i],
                            fit: BoxFit.cover,
                            cacheWidth: BinaryMediaService.isAnimatedOrVector(
                              urls[i],
                            )
                                ? null
                                : 160,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Opens an interactive HTML5 video preview dialog.
Future<void> openOrderVideoDialog(
  BuildContext context,
  String rawUrl, {
  String title = 'Reference Video',
}) async {
  final resolved = ApiConstants.resolveMediaUrl(rawUrl);
  if (resolved.isEmpty) return;

  await showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (ctx) => Dialog(
      backgroundColor: const Color(0xFF14110F),
      insetPadding: const EdgeInsets.all(16),
      child: SizedBox(
        width: math.min(900.0, MediaQuery.sizeOf(ctx).width * 0.92),
        height: math.min(620.0, MediaQuery.sizeOf(ctx).height * 0.85),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: const Color(0xFF1D1613),
              child: Row(
                children: [
                  const Icon(
                    Icons.videocam_outlined,
                    color: Color(0xFFF3DFA2),
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    color: Colors.white,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: EmbeddedVideoPlayer(url: resolved, autoplay: true),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Full summary & media preview panel shown when linking a Customer Custom Order
/// to an ERP Workshop / Shop Order.
class CustomOrderAssignmentPreviewCard extends StatelessWidget {
  const CustomOrderAssignmentPreviewCard({super.key, required this.order});

  final CustomOrderModel order;

  String _fmtDate(DateTime? d) =>
      d == null ? 'Not set' : DateFormat('dd MMM yyyy').format(d.toLocal());

  @override
  Widget build(BuildContext context) {
    final allImages = order.items
        .expand((i) => i.designImages)
        .map(ApiConstants.resolveMediaUrl)
        .where((u) => u.isNotEmpty)
        .toList();
    final allVideos = order.items
        .expand((i) => i.designVideos)
        .map(ApiConstants.resolveMediaUrl)
        .where((u) => u.isNotEmpty)
        .toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF4FAF9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE0D1B8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Icon(
                Icons.design_services_outlined,
                size: 18,
                color: Color(0xFF4A0E17),
              ),
              Text(
                'Customer Order · ${order.customOrderNumber}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: Color(0xFF0D5C58),
                ),
              ),
              OrderLinkBadges(
                erpOrderNumber: order.erpOrderNumber,
                kaarigarOrderNumber: order.assignedShopOrderNumber ?? '',
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Customer: ${order.customerName}'
            '${order.customerPhone.isEmpty ? '' : ' (${order.customerPhone})'}'
            '  ·  Expected: ${_fmtDate(order.expectedDeliveryDate)}'
            '${order.revisedDeliveryDate != null ? '  ·  Revised: ${_fmtDate(order.revisedDeliveryDate)}' : ''}',
            style: const TextStyle(
              fontSize: 12,
              color: AppPalette.textSecondary,
            ),
          ),
          if ((order.reviewNotes ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Review Notes: ${order.reviewNotes}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ],
          const SizedBox(height: 10),
          for (var idx = 0; idx < order.items.length; idx++) ...[
            if (idx > 0) const SizedBox(height: 8),
            _CustomItemSpecTile(
              item: order.items[idx],
              index: idx,
            ),
          ],
          if (allImages.isNotEmpty || allVideos.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Attached Customer Media (${allImages.length} image(s) · ${allVideos.length} video(s))',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: Color(0xFF0D5C58),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < allImages.length; i++)
                  InkWell(
                    onTap: () => openOrderImageLightbox(
                      context,
                      allImages,
                      i,
                      title: order.customOrderNumber,
                    ),
                    borderRadius: BorderRadius.circular(8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        allImages[i],
                        width: 72,
                        height: 72,
                        filterQuality: FilterQuality.high,
                        cacheWidth: BinaryMediaService.isAnimatedOrVector(
                          allImages[i],
                        )
                            ? null
                            : 200,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: 72,
                          height: 72,
                          color: Colors.grey.shade200,
                          child: const Icon(Icons.broken_image_outlined),
                        ),
                      ),
                    ),
                  ),
                for (var i = 0; i < allVideos.length; i++)
                  OutlinedButton.icon(
                    onPressed: () => openOrderVideoDialog(
                      context,
                      allVideos[i],
                      title: '${order.customOrderNumber} · Video ${i + 1}',
                    ),
                    icon: const Icon(Icons.play_circle_outline, size: 18),
                    label: Text('Video ${i + 1}'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CustomItemSpecTile extends StatelessWidget {
  const _CustomItemSpecTile({required this.item, required this.index});
  final CustomOrderItem item;
  final int index;

  @override
  Widget build(BuildContext context) {
    final specs = <String>[
      if ((item.metal ?? '').isNotEmpty) item.metal!,
      if ((item.purity ?? '').isNotEmpty) item.purity!,
      if ((item.category ?? '').isNotEmpty) item.category!,
      if ((item.designReference ?? '').isNotEmpty) 'Ref: ${item.designReference}',
      if (item.grossWeightRangeLabel != null)
        'GW: ${item.grossWeightRangeLabel}',
      if (item.netWeightRangeLabel != null) 'NW: ${item.netWeightRangeLabel}',
      if ((item.stoneDetails ?? '').isNotEmpty)
        'Stone: ${item.stoneDetails}'
            '${item.stoneCount != null ? ' ×${item.stoneCount}' : ''}'
            '${item.stoneWeightGrams != null ? ' (${item.stoneWeightGrams}g)' : ''}',
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFDDE7E6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${index + 1}. ${item.itemName} (Qty: ${item.quantity})',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
          ),
          if (specs.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              specs.join(' · '),
              style: const TextStyle(
                fontSize: 11.5,
                color: AppPalette.textSecondary,
              ),
            ),
          ],
          if ((item.notes ?? '').isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              'Notes: ${item.notes}',
              style: const TextStyle(fontSize: 11.5),
            ),
          ],
        ],
      ),
    );
  }
}

/// Summary card shown in Workshop assignment when linking an existing
/// Customer Reserved / Custom ERP Order (`ErpCustomerOrderModel`).
class CustomerOrderAssignmentPreviewCard extends StatelessWidget {
  const CustomerOrderAssignmentPreviewCard({super.key, required this.order});

  final ErpCustomerOrderModel order;

  @override
  Widget build(BuildContext context) {
    final activeItems = order.items.where((i) => !i.cancelled).toList();
    final specNotes = (order.customSpec['notes'] ?? '').toString();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF4FAF9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE0D1B8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                'Customer Order · ${order.orderNumber}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: Color(0xFF0D5C58),
                ),
              ),
              if (order.linkedWorkshopOrderNumbers.isNotEmpty)
                Text(
                  'Linked ERP: ${order.linkedWorkshopOrderNumbers}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1B5E20),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Customer: ${order.customerName}'
            '${order.customerPhone.isEmpty ? '' : ' (${order.customerPhone})'}'
            '  ·  Total INR ${order.total.toStringAsFixed(2)}',
            style: const TextStyle(
              fontSize: 12,
              color: AppPalette.textSecondary,
            ),
          ),
          if (specNotes.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Notes: $specNotes', style: const TextStyle(fontSize: 12)),
          ],
          if (activeItems.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final it in activeItems)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• ${it.sku} — ${it.name} (${it.metal} ${it.purity}, Net ${it.netWeightGrams.toStringAsFixed(3)}g, Qty ${it.quantity})',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Streamlined 1-step dialog to convert an ERP Custom Customer Order directly
/// into an issued Workshop / Shop Order.
Future<void> openDirectShopOrderFromCustomerOrderDialog(
  BuildContext context,
  ErpCustomerOrderModel order, {
  void Function(String message)? onMessage,
}) async {
  final erp = context.read<ErpStore>();
  String? kaarigarId = erp.kaarigars.firstOrNull?.id;
  final metal = (order.customSpec['metal'] ?? '').toString();
  final purity = (order.customSpec['purity'] ?? '').toString();
  final notesCtrl = TextEditingController(
    text: (order.customSpec['notes'] ?? '').toString(),
  );
  final wtCtrl = TextEditingController(text: '0');
  bool saving = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        title: Text('Direct Shop Order · ${order.orderNumber}'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomerOrderAssignmentPreviewCard(order: order),
                const SizedBox(height: 14),
                SearchableComboBox<String>(
                  label: 'Assign Kaarigar *',
                  hint: 'Select kaarigar',
                  selectedValue: kaarigarId,
                  items: erp.kaarigars
                      .map(
                        (k) => ComboBoxItem(
                          value: k.id,
                          label: '${k.name} (${k.phone})',
                          badge: k.specialty,
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setDlg(() => kaarigarId = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: wtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText:
                        'Initial Metal Issued (g${metal.isEmpty ? '' : ' · $metal $purity'})',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Workshop Instructions',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.factory_outlined, size: 17),
            label: Text(saving ? 'Issuing…' : 'Issue Shop Order'),
            onPressed: saving || kaarigarId == null
                ? null
                : () async {
                    setDlg(() => saving = true);
                    final k = erp.kaarigars
                        .where((e) => e.id == kaarigarId)
                        .firstOrNull;
                    final wt = double.tryParse(wtCtrl.text.trim()) ?? 0;
                    final created = await erp.createWorkshopOrder(
                      customerOrderId: order.id,
                      customerName: order.customerName,
                      kaarigarId: kaarigarId!,
                      kaarigarName: k?.name ?? '',
                      metal: metal,
                      purity: purity,
                      dueDate: order.expectedDeliveryDate,
                      revisedDate: order.revisedDeliveryDate,
                      notes: notesCtrl.text.trim(),
                      materials: wt > 0
                          ? [
                              WorkshopMaterialModel(
                                kind: 'metal_bar',
                                materialName:
                                    '${metal.isEmpty ? 'Gold' : metal} $purity'
                                        .trim(),
                                purity: purity,
                                qtyCount: 1,
                                weightGrams: wt,
                              ),
                            ]
                          : const [],
                    );
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    final msg = created != null
                        ? UiMessages.created(
                            'Shop order ${created.orderNumber} for ${order.orderNumber}',
                          )
                        : (erp.lastError ??
                              UiMessages.createFailed('Shop order'));
                    if (onMessage != null) {
                      onMessage(msg);
                    } else if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(msg)),
                      );
                    }
                  },
          ),
        ],
      ),
    ),
  );
}

/// Shared 3-way order link badges (`ERP #`, `Customer #`, `Kaarigar WO #`)
/// shown exclusively inside ERP Owner/Admin views so staff can cross-reference
/// customer-facing IDs, internal ERP tracking IDs, and artisan bench lots.
class OrderLinkBadges extends StatelessWidget {
  const OrderLinkBadges({
    super.key,
    this.erpOrderNumber = '',
    this.customerOrderNumber = '',
    this.kaarigarOrderNumber = '',
  });

  final String erpOrderNumber;
  final String customerOrderNumber;
  final String kaarigarOrderNumber;

  @override
  Widget build(BuildContext context) {
    final erp = erpOrderNumber.trim();
    final cust = customerOrderNumber.trim();
    final wo = kaarigarOrderNumber.trim();
    if (erp.isEmpty && cust.isEmpty && wo.isEmpty) {
      return const SizedBox.shrink();
    }
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        if (erp.isNotEmpty)
          _OrderIdPill(
            prefix: 'ERP',
            value: erp,
            bgColor: const Color(0xFFFDF6E9),
            borderColor: const Color(0xFFC5A059),
            textColor: const Color(0xFF4A0E17),
          ),
        if (cust.isNotEmpty)
          _OrderIdPill(
            prefix: 'Customer',
            value: cust,
            bgColor: const Color(0xFFEFF3FB),
            borderColor: const Color(0xFF9FB5DF),
            textColor: const Color(0xFF1D3E7A),
          ),
        if (wo.isNotEmpty)
          _OrderIdPill(
            prefix: 'Kaarigar WO',
            value: wo,
            bgColor: const Color(0xFFE8F5E9),
            borderColor: const Color(0xFF81C784),
            textColor: const Color(0xFF1B5E20),
          ),
      ],
    );
  }
}

class _OrderIdPill extends StatelessWidget {
  const _OrderIdPill({
    required this.prefix,
    required this.value,
    required this.bgColor,
    required this.borderColor,
    required this.textColor,
  });

  final String prefix;
  final String value;
  final Color bgColor;
  final Color borderColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor, width: 0.8),
      ),
      child: SelectableText(
        '$prefix: $value',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
      ),
    );
  }
}
