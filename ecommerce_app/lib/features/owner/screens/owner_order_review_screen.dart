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
import '../widgets/order_media_preview.dart';

/// Customer Order & Custom Design Review Screen:
/// - Proper ERP table layout with Customer Name, Specs, Media counts, Dates, & Actions
/// - Full-detail slide/modal panel for inspecting every custom item + full-clarity
///   interactive image/GIF lightbox & embedded video playback
/// - Approve / Reject / Convert to Shop Order (hiding already-converted custom orders)
class OwnerOrderReviewScreen extends StatefulWidget {
  const OwnerOrderReviewScreen({super.key});

  @override
  State<OwnerOrderReviewScreen> createState() => _OwnerOrderReviewScreenState();
}

class _OwnerOrderReviewScreenState extends State<OwnerOrderReviewScreen> {
  String _filterStatus = 'custom_requests';
  String _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final erp = context.read<ErpStore>();
      erp.fetchCustomerOrders();
      erp.fetchCustomOrders();
      erp.fetchWorkshopOrders();
      erp.fetchKaarigars();
      erp.checkDeliveryDueAlerts(broadcast: false);
    });
  }

  String _fmtDate(DateTime? dt) =>
      dt == null ? '—' : DateFormat('dd MMM yyyy').format(dt.toLocal());

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _openFullImageGallery(
    BuildContext context,
    List<String> rawUrls,
    int initialIndex,
  ) {
    final urls = rawUrls
        .map(ApiConstants.resolveMediaUrl)
        .where((u) => u.isNotEmpty)
        .toList();
    if (urls.isEmpty) return;
    var index = initialIndex.clamp(0, urls.length - 1);

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => Dialog(
          backgroundColor: const Color(0xFF14110F),
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: math.min(1040.0, MediaQuery.sizeOf(ctx).width * 0.94),
            height: math.min(760.0, MediaQuery.sizeOf(ctx).height * 0.90),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  color: const Color(0xFF231814),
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
                          'Design Media Preview · ${index + 1} of ${urls.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      if (urls.length > 1) ...[
                        IconButton(
                          tooltip: 'Previous',
                          icon: const Icon(
                            Icons.chevron_left_rounded,
                            color: Colors.white,
                          ),
                          onPressed: index > 0
                              ? () => setDlg(() => index -= 1)
                              : null,
                        ),
                        IconButton(
                          tooltip: 'Next',
                          icon: const Icon(
                            Icons.chevron_right_rounded,
                            color: Colors.white,
                          ),
                          onPressed: index < urls.length - 1
                              ? () => setDlg(() => index += 1)
                              : null,
                        ),
                      ],
                      IconButton(
                        tooltip: 'Close',
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 5.0,
                    child: Center(
                      child: Image.network(
                        urls[index],
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return const Center(
                            child: CircularProgressIndicator(
                              color: Color(0xFFF3DFA2),
                            ),
                          );
                        },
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
                                      urls[i])
                                  ? null
                                  : 180,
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

  void _openFullVideoDialog(BuildContext context, String rawUrl, String title) {
    final url = ApiConstants.resolveMediaUrl(rawUrl);
    if (url.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF14110F),
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: math.min(960.0, MediaQuery.sizeOf(ctx).width * 0.92),
          height: math.min(620.0, MediaQuery.sizeOf(ctx).height * 0.85),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                color: const Color(0xFF231814),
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
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              Expanded(child: EmbeddedVideoPlayer(url: url, autoplay: true)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openConvertCustomOrderDialog(CustomOrderModel order) async {
    final erp = context.read<ErpStore>();
    if (order.isConverted) {
      _showMessage(
        '${order.customOrderNumber} has already been converted to a shop order.',
      );
      return;
    }
    String? kaarigarId = erp.kaarigars.firstOrNull?.id;
    DateTime? expectedDate = order.expectedDeliveryDate;
    DateTime? revisedDate = order.revisedDeliveryDate;
    final notesCtrl = TextEditingController(
      text: order.items
          .map(
            (it) =>
                '${it.itemName} (x${it.quantity})'
                '${it.grossWeightRangeLabel != null ? ' GW:${it.grossWeightRangeLabel}' : ''}'
                '${it.netWeightRangeLabel != null ? ' NW:${it.netWeightRangeLabel}' : ''}',
          )
          .join('; '),
    );
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(
            'Create Shop Order · ${order.customOrderNumber}',
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomOrderAssignmentPreviewCard(order: order),
                  const SizedBox(height: 16),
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
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.event_outlined, size: 17),
                        label: Text(
                          expectedDate == null
                              ? 'Due Date (Optional)'
                              : 'Due: ${_fmtDate(expectedDate)}',
                        ),
                        onPressed: () async {
                          final now = DateTime.now();
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate:
                                expectedDate ?? now.add(const Duration(days: 7)),
                            firstDate: DateTime(now.year - 1),
                            lastDate: now.add(const Duration(days: 730)),
                          );
                          if (picked != null) {
                            setDlg(() => expectedDate = picked);
                          }
                        },
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.edit_calendar_outlined, size: 17),
                        label: Text(
                          revisedDate == null
                              ? 'Revised Date (Optional)'
                              : 'Revised: ${_fmtDate(revisedDate)}',
                        ),
                        onPressed: () async {
                          final now = DateTime.now();
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate:
                                revisedDate ??
                                expectedDate ??
                                now.add(const Duration(days: 10)),
                            firstDate: DateTime(now.year - 1),
                            lastDate: now.add(const Duration(days: 730)),
                          );
                          if (picked != null) {
                            setDlg(() => revisedDate = picked);
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Workshop Instructions',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 3,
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
              icon: const Icon(Icons.factory_outlined, size: 18),
              label: Text(saving ? 'Creating…' : 'Issue Shop Order'),
              onPressed: saving || kaarigarId == null
                  ? null
                  : () async {
                      setDlg(() => saving = true);
                      final k = erp.kaarigars
                          .where((e) => e.id == kaarigarId)
                          .first;
                      final firstItem = order.items.firstOrNull;
                      final allImgs = order.items
                          .expand((i) => i.designImages)
                          .where((s) => s.trim().isNotEmpty)
                          .toList();
                      final allVids = order.items
                          .expand((i) => i.designVideos)
                          .where((s) => s.trim().isNotEmpty)
                          .toList();
                      final created =
                          await erp.createWorkshopOrderFromCustomOrder(
                            customOrderId: order.id,
                            kaarigarId: kaarigarId!,
                            kaarigarName: k.name,
                            metal: firstItem?.metal ?? '',
                            purity: firstItem?.purity ?? '',
                            dueDate: expectedDate,
                            revisedDate: revisedDate,
                            notes: notesCtrl.text.trim(),
                            images: allImgs,
                            videos: allVids,
                          );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      _showMessage(
                        created != null
                            ? 'Shop order ${created.orderNumber} issued to ${k.name}.'
                            : (erp.lastError ??
                                  'Could not convert custom order.'),
                      );
                    },
            ),
          ],
        ),
      ),
    );
  }

  void _openCustomOrderDetailsDialog(CustomOrderModel initialOrder) {
    final erp = context.read<ErpStore>();
    final notesCtrl = TextEditingController(
      text: initialOrder.reviewNotes ?? '',
    );
    DateTime? expectedDate = initialOrder.expectedDeliveryDate;
    DateTime? revisedDate = initialOrder.revisedDeliveryDate;
    bool busy = false;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final live = erp.customOrders
              .where((o) => o.id == initialOrder.id)
              .firstOrNull ??
              initialOrder;
          final allImages = <String>[
            for (final it in live.items)
              ...it.designImages.map(ApiConstants.resolveMediaUrl),
          ].where((u) => u.isNotEmpty).toList();
          final allVideos = <String>[
            for (final it in live.items)
              ...it.designVideos.map(ApiConstants.resolveMediaUrl),
          ].where((u) => u.isNotEmpty).toList();

          final size = MediaQuery.sizeOf(ctx);
          return Dialog(
            insetPadding: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: math.min(1040.0, size.width * 0.94),
              height: math.min(840.0, size.height * 0.92),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    color: const Color(0xFF1F2A2E),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD4AF37).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.design_services_outlined,
                            color: Color(0xFFF3E5AB),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${live.customOrderNumber} · ${live.customerName}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 17,
                                ),
                              ),
                              Text(
                                '${live.customerPhone} · Status: ${live.status.label}',
                                style: const TextStyle(
                                  color: Color(0xFFF3E5AB),
                                  fontSize: 12.5,
                                ),
                              ),
                              if (live.erpOrderNumber.isNotEmpty ||
                                  (live.assignedShopOrderNumber ?? '')
                                      .isNotEmpty) ...[
                                const SizedBox(height: 6),
                                OrderLinkBadges(
                                  erpOrderNumber: live.erpOrderNumber,
                                  kaarigarOrderNumber:
                                      live.assignedShopOrderNumber ?? '',
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Container(
                      color: const Color(0xFFFBF8F3),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Customer & Dates summary card
                            Card(
                              elevation: 0,
                              color: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(
                                  color: AppPalette.divider,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Wrap(
                                  spacing: 24,
                                  runSpacing: 10,
                                  children: [
                                    _DetailMeta(
                                      label: 'Customer Name',
                                      value: live.customerName,
                                    ),
                                    _DetailMeta(
                                      label: 'Phone',
                                      value: live.customerPhone.isEmpty
                                          ? '—'
                                          : live.customerPhone,
                                    ),
                                    _DetailMeta(
                                      label: 'Submitted On',
                                      value: _fmtDate(live.createdAt),
                                    ),
                                    _DetailMeta(
                                      label: 'Preferred Delivery',
                                      value: _fmtDate(expectedDate),
                                    ),
                                    _DetailMeta(
                                      label: 'Revised Date',
                                      value: _fmtDate(revisedDate),
                                    ),
                                    _DetailMeta(
                                      label: 'Est. Total',
                                      value: live.estimatedTotal != null
                                          ? '₹${live.estimatedTotal!.toStringAsFixed(2)}'
                                          : 'On Quote',
                                    ),
                                    if (live.isConverted)
                                      const _DetailMeta(
                                        label: 'Workshop Status',
                                        value: 'Converted to Shop Order',
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Item breakdown cards
                            Text(
                              'Custom Jewellery Items (${live.items.length})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: Color(0xFF1F1715),
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (var idx = 0; idx < live.items.length; idx++)
                              _CustomOrderItemDetailCard(
                                index: idx,
                                item: live.items[idx],
                                onOpenImages: (urls, imgIdx) =>
                                    _openFullImageGallery(ctx, urls, imgIdx),
                                onOpenVideo: (url, label) =>
                                    _openFullVideoDialog(ctx, url, label),
                              ),

                            if (allImages.isNotEmpty || allVideos.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Text(
                                'All Uploaded Media (${allImages.length} Photos/GIFs · ${allVideos.length} Videos)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: Color(0xFF1F1715),
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            if (allImages.isNotEmpty)
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: allImages.asMap().entries.map((entry) {
                                  final i = entry.key;
                                  final url = entry.value;
                                  final isGif =
                                      BinaryMediaService.isAnimatedOrVector(
                                        url,
                                      );
                                  return InkWell(
                                    onTap: () => _openFullImageGallery(
                                      ctx,
                                      allImages,
                                      i,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      width: 140,
                                      height: 140,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: const Color(0xFFB08D57),
                                        ),
                                      ),
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              9,
                                            ),
                                            child: Image.network(
                                              url,
                                              fit: BoxFit.cover,
                                              filterQuality: FilterQuality.high,
                                              cacheWidth: isGif ? null : 320,
                                              errorBuilder: (_, _, _) =>
                                                  const Center(
                                                    child: Icon(
                                                      Icons.broken_image_outlined,
                                                    ),
                                                  ),
                                            ),
                                          ),
                                          Positioned(
                                            right: 6,
                                            bottom: 6,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 3,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.black
                                                    .withValues(alpha: 0.65),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.zoom_in_rounded,
                                                    size: 13,
                                                    color: Colors.white,
                                                  ),
                                                  SizedBox(width: 3),
                                                  Text(
                                                    'View',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            if (allVideos.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: allVideos.asMap().entries.map((entry) {
                                  final i = entry.key;
                                  final vUrl = entry.value;
                                  return Container(
                                    width: 340,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: AppPalette.divider,
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        AspectRatio(
                                          aspectRatio: 16 / 9,
                                          child: EmbeddedVideoPlayer(url: vUrl),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  'Video ${i + 1}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ),
                                              TextButton.icon(
                                                icon: const Icon(
                                                  Icons.fullscreen_rounded,
                                                  size: 16,
                                                ),
                                                label: const Text('Full View'),
                                                onPressed: () =>
                                                    _openFullVideoDialog(
                                                      ctx,
                                                      vUrl,
                                                      '${live.customOrderNumber} · Video ${i + 1}',
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                            const SizedBox(height: 18),

                            // Schedule & review notes controls
                            Card(
                              elevation: 0,
                              color: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(
                                  color: AppPalette.divider,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Approval Schedule & Review Notes',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 10,
                                      children: [
                                        OutlinedButton.icon(
                                          icon: const Icon(
                                            Icons.calendar_today_outlined,
                                            size: 16,
                                          ),
                                          label: Text(
                                            expectedDate == null
                                                ? 'Expected Delivery (Optional)'
                                                : 'Expected: ${_fmtDate(expectedDate)}',
                                          ),
                                          onPressed: () async {
                                            final now = DateTime.now();
                                            final picked = await showDatePicker(
                                              context: ctx,
                                              initialDate:
                                                  expectedDate ??
                                                  now.add(
                                                    const Duration(days: 7),
                                                  ),
                                              firstDate: DateTime(now.year - 1),
                                              lastDate: now.add(
                                                const Duration(days: 730),
                                              ),
                                            );
                                            if (picked != null) {
                                              setDlg(
                                                () => expectedDate = picked,
                                              );
                                            }
                                          },
                                        ),
                                        OutlinedButton.icon(
                                          icon: const Icon(
                                            Icons.edit_calendar_outlined,
                                            size: 16,
                                          ),
                                          label: Text(
                                            revisedDate == null
                                                ? 'Revised Date (Optional)'
                                                : 'Revised: ${_fmtDate(revisedDate)}',
                                          ),
                                          onPressed: () async {
                                            final now = DateTime.now();
                                            final picked = await showDatePicker(
                                              context: ctx,
                                              initialDate:
                                                  revisedDate ??
                                                  expectedDate ??
                                                  now.add(
                                                    const Duration(days: 10),
                                                  ),
                                              firstDate: DateTime(now.year - 1),
                                              lastDate: now.add(
                                                const Duration(days: 730),
                                              ),
                                            );
                                            if (picked != null) {
                                              setDlg(
                                                () => revisedDate = picked,
                                              );
                                            }
                                          },
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    TextField(
                                      controller: notesCtrl,
                                      decoration: const InputDecoration(
                                        labelText:
                                            'Review / Approval Notes (Optional)',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                      maxLines: 2,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(top: BorderSide(color: AppPalette.divider)),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        TextButton(
                          onPressed: busy ? null : () => Navigator.pop(ctx),
                          child: const Text('Close'),
                        ),
                        if (live.status != CustomOrderStatus.rejected &&
                            !live.isConverted)
                          OutlinedButton.icon(
                            icon: const Icon(Icons.close, size: 17),
                            label: const Text('Reject'),
                            onPressed: busy
                                ? null
                                : () async {
                                    setDlg(() => busy = true);
                                    final ok =
                                        await erp.updateCustomOrderStatus(
                                          customOrderId: live.id,
                                          status: CustomOrderStatus.rejected,
                                          reviewNotes: notesCtrl.text
                                                  .trim()
                                                  .isNotEmpty
                                              ? notesCtrl.text.trim()
                                              : 'Design needs revision',
                                          expectedDeliveryDate: expectedDate,
                                          revisedDeliveryDate: revisedDate,
                                        );
                                    if (!ctx.mounted) return;
                                    setDlg(() => busy = false);
                                    if (ok) {
                                      Navigator.pop(ctx);
                                      _showMessage(
                                        '${live.customOrderNumber} marked Rejected.',
                                      );
                                    } else {
                                      _showMessage(
                                        erp.lastError ??
                                            'Could not reject custom order.',
                                      );
                                    }
                                  },
                          ),
                        if (live.status != CustomOrderStatus.approved &&
                            !live.isConverted)
                          FilledButton.icon(
                            icon: const Icon(Icons.check, size: 17),
                            label: const Text('Approve'),
                            onPressed: busy
                                ? null
                                : () async {
                                    setDlg(() => busy = true);
                                    final ok =
                                        await erp.updateCustomOrderStatus(
                                          customOrderId: live.id,
                                          status: CustomOrderStatus.approved,
                                          reviewNotes: notesCtrl.text
                                                  .trim()
                                                  .isNotEmpty
                                              ? notesCtrl.text.trim()
                                              : 'Approved by shop owner',
                                          expectedDeliveryDate: expectedDate,
                                          revisedDeliveryDate: revisedDate,
                                        );
                                    if (!ctx.mounted) return;
                                    setDlg(() => busy = false);
                                    if (ok) {
                                      Navigator.pop(ctx);
                                      _showMessage(
                                        '${live.customOrderNumber} approved.',
                                      );
                                    } else {
                                      _showMessage(
                                        erp.lastError ??
                                            'Could not approve custom order.',
                                      );
                                    }
                                  },
                          ),
                        if (!live.isConverted &&
                            live.status != CustomOrderStatus.rejected)
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF08524F),
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.factory_outlined, size: 17),
                            label: const Text('Create Shop Order'),
                            onPressed: busy
                                ? null
                                : () {
                                    Navigator.pop(ctx);
                                    _openConvertCustomOrderDialog(live);
                                  },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openReviewDialog(ErpCustomerOrderModel order) {
    final erp = context.read<ErpStore>();

    String action = 'accept';
    final notesCtrl = TextEditingController();
    DateTime? expectedDate =
        order.expectedDeliveryDate ??
        DateTime.now().add(const Duration(days: 7));
    DateTime? revisedDate = order.revisedDeliveryDate;
    String? selectedKaarigarId = erp.kaarigars.firstOrNull?.id;
    final alreadyHasWorkshop = erp.workshopOrders.any(
      (wo) => wo.customerOrderId == order.id && wo.status != 'cancelled',
    );
    bool createShopOrder = !alreadyHasWorkshop;
    bool saving = false;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Order Details & Review · ${order.orderNumber}'),
              if (order.erpOrderNumber.isNotEmpty ||
                  order.linkedWorkshopOrderNumbers.isNotEmpty) ...[
                const SizedBox(height: 6),
                OrderLinkBadges(
                  erpOrderNumber: order.erpOrderNumber,
                  kaarigarOrderNumber: order.linkedWorkshopOrderNumbers,
                ),
              ],
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppPalette.surfaceMuted,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppPalette.divider),
                    ),
                    child: Wrap(
                      spacing: 24,
                      runSpacing: 8,
                      children: [
                        _DetailMeta(
                          label: 'Customer Name',
                          value: order.customerName,
                        ),
                        _DetailMeta(
                          label: 'Phone',
                          value: order.customerPhone.isEmpty
                              ? '—'
                              : order.customerPhone,
                        ),
                        _DetailMeta(
                          label: 'Order Kind',
                          value: order.orderKind,
                        ),
                        _DetailMeta(
                          label: 'Payment',
                          value: order.paymentStatus,
                        ),
                        _DetailMeta(
                          label: 'Total',
                          value: '₹${order.total.toStringAsFixed(2)}',
                        ),
                        _DetailMeta(
                          label: 'Placed On',
                          value: _fmtDate(order.placedAt),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Order Line Items:',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  for (final item in order.items)
                    Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: const BorderSide(color: AppPalette.divider),
                      ),
                      child: ListTile(
                        leading: const Icon(Icons.inventory_2_outlined),
                        title: Text(
                          item.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          [
                            'SKU: ${item.sku.isEmpty ? "—" : item.sku}',
                            'Qty: ${item.quantity}',
                            if (item.metal.isNotEmpty) item.metal,
                            if (item.purity.isNotEmpty) item.purity,
                            if (item.grossWeightGrams > 0)
                              'GW ${item.grossWeightGrams.toStringAsFixed(2)}g',
                            if (item.netWeightGrams > 0)
                              'NW ${item.netWeightGrams.toStringAsFixed(2)}g',
                          ].join(' · '),
                        ),
                        trailing: Text(
                          '₹${(item.lineNet + item.tax).toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  if (order.status == 'placed' ||
                      order.status == 'pending_review') ...[
                    const SizedBox(height: 14),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'accept',
                          label: Text('Accept'),
                          icon: Icon(
                            Icons.check_circle_outline,
                            color: Colors.green,
                          ),
                        ),
                        ButtonSegment(
                          value: 'reject',
                          label: Text('Reject'),
                          icon: Icon(Icons.cancel_outlined, color: Colors.red),
                        ),
                      ],
                      selected: {action},
                      onSelectionChanged: (v) => setDlg(() => action = v.first),
                    ),
                    const SizedBox(height: 14),
                    if (action == 'accept') ...[
                      if (!alreadyHasWorkshop)
                        SearchableComboBox<String>(
                          label: 'Assign Kaarigar (for Shop Order) *',
                          selectedValue: selectedKaarigarId,
                          items: erp.kaarigars
                              .map(
                                (k) => ComboBoxItem(
                                  value: k.id,
                                  label: '${k.name} (${k.phone})',
                                  badge: k.specialty,
                                ),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setDlg(() => selectedKaarigarId = v),
                        ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today, size: 17),
                            label: Text(
                              expectedDate != null
                                  ? 'Expected: ${_fmtDate(expectedDate)}'
                                  : 'Expected Delivery Date *',
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate:
                                    expectedDate ??
                                    DateTime.now().add(const Duration(days: 7)),
                                firstDate: DateTime.now(),
                                lastDate: DateTime.now().add(
                                  const Duration(days: 365),
                                ),
                              );
                              if (picked != null) {
                                setDlg(() => expectedDate = picked);
                              }
                            },
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.edit_calendar, size: 17),
                            label: Text(
                              revisedDate != null
                                  ? 'Revised: ${_fmtDate(revisedDate)}'
                                  : 'Revised Date (Optional)',
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate:
                                    revisedDate ??
                                    DateTime.now().add(
                                      const Duration(days: 14),
                                    ),
                                firstDate: DateTime.now(),
                                lastDate: DateTime.now().add(
                                  const Duration(days: 365),
                                ),
                              );
                              if (picked != null) {
                                setDlg(() => revisedDate = picked);
                              }
                            },
                          ),
                        ],
                      ),
                      if (!alreadyHasWorkshop)
                        CheckboxListTile(
                          value: createShopOrder,
                          onChanged: (v) =>
                              setDlg(() => createShopOrder = v ?? true),
                          title: const Text(
                            'Create Shop Order (Workshop Order) for production',
                          ),
                          contentPadding: EdgeInsets.zero,
                        ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: notesCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Internal Notes (Optional)',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 2,
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            if (order.status == 'placed' || order.status == 'pending_review')
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (action == 'accept') {
                          if (expectedDate == null) {
                            _showMessage('Expected delivery date is required');
                            return;
                          }
                          if (createShopOrder && selectedKaarigarId == null) {
                            _showMessage(
                              'Please select a kaarigar to create shop order',
                            );
                            return;
                          }
                        }
                        setDlg(() => saving = true);
                        try {
                          if (action == 'accept') {
                            final success =
                                await erp.updateCustomerOrderStatus(
                                  orderId: order.id,
                                  status: 'confirmed',
                                  expectedDeliveryDate: expectedDate!,
                                  revisedDeliveryDate: revisedDate,
                                );
                            if (!success) {
                              throw StateError(
                                erp.lastError ??
                                    'The order status could not be updated.',
                              );
                            }
                            if (createShopOrder &&
                                !alreadyHasWorkshop &&
                                selectedKaarigarId != null) {
                              final k = erp.kaarigars
                                  .where((e) => e.id == selectedKaarigarId)
                                  .first;
                              await erp.createWorkshopOrder(
                                customerOrderId: order.id,
                                customerName: order.customerName,
                                kaarigarId: selectedKaarigarId!,
                                kaarigarName: k.name,
                                metal: order.items.firstOrNull?.metal ?? 'Gold',
                                purity:
                                    order.items.firstOrNull?.purity ?? '22K',
                                dueDate: expectedDate,
                                revisedDate: revisedDate,
                                notes: notesCtrl.text.trim(),
                              );
                            }
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            _showMessage('Order accepted.');
                          } else {
                            final success =
                                await erp.updateCustomerOrderStatus(
                                  orderId: order.id,
                                  status: 'rejected',
                                );
                            if (!success) {
                              throw StateError(
                                erp.lastError ??
                                    'The order could not be declined.',
                              );
                            }
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            _showMessage('Order rejected.');
                          }
                        } catch (e) {
                          if (!ctx.mounted) return;
                          UiMessages.report('Order review', e);
                          _showMessage(
                            UiMessages.actionFailed('update this order'),
                          );
                        } finally {
                          if (ctx.mounted) setDlg(() => saving = false);
                        }
                      },
                child: Text(
                  action == 'accept'
                      ? (createShopOrder
                            ? 'Accept & Create Shop Order'
                            : 'Accept Order')
                      : 'Reject Order',
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    final scheme = Theme.of(context).colorScheme;
    final query = _search.trim().toLowerCase();

    final customRequests = erp.customOrders.where((o) {
      if (query.isEmpty) return true;
      return o.customOrderNumber.toLowerCase().contains(query) ||
          o.erpOrderNumber.toLowerCase().contains(query) ||
          (o.assignedShopOrderNumber ?? '').toLowerCase().contains(query) ||
          o.customerName.toLowerCase().contains(query) ||
          o.customerPhone.toLowerCase().contains(query) ||
          o.items.any((it) => it.itemName.toLowerCase().contains(query));
    }).toList();

    final pendingCustomerCount = erp.customerOrders
        .where((o) => o.status == 'placed' || o.status == 'pending_review')
        .length;
    final confirmedCount = erp.customerOrders
        .where((o) => o.status == 'confirmed')
        .length;

    final filteredOrders = erp.customerOrders.where((o) {
      if (_filterStatus == 'pending_review' &&
          o.status != 'placed' &&
          o.status != 'pending_review') {
        return false;
      }
      if (_filterStatus == 'confirmed' && o.status != 'confirmed') {
        return false;
      }
      if (query.isEmpty) return true;
      return o.orderNumber.toLowerCase().contains(query) ||
          o.erpOrderNumber.toLowerCase().contains(query) ||
          o.linkedWorkshopOrderNumbers.toLowerCase().contains(query) ||
          o.customerName.toLowerCase().contains(query) ||
          o.customerPhone.toLowerCase().contains(query) ||
          o.items.any((it) => it.name.toLowerCase().contains(query));
    }).toList();

    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: AppBarWidget(
        title: 'Customer Order & Custom Design Review',
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Refresh orders & custom requests',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              erp.fetchCustomerOrders();
              erp.fetchCustomOrders();
              erp.fetchWorkshopOrders();
              erp.checkDeliveryDueAlerts(broadcast: true);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppPalette.divider)),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: 'custom_requests',
                        icon: const Icon(
                          Icons.design_services_outlined,
                          size: 16,
                        ),
                        label: Text(
                          'Custom Requests (${erp.customOrders.length})',
                        ),
                      ),
                      ButtonSegment(
                        value: 'pending_review',
                        label: Text('Pending Review ($pendingCustomerCount)'),
                      ),
                      ButtonSegment(
                        value: 'confirmed',
                        label: Text('Confirmed ($confirmedCount)'),
                      ),
                      ButtonSegment(
                        value: 'all',
                        label: Text('All Orders (${erp.customerOrders.length})'),
                      ),
                    ],
                    selected: {_filterStatus},
                    onSelectionChanged: (v) =>
                        setState(() => _filterStatus = v.first),
                  ),
                ),
                SizedBox(
                  width: 300,
                  child: TextField(
                    onChanged: (v) => setState(() => _search = v),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search, size: 18),
                      hintText: 'Filter by customer name, phone or order #...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _filterStatus == 'custom_requests'
                ? _buildCustomRequestsTable(context, erp, customRequests, scheme)
                : _buildCustomerOrdersTable(context, filteredOrders, scheme),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomRequestsTable(
    BuildContext context,
    ErpStore erp,
    List<CustomOrderModel> orders,
    ColorScheme scheme,
  ) {
    if (orders.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.design_services_outlined,
              size: 64,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'No Custom Design Requests Yet',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Custom orders submitted by customers appear here live.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: _ErpReviewTableContainer(
        child: DataTable(
          showCheckboxColumn: false,
          headingRowColor: const WidgetStatePropertyAll(Color(0xFFFAF9F6)),
          dataRowMinHeight: 62,
          dataRowMaxHeight: 96,
          columnSpacing: 12,
          horizontalMargin: 12,
          columns: const [
            DataColumn(label: Text('Order #')),
            DataColumn(label: Text('Customer Name')),
            DataColumn(label: Text('Items & Weight Specs')),
            DataColumn(label: Text('Media')),
            DataColumn(label: Text('Delivery / Revised')),
            DataColumn(label: Text('Est. Total'), numeric: true),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Actions')),
          ],
          rows: orders.map((order) {
            final imgCount = order.items.fold<int>(
              0,
              (s, it) => s + it.designImages.length,
            );
            final vidCount = order.items.fold<int>(
              0,
              (s, it) => s + it.designVideos.length,
            );
            return DataRow(
              onSelectChanged: (_) => _openCustomOrderDetailsDialog(order),
              cells: [
                DataCell(
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.customOrderNumber,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F2A2E),
                        ),
                      ),
                      if (order.erpOrderNumber.isNotEmpty ||
                          (order.assignedShopOrderNumber ?? '').isNotEmpty) ...[
                        const SizedBox(height: 4),
                        OrderLinkBadges(
                          erpOrderNumber: order.erpOrderNumber,
                          kaarigarOrderNumber:
                              order.assignedShopOrderNumber ?? '',
                        ),
                      ],
                      Text(
                        _fmtDate(order.createdAt),
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                DataCell(
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.customerName.isEmpty
                            ? 'Customer'
                            : order.customerName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (order.customerPhone.isNotEmpty)
                        Text(
                          order.customerPhone,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                DataCell(
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 220),
                    child: Text(
                      order.items
                          .map((it) {
                            final parts = <String>[
                              '${it.itemName} ×${it.quantity}',
                              if (it.grossWeightRangeLabel != null)
                                'GW ${it.grossWeightRangeLabel}',
                              if (it.netWeightRangeLabel != null)
                                'NW ${it.netWeightRangeLabel}',
                            ];
                            return parts.join(' · ');
                          })
                          .join('\n'),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                DataCell(
                  InkWell(
                    onTap: () => _openCustomOrderDetailsDialog(order),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (imgCount > 0)
                          _MiniCountBadge(
                            icon: Icons.photo_outlined,
                            label: '$imgCount',
                            color: const Color(0xFF08524F),
                          ),
                        if (vidCount > 0)
                          _MiniCountBadge(
                            icon: Icons.videocam_outlined,
                            label: '$vidCount',
                            color: const Color(0xFF1F2A2E),
                          ),
                        if (imgCount == 0 && vidCount == 0)
                          Text(
                            '—',
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                ),
                DataCell(
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Due: ${_fmtDate(order.expectedDeliveryDate)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (order.revisedDeliveryDate != null)
                        Text(
                          'Rev: ${_fmtDate(order.revisedDeliveryDate)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF08524F),
                          ),
                        ),
                    ],
                  ),
                ),
                DataCell(
                  Text(
                    order.estimatedTotal != null
                        ? '₹${order.estimatedTotal!.toStringAsFixed(0)}'
                        : '—',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                DataCell(
                  Chip(
                    label: Text(
                      order.status.label,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    backgroundColor: order.status.color,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                DataCell(
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                        onPressed: () => _openCustomOrderDetailsDialog(order),
                        icon: const Icon(Icons.visibility_outlined, size: 15),
                        label: const Text('Details'),
                      ),
                      if (order.status != CustomOrderStatus.approved &&
                          !order.isConverted)
                        FilledButton(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                          ),
                          onPressed: () async {
                            final ok = await erp.updateCustomOrderStatus(
                              customOrderId: order.id,
                              status: CustomOrderStatus.approved,
                              reviewNotes: 'Approved by shop owner',
                            );
                            _showMessage(
                              ok
                                  ? '${order.customOrderNumber} approved'
                                  : (erp.lastError ?? 'Could not approve'),
                            );
                          },
                          child: const Text('Approve'),
                        ),
                      if (!order.isConverted &&
                          order.status != CustomOrderStatus.rejected)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF08524F),
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                          ),
                          icon: const Icon(Icons.factory_outlined, size: 15),
                          label: const Text('Shop Order'),
                          onPressed: () => _openConvertCustomOrderDialog(order),
                        ),
                    ],
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildCustomerOrdersTable(
    BuildContext context,
    List<ErpCustomerOrderModel> orders,
    ColorScheme scheme,
  ) {
    if (orders.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.assignment_outlined,
              size: 64,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'No orders for review',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              _filterStatus == 'pending_review'
                  ? 'Customer orders awaiting your review appear here live.'
                  : 'No orders match this filter.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: _ErpReviewTableContainer(
        child: DataTable(
          showCheckboxColumn: false,
          headingRowColor: const WidgetStatePropertyAll(Color(0xFFFAF9F6)),
          dataRowMinHeight: 58,
          dataRowMaxHeight: 88,
          columnSpacing: 18,
          columns: const [
            DataColumn(label: Text('Order #')),
            DataColumn(label: Text('Customer Name')),
            DataColumn(label: Text('Items')),
            DataColumn(label: Text('Delivery / Revised')),
            DataColumn(label: Text('Amount'), numeric: true),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Actions')),
          ],
          rows: orders.map((order) {
            return DataRow(
              onSelectChanged: (_) => _openReviewDialog(order),
              cells: [
                DataCell(
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.orderNumber,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F2A2E),
                        ),
                      ),
                      if (order.erpOrderNumber.isNotEmpty ||
                          order.linkedWorkshopOrderNumbers.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        OrderLinkBadges(
                          erpOrderNumber: order.erpOrderNumber,
                          kaarigarOrderNumber: order.linkedWorkshopOrderNumbers,
                        ),
                      ],
                      Text(
                        '${order.orderKind} · ${_fmtDate(order.placedAt)}',
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                DataCell(
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.customerName.isEmpty
                            ? 'Customer'
                            : order.customerName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (order.customerPhone.isNotEmpty)
                        Text(
                          order.customerPhone,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                DataCell(
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: Text(
                      order.items.isEmpty
                          ? '${order.totalQuantity} item(s)'
                          : order.items
                                .map((it) => '${it.name} ×${it.quantity}')
                                .join(', '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                DataCell(
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Due: ${_fmtDate(order.expectedDeliveryDate)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (order.revisedDeliveryDate != null)
                        Text(
                          'Rev: ${_fmtDate(order.revisedDeliveryDate)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF08524F),
                          ),
                        ),
                    ],
                  ),
                ),
                DataCell(
                  Text(
                    '₹${order.total.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                DataCell(_StatusChip(status: order.status)),
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                        icon: const Icon(Icons.visibility_outlined, size: 16),
                        label: Text(
                          order.status == 'placed' ||
                                  order.status == 'pending_review'
                              ? 'Review'
                              : 'Details',
                        ),
                        onPressed: () => _openReviewDialog(order),
                      ),
                      if (order.orderKind == 'custom_order' &&
                          order.linkedWorkshopOrderNumbers.isEmpty &&
                          order.status != 'cancelled' &&
                          order.status != 'rejected') ...[
                        const SizedBox(width: 6),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: const Color(0xFF08524F),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                          icon: const Icon(Icons.factory_outlined, size: 15),
                          label: const Text('Shop Order'),
                          onPressed: () =>
                              openDirectShopOrderFromCustomerOrderDialog(
                                context,
                                order,
                                onMessage: _showMessage,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _ErpReviewTableContainer extends StatelessWidget {
  const _ErpReviewTableContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppPalette.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.vertical,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: math.max(constraints.maxWidth, 1060),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailMeta extends StatelessWidget {
  const _DetailMeta({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: AppPalette.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1F1715),
          ),
        ),
      ],
    );
  }
}

class _MiniCountBadge extends StatelessWidget {
  const _MiniCountBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomOrderItemDetailCard extends StatelessWidget {
  const _CustomOrderItemDetailCard({
    required this.index,
    required this.item,
    required this.onOpenImages,
    required this.onOpenVideo,
  });

  final int index;
  final CustomOrderItem item;
  final void Function(List<String> urls, int initialIndex) onOpenImages;
  final void Function(String url, String title) onOpenVideo;

  @override
  Widget build(BuildContext context) {
    final resolvedImages = item.designImages
        .map(ApiConstants.resolveMediaUrl)
        .where((u) => u.isNotEmpty)
        .toList();
    final resolvedVideos = item.designVideos
        .map(ApiConstants.resolveMediaUrl)
        .where((u) => u.isNotEmpty)
        .toList();

    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppPalette.divider),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F2A2E),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'ITEM ${index + 1}',
                    style: const TextStyle(
                      color: Color(0xFFF3E5AB),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  item.itemName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                Text(
                  '×${item.quantity}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF08524F),
                  ),
                ),
                if (item.estimatedPrice != null)
                  Text(
                    '· Est. ₹${item.estimatedPrice!.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1F2A2E),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 18,
              runSpacing: 8,
              children: [
                if ((item.purity ?? '').isNotEmpty)
                  _DetailMeta(label: 'Purity', value: item.purity!),
                if ((item.metal ?? '').isNotEmpty)
                  _DetailMeta(label: 'Metal', value: item.metal!),
                if ((item.category ?? '').isNotEmpty)
                  _DetailMeta(label: 'Category', value: item.category!),
                if (item.grossWeightRangeLabel != null)
                  _DetailMeta(
                    label: 'Gross Weight Range',
                    value: item.grossWeightRangeLabel!,
                  ),
                if (item.netWeightRangeLabel != null)
                  _DetailMeta(
                    label: 'Net Weight Range',
                    value: item.netWeightRangeLabel!,
                  ),
                if (item.stoneWeightGrams != null)
                  _DetailMeta(
                    label: 'Stone Weight',
                    value: '${item.stoneWeightGrams!.toStringAsFixed(2)} g',
                  ),
                if (item.stoneCount != null && item.stoneCount! > 0)
                  _DetailMeta(
                    label: 'Stone Count',
                    value: '${item.stoneCount}',
                  ),
              ],
            ),
            if ((item.designReference ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Design Reference: ${item.designReference}',
                style: const TextStyle(fontSize: 12.5),
              ),
            ],
            if ((item.stoneDetails ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Stone Spec: ${item.stoneDetails}',
                style: const TextStyle(fontSize: 12.5),
              ),
            ],
            if ((item.notes ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Notes: ${item.notes}',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppPalette.textSecondary,
                ),
              ),
            ],
            if (resolvedImages.isNotEmpty || resolvedVideos.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < resolvedImages.length; i++)
                    InkWell(
                      onTap: () => onOpenImages(resolvedImages, i),
                      borderRadius: BorderRadius.circular(8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          resolvedImages[i],
                          width: 68,
                          height: 68,
                          filterQuality: FilterQuality.high,
                          cacheWidth: BinaryMediaService.isAnimatedOrVector(
                                  resolvedImages[i])
                              ? null
                              : 200,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  for (var i = 0; i < resolvedVideos.length; i++)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.play_circle_outline, size: 17),
                      label: Text('Play Video ${i + 1}'),
                      onPressed: () => onOpenVideo(
                        resolvedVideos[i],
                        '${item.itemName} · Video ${i + 1}',
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    Color color;
    String label;
    switch (status) {
      case 'placed':
      case 'pending_review':
        color = const Color(0xFFF59E0B);
        label = 'Pending Review';
        break;
      case 'confirmed':
        color = const Color(0xFF3B82F6);
        label = 'Confirmed';
        break;
      case 'packed':
        color = const Color(0xFF7C3AED);
        label = 'Packed';
        break;
      case 'shipped':
        color = const Color(0xFF06B6D4);
        label = 'Shipped';
        break;
      case 'delivered':
        color = const Color(0xFF10B981);
        label = 'Delivered';
        break;
      case 'rejected':
      case 'cancelled':
        color = const Color(0xFFEF4444);
        label = status == 'rejected' ? 'Rejected' : 'Cancelled';
        break;
      default:
        color = const Color(0xFF6B7280);
        label = status;
    }
    return Chip(
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 10.5,
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: color,
      visualDensity: VisualDensity.compact,
    );
  }
}
