import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/models/erp_models.dart';
import '../../../core/models/masters.dart';
import '../../../core/models/user.dart';
import '../../../core/navigation/nav_helpers.dart';
import '../../../core/services/binary_media_service.dart';
import '../../../core/services/universal_media_picker.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/toast_extensions.dart';
import '../../../services/realtime_socket_service.dart';
import '../../auth/providers/auth_provider.dart';
import 'package:common_widgets/common_widgets.dart';

/// Custom Order Screen: Customers create custom/made-to-order requests
/// with metal, purity, design, stone details, images, etc.
class CustomerCustomOrderScreen extends StatefulWidget {
  const CustomerCustomOrderScreen({super.key});

  @override
  State<CustomerCustomOrderScreen> createState() =>
      _CustomerCustomOrderScreenState();
}

class _CustomerCustomOrderScreenState extends State<CustomerCustomOrderScreen> {
  final List<CustomOrderItem> _items = [];
  CustomOrderItem _draftItem = CustomOrderItem(
    id: 'item-${DateTime.now().millisecondsSinceEpoch}',
    itemName: '',
    quantity: 1,
  );
  int? _editingIndex;
  int _draftFormSeed = 0;
  DateTime? _expectedDeliveryDate;
  DateTime? _revisedDeliveryDate;
  bool _loading = false;
  bool _uploading = false;
  StreamSubscription<Map<String, dynamic>>? _realtimeSub;

  void _refreshSheet(VoidCallback? refresh) {
    if (refresh == null) return;
    try {
      refresh();
    } catch (_) {
      // Sheet was dismissed while the upload was in flight.
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final erp = context.read<ErpStore>();
      final commerce = context.read<CommerceStore>();
      final isOwner = context.read<AuthProvider>().role == UserRole.owner;
      // The ERP reviews every request; a customer sees only their own.
      if (isOwner) {
        erp.fetchCustomOrders();
      } else {
        erp.fetchMyCustomOrders();
      }
      // Ensure live master data is loaded for all combo boxes
      commerce.fetchLiveMasters(force: true);
      // Subscribe to the app-wide socket. Connecting here would replace the
      // global handler, and disconnecting on dispose killed realtime for the
      // whole app.
      final service = Provider.of<RealtimeSocketService?>(
        context,
        listen: false,
      );
      _realtimeSub = service?.events.listen(_handleRealtimeEvent);
    });
  }

  void _handleRealtimeEvent(Map<String, dynamic> event) {
    final type = event['type'] as String?;
    if (type == null) return;
    // Refresh master data when shop updates it
    if (type == 'master_data_updated' ||
        type == 'metal_updated' ||
        type == 'purity_updated' ||
        type == 'category_updated' ||
        type == 'stone_updated' ||
        type == 'brand_updated' ||
        type == 'shade_updated') {
      if (mounted) {
        context.read<CommerceStore>().fetchLiveMasters();
      }
    }
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    super.dispose();
  }

  CustomOrderItem _newBlankItem() => CustomOrderItem(
    id: 'item-${DateTime.now().millisecondsSinceEpoch}-${math.Random().nextInt(999)}',
    itemName: '',
    quantity: 1,
  );

  void _resetDraft() {
    setState(() {
      _editingIndex = null;
      _draftItem = _newBlankItem();
      _draftFormSeed++;
    });
  }

  bool _commitDraftToTable({VoidCallback? refresh, bool requireNonEmpty = true}) {
    final name = _draftItem.itemName.trim();
    if (name.isEmpty) {
      if (requireNonEmpty) {
        context.showErrorToast('Please select or enter a custom item title first');
      }
      return false;
    }

    // Normalize Min/Max if entered reversed so saved ranges are always valid.
    double? gwMin = _draftItem.grossWeightMinGrams;
    double? gwMax = _draftItem.grossWeightMaxGrams;
    if (gwMin != null && gwMax != null && gwMin > gwMax) {
      final t = gwMin;
      gwMin = gwMax;
      gwMax = t;
    }
    double? nwMin = _draftItem.netWeightMinGrams;
    double? nwMax = _draftItem.netWeightMaxGrams;
    if (nwMin != null && nwMax != null && nwMin > nwMax) {
      final t = nwMin;
      nwMin = nwMax;
      nwMax = t;
    }

    final normalized = _draftItem.copyWith(
      itemName: name,
      grossWeightMinGrams: gwMin,
      grossWeightMaxGrams: gwMax,
      grossWeightGrams: gwMax ?? gwMin ?? _draftItem.grossWeightGrams,
      netWeightMinGrams: nwMin,
      netWeightMaxGrams: nwMax,
      netWeightGrams: nwMax ?? nwMin ?? _draftItem.netWeightGrams,
      makingChargeType: null,
      makingChargeValue: null,
      quantity: math.max(1, _draftItem.quantity),
    );

    setState(() {
      if (_editingIndex != null &&
          _editingIndex! >= 0 &&
          _editingIndex! < _items.length) {
        _items[_editingIndex!] = normalized;
      } else {
        _items.add(normalized);
      }
      _editingIndex = null;
      _draftItem = _newBlankItem();
      _draftFormSeed++;
    });
    _refreshSheet(refresh);
    return true;
  }

  Future<void> _pickImages({VoidCallback? refresh}) async {
    try {
      final picked = await UniversalMediaPicker.pick(
        allowMultiple: true,
        allowImages: true,
        allowVideos: true,
      );
      if (picked.isEmpty) return;
      setState(() => _uploading = true);
      _refreshSheet(refresh);
      final imageUrls = <String>[];
      final videoUrls = <String>[];
      for (final f in picked) {
        final url = await BinaryMediaService.uploadBytes(
          f.bytes,
          f.name,
          contentType: f.contentType,
          isVideo: f.isVideo,
        );
        if (f.isVideo) {
          videoUrls.add(url);
        } else {
          imageUrls.add(url);
        }
      }
      if (!mounted) return;
      setState(() {
        _draftItem = _draftItem.copyWith(
          designImages: [..._draftItem.designImages, ...imageUrls],
          designVideos: [..._draftItem.designVideos, ...videoUrls],
        );
        _uploading = false;
      });
      _refreshSheet(refresh);
      if (mounted) {
        context.showSuccessToast(
          'Uploaded ${imageUrls.length + videoUrls.length} media file(s)',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _uploading = false);
        _refreshSheet(refresh);
        context.showErrorToast('Failed to pick media: $e');
      }
    }
  }

  Future<void> _pickVideos({VoidCallback? refresh}) async {
    try {
      final videos = await UniversalMediaPicker.pick(
        allowMultiple: true,
        allowImages: false,
        allowVideos: true,
      );
      if (videos.isEmpty) return;
      setState(() => _uploading = true);
      _refreshSheet(refresh);
      final urls = await Future.wait(
        videos.map(
          (f) => BinaryMediaService.uploadBytes(
            f.bytes,
            f.name,
            contentType: f.contentType,
            isVideo: true,
          ),
        ),
      );
      if (!mounted) return;
      setState(() {
        _draftItem = _draftItem.copyWith(
          designVideos: [..._draftItem.designVideos, ...urls],
        );
        _uploading = false;
      });
      _refreshSheet(refresh);
      if (mounted) {
        context.showSuccessToast('Uploaded ${urls.length} video(s)');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _uploading = false);
        _refreshSheet(refresh);
        context.showErrorToast('Failed to pick videos: $e');
      }
    }
  }

  void _removeImage(int imageIndex, {VoidCallback? refresh}) {
    setState(() {
      final currentImages = List<String>.from(_draftItem.designImages);
      currentImages.removeAt(imageIndex);
      _draftItem = _draftItem.copyWith(
        designImages: currentImages,
      );
    });
    _refreshSheet(refresh);
  }

  void _removeVideo(int videoIndex, {VoidCallback? refresh}) {
    setState(() {
      final currentVideos = List<String>.from(_draftItem.designVideos);
      currentVideos.removeAt(videoIndex);
      _draftItem = _draftItem.copyWith(
        designVideos: currentVideos,
      );
    });
    _refreshSheet(refresh);
  }

  Future<bool> _submitCustomOrder({VoidCallback? refresh}) async {
    final auth = context.read<AuthProvider>();
    final erp = context.read<ErpStore>();
    final user = auth.user;

    if (user == null) {
      context.showErrorToast('Please sign in first');
      return false;
    }

    if (_draftItem.itemName.trim().isNotEmpty) {
      _commitDraftToTable(refresh: refresh, requireNonEmpty: false);
    }

    if (_items.isEmpty) {
      context.showErrorToast(
        'Please complete item details and add at least one item',
      );
      return false;
    }

    for (final item in _items) {
      if (item.itemName.trim().isEmpty) {
        context.showErrorToast('All items must have a name');
        return false;
      }
    }

    setState(() => _loading = true);
    _refreshSheet(refresh);

    try {
      final double totalEst = _items.fold<double>(
        0.0,
        (sum, it) => sum + ((it.estimatedPrice ?? 0) * math.max(1, it.quantity)),
      );
      final result = await erp.createCustomOrder(
        customerId: user.id,
        customerName: user.displayName,
        customerPhone: user.phone,
        items: _items,
        estimatedTotal: totalEst > 0 ? totalEst : null,
        expectedDeliveryDate: _expectedDeliveryDate,
        revisedDeliveryDate: _revisedDeliveryDate,
      );

      if (!mounted) return false;
      if (result != null) {
        context.showSuccessToast(
          'Custom order submitted: ${result.customOrderNumber}',
        );
        setState(() {
          _items.clear();
          _editingIndex = null;
          _draftItem = _newBlankItem();
          _expectedDeliveryDate = null;
          _revisedDeliveryDate = null;
          _draftFormSeed++;
        });
        erp.fetchMyCustomOrders();
        return true;
      } else {
        context.showErrorToast(erp.lastError ?? 'Failed to submit custom order');
        return false;
      }
    } catch (e) {
      if (!mounted) return false;
      context.showErrorToast('Error: $e');
      return false;
    } finally {
      if (mounted) setState(() => _loading = false);
      _refreshSheet(refresh);
    }
  }

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    final scheme = Theme.of(context).colorScheme;
    final isOwner = context.watch<AuthProvider>().role == UserRole.owner;
    final myOrders = erp.customOrders;

    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: AppBarWidget(
        title: 'Custom Orders',
        centerTitle: false,
        showBack: true,
        onBackPressed: () => navBack(context),
        foregroundColor: const Color(0xFF380B13),
        backgroundColor: Colors.white,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New Custom Order'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF380B13),
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () => _showCreateOrderBottomSheet(),
            ),
          ),
        ],
      ),
      body: myOrders.isEmpty
          ? Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.design_services_outlined,
                        size: 64,
                        color: const Color(0xFF380B13).withValues(alpha: 0.7),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No Custom Orders Yet',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              color: const Color(0xFF1F1715),
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Create a custom design request with your jewellery specifications & reference photos.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: AppPalette.textSecondary,
                            ),
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        icon: const Icon(Icons.add),
                        label: const Text('Create Custom Order'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF380B13),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                        ),
                        onPressed: () => _showCreateOrderBottomSheet(),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1320),
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: myOrders.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton.icon(
                            icon: const Icon(Icons.add),
                            label: const Text('Create Custom Order'),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF380B13),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 12,
                              ),
                            ),
                            onPressed: () => _showCreateOrderBottomSheet(),
                          ),
                        ),
                      );
                    }
                    final order = myOrders[index - 1];
                    return _CustomOrderCard(order: order, isOwner: isOwner);
                  },
                ),
              ),
            ),
    );
  }

  void _showCreateOrderBottomSheet() {
    _items.clear();
    _editingIndex = null;
    _draftItem = _newBlankItem();
    _expectedDeliveryDate = null;
    _revisedDeliveryDate = null;
    _draftFormSeed++;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final size = MediaQuery.sizeOf(ctx);
          final isCompact = size.width < 600;
          final isTablet = size.width >= 600 && size.width < 1000;
          final dialogWidth = isCompact
              ? math.max(280.0, size.width - 16)
              : (isTablet
                    ? size.width * 0.95
                    : math.min(1260.0, size.width * 0.94));
          final dialogHeight = isCompact
              ? size.height * 0.95
              : (isTablet
                    ? size.height * 0.93
                    : math.min(900.0, size.height * 0.94));
          final totalQty = _items.fold<int>(
            0,
            (s, e) => s + math.max(1, e.quantity),
          );

          return Dialog(
            insetPadding: isCompact
                ? const EdgeInsets.all(8)
                : EdgeInsets.symmetric(
                    horizontal: isTablet ? 14 : 24,
                    vertical: isTablet ? 14 : 18,
                  ),
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(isCompact ? 14 : 18),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: dialogWidth,
              height: dialogHeight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 14 : 24,
                      vertical: isCompact ? 12 : 16,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0xFF380B13),
                      border: Border(
                        bottom: BorderSide(color: Color(0xFFD4AF37), width: 2),
                      ),
                    ),
                    child: Row(
                      children: [
                        if (!isCompact) ...[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4AF37).withValues(
                                alpha: 0.18,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFD4AF37),
                              ),
                            ),
                            child: const Icon(
                              Icons.design_services_outlined,
                              color: Color(0xFFF3E5AB),
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Create Custom Jewellery Order',
                                style: TextStyle(
                                  fontSize: isCompact ? 16 : 20,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Select Purity, Metal, Item, Design & Weight Ranges · Review Added Items in Table Below',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: const Color(0xFFF3E5AB),
                                  fontSize: isCompact ? 11.5 : 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!isCompact)
                          Container(
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4AF37).withValues(
                                alpha: 0.16,
                              ),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: const Color(0xFFD4AF37).withValues(
                                  alpha: 0.55,
                                ),
                              ),
                            ),
                            child: Text(
                              '${_items.length} Added · $totalQty Qty',
                              style: const TextStyle(
                                color: Color(0xFFF3E5AB),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  if (_uploading) ...[
                    const LinearProgressIndicator(),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompact ? 14 : 24,
                        vertical: 8,
                      ),
                      child: const Text(
                        'Uploading your photos and videos…',
                        style: TextStyle(color: AppPalette.textSecondary),
                      ),
                    ),
                  ],
                  Expanded(
                    child: Container(
                      color: const Color(0xFFFBF8F3),
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(isCompact ? 12 : 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _CustomOrderItemForm(
                              key: ValueKey(
                                'draft-$_draftFormSeed-${_editingIndex ?? 'new'}',
                              ),
                              item: _draftItem,
                              index: _editingIndex ?? _items.length,
                              isEditing: _editingIndex != null,
                              onChanged: (updated) =>
                                  setSheet(() => _draftItem = updated),
                              onPickImages: () => _pickImages(
                                refresh: () => setSheet(() {}),
                              ),
                              onPickVideos: () => _pickVideos(
                                refresh: () => setSheet(() {}),
                              ),
                              onRemoveImage: (imgIdx) => _removeImage(
                                imgIdx,
                                refresh: () => setSheet(() {}),
                              ),
                              onRemoveVideo: (vidIdx) => _removeVideo(
                                vidIdx,
                                refresh: () => setSheet(() {}),
                              ),
                              onCommitItem: () => _commitDraftToTable(
                                refresh: () => setSheet(() {}),
                              ),
                              onCancelEdit: _editingIndex != null
                                  ? () {
                                      _resetDraft();
                                      setSheet(() {});
                                    }
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFE6DDD0),
                                ),
                              ),
                              child: Wrap(
                                spacing: 12,
                                runSpacing: 10,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: const [
                                      Icon(
                                        Icons.event_available_outlined,
                                        size: 18,
                                        color: Color(0xFF7D5B34),
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        'Preferred Schedule (Optional):',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: Color(0xFF1F1715),
                                        ),
                                      ),
                                    ],
                                  ),
                                  OutlinedButton.icon(
                                    icon: const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 16,
                                    ),
                                    label: Text(
                                      _expectedDeliveryDate == null
                                          ? 'Delivery Date (Optional)'
                                          : 'Delivery: ${_expectedDeliveryDate!.day.toString().padLeft(2, '0')}/${_expectedDeliveryDate!.month.toString().padLeft(2, '0')}/${_expectedDeliveryDate!.year}',
                                    ),
                                    onPressed: () async {
                                      final now = DateTime.now();
                                      final picked = await showDatePicker(
                                        context: ctx,
                                        initialDate:
                                            _expectedDeliveryDate ??
                                            now.add(const Duration(days: 7)),
                                        firstDate: DateTime(
                                          now.year,
                                          now.month,
                                          now.day,
                                        ),
                                        lastDate: now.add(
                                          const Duration(days: 730),
                                        ),
                                      );
                                      if (picked != null) {
                                        setState(
                                          () => _expectedDeliveryDate = picked,
                                        );
                                        setSheet(() {});
                                      }
                                    },
                                  ),
                                  if (_expectedDeliveryDate != null)
                                    IconButton(
                                      tooltip: 'Clear delivery date',
                                      icon: const Icon(Icons.close, size: 17),
                                      onPressed: () {
                                        setState(
                                          () => _expectedDeliveryDate = null,
                                        );
                                        setSheet(() {});
                                      },
                                    ),
                                  OutlinedButton.icon(
                                    icon: const Icon(
                                      Icons.edit_calendar_outlined,
                                      size: 16,
                                    ),
                                    label: Text(
                                      _revisedDeliveryDate == null
                                          ? 'Revised Date (Optional)'
                                          : 'Revised: ${_revisedDeliveryDate!.day.toString().padLeft(2, '0')}/${_revisedDeliveryDate!.month.toString().padLeft(2, '0')}/${_revisedDeliveryDate!.year}',
                                    ),
                                    onPressed: () async {
                                      final now = DateTime.now();
                                      final picked = await showDatePicker(
                                        context: ctx,
                                        initialDate:
                                            _revisedDeliveryDate ??
                                            _expectedDeliveryDate ??
                                            now.add(const Duration(days: 10)),
                                        firstDate: DateTime(
                                          now.year,
                                          now.month,
                                          now.day,
                                        ),
                                        lastDate: now.add(
                                          const Duration(days: 730),
                                        ),
                                      );
                                      if (picked != null) {
                                        setState(
                                          () => _revisedDeliveryDate = picked,
                                        );
                                        setSheet(() {});
                                      }
                                    },
                                  ),
                                  if (_revisedDeliveryDate != null)
                                    IconButton(
                                      tooltip: 'Clear revised date',
                                      icon: const Icon(Icons.close, size: 17),
                                      onPressed: () {
                                        setState(
                                          () => _revisedDeliveryDate = null,
                                        );
                                        setSheet(() {});
                                      },
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            _AddedCustomItemsTable(
                              items: _items,
                              editingIndex: _editingIndex,
                              onEdit: (idx) {
                                setSheet(() {
                                  _editingIndex = idx;
                                  _draftItem = _items[idx];
                                  _draftFormSeed++;
                                });
                              },
                              onRemove: (idx) {
                                setSheet(() {
                                  _items.removeAt(idx);
                                  if (_editingIndex == idx) {
                                    _editingIndex = null;
                                    _draftItem = _newBlankItem();
                                    _draftFormSeed++;
                                  } else if (_editingIndex != null &&
                                      _editingIndex! > idx) {
                                    _editingIndex = _editingIndex! - 1;
                                  }
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isCompact ? 14 : 24,
                      vertical: isCompact ? 12 : 14,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(top: BorderSide(color: AppPalette.divider)),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 10,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            OutlinedButton.icon(
                              icon: Icon(
                                _editingIndex != null
                                    ? Icons.save_outlined
                                    : Icons.playlist_add_rounded,
                                size: 18,
                              ),
                              label: Text(
                                _editingIndex != null
                                    ? 'Save Item Changes'
                                    : 'Add Another Item',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF380B13),
                                side: const BorderSide(
                                  color: Color(0xFF380B13),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                              onPressed: () => _commitDraftToTable(
                                refresh: () => setSheet(() {}),
                              ),
                            ),
                            Text(
                              _items.isEmpty
                                  ? 'Fill details & add to list or submit directly'
                                  : '${_items.length} item${_items.length == 1 ? '' : 's'} ready in table',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppPalette.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        FilledButton.icon(
                          icon: _loading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.check_circle_outline,
                                  size: 18,
                                ),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF380B13),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 14,
                            ),
                          ),
                          onPressed: _loading || _uploading
                              ? null
                              : () async {
                                  final ok = await _submitCustomOrder(
                                    refresh: () => setSheet(() {}),
                                  );
                                  if (ok && ctx.mounted) {
                                    Navigator.pop(ctx);
                                  }
                                },
                          label: Text(
                            _loading ? 'Submitting…' : 'Submit Custom Order',
                          ),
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
}

class _CustomOrderItemForm extends StatefulWidget {
  const _CustomOrderItemForm({
    super.key,
    required this.item,
    required this.index,
    required this.isEditing,
    required this.onChanged,
    required this.onPickImages,
    required this.onPickVideos,
    required this.onRemoveImage,
    required this.onRemoveVideo,
    required this.onCommitItem,
    this.onCancelEdit,
  });

  final CustomOrderItem item;
  final int index;
  final bool isEditing;
  final void Function(CustomOrderItem) onChanged;
  final VoidCallback onPickImages;
  final VoidCallback onPickVideos;
  final void Function(int) onRemoveImage;
  final void Function(int) onRemoveVideo;
  final VoidCallback onCommitItem;
  final VoidCallback? onCancelEdit;

  @override
  State<_CustomOrderItemForm> createState() => _CustomOrderItemFormState();
}

class _CustomOrderItemFormState extends State<_CustomOrderItemForm> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _grossMinCtrl;
  late final TextEditingController _grossMaxCtrl;
  late final TextEditingController _netMinCtrl;
  late final TextEditingController _netMaxCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _designRefCtrl;
  late final TextEditingController _stoneWtCtrl;
  late final TextEditingController _stoneCountCtrl;
  late final TextEditingController _stoneDetailsCtrl;
  late final TextEditingController _estPriceCtrl;
  late final TextEditingController _notesCtrl;

  String? _selectedMasterItem;
  String? _selectedDesign;
  String? _selectedBrand;
  String? _selectedStone;
  String? _selectedShade;
  String? _selectedSize;
  bool _manualTitleEdited = false;

  static String _fmtInitial(double? v) =>
      v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString());

  void _syncAutoTitle(
    CustomOrderItem current, {
    String? purity,
    bool clearPurity = false,
    String? metal,
    bool clearMetal = false,
    String? masterItem,
    String? category,
    bool clearCategory = false,
    String? design,
    bool syncDesignRef = false,
    String? shade,
    String? size,
  }) {
    final p = clearPurity ? null : (purity ?? current.purity);
    final m = clearMetal ? null : (metal ?? current.metal);
    final i = masterItem ?? _selectedMasterItem;
    final d = design ?? _selectedDesign;
    final sh = shade ?? _selectedShade;
    final sz = size ?? _selectedSize;

    final refParts = <String>[
      if (d != null && d.isNotEmpty) 'Design: $d',
      if (sh != null && sh.isNotEmpty) 'Shade: $sh',
      if (sz != null && sz.isNotEmpty) 'Size: $sz',
    ];
    final combinedRef = refParts.isNotEmpty
        ? refParts.join(' · ')
        : (syncDesignRef ? null : current.designReference);
    if (refParts.isNotEmpty || syncDesignRef) {
      _designRefCtrl.text = combinedRef ?? '';
    }

    var nextName = current.itemName;
    if (!_manualTitleEdited) {
      final titleParts = <String>[
        if (p != null && p.trim().isNotEmpty) p.trim(),
        if (m != null && m.trim().isNotEmpty) m.trim(),
        if (i != null && i.trim().isNotEmpty) i.trim(),
      ];
      nextName = titleParts.join(' ');
      _nameCtrl.text = nextName;
    }

    widget.onChanged(
      current.copyWith(
        purity: p,
        clearPurity: clearPurity,
        metal: m,
        clearMetal: clearMetal,
        category: clearCategory ? null : (category ?? current.category),
        clearCategory: clearCategory,
        itemName: nextName,
        designReference: combinedRef,
        clearDesignReference: syncDesignRef && refParts.isEmpty,
      ),
    );
  }

  List<MetalMasterEntry> _metalsForPurity(
    List<MetalMasterEntry> metals,
    List<PurityMasterEntry> purities,
    List<ItemMasterEntry> masterItems,
    String? purity,
  ) {
    final pNorm = (purity ?? '').trim().toLowerCase();
    if (pNorm.isEmpty) return metals;
    final sp = purities
        .where(
          (p) =>
              p.karat.trim().toLowerCase() == pNorm ||
              p.name.trim().toLowerCase() == pNorm,
        )
        .firstOrNull;
    return metals.where((m) {
      if (sp != null &&
          m.purityId.trim().isNotEmpty &&
          m.purityId.trim().toLowerCase() == sp.id.trim().toLowerCase()) {
        return true;
      }
      final mKarat = m.purityKarat.trim().toLowerCase();
      if (mKarat.isNotEmpty &&
          (mKarat == pNorm ||
              (sp != null && mKarat == sp.karat.trim().toLowerCase()))) {
        return true;
      }
      if (sp != null &&
          sp.metalId.trim().isNotEmpty &&
          m.id.trim().toLowerCase() == sp.metalId.trim().toLowerCase()) {
        return true;
      }
      return masterItems.any(
        (it) =>
            it.purityKarat.trim().toLowerCase() == pNorm &&
            (it.metalId.trim().toLowerCase() == m.id.trim().toLowerCase() ||
                it.metalName.trim().toLowerCase() ==
                    m.name.trim().toLowerCase()),
      );
    }).toList();
  }

  List<ItemMasterEntry> _itemsForSelection(
    List<ItemMasterEntry> masterItems,
    List<MetalMasterEntry> metals,
    List<PurityMasterEntry> purities, {
    required String? purity,
    required String? metal,
  }) {
    final pNorm = (purity ?? '').trim().toLowerCase();
    final mNorm = (metal ?? '').trim().toLowerCase();
    if (pNorm.isEmpty && mNorm.isEmpty) return masterItems;

    final sp = pNorm.isEmpty
        ? null
        : purities
              .where(
                (p) =>
                    p.karat.trim().toLowerCase() == pNorm ||
                    p.name.trim().toLowerCase() == pNorm,
              )
              .firstOrNull;
    final sm = mNorm.isEmpty
        ? null
        : metals
              .where((m) => m.name.trim().toLowerCase() == mNorm)
              .firstOrNull;
    final allowedMetals = mNorm.isNotEmpty
        ? const <MetalMasterEntry>[]
        : _metalsForPurity(metals, purities, masterItems, purity);
    final allowedMetalIds =
        allowedMetals.map((m) => m.id.trim().toLowerCase()).toSet();
    final allowedMetalNames =
        allowedMetals.map((m) => m.name.trim().toLowerCase()).toSet();

    return masterItems.where((entry) {
      if (mNorm.isNotEmpty) {
        final byId =
            sm != null &&
            entry.metalId.trim().isNotEmpty &&
            entry.metalId.trim().toLowerCase() == sm.id.trim().toLowerCase();
        final byName = entry.metalName.trim().toLowerCase() == mNorm;
        if (!byId && !byName) return false;
      } else if (pNorm.isNotEmpty) {
        final eMetalId = entry.metalId.trim().toLowerCase();
        final eMetalName = entry.metalName.trim().toLowerCase();
        final ePurity = entry.purityKarat.trim().toLowerCase();
        final matchesMetal =
            (eMetalId.isNotEmpty && allowedMetalIds.contains(eMetalId)) ||
            (eMetalName.isNotEmpty && allowedMetalNames.contains(eMetalName));
        final matchesPurity =
            ePurity.isNotEmpty &&
            (ePurity == pNorm ||
                (sp != null && ePurity == sp.karat.trim().toLowerCase()));
        if (!matchesMetal && !matchesPurity) return false;
      }

      if (pNorm.isNotEmpty && entry.purityKarat.trim().isNotEmpty) {
        final ePurity = entry.purityKarat.trim().toLowerCase();
        if (ePurity != pNorm &&
            (sp == null || ePurity != sp.karat.trim().toLowerCase())) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  List<CategoryMasterEntry> _categoriesForSelection(
    List<CategoryMasterEntry> categories,
    List<ItemMasterEntry> masterItems,
    List<ItemMasterEntry> visibleItems, {
    required String? itemName,
    required String? metal,
    required String? purity,
  }) {
    final iNorm = (itemName ?? '').trim().toLowerCase();
    final mNorm = (metal ?? '').trim().toLowerCase();
    final pNorm = (purity ?? '').trim().toLowerCase();

    if (iNorm.isNotEmpty) {
      final si = masterItems
          .where((it) => it.name.trim().toLowerCase() == iNorm)
          .firstOrNull;
      return categories.where((c) {
        final byId =
            si != null &&
            c.itemId.trim().isNotEmpty &&
            c.itemId.trim().toLowerCase() == si.id.trim().toLowerCase();
        final byName = c.itemName.trim().toLowerCase() == iNorm;
        if (!byId && !byName) return false;
        if (mNorm.isNotEmpty && c.metalName.trim().isNotEmpty) {
          if (c.metalName.trim().toLowerCase() != mNorm) return false;
        }
        return true;
      }).toList();
    }

    if (mNorm.isNotEmpty || pNorm.isNotEmpty) {
      final itemIds = visibleItems
          .map((it) => it.id.trim().toLowerCase())
          .where((id) => id.isNotEmpty)
          .toSet();
      final itemNames = visibleItems
          .map((it) => it.name.trim().toLowerCase())
          .where((n) => n.isNotEmpty)
          .toSet();
      return categories.where((c) {
        final hasItem =
            c.itemId.trim().isNotEmpty || c.itemName.trim().isNotEmpty;
        if (hasItem) {
          final matchesVisibleItem =
              itemIds.contains(c.itemId.trim().toLowerCase()) ||
              itemNames.contains(c.itemName.trim().toLowerCase());
          if (!matchesVisibleItem) return false;
        }
        if (mNorm.isNotEmpty && c.metalName.trim().isNotEmpty) {
          if (c.metalName.trim().toLowerCase() != mNorm) return false;
        }
        if (pNorm.isNotEmpty && c.purityKarat.trim().isNotEmpty) {
          if (c.purityKarat.trim().toLowerCase() != pNorm) return false;
        }
        return hasItem ||
            c.metalName.trim().isNotEmpty ||
            c.purityKarat.trim().isNotEmpty;
      }).toList();
    }

    return categories;
  }

  List<ItemDesignMasterEntry> _designsForSelection(
    List<ItemDesignMasterEntry> designs,
    List<CategoryMasterEntry> visibleCategories, {
    required String? itemName,
    required String? category,
    required String? metal,
    required String? purity,
  }) {
    final catNorm = (category ?? '').trim().toLowerCase();
    final iNorm = (itemName ?? '').trim().toLowerCase();
    final mNorm = (metal ?? '').trim().toLowerCase();
    final pNorm = (purity ?? '').trim().toLowerCase();
    final visibleCatNames = visibleCategories
        .map((c) => c.name.trim().toLowerCase())
        .where((n) => n.isNotEmpty)
        .toSet();

    if (catNorm.isNotEmpty) {
      return designs.where((d) {
        final dCat = d.categoryName.trim().toLowerCase();
        return dCat == catNorm || (iNorm.isNotEmpty && dCat == iNorm);
      }).toList();
    }
    if (iNorm.isNotEmpty) {
      return designs.where((d) {
        final dCat = d.categoryName.trim().toLowerCase();
        return dCat == iNorm || visibleCatNames.contains(dCat);
      }).toList();
    }
    if (mNorm.isNotEmpty || pNorm.isNotEmpty) {
      return designs.where((d) {
        final dCat = d.categoryName.trim().toLowerCase();
        return dCat.isEmpty || visibleCatNames.contains(dCat);
      }).toList();
    }
    return designs;
  }

  List<SizeMasterEntry> _sizesForItem(
    List<SizeMasterEntry> allSizes,
    String? itemName,
  ) {
    final iNorm = (itemName ?? '').trim().toLowerCase();
    if (iNorm.isEmpty) return const [];
    return allSizes
        .where((s) => s.isActive && s.category.trim().toLowerCase() == iNorm)
        .toList();
  }

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _nameCtrl = TextEditingController(text: item.itemName);
    _manualTitleEdited = item.itemName.trim().isNotEmpty;
    _grossMinCtrl = TextEditingController(
      text: _fmtInitial(item.grossWeightMinGrams ?? item.grossWeightGrams),
    );
    _grossMaxCtrl = TextEditingController(
      text: _fmtInitial(item.grossWeightMaxGrams),
    );
    _netMinCtrl = TextEditingController(
      text: _fmtInitial(item.netWeightMinGrams ?? item.netWeightGrams),
    );
    _netMaxCtrl = TextEditingController(
      text: _fmtInitial(item.netWeightMaxGrams),
    );
    _qtyCtrl = TextEditingController(text: item.quantity.toString());
    _designRefCtrl = TextEditingController(text: item.designReference ?? '');
    _stoneWtCtrl = TextEditingController(
      text: _fmtInitial(item.stoneWeightGrams),
    );
    _stoneCountCtrl = TextEditingController(
      text: item.stoneCount?.toString() ?? '',
    );
    _stoneDetailsCtrl = TextEditingController(text: item.stoneDetails ?? '');
    _estPriceCtrl = TextEditingController(
      text: _fmtInitial(item.estimatedPrice),
    );
    _notesCtrl = TextEditingController(text: item.notes ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _grossMinCtrl.dispose();
    _grossMaxCtrl.dispose();
    _netMinCtrl.dispose();
    _netMaxCtrl.dispose();
    _qtyCtrl.dispose();
    _designRefCtrl.dispose();
    _stoneWtCtrl.dispose();
    _stoneCountCtrl.dispose();
    _stoneDetailsCtrl.dispose();
    _estPriceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  double? _parseOptionalDouble(String v) {
    final trimmed = v.trim();
    if (trimmed.isEmpty) return null;
    return double.tryParse(trimmed);
  }

  Widget _responsiveColumns(
    double availableWidth,
    List<Widget> children, {
    double spacing = 12,
    double runSpacing = 12,
    required int columns,
  }) {
    final cols = columns.clamp(1, children.length.clamp(1, 6));
    final colWidth = ((availableWidth - (spacing * (cols - 1))) / cols)
        .clamp(120.0, availableWidth);
    return Wrap(
      spacing: spacing,
      runSpacing: runSpacing,
      children: children
          .map((child) => SizedBox(width: colWidth, child: child))
          .toList(),
    );
  }

  Widget _weightRangeCard({
    required String title,
    required String hintMin,
    required String hintMax,
    required TextEditingController minCtrl,
    required TextEditingController maxCtrl,
    required double? minVal,
    required double? maxVal,
    required void Function(double? min, double? max) onRangeChanged,
  }) {
    final hasInvalidOrder =
        minVal != null && maxVal != null && minVal > maxVal;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFCF9F4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasInvalidOrder
              ? AppPalette.warning
              : const Color(0xFFE5DAC6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.scale_outlined,
                size: 14,
                color: AppPalette.goldDark,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF3E2D18),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: minCtrl,
                  decoration: InputDecoration(
                    labelText: 'Min (g)',
                    hintText: hintMin,
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    border: const OutlineInputBorder(),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (v) =>
                      onRangeChanged(_parseOptionalDouble(v), maxVal),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '–',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppPalette.textSecondary,
                  ),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: maxCtrl,
                  decoration: InputDecoration(
                    labelText: 'Max (g)',
                    hintText: hintMax,
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    border: const OutlineInputBorder(),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (v) =>
                      onRangeChanged(minVal, _parseOptionalDouble(v)),
                ),
              ),
            ],
          ),
          if (hasInvalidOrder) ...[
            const SizedBox(height: 4),
            const Text(
              'Min exceeds Max (auto-balanced on add)',
              style: TextStyle(
                fontSize: 10.5,
                color: AppPalette.goldDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _countStepperField({
    required String label,
    required TextEditingController controller,
    required int minValue,
    bool allowEmpty = false,
    String hintText = '1',
    required ValueChanged<int?> onChanged,
  }) {
    final parsed = int.tryParse(controller.text.trim());
    final current = parsed ?? (allowEmpty ? 0 : minValue);
    final canDecrement = allowEmpty ? current > 0 : current > minValue;

    void apply(int? next) {
      final text = next == null ? '' : next.toString();
      controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      onChanged(next);
    }

    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Decrease $label',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.remove_rounded, size: 18),
            onPressed: canDecrement
                ? () {
                    final next = current - 1;
                    if (allowEmpty && next <= 0) {
                      apply(null);
                    } else {
                      apply(math.max(minValue, next));
                    }
                  }
                : null,
          ),
          Expanded(
            child: TextField(
              controller: controller,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: Color(0xFF1F1715),
              ),
              decoration: InputDecoration(
                hintText: hintText,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
              onChanged: (raw) {
                final trimmed = raw.trim();
                if (trimmed.isEmpty) {
                  onChanged(allowEmpty ? null : minValue);
                  return;
                }
                final v = int.tryParse(trimmed);
                if (v == null) return;
                if (allowEmpty && v <= 0) {
                  onChanged(null);
                } else {
                  onChanged(math.max(minValue, v));
                }
              },
            ),
          ),
          IconButton(
            tooltip: 'Increase $label',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.add_rounded, size: 18),
            onPressed: () {
              final next = current < minValue ? minValue : current + 1;
              apply(next);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final scheme = Theme.of(context).colorScheme;
    final commerce = context.watch<CommerceStore>();

    final categories = commerce.categoriesMaster;
    final metals = commerce.metals;
    final purities = commerce.purities;
    final masterItems = commerce.itemsMaster;
    final designs = commerce.itemDesigns;
    final stones = commerce.stones;
    final brands = commerce.brands;
    final shades = commerce.shades;
    final sizes = commerce.sizes;

    final visiblePurities = purities;
    final visibleMetals = _metalsForPurity(
      metals,
      purities,
      masterItems,
      item.purity,
    );
    final visibleItems = _itemsForSelection(
      masterItems,
      metals,
      purities,
      purity: item.purity,
      metal: item.metal,
    );
    final visibleCategories = _categoriesForSelection(
      categories,
      masterItems,
      visibleItems,
      itemName: _selectedMasterItem,
      metal: item.metal,
      purity: item.purity,
    );
    final visibleDesigns = _designsForSelection(
      designs,
      visibleCategories,
      itemName: _selectedMasterItem,
      category: item.category,
      metal: item.metal,
      purity: item.purity,
    );
    final visibleSizes = _sizesForItem(sizes, _selectedMasterItem);

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE6DDD0)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 540;
          final innerPad = isNarrow ? 14.0 : 20.0;
          final w = (constraints.maxWidth - innerPad * 2).clamp(200.0, 2000.0);
          final step1Cols = w >= 920 ? 4 : (w >= 540 ? 2 : 1);
          final step2Cols = w >= 980 ? 5 : (w >= 680 ? 3 : (w >= 460 ? 2 : 1));
          final specsCols = w >= 960 ? 4 : (w >= 560 ? 2 : 1);
          final summaryCols = w >= 720 ? 2 : 1;

          return Padding(
            padding: EdgeInsets.all(innerPad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF380B13),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        widget.isEditing
                            ? 'EDITING ITEM ${widget.index + 1}'
                            : 'ITEM ${widget.index + 1}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: Color(0xFFF3E5AB),
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    const Text(
                      'Master Jewellery Specifications',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: Color(0xFF1F1715),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // STEP 1: Purity -> Metal -> Item -> Category
                _responsiveColumns(
                  w,
                  columns: step1Cols,
                  [
                    SearchableComboBox<String>(
                      label: '1. Purity *',
                      hint: 'Select purity (e.g. 22K)',
                      items: visiblePurities
                          .map(
                            (p) => ComboBoxItem(
                              value: p.karat,
                              label: '${p.name} (${p.karat})',
                            ),
                          )
                          .toList(),
                      selectedValue: item.purity,
                      onChanged: (v) {
                        final nextMetals = _metalsForPurity(
                          metals,
                          purities,
                          masterItems,
                          v,
                        );
                        final keepMetal =
                            item.metal != null &&
                                nextMetals.any(
                                  (m) =>
                                      m.name.trim().toLowerCase() ==
                                      item.metal!.trim().toLowerCase(),
                                )
                            ? item.metal
                            : null;
                        final nextItems = _itemsForSelection(
                          masterItems,
                          metals,
                          purities,
                          purity: v,
                          metal: keepMetal,
                        );
                        final keepItem =
                            _selectedMasterItem != null &&
                                nextItems.any(
                                  (it) =>
                                      it.name.trim().toLowerCase() ==
                                      _selectedMasterItem!
                                          .trim()
                                          .toLowerCase(),
                                )
                            ? _selectedMasterItem
                            : null;
                        final nextCats = _categoriesForSelection(
                          categories,
                          masterItems,
                          nextItems,
                          itemName: keepItem,
                          metal: keepMetal,
                          purity: v,
                        );
                        final keepCat =
                            item.category != null &&
                                nextCats.any(
                                  (c) =>
                                      c.name.trim().toLowerCase() ==
                                      item.category!.trim().toLowerCase(),
                                )
                            ? item.category
                            : null;
                        final nextDesigns = _designsForSelection(
                          designs,
                          nextCats,
                          itemName: keepItem,
                          category: keepCat,
                          metal: keepMetal,
                          purity: v,
                        );
                        final keepDesign =
                            _selectedDesign != null &&
                                nextDesigns.any(
                                  (d) =>
                                      d.name.trim().toLowerCase() ==
                                      _selectedDesign!.trim().toLowerCase(),
                                )
                            ? _selectedDesign
                            : null;
                        final nextSizes = _sizesForItem(sizes, keepItem);
                        final keepSize =
                            _selectedSize != null &&
                                nextSizes.any(
                                  (s) =>
                                      s.sizeLabel.trim().toLowerCase() ==
                                      _selectedSize!.trim().toLowerCase(),
                                )
                            ? _selectedSize
                            : null;
                        setState(() {
                          _selectedMasterItem = keepItem;
                          _selectedDesign = keepDesign;
                          _selectedSize = keepSize;
                        });
                        _syncAutoTitle(
                          item,
                          purity: v,
                          clearPurity: v == null,
                          metal: keepMetal,
                          clearMetal: keepMetal == null,
                          masterItem: keepItem,
                          category: keepCat,
                          clearCategory: keepCat == null,
                          design: keepDesign,
                          size: keepSize,
                          syncDesignRef: true,
                        );
                      },
                    ),
                    SearchableComboBox<String>(
                      label: '2. Metal *',
                      hint:
                          (item.purity ?? '').isNotEmpty &&
                              visibleMetals.isEmpty
                          ? 'No metals for ${item.purity}'
                          : 'Select metal (e.g. Gold)',
                      items: visibleMetals
                          .map(
                            (m) => ComboBoxItem(value: m.name, label: m.name),
                          )
                          .toList(),
                      selectedValue: item.metal,
                      onChanged: (v) {
                        final nextItems = _itemsForSelection(
                          masterItems,
                          metals,
                          purities,
                          purity: item.purity,
                          metal: v,
                        );
                        final keepItem =
                            _selectedMasterItem != null &&
                                nextItems.any(
                                  (it) =>
                                      it.name.trim().toLowerCase() ==
                                      _selectedMasterItem!
                                          .trim()
                                          .toLowerCase(),
                                )
                            ? _selectedMasterItem
                            : null;
                        final nextCats = _categoriesForSelection(
                          categories,
                          masterItems,
                          nextItems,
                          itemName: keepItem,
                          metal: v,
                          purity: item.purity,
                        );
                        final keepCat =
                            item.category != null &&
                                nextCats.any(
                                  (c) =>
                                      c.name.trim().toLowerCase() ==
                                      item.category!.trim().toLowerCase(),
                                )
                            ? item.category
                            : null;
                        final nextDesigns = _designsForSelection(
                          designs,
                          nextCats,
                          itemName: keepItem,
                          category: keepCat,
                          metal: v,
                          purity: item.purity,
                        );
                        final keepDesign =
                            _selectedDesign != null &&
                                nextDesigns.any(
                                  (d) =>
                                      d.name.trim().toLowerCase() ==
                                      _selectedDesign!.trim().toLowerCase(),
                                )
                            ? _selectedDesign
                            : null;
                        final nextSizes = _sizesForItem(sizes, keepItem);
                        final keepSize =
                            _selectedSize != null &&
                                nextSizes.any(
                                  (s) =>
                                      s.sizeLabel.trim().toLowerCase() ==
                                      _selectedSize!.trim().toLowerCase(),
                                )
                            ? _selectedSize
                            : null;
                        setState(() {
                          _selectedMasterItem = keepItem;
                          _selectedDesign = keepDesign;
                          _selectedSize = keepSize;
                        });
                        _syncAutoTitle(
                          item,
                          metal: v,
                          clearMetal: v == null,
                          masterItem: keepItem,
                          category: keepCat,
                          clearCategory: keepCat == null,
                          design: keepDesign,
                          size: keepSize,
                          syncDesignRef: true,
                        );
                      },
                    ),
                    SearchableComboBox<String>(
                      label: '3. Item *',
                      hint:
                          (item.metal ?? '').isNotEmpty && visibleItems.isEmpty
                          ? 'No items for ${item.metal}'
                          : 'Select jewellery item',
                      items: visibleItems
                          .map(
                            (it) => ComboBoxItem(value: it.name, label: it.name),
                          )
                          .toList(),
                      selectedValue: _selectedMasterItem,
                      onChanged: (v) {
                        final nextCats = _categoriesForSelection(
                          categories,
                          masterItems,
                          visibleItems,
                          itemName: v,
                          metal: item.metal,
                          purity: item.purity,
                        );
                        String? nextCat;
                        if (item.category != null &&
                            nextCats.any(
                              (c) =>
                                  c.name.trim().toLowerCase() ==
                                  item.category!.trim().toLowerCase(),
                            )) {
                          nextCat = item.category;
                        } else if (v != null && nextCats.length == 1) {
                          nextCat = nextCats.first.name;
                        }
                        final nextDesigns = _designsForSelection(
                          designs,
                          nextCats,
                          itemName: v,
                          category: nextCat,
                          metal: item.metal,
                          purity: item.purity,
                        );
                        final keepDesign =
                            _selectedDesign != null &&
                                nextDesigns.any(
                                  (d) =>
                                      d.name.trim().toLowerCase() ==
                                      _selectedDesign!.trim().toLowerCase(),
                                )
                            ? _selectedDesign
                            : null;
                        final nextSizes = _sizesForItem(sizes, v);
                        final keepSize =
                            _selectedSize != null &&
                                nextSizes.any(
                                  (s) =>
                                      s.sizeLabel.trim().toLowerCase() ==
                                      _selectedSize!.trim().toLowerCase(),
                                )
                            ? _selectedSize
                            : null;
                        setState(() {
                          _selectedMasterItem = v;
                          _selectedDesign = keepDesign;
                          _selectedSize = keepSize;
                        });
                        _syncAutoTitle(
                          item,
                          masterItem: v,
                          category: nextCat,
                          clearCategory: nextCat == null,
                          design: keepDesign,
                          size: keepSize,
                          syncDesignRef: true,
                        );
                      },
                    ),
                    SearchableComboBox<String>(
                      label: '4. Category',
                      hint:
                          (_selectedMasterItem ?? '').isNotEmpty &&
                              visibleCategories.isEmpty
                          ? 'No categories for $_selectedMasterItem'
                          : 'Select category',
                      items: visibleCategories
                          .map(
                            (c) => ComboBoxItem(value: c.name, label: c.name),
                          )
                          .toList(),
                      selectedValue: item.category,
                      onChanged: (v) {
                        final nextDesigns = _designsForSelection(
                          designs,
                          visibleCategories,
                          itemName: _selectedMasterItem,
                          category: v,
                          metal: item.metal,
                          purity: item.purity,
                        );
                        final keepDesign =
                            _selectedDesign != null &&
                                nextDesigns.any(
                                  (d) =>
                                      d.name.trim().toLowerCase() ==
                                      _selectedDesign!.trim().toLowerCase(),
                                )
                            ? _selectedDesign
                            : null;
                        setState(() => _selectedDesign = keepDesign);
                        _syncAutoTitle(
                          item,
                          category: v,
                          clearCategory: v == null,
                          design: keepDesign,
                          syncDesignRef: true,
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // STEP 2: Design, Brand, Stone, Shade / Finish, Size / Dimension
                _responsiveColumns(
                  w,
                  columns: step2Cols,
                  [
                    SearchableComboBox<String>(
                      label: '5. Design',
                      hint: 'Select design pattern',
                      items: visibleDesigns
                          .map(
                            (d) => ComboBoxItem(
                              value: d.name,
                              label: d.name,
                              subtitle: d.categoryName.isNotEmpty
                                  ? d.categoryName
                                  : null,
                            ),
                          )
                          .toList(),
                      selectedValue: _selectedDesign,
                      onChanged: (v) {
                        setState(() => _selectedDesign = v);
                        _syncAutoTitle(item, design: v, syncDesignRef: true);
                      },
                    ),
                    SearchableComboBox<String>(
                      label: '6. Brand',
                      hint: 'Select brand',
                      items: brands
                          .map(
                            (b) => ComboBoxItem(value: b.name, label: b.name),
                          )
                          .toList(),
                      selectedValue: _selectedBrand,
                      onChanged: (v) {
                        setState(() => _selectedBrand = v);
                        if (v != null && v.isNotEmpty) {
                          final cur = _notesCtrl.text.trim();
                          final updated = cur.isEmpty
                              ? 'Preferred brand: $v'
                              : (cur.contains('Preferred brand:')
                                    ? cur
                                    : '$cur · Preferred brand: $v');
                          _notesCtrl.text = updated;
                          widget.onChanged(item.copyWith(notes: updated));
                        }
                      },
                    ),
                    SearchableComboBox<String>(
                      label: '7. Stone',
                      hint: 'Select gemstone',
                      items: stones
                          .map(
                            (s) => ComboBoxItem(
                              value: s.stoneType,
                              label: s.clarity.isNotEmpty
                                  ? '${s.stoneType} (${s.clarity})'
                                  : s.stoneType,
                            ),
                          )
                          .toList(),
                      selectedValue: _selectedStone,
                      onChanged: (v) {
                        setState(() => _selectedStone = v);
                        if (v != null && v.isNotEmpty) {
                          _stoneDetailsCtrl.text = v;
                          widget.onChanged(item.copyWith(stoneDetails: v));
                        }
                      },
                    ),
                    SearchableComboBox<String>(
                      label: '8. Shade / Finish',
                      hint: 'Select shade',
                      items: shades
                          .map(
                            (s) => ComboBoxItem(
                              value: s.name,
                              label: s.name,
                              subtitle: s.finishType,
                            ),
                          )
                          .toList(),
                      selectedValue: _selectedShade,
                      onChanged: (v) {
                        setState(() => _selectedShade = v);
                        _syncAutoTitle(item, shade: v);
                      },
                    ),
                    if (visibleSizes.isNotEmpty)
                      SearchableComboBox<String>(
                        label: '9. Size / Dimension',
                        hint: 'Select size',
                        items: visibleSizes
                            .map(
                              (sz) => ComboBoxItem(
                                value: sz.sizeLabel,
                                label: '${sz.category}: ${sz.sizeLabel}',
                                subtitle: sz.standardMm,
                              ),
                            )
                            .toList(),
                        selectedValue: _selectedSize,
                        onChanged: (v) {
                          setState(() => _selectedSize = v);
                          _syncAutoTitle(item, size: v);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                // Title + Quantity + Estimated Price (responsive row)
                if (w >= 680)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: TextField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(
                            labelText:
                                'Custom Item Title * (auto-filled from Purity + Metal + Item)',
                            hintText: 'e.g., 22K Gold Bridal Choker',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onChanged: (v) {
                            _manualTitleEdited = v.trim().isNotEmpty;
                            widget.onChanged(item.copyWith(itemName: v));
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: _countStepperField(
                          label: 'Quantity',
                          controller: _qtyCtrl,
                          minValue: 1,
                          hintText: '1',
                          onChanged: (v) => widget.onChanged(
                            item.copyWith(quantity: math.max(1, v ?? 1)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _estPriceCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Est. Price (₹)',
                            border: OutlineInputBorder(),
                            hintText: '0',
                            isDense: true,
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (v) => widget.onChanged(
                            item.copyWith(estimatedPrice: _parseOptionalDouble(v)),
                          ),
                        ),
                      ),
                    ],
                  )
                else ...[
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText:
                          'Custom Item Title * (auto-filled from Purity + Metal + Item)',
                      hintText: 'e.g., 22K Gold Bridal Choker',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) {
                      _manualTitleEdited = v.trim().isNotEmpty;
                      widget.onChanged(item.copyWith(itemName: v));
                    },
                  ),
                  const SizedBox(height: 10),
                  _responsiveColumns(
                    w,
                    columns: w >= 340 ? 2 : 1,
                    [
                      _countStepperField(
                        label: 'Quantity',
                        controller: _qtyCtrl,
                        minValue: 1,
                        hintText: '1',
                        onChanged: (v) => widget.onChanged(
                          item.copyWith(quantity: math.max(1, v ?? 1)),
                        ),
                      ),
                      TextField(
                        controller: _estPriceCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Est. Price (₹)',
                          border: OutlineInputBorder(),
                          hintText: '0',
                          isDense: true,
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (v) => widget.onChanged(
                          item.copyWith(estimatedPrice: _parseOptionalDouble(v)),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                // Gross Weight Range, Net Weight Range, Stone Weight & Stone Count
                _responsiveColumns(
                  w,
                  columns: specsCols,
                  [
                    _weightRangeCard(
                      title: 'Gross Weight Range (g)',
                      hintMin: '45.0',
                      hintMax: '50.0',
                      minCtrl: _grossMinCtrl,
                      maxCtrl: _grossMaxCtrl,
                      minVal: item.grossWeightMinGrams,
                      maxVal: item.grossWeightMaxGrams,
                      onRangeChanged: (min, max) {
                        widget.onChanged(
                          item.copyWith(
                            grossWeightMinGrams: min,
                            grossWeightMaxGrams: max,
                            grossWeightGrams: max ?? min,
                          ),
                        );
                      },
                    ),
                    _weightRangeCard(
                      title: 'Net Weight Range (g)',
                      hintMin: '40.0',
                      hintMax: '45.0',
                      minCtrl: _netMinCtrl,
                      maxCtrl: _netMaxCtrl,
                      minVal: item.netWeightMinGrams,
                      maxVal: item.netWeightMaxGrams,
                      onRangeChanged: (min, max) {
                        widget.onChanged(
                          item.copyWith(
                            netWeightMinGrams: min,
                            netWeightMaxGrams: max,
                            netWeightGrams: max ?? min,
                          ),
                        );
                      },
                    ),
                    TextField(
                      controller: _stoneWtCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Stone Weight (g)',
                        border: OutlineInputBorder(),
                        hintText: '2.5',
                        isDense: true,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (v) => widget.onChanged(
                        item.copyWith(stoneWeightGrams: _parseOptionalDouble(v)),
                      ),
                    ),
                    _countStepperField(
                      label: 'Stone Count',
                      controller: _stoneCountCtrl,
                      minValue: 0,
                      allowEmpty: true,
                      hintText: '0',
                      onChanged: (v) => widget.onChanged(
                        item.copyWith(
                          stoneCount: v,
                          clearStoneCount: v == null,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _responsiveColumns(
                  w,
                  columns: summaryCols,
                  [
                    TextField(
                      controller: _designRefCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Design Reference / Combined Summary',
                        hintText:
                            'Auto-summarizes Design, Shade, Size or custom notes',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      maxLines: 2,
                      onChanged: (v) => widget.onChanged(
                        item.copyWith(designReference: v.isEmpty ? null : v),
                      ),
                    ),
                    TextField(
                      controller: _stoneDetailsCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Additional Stone Specification (optional)',
                        border: OutlineInputBorder(),
                        hintText:
                            'e.g., VVS1 Natural Diamond + Burma Ruby accents',
                        isDense: true,
                      ),
                      maxLines: 2,
                      onChanged: (v) => widget.onChanged(
                        item.copyWith(stoneDetails: v.isEmpty ? null : v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Notes (Optional)',
                    border: OutlineInputBorder(),
                    hintText: 'Any additional notes for the shop...',
                    isDense: true,
                  ),
                  maxLines: 2,
                  onChanged: (v) => widget.onChanged(
                    item.copyWith(notes: v.isEmpty ? null : v),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'Design Media',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 18,
                            ),
                            label: const Text('Add Images'),
                            onPressed: widget.onPickImages,
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.videocam_outlined, size: 18),
                            label: const Text('Add Videos'),
                            onPressed: widget.onPickVideos,
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (widget.onCancelEdit != null)
                            TextButton(
                              onPressed: widget.onCancelEdit,
                              child: const Text('Cancel Edit'),
                            ),
                          FilledButton.icon(
                            icon: Icon(
                              widget.isEditing
                                  ? Icons.save_outlined
                                  : Icons.add_task_rounded,
                              size: 18,
                            ),
                            label: Text(
                              widget.isEditing
                                  ? 'Save Item Changes'
                                  : 'Add Item to Table',
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF7D5B34),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 11,
                              ),
                            ),
                            onPressed: widget.onCommitItem,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (item.designImages.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: item.designImages.asMap().entries.map((entry) {
                      final imgIndex = entry.key;
                      final imgPath = entry.value;
                      return Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              imgPath,
                              width: 72,
                              height: 72,
                              cacheWidth: BinaryMediaService.isAnimatedOrVector(imgPath)
                                  ? null
                                  : 180,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 72,
                                height: 72,
                                color: scheme.surfaceContainerHighest,
                                child: const Icon(Icons.broken_image),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 2,
                            right: 2,
                            child: GestureDetector(
                              onTap: () => widget.onRemoveImage(imgIndex),
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close,
                                  size: 13,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ],
                if (item.designVideos.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: item.designVideos.asMap().entries.map((entry) {
                      final vidIndex = entry.key;
                      return Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              width: 72,
                              height: 72,
                              color: Colors.grey.shade200,
                              child: const Center(
                                child: Icon(
                                  Icons.videocam,
                                  size: 28,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 2,
                            right: 2,
                            child: GestureDetector(
                              onTap: () => widget.onRemoveVideo(vidIndex),
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close,
                                  size: 13,
                                  color: Colors.white,
                                ),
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
          );
        },
      ),
    );
  }
}

class _AddedCustomItemsTable extends StatelessWidget {
  const _AddedCustomItemsTable({
    required this.items,
    required this.editingIndex,
    required this.onEdit,
    required this.onRemove,
  });

  final List<CustomOrderItem> items;
  final int? editingIndex;
  final void Function(int) onEdit;
  final void Function(int) onRemove;

  @override
  Widget build(BuildContext context) {
    final totalQty = items.fold<int>(0, (s, e) => s + math.max(1, e.quantity));
    final totalEst = items.fold<double>(
      0,
      (s, e) => s + ((e.estimatedPrice ?? 0) * math.max(1, e.quantity)),
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE6DDD0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: Color(0xFFF6EFE4),
              borderRadius: BorderRadius.vertical(top: Radius.circular(13)),
              border: Border(bottom: BorderSide(color: Color(0xFFE6DDD0))),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.table_rows_outlined,
                      size: 18,
                      color: Color(0xFF380B13),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Added Items for Custom Order',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: Color(0xFF1F1715),
                        ),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _tableChip('${items.length} Item${items.length == 1 ? '' : 's'}'),
                    _tableChip('Total Qty: $totalQty'),
                    if (totalEst > 0)
                      _tableChip('Est. ₹${totalEst.toStringAsFixed(0)}'),
                  ],
                ),
              ],
            ),
          ),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'No items added to the table yet. Fill the specification form above and tap "Add Item to Table" (or tap "Submit Custom Order" directly for a single item).',
                style: TextStyle(
                  fontSize: 13,
                  color: AppPalette.textSecondary,
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 700) {
                  return Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        for (var i = 0; i < items.length; i++)
                          _mobileRow(items[i], i),
                      ],
                    ),
                  );
                }
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(
                        const Color(0xFFFCF9F4),
                      ),
                      dataRowMinHeight: 54,
                      dataRowMaxHeight: 82,
                      columnSpacing: 18,
                      horizontalMargin: 16,
                      columns: const [
                        DataColumn(label: Text('#')),
                        DataColumn(label: Text('Item & Design')),
                        DataColumn(label: Text('Metal / Purity')),
                        DataColumn(label: Text('Gross Wt Range')),
                        DataColumn(label: Text('Net Wt Range')),
                        DataColumn(label: Text('Stone')),
                        DataColumn(label: Text('Qty'), numeric: true),
                        DataColumn(label: Text('Est. Price'), numeric: true),
                        DataColumn(label: Text('Actions')),
                      ],
                      rows: [
                        for (var i = 0; i < items.length; i++)
                          DataRow(
                            selected: editingIndex == i,
                            color: editingIndex == i
                                ? WidgetStateProperty.all(
                                    const Color(0xFFFDF5E6),
                                  )
                                : null,
                            cells: [
                              DataCell(Text('${i + 1}')),
                              DataCell(
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 240,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        items[i].itemName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                      if ((items[i].designReference ?? '')
                                          .isNotEmpty)
                                        Text(
                                          items[i].designReference!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppPalette.textSecondary,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  [
                                    if ((items[i].purity ?? '').isNotEmpty)
                                      items[i].purity!,
                                    if ((items[i].metal ?? '').isNotEmpty)
                                      items[i].metal!,
                                    if ((items[i].category ?? '').isNotEmpty)
                                      items[i].category!,
                                  ].join(' · ').ifEmpty('—'),
                                ),
                              ),
                              DataCell(
                                Text(items[i].grossWeightRangeLabel ?? '—'),
                              ),
                              DataCell(
                                Text(items[i].netWeightRangeLabel ?? '—'),
                              ),
                              DataCell(
                                Text(
                                  _stoneSummary(items[i]),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              DataCell(Text('${items[i].quantity}')),
                              DataCell(
                                Text(
                                  items[i].estimatedPrice != null &&
                                          items[i].estimatedPrice! > 0
                                      ? '₹${items[i].estimatedPrice!.toStringAsFixed(0)}'
                                      : '—',
                                ),
                              ),
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Edit item',
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                        color: Color(0xFF7D5B34),
                                      ),
                                      onPressed: () => onEdit(i),
                                    ),
                                    IconButton(
                                      tooltip: 'Remove item',
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 18,
                                        color: Colors.red,
                                      ),
                                      onPressed: () => onRemove(i),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _tableChip(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFDCCBB1)),
    ),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: Color(0xFF380B13),
      ),
    ),
  );

  String _stoneSummary(CustomOrderItem item) {
    final parts = <String>[
      if (item.stoneWeightGrams != null && item.stoneWeightGrams! > 0)
        '${CustomOrderItem.formatWeightRange(single: item.stoneWeightGrams) ?? ''}',
      if (item.stoneCount != null && item.stoneCount! > 0)
        '${item.stoneCount} pcs',
      if ((item.stoneDetails ?? '').isNotEmpty) item.stoneDetails!,
    ];
    return parts.isEmpty ? '—' : parts.join(' · ');
  }

  Widget _mobileRow(CustomOrderItem item, int i) {
    final isSelected = editingIndex == i;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFFFDF5E6) : const Color(0xFFFCF9F4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isSelected ? AppPalette.goldDark : const Color(0xFFE6DDD0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 11,
                backgroundColor: const Color(0xFF380B13),
                child: Text(
                  '${i + 1}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFF3E5AB),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.itemName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Edit item',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: Color(0xFF7D5B34),
                ),
                onPressed: () => onEdit(i),
              ),
              IconButton(
                tooltip: 'Remove item',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: Colors.red,
                ),
                onPressed: () => onRemove(i),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                'Qty: ${item.quantity}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              Text(
                'Gross Wt: ${item.grossWeightRangeLabel ?? '—'}',
                style: const TextStyle(fontSize: 12),
              ),
              Text(
                'Net Wt: ${item.netWeightRangeLabel ?? '—'}',
                style: const TextStyle(fontSize: 12),
              ),
              if (item.estimatedPrice != null && item.estimatedPrice! > 0)
                Text(
                  'Est: ₹${item.estimatedPrice!.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

extension _EmptyStringFallback on String {
  String ifEmpty(String fallback) => trim().isEmpty ? fallback : this;
}

class _CustomOrderCard extends StatelessWidget {
  const _CustomOrderCard({required this.order, required this.isOwner});

  final CustomOrderModel order;
  final bool isOwner;

  /// Every attachment across every item — the ERP must be able to see the
  /// designs the customer uploaded, not just their names.
  List<String> get _allImages => [
    for (final item in order.items) ...item.designImages,
  ];

  List<String> get _allVideos => [
    for (final item in order.items) ...item.designVideos,
  ];

  Future<void> _setStatus(
    BuildContext context,
    CustomOrderStatus next, {
    String? notes,
  }) async {
    final erp = context.read<ErpStore>();
    final ok = await erp.updateCustomOrderStatus(
      customOrderId: order.id,
      status: next,
      reviewNotes: notes,
    );
    if (!context.mounted) return;
    if (ok) {
      context.showSuccessToast(
        '${order.customOrderNumber} → ${next.label}',
      );
    } else {
      context.showErrorToast('Could not update ${order.customOrderNumber}');
    }
  }

  /// ERP step 3: turn the approved design request into a shop order issued to
  /// a kaarigar. The endpoint flags the custom order converted and pushes both
  /// `workshop.order.created` (kaarigar) and `erp.custom_order.updated` (ERP).
  void _openConvertDialog(BuildContext context) {
    final erp = context.read<ErpStore>();
    final kaarigars = erp.kaarigars;
    if (kaarigars.isEmpty) {
      context.showErrorToast('Add a kaarigar first (Workshop → Kaarigars)');
      return;
    }

    String? kaarigarId;
    DateTime? dueDate;
    final notesCtrl = TextEditingController();
    var saving = false;
    final first = order.items.isNotEmpty ? order.items : null;
    var metal = first?.first.metal ?? '';
    var purity = first?.first.purity ?? '';

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final navigator = Navigator.of(ctx);
          return AlertDialog(
            title: Text('Shop order · ${order.customOrderNumber}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: kaarigarId,
                    decoration: const InputDecoration(
                      labelText: 'Kaarigar *',
                      border: OutlineInputBorder(),
                    ),
                    items: kaarigars
                        .map(
                          (k) => DropdownMenuItem(
                            value: k.id,
                            child: Text('${k.name} (${k.phone})'),
                          ),
                        )
                        .toList(),
                    onChanged: saving
                        ? null
                        : (v) => setDlg(() => kaarigarId = v),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          initialValue: metal,
                          decoration: const InputDecoration(
                            labelText: 'Metal',
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (v) => metal = v,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          initialValue: purity,
                          decoration: const InputDecoration(
                            labelText: 'Purity',
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (v) => purity = v,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event),
                    title: Text(
                      dueDate == null
                          ? 'Due date (optional)'
                          : 'Due ${dueDate!.toLocal()}'.split(' ').first,
                    ),
                    subtitle: dueDate == null
                        ? null
                        : Text(dueDate.toString().split(' ').first),
                    onTap: saving
                        ? null
                        : () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(
                                const Duration(days: 365),
                              ),
                              initialDate: DateTime.now().add(
                                const Duration(days: 14),
                              ),
                            );
                            if (picked != null) {
                              setDlg(() => dueDate = picked);
                            }
                          },
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Notes for the kaarigar',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => navigator.pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: saving || kaarigarId == null
                    ? null
                    : () async {
                        final kaarigar = kaarigars.firstWhere(
                          (k) => k.id == kaarigarId,
                        );
                        setDlg(() => saving = true);
                        final result =
                            await erp.createWorkshopOrderFromCustomOrder(
                              customOrderId: order.id,
                              kaarigarId: kaarigarId!,
                              kaarigarName: kaarigar.name,
                              metal: metal,
                              purity: purity,
                              dueDate: dueDate,
                              notes: notesCtrl.text,
                            );
                        navigator.pop();
                        if (!context.mounted) return;
                        if (result != null) {
                          context.showSuccessToast(
                            '${result.orderNumber} issued to ${kaarigar.name}',
                          );
                        } else {
                          context.showErrorToast(
                            'Failed to create the shop order',
                          );
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Create & Issue'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = order.status;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.customOrderNumber,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${order.customerName} · ${order.customerPhone}',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                      if (order.expectedDeliveryDate != null ||
                          order.revisedDeliveryDate != null) ...[
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 10,
                          runSpacing: 4,
                          children: [
                            if (order.expectedDeliveryDate != null)
                              Text(
                                'Delivery: ${order.expectedDeliveryDate!.toLocal().day.toString().padLeft(2, '0')}/${order.expectedDeliveryDate!.toLocal().month.toString().padLeft(2, '0')}/${order.expectedDeliveryDate!.toLocal().year}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF7D5B34),
                                ),
                              ),
                            if (order.revisedDeliveryDate != null)
                              Text(
                                'Revised: ${order.revisedDeliveryDate!.toLocal().day.toString().padLeft(2, '0')}/${order.revisedDeliveryDate!.toLocal().month.toString().padLeft(2, '0')}/${order.revisedDeliveryDate!.toLocal().year}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF380B13),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Chip(
                      label: Text(
                        status.label,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      backgroundColor: status.color,
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(status.icon, size: 12, color: Colors.white),
                    ),
                    if (order.reviewNotes != null &&
                        order.reviewNotes!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Note: ${order.reviewNotes}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.red,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: order.items
                  .map(
                    (item) => Chip(
                      label: Text(
                        [
                          '${item.itemName} ×${item.quantity}',
                          if (item.grossWeightRangeLabel != null)
                            'GW ${item.grossWeightRangeLabel}',
                          if (item.netWeightRangeLabel != null)
                            'NW ${item.netWeightRangeLabel}',
                        ].join(' · '),
                        style: const TextStyle(fontSize: 11),
                      ),
                      avatar: item.designImages.isNotEmpty
                          ? CircleAvatar(
                              radius: 12,
                              backgroundImage: NetworkImage(
                                item.designImages.first,
                              ),
                            )
                          : null,
                    ),
                  )
                  .toList(),
            ),
            if (order.estimatedTotal != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Estimated: ₹${order.estimatedTotal!.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
            if (_allImages.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Design photos (${_allImages.length})',
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 72,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _allImages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      _allImages[i],
                      width: 72,
                      height: 72,
                      cacheWidth: BinaryMediaService.isAnimatedOrVector(_allImages[i])
                          ? null
                          : 180,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 72,
                        height: 72,
                        color: scheme.surfaceContainerHighest,
                        child: const Icon(Icons.broken_image, size: 20),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            if (_allVideos.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '📎 ${_allVideos.length} video attachment(s)',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (isOwner) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (order.status != CustomOrderStatus.approved &&
                      order.status != CustomOrderStatus.rejected &&
                      order.status != CustomOrderStatus.convertedToShopOrder)
                    OutlinedButton.icon(
                      onPressed: () => _setStatus(
                        context,
                        CustomOrderStatus.approved,
                        notes: 'Approved for production',
                      ),
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Approve'),
                    ),
                  if (order.status != CustomOrderStatus.rejected &&
                      order.status != CustomOrderStatus.convertedToShopOrder)
                    OutlinedButton.icon(
                      onPressed: () => _setStatus(
                        context,
                        CustomOrderStatus.rejected,
                        notes: 'Needs changes — please revise the design',
                      ),
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Reject'),
                    ),
                  if (!order.isConverted &&
                      order.status != CustomOrderStatus.rejected)
                    FilledButton.icon(
                      onPressed: () => _openConvertDialog(context),
                      icon: const Icon(Icons.factory_outlined, size: 18),
                      label: const Text('Create Shop Order'),
                    ),
                ],
              ),
            ],
            if (order.isConverted)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    Icon(Icons.check_circle, size: 16, color: scheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Issued to the workshop — track it under Workshop.',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}