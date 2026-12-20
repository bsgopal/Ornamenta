import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../constants/api_constants.dart';
import '../../../core/models/erp_models.dart';
import '../../../core/models/masters.dart';
import '../../../core/product.dart';
import '../../../core/services/binary_media_service.dart';
import '../../../core/services/universal_media_picker.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';
import '../../auth/providers/auth_provider.dart';
import '../widgets/erp_data_table.dart';

class _StoneLineDraft {
  _StoneLineDraft({
    this.name = '',
    this.count = 0,
    this.weightGrams = 0,
    this.rate = 0,
  });
  String name;
  int count;
  double weightGrams;
  double rate;
  double get value => weightGrams * rate;
}

/// 2-Column Add / Edit Stock Studio:
/// Left Workspace: Auto-Batch Bar, Normal vs Workshop Order Stock (partial item-by-item),
/// All 10 Master ComboBoxes, Locked Auto-SKU, Dual Tare Weights, Multi-Stone Rate, WA/MC.
/// Right independently scrollable Media Studio + live SKU and valuation card.
class OwnerProductFormScreen extends StatefulWidget {
  const OwnerProductFormScreen({super.key, required this.productId});

  final String? productId;

  @override
  State<OwnerProductFormScreen> createState() => _OwnerProductFormScreenState();
}

class _OwnerProductFormScreenState extends State<OwnerProductFormScreen> {
  final _nameCtrl = TextEditingController();
  final _skuCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _grossCtrl = TextEditingController();
  final _tare1Ctrl = TextEditingController(text: '0');
  final _tare2Ctrl = TextEditingController(text: '0');
  final _waCtrl = TextEditingController(text: '0');
  final _mcValCtrl = TextEditingController(text: '0');
  final _huidCtrl = TextEditingController();
  final _overridePriceCtrl = TextEditingController();
  final _discountPercentCtrl = TextEditingController(text: '0');
  final _ratingCtrl = TextEditingController(text: '5');
  final _stockQtyCtrl = TextEditingController(text: '1');

  String _sourceMode = 'normal'; // 'normal' | 'workshop_order'
  String? _selectedWoId;
  String? _selectedConsumptionId;
  String? _reservedCustomerId;
  String? _reservedOrderId;

  String? _metalName;
  String? _itemName;
  String? _designName;
  String? _brandName;
  String? _purityKarat;
  String? _floorName;
  String? _hsnCode;
  final Set<String> _selectedSizes = {};
  final Set<String> _selectedShades = {};
  String _mcKind = 'per_gram';
  bool _dynamicLivePricing = true;
  bool _isPublished = false;

  final List<_StoneLineDraft> _stoneLines = [];
  final List<String> _images = [];
  final List<String> _videos = [];
  bool _saving = false;
  bool _generatingSku = false;
  bool _loadingExisting = false;
  bool _loadedPartial = false;
  bool _loadedFullDetail = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialData());
  }

  @override
  void didUpdateWidget(covariant OwnerProductFormScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.productId != widget.productId) {
      _loadedPartial = false;
      _loadedFullDetail = false;
      _loadedVersion = null;
      _isPublished = false;
      _discountPercentCtrl.text = '0';
      _ratingCtrl.text = '5';
      _loadInitialData();
    }
  }

  Future<void> _safe(Future<void> Function() task) async {
    try {
      await task();
    } catch (e) {
      debugPrint('OwnerProductFormScreen load notice: $e');
    }
  }

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    final erp = context.read<ErpStore>();
    final store = context.read<CommerceStore>();
    final productId = widget.productId;
    if (productId != null) {
      setState(() => _loadingExisting = true);
      // Immediately populate any cached stock row / catalog item while
      // the full detail endpoint is fetched concurrently.
      _prefillExistingProduct(store, erp);
    }

    Map<String, dynamic>? detail;
    await Future.wait([
      _safe(() => store.fetchLiveMasters(force: true)),
      _safe(() => erp.fetchBatches()),
      _safe(() => erp.fetchUnstockedOrders()),
      _safe(() => erp.fetchGoldRates()),
      _safe(() => erp.fetchErpCustomers()),
      _safe(() => erp.fetchStockRows()),
      if (productId != null)
        _safe(() async {
          detail = await erp.fetchOwnerProductDetail(productId);
        }),
    ]);

    if (!mounted) return;
    if (productId != null) {
      _prefillExistingProduct(store, erp, detail: detail);
      setState(() => _loadingExisting = false);
    }
  }

  int? _loadedVersion;

  String? _matchMasterValue(String? raw, Iterable<String> candidates) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return null;
    for (final c in candidates) {
      if (c.trim().toLowerCase() == trimmed.toLowerCase()) return c;
    }
    return trimmed;
  }

  List<ComboBoxItem<String>> _withSavedOption(
    List<ComboBoxItem<String>> items,
    String? savedValue,
  ) {
    if (widget.productId == null) return items;
    final v = (savedValue ?? '').trim();
    if (v.isEmpty || items.any((i) => i.value == v)) return items;
    return [...items, ComboBoxItem(value: v, label: '$v (saved)')];
  }

  void _prefillExistingProduct(
    CommerceStore store,
    ErpStore erp, {
    Map<String, dynamic>? detail,
  }) {
    final productId = widget.productId;
    if (productId == null) return;
    if (detail == null && _loadedFullDetail) return;
    if (detail == null && _loadedPartial) return;
    final p = store.productById(productId);
    final stockRow = erp.stockRows
        .where((row) => row.id == productId)
        .firstOrNull;
    if (detail == null && p == null && stockRow == null) return;
    if (detail != null) {
      _loadedFullDetail = true;
    } else {
      _loadedPartial = true;
    }

    setState(() {
      if (detail != null) {
        _loadedVersion = (detail['version'] as num?)?.toInt();
        _nameCtrl.text = (detail['name'] ?? '').toString();
        _skuCtrl.text = (detail['sku'] ?? '').toString();
        _descCtrl.text = (detail['description'] ?? '').toString();
        _metalName = _matchMasterValue(
          detail['metal']?.toString(),
          store.metals.map((m) => m.name),
        );
        _designName = _matchMasterValue(
          (detail['designName'] ?? detail['categoryName'])?.toString(),
          store.categoriesMaster.map((c) => c.name),
        );
        _brandName = _matchMasterValue(
          detail['brandName']?.toString(),
          store.brands.map((b) => b.name),
        );
        _purityKarat = _matchMasterValue(
          detail['purity']?.toString(),
          store.purities.map((pt) => pt.karat),
        );
        _itemName = _matchMasterValue(
          detail['itemName']?.toString(),
          store.itemsMaster.map((it) => it.name),
        );
        _floorName = _matchMasterValue(
          detail['floorName']?.toString(),
          store.locations.map((l) => l.name),
        );
        _hsnCode = _matchMasterValue(
          detail['hsnCode']?.toString(),
          store.hsnCodes.map((h) => h.code),
        );
        final resCust =
            detail['reservedForCustomerId']?.toString().trim() ?? '';
        final resOrd = detail['reservedOrderId']?.toString().trim() ?? '';
        final srcKind = detail['sourceOrderKind']?.toString().trim() ?? '';
        if (resCust.isNotEmpty) _reservedCustomerId = resCust;
        if (resOrd.isNotEmpty) _reservedOrderId = resOrd;
        if (srcKind == 'normal' || srcKind == 'workshop_order') {
          _sourceMode = srcKind;
        }
        _huidCtrl.text = (detail['huid'] ?? '').toString();
        _setPriceFields(detail['price'], detail['mrp']);
        _stockQtyCtrl.text = ((detail['stock'] as num?)?.toInt() ?? 1)
            .toString();
        _isPublished = detail['isPublished'] == true;
        _dynamicLivePricing = detail['dynamicLivePricing'] != false;
        final detailRating = (detail['rating'] as num?)?.toDouble() ?? 0;
        final detailReviewCount = (detail['reviewCount'] as num?)?.toInt() ?? 0;
        if (detailReviewCount > 0 && detailRating > 0) {
          _ratingCtrl.text = detailRating.toStringAsFixed(
            detailRating.truncateToDouble() == detailRating ? 0 : 1,
          );
        } else {
          _ratingCtrl.text = '5';
        }

        final gross = (detail['grossWeightGrams'] as num?)?.toDouble() ?? 0;
        final tare1 = (detail['tare1Grams'] as num?)?.toDouble() ?? 0;
        final tare2 = (detail['tare2Grams'] as num?)?.toDouble() ?? 0;
        final wa = (detail['wastagePercent'] as num?)?.toDouble() ?? 0;
        final mcVal = (detail['makingChargeValue'] as num?)?.toDouble() ?? 0;
        final mcKind = (detail['makingChargeKind'] ?? 'per_gram').toString();
        if (gross > 0) _grossCtrl.text = gross.toStringAsFixed(3);
        _tare1Ctrl.text = tare1.toStringAsFixed(3);
        _tare2Ctrl.text = tare2.toStringAsFixed(3);
        _waCtrl.text = wa.toStringAsFixed(2);
        _mcKind = mcKind.isEmpty ? 'per_gram' : mcKind;
        _mcValCtrl.text = mcVal.toStringAsFixed(2);

        _images.clear();
        final rawImgs = detail['images'];
        if (rawImgs is List) {
          for (final img in rawImgs) {
            final u = img.toString();
            if (u.startsWith('/')) {
              _images.add('${ApiConstants.baseUrl}$u');
            } else if (u.isNotEmpty) {
              _images.add(u);
            }
          }
        }
        _stoneLines.clear();
        final rawStones = detail['stoneLines'];
        if (rawStones is List) {
          for (final s in rawStones) {
            if (s is Map) {
              _stoneLines.add(
                _StoneLineDraft(
                  name: (s['name'] ?? '').toString(),
                  count: (s['count'] as num?)?.toInt() ?? 0,
                  weightGrams: (s['weightGrams'] as num?)?.toDouble() ?? 0,
                  rate: (s['rate'] as num?)?.toDouble() ?? 0,
                ),
              );
            }
          }
        }
        _selectedSizes
          ..clear()
          ..addAll(
            (detail['sizes'] as List? ?? const []).map((e) => e.toString()),
          );
        _selectedShades
          ..clear()
          ..addAll(
            (detail['shades'] as List? ?? const []).map((e) => e.toString()),
          );
      } else if (stockRow != null) {
        _loadedVersion = stockRow.backendVersion;
        _nameCtrl.text = stockRow.name;
        _skuCtrl.text = stockRow.sku;
        _metalName = _matchMasterValue(
          stockRow.metal,
          store.metals.map((m) => m.name),
        );
        _designName = _matchMasterValue(
          stockRow.designName.isEmpty
              ? stockRow.categoryName
              : stockRow.designName,
          store.categoriesMaster.map((c) => c.name),
        );
        _brandName = _matchMasterValue(
          stockRow.brandName,
          store.brands.map((b) => b.name),
        );
        _purityKarat = _matchMasterValue(
          stockRow.purity,
          store.purities.map((pt) => pt.karat),
        );
        _itemName = _matchMasterValue(
          stockRow.itemName,
          store.itemsMaster.map((it) => it.name),
        );
        _floorName = _matchMasterValue(
          stockRow.floorName,
          store.locations.map((l) => l.name),
        );
        _hsnCode = _matchMasterValue(
          stockRow.hsnCode,
          store.hsnCodes.map((h) => h.code),
        );
        if (stockRow.reservedForCustomerId != null &&
            stockRow.reservedForCustomerId!.isNotEmpty) {
          _reservedCustomerId = stockRow.reservedForCustomerId;
        }
        _huidCtrl.text = stockRow.huid;
        if (stockRow.grossWeightGrams > 0)
          _grossCtrl.text = stockRow.grossWeightGrams.toStringAsFixed(3);
        _tare1Ctrl.text = stockRow.tare1Grams.toStringAsFixed(3);
        _tare2Ctrl.text = stockRow.tare2Grams.toStringAsFixed(3);
        _waCtrl.text = stockRow.wastagePercent.toStringAsFixed(2);
        if (stockRow.makingChargeKind.isNotEmpty)
          _mcKind = stockRow.makingChargeKind;
        _mcValCtrl.text = stockRow.makingChargeValue.toStringAsFixed(2);
        _setPriceFields(stockRow.price, stockRow.mrp);
        _stockQtyCtrl.text = stockRow.onHand.toString();
        _isPublished = stockRow.isPublished;
        if (stockRow.imageMediaId != null &&
            stockRow.imageMediaId!.isNotEmpty) {
          _images
            ..clear()
            ..add(
              '${ApiConstants.baseUrl}/api/images/${stockRow.imageMediaId}',
            );
        }
      } else if (p != null) {
        _loadedVersion = p.backendVersion;
        _nameCtrl.text = p.name;
        _skuCtrl.text = p.sku;
        _descCtrl.text = p.description;
        _metalName = _matchMasterValue(
          p.metal,
          store.metals.map((m) => m.name),
        );
        _designName = _matchMasterValue(
          p.category,
          store.categoriesMaster.map((c) => c.name),
        );
        _brandName = _matchMasterValue(
          p.brand,
          store.brands.map((b) => b.name),
        );
        _purityKarat = _matchMasterValue(
          p.purity,
          store.purities.map((pt) => pt.karat),
        );
        _itemName = _matchMasterValue(
          p.family,
          store.itemsMaster.map((it) => it.name),
        );
        _setPriceFields(p.price, p.mrp);
        _stockQtyCtrl.text = p.stock.toString();
        _isPublished = p.isPublished;
        _images
          ..clear()
          ..addAll(p.images);
      }
    });
  }

  double _priceValue(Object? value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

  void _setPriceFields(Object? priceValue, Object? mrpValue) {
    final price = _priceValue(priceValue);
    final mrp = _priceValue(mrpValue);
    final basePrice = mrp > 0 ? mrp : price;
    _overridePriceCtrl.text = basePrice.toStringAsFixed(2);
    final discount = basePrice > 0
        ? (((basePrice - price) / basePrice) * 100).round().clamp(0, 99)
        : 0;
    _discountPercentCtrl.text = discount.toString();
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl,
      _skuCtrl,
      _descCtrl,
      _grossCtrl,
      _tare1Ctrl,
      _tare2Ctrl,
      _waCtrl,
      _mcValCtrl,
      _huidCtrl,
      _overridePriceCtrl,
      _discountPercentCtrl,
      _ratingCtrl,
      _stockQtyCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double get _grossG => double.tryParse(_grossCtrl.text.trim()) ?? 0;
  double get _tare1G => double.tryParse(_tare1Ctrl.text.trim()) ?? 0;
  double get _tare2G => double.tryParse(_tare2Ctrl.text.trim()) ?? 0;
  int get _stoneCountTotal => _stoneLines.fold(0, (a, s) => a + s.count);
  double get _stoneWtG => _stoneLines.fold(0.0, (a, s) => a + s.weightGrams);
  double get _stoneValueTotal => _stoneLines.fold(0.0, (a, s) => a + s.value);
  double get _netMetalG =>
      (_grossG - _stoneWtG - _tare1G - _tare2G).clamp(0.0, 999999.0);

  double _liveRatePerGram(ErpStore erp) {
    if (_metalName == null || _purityKarat == null) return 0;
    return erp.latestRateFor(_metalName!, _purityKarat!) ?? 0;
  }

  double _computedValuation(ErpStore erp) {
    final override = double.tryParse(_overridePriceCtrl.text.trim());
    if (!_dynamicLivePricing && override != null && override > 0) {
      return override;
    }
    final rate = _liveRatePerGram(erp);
    final waPct = double.tryParse(_waCtrl.text.trim()) ?? 0;
    final mcVal = double.tryParse(_mcValCtrl.text.trim()) ?? 0;
    final effectiveMetalWt = _netMetalG * (1.0 + waPct / 100.0);
    final metalVal = effectiveMetalWt * rate;
    final double mcTotal = switch (_mcKind) {
      'flat' => mcVal,
      'percent' => metalVal * (mcVal / 100.0),
      _ => _netMetalG * mcVal,
    };
    return metalVal + mcTotal + _stoneValueTotal;
  }

  bool _matchesMetal(
    String entryMetalId,
    String entryMetalName,
    MetalMasterEntry? metal,
  ) {
    if (metal == null) return true;
    final mId = entryMetalId.trim();
    final mName = entryMetalName.trim().toLowerCase();
    if (mId.isEmpty && mName.isEmpty) return true;
    return (mId.isNotEmpty && mId == metal.id.trim()) ||
        mName == metal.name.trim().toLowerCase();
  }

  bool _matchesItem(
    String entryItemId,
    String entryItemName,
    ItemMasterEntry? item,
  ) {
    if (item == null) return true;
    final iId = entryItemId.trim();
    final iName = entryItemName.trim().toLowerCase();
    if (iId.isEmpty && iName.isEmpty) return true;
    return (iId.isNotEmpty && iId == item.id.trim()) ||
        iName == item.name.trim().toLowerCase();
  }

  void _syncAutoPieceTitle({
    String? prevItem,
    String? prevDesign,
    String? nextItem,
    String? nextDesign,
  }) {
    final current = _nameCtrl.text.trim();
    final oldAuto1 = (prevItem ?? '').trim();
    final oldAuto2 = [
      (prevDesign ?? '').trim(),
      (prevItem ?? '').trim(),
    ].where((s) => s.isNotEmpty).join(' ');
    if (current.isEmpty || current == oldAuto1 || current == oldAuto2) {
      final nextAuto = [
        (nextDesign ?? '').trim(),
        (nextItem ?? '').trim(),
      ].where((s) => s.isNotEmpty).join(' ');
      _nameCtrl.text = nextAuto;
    }
  }

  Future<void> _autoGenerateSkuIfReady() async {
    if (widget.productId != null) return; // Don't mutate SKU on existing item
    if (_metalName == null || _itemName == null) return;
    final store = context.read<CommerceStore>();
    final erp = context.read<ErpStore>();

    final metCode =
        store.metals
            .where((m) => m.name == _metalName)
            .firstOrNull
            ?.shortCode ??
        _metalName!;
    final itmCode =
        store.itemsMaster
            .where((i) => i.name == _itemName)
            .firstOrNull
            ?.shortCode ??
        _itemName!;
    final desCode =
        store.categoriesMaster
            .where((c) => c.name == _designName)
            .firstOrNull
            ?.shortCode ??
        '';
    final brCode =
        store.brands
            .where((b) => b.name == _brandName)
            .firstOrNull
            ?.shortCode ??
        '';
    final flCode =
        store.locations.where((l) => l.name == _floorName).firstOrNull?.code ??
        '';

    setState(() => _generatingSku = true);
    try {
      final sku = await erp.generateNextSku(
        metalCode: metCode,
        itemCode: itmCode,
        designCode: desCode,
        brandCode: brCode,
        purityCode: _purityKarat ?? '',
        floorCode: flCode,
      );
      if (mounted && sku != null && sku.isNotEmpty) {
        setState(() => _skuCtrl.text = sku);
      }
    } finally {
      if (mounted) setState(() => _generatingSku = false);
    }
  }

  Future<void> _uploadImages() async {
    final files = await UniversalMediaPicker.pick(
      allowMultiple: true,
      allowImages: true,
      allowVideos: true,
    );
    for (final f in files) {
      final url = await BinaryMediaService.uploadBytes(
        f.bytes,
        f.name,
        contentType: f.contentType,
        isVideo: f.isVideo,
      );
      if (mounted) {
        setState(() => (f.isVideo ? _videos : _images).add(url));
      }
    }
  }

  Future<void> _capturePhotoCamera() async {
    final picker = ImagePicker();
    final photo = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 90,
    );
    if (photo == null) return;
    final bytes = await photo.readAsBytes();
    final url = await BinaryMediaService.uploadBytes(bytes, photo.name);
    if (mounted) setState(() => _images.add(url));
  }

  Future<void> _addImageByUrl() async {
    final ctrl = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Photo URL'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Image URL',
            hintText: 'https://...',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (url != null && url.isNotEmpty && mounted) {
      setState(() => _images.add(url));
    }
  }

  Future<void> _uploadVideo() async {
    final files = await UniversalMediaPicker.pick(
      allowMultiple: true,
      allowImages: false,
      allowVideos: true,
    );
    for (final vid in files) {
      final url = await BinaryMediaService.uploadBytes(
        vid.bytes,
        vid.name,
        contentType: vid.contentType,
        isVideo: true,
      );
      if (mounted) setState(() => _videos.add(url));
    }
  }

  void _applyConsumptionItem(WorkshopConsumptionModel c, CommerceStore store) {
    setState(() {
      _selectedConsumptionId = c.id;
      _nameCtrl.text = c.itemName;
      _metalName = c.metal.isEmpty ? null : c.metal;
      _itemName = c.itemCategory.isEmpty ? c.itemName : c.itemCategory;
      _designName = c.design.isEmpty ? null : c.design;
      _purityKarat = c.purity.isEmpty ? null : c.purity;
      _hsnCode = c.hsnCode.isEmpty ? null : c.hsnCode;
      _grossCtrl.text = c.grossWeightGrams.toStringAsFixed(3);
      _tare1Ctrl.text = c.tareWeight1Grams.toStringAsFixed(3);
      _tare2Ctrl.text = c.tareWeight2Grams.toStringAsFixed(3);
      _waCtrl.text = c.wastagePercent.toStringAsFixed(2);
      _mcKind = c.makingChargeKind.isEmpty ? 'per_gram' : c.makingChargeKind;
      _mcValCtrl.text = c.makingChargeValue.toStringAsFixed(2);
      _stoneLines.clear();
      if (c.stoneName.isNotEmpty || c.stoneWeightGrams > 0) {
        _stoneLines.add(
          _StoneLineDraft(
            name: c.stoneName,
            count: c.stoneCountUsed,
            weightGrams: c.stoneWeightGrams,
            rate: c.stoneRate,
          ),
        );
      }
      if (c.customerOrderId != null && c.customerOrderId!.isNotEmpty) {
        _reservedOrderId = c.customerOrderId;
        final ord = context
            .read<ErpStore>()
            .customerOrders
            .where((o) => o.id == c.customerOrderId)
            .firstOrNull;
        if (ord != null) _reservedCustomerId = ord.customerId;
      }
    });
    _autoGenerateSkuIfReady();
  }

  Future<void> _savePiece({required bool addAnother}) async {
    final store = context.read<CommerceStore>();
    final erp = context.read<ErpStore>();
    final auth = context.read<AuthProvider>();

    if (_nameCtrl.text.trim().isEmpty ||
        _metalName == null ||
        _purityKarat == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Metal, Purity, and Item/Piece Name are required.'),
        ),
      );
      return;
    }
    final discountPercent = int.tryParse(_discountPercentCtrl.text.trim());
    if (discountPercent == null ||
        discountPercent < 0 ||
        discountPercent > 99) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Discount must be between 0 and 99%.')),
      );
      return;
    }
    final rating = double.tryParse(_ratingCtrl.text.trim());
    if (rating == null || rating < 1 || rating > 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rating must be between 1 and 5.')),
      );
      return;
    }

    // Ensure active Stock Batch session exists (auto-generated from Settings!)
    StockBatchSessionModel? batch = erp.activeBatch;
    if (batch == null && widget.productId == null) {
      batch = await erp.startBatch(
        sourceMode: _sourceMode,
        floorName: _floorName ?? '',
      );
    }

    if (_skuCtrl.text.trim().isEmpty) {
      await _autoGenerateSkuIfReady();
    }
    final sku = _skuCtrl.text.trim().isEmpty
        ? 'SKU-${DateTime.now().millisecondsSinceEpoch}'
        : _skuCtrl.text.trim();

    final val = _computedValuation(erp);
    final existingProduct = widget.productId == null
        ? null
        : store.productById(widget.productId!);
    final existingStockRow = widget.productId == null
        ? null
        : erp.stockRows.where((row) => row.id == widget.productId).firstOrNull;
    final specs = <String, String>{
      'Gross Weight': '${_grossG.toStringAsFixed(3)} g',
      'Tare Weight 1': '${_tare1G.toStringAsFixed(3)} g',
      'Tare Weight 2': '${_tare2G.toStringAsFixed(3)} g',
      'Stone Weight': '${_stoneWtG.toStringAsFixed(3)} g',
      'Net Weight': '${_netMetalG.toStringAsFixed(3)} g',
      'Wastage %': _waCtrl.text.trim(),
      'MC Kind': _mcKind,
      'MC Value': _mcValCtrl.text.trim(),
      if (_stoneValueTotal > 0)
        'Stone Value': _stoneValueTotal.toStringAsFixed(2),
      if (_hsnCode != null && _hsnCode!.isNotEmpty) 'HSN Code': _hsnCode!,
      if (_huidCtrl.text.trim().isNotEmpty) 'HUID': _huidCtrl.text.trim(),
      if (_floorName != null && _floorName!.isNotEmpty) 'Floor': _floorName!,
      if (_itemName != null && _itemName!.isNotEmpty) 'Item': _itemName!,
    };

    final roundedPrice = val > 0 ? val.round() : 1;
    final discountedPrice =
        ((roundedPrice * (100 - discountPercent) + 50) ~/ 100)
            .clamp(1, roundedPrice)
            .toInt();
    final product = Product(
      id: widget.productId ?? 'prod-${DateTime.now().millisecondsSinceEpoch}',
      name: _nameCtrl.text.trim(),
      brand: _brandName ?? 'House',
      category: _designName ?? (_itemName ?? 'Jewellery'),
      sku: sku,
      price: discountedPrice,
      mrp: roundedPrice,
      rating: rating,
      reviewCount: existingProduct?.reviewCount ?? 0,
      images: _images,
      videos: _videos,
      icon: Icons.diamond_outlined,
      sizes: _selectedSizes.map((s) => ProductVariant(s)).toList(),
      shades: _selectedShades.map((s) => ProductVariant(s)).toList(),
      wholesalePriceTiers: const [],
      specs: specs,
      description: _descCtrl.text.trim(),
      minimumOrderQuantity: 1,
      deliveryDays: 2,
      ownerId: auth.user?.id ?? 'owner',
      stock: int.tryParse(_stockQtyCtrl.text.trim()) ?? 1,
      isPublished: _isPublished,
      backendVersion:
          _loadedVersion ??
          existingStockRow?.backendVersion ??
          existingProduct?.backendVersion,
      family: _itemName ?? '',
      style: _designName ?? '',
      metal: _metalName ?? '',
      purity: _purityKarat ?? '',
    );

    final wo = _selectedWoId == null
        ? null
        : erp.unstockedOrders
              .where((o) => o.workshopOrderId == _selectedWoId)
              .firstOrNull;
    final avgStoneRate = _stoneWtG > 0 ? (_stoneValueTotal / _stoneWtG) : 0.0;

    setState(() => _saving = true);
    try {
      final saved = await store.saveProductToBackend(
        product,
        isNew: widget.productId == null,
        extraErpFields: {
          'itemName': _itemName ?? _nameCtrl.text.trim(),
          'designName': _designName ?? '',
          'floorName': _floorName ?? '',
          if (wo != null) 'kaarigarName': wo.kaarigarName,
          'grossWeightMg': (_grossG * 1000).round(),
          'netWeightMg': (_netMetalG * 1000).round(),
          'tareWeight1Mg': (_tare1G * 1000).round(),
          'tareWeight2Mg': (_tare2G * 1000).round(),
          'stoneCount': _stoneCountTotal,
          'stoneWeightMg': (_stoneWtG * 1000).round(),
          'stoneValueMinor': (_stoneValueTotal * 100).round(),
          'stoneRateMinor': (avgStoneRate * 100).round(),
          'makingChargeKind': _mcKind,
          'makingChargeValue':
              ((double.tryParse(_mcValCtrl.text.trim()) ?? 0) * 100).round(),
          'stoneLines': _stoneLines
              .map(
                (s) => {
                  'name': s.name,
                  'count': s.count,
                  'weightGrams': s.weightGrams,
                  'rate': s.rate,
                },
              )
              .toList(),
          'wastagePercent': double.tryParse(_waCtrl.text.trim()) ?? 0,
          'stockStatus': _reservedCustomerId != null ? 'reserved' : 'available',
          if (_reservedCustomerId != null)
            'reservedForCustomerId': _reservedCustomerId,
          if (_reservedOrderId != null) 'reservedOrderId': _reservedOrderId,
          'sourceOrderKind': _sourceMode,
          if (_selectedWoId != null) 'sourceOrderId': _selectedWoId,
          if (_selectedConsumptionId != null)
            'sourceConsumptionId': _selectedConsumptionId,
          if (batch != null) 'batchId': batch.id,
          if (batch != null) 'batchNumber': batch.batchNumber,
          'huid': _huidCtrl.text.trim(),
          'dynamicLivePricing': _dynamicLivePricing,
          'rating': rating,
        },
      );

      // PostgreSQL rejected the save: keep everything the user typed and say
      // so, instead of navigating away as if the row existed.
      if (saved == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.error,
            content: Text(
              UiMessages.saveFailedWhy(
                'Stock SKU $sku',
                detail: UiMessages.safeDetail(store.lastSyncError),
              ),
            ),
          ),
        );
        return;
      }

      await Future.wait([
        erp.fetchBatches(),
        erp.fetchUnstockedOrders(),
        erp.fetchStockRows(),
      ]);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Stock SKU $sku saved in Batch ${batch?.batchNumber ?? ""}.',
          ),
        ),
      );

      if (addAnother) {
        setState(() {
          _nameCtrl.clear();
          _skuCtrl.clear();
          _grossCtrl.clear();
          _tare1Ctrl.text = '0';
          _tare2Ctrl.text = '0';
          _huidCtrl.clear();
          _overridePriceCtrl.clear();
          _discountPercentCtrl.text = '0';
          _ratingCtrl.text = '5';
          _stoneLines.clear();
          _images.clear();
          _videos.clear();
          _selectedConsumptionId = null;
        });
        await _autoGenerateSkuIfReady();
      } else {
        context.go('/owner/products');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final erp = context.watch<ErpStore>();
    final activeBatch = erp.activeBatch;
    final allBatches = erp.batches;
    final activeBatchRows = activeBatch == null
        ? const <ErpStockRowModel>[]
        : erp.stockRows
              .where(
                (r) =>
                    activeBatch.batchNumber.isNotEmpty &&
                    r.batchNumber == activeBatch.batchNumber,
              )
              .toList();

    final selectedUnstockedWo = _selectedWoId == null
        ? null
        : erp.unstockedOrders
              .where((o) => o.workshopOrderId == _selectedWoId)
              .firstOrNull;

    final liveRate = _liveRatePerGram(erp);
    final estTotal = _computedValuation(erp);

    // ─── Size & cascading master filters ─────────────────────────────────
    final selectedMetal = _metalName == null
        ? null
        : store.metals
              .where(
                (m) =>
                    m.name.trim().toLowerCase() ==
                    _metalName!.trim().toLowerCase(),
              )
              .firstOrNull;
    final filteredItems = store.itemsMaster
        .where(
          (i) =>
              i.isActive &&
              (selectedMetal == null
                  ? (_metalName == null ||
                        i.metalName.trim().isEmpty ||
                        i.metalName.trim().toLowerCase() ==
                            _metalName!.trim().toLowerCase())
                  : _matchesMetal(i.metalId, i.metalName, selectedMetal)),
        )
        .toList();
    final itemKey = _itemName?.trim().toLowerCase();
    final selectedItem = _itemName == null
        ? null
        : store.itemsMaster
              .where((i) => i.name.trim().toLowerCase() == itemKey)
              .firstOrNull;
    final filteredDesigns = <ComboBoxItem<String>>[];
    final seenDesignKeys = <String>{};
    for (final c in store.categoriesMaster) {
      final matches = selectedItem != null
          ? _matchesItem(c.itemId, c.itemName, selectedItem)
          : (_itemName != null
                ? (c.itemName.trim().isEmpty ||
                      c.itemName.trim().toLowerCase() == itemKey)
                : (selectedMetal == null
                      ? true
                      : (c.metalName.trim().isEmpty ||
                            c.metalName.trim().toLowerCase() ==
                                selectedMetal.name.trim().toLowerCase())));
      if (!matches) continue;
      final key = c.name.trim().toLowerCase();
      if (key.isEmpty || !seenDesignKeys.add(key)) continue;
      filteredDesigns.add(
        ComboBoxItem(
          value: c.name,
          label: '${c.name} (${c.shortCode})',
          badge: c.itemName.isNotEmpty ? c.itemName : c.metalName,
        ),
      );
    }
    for (final d in store.itemDesigns) {
      final matches = selectedItem != null
          ? (d.categoryName.trim().isEmpty ||
                d.categoryName.trim().toLowerCase() ==
                    selectedItem.name.trim().toLowerCase())
          : _itemName == null;
      if (!matches) continue;
      final key = d.name.trim().toLowerCase();
      if (key.isEmpty || !seenDesignKeys.add(key)) continue;
      filteredDesigns.add(
        ComboBoxItem(
          value: d.name,
          label: d.code.isEmpty ? d.name : '${d.name} (${d.code})',
          badge: d.categoryName,
        ),
      );
    }
    final filteredPurities = store.purities.where((p) {
      if (!p.isActive) return false;
      if (selectedMetal == null) return true;
      if (p.metalId.trim().isEmpty) return true;
      return _matchesMetal(p.metalId, p.metalId, selectedMetal) ||
          (selectedMetal.purityKarat.isNotEmpty &&
              p.karat.trim().toLowerCase() ==
                  selectedMetal.purityKarat.trim().toLowerCase());
    }).toList();
    final matchedSizes = store.sizes
        .where(
          (s) =>
              s.isActive &&
              itemKey != null &&
              itemKey.isNotEmpty &&
              s.category.trim().toLowerCase() == itemKey,
        )
        .toList();
    final showSizeSelector = matchedSizes.isNotEmpty || _selectedSizes.isNotEmpty;
    final sizeItems = matchedSizes
        .map(
          (s) => ComboBoxItem<String>(
            value: s.sizeLabel,
            label: '${s.sizeLabel} (${s.category})',
            subtitle: s.standardMm.isEmpty ? null : s.standardMm,
          ),
        )
        .toList();
    final listedSizes = sizeItems.map((i) => i.value).toSet();
    for (final saved in _selectedSizes) {
      if (!listedSizes.contains(saved)) {
        sizeItems.add(
          ComboBoxItem<String>(value: saved, label: '$saved (saved)'),
        );
      }
    }

    return Scaffold(
      appBar: AppBarWidget(
        title: widget.productId == null
            ? 'Add Stock / Jewellery Piece (Dashboard Entry)'
            : 'Edit Stock SKU',
        centerTitle: false,
        showBack: true,
        onBackPressed: () => context.go('/owner/products'),
        actions: [
          if (widget.productId != null && erp.isSuperAdmin)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                onPressed: _saving
                    ? null
                    : () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Delete Stock Piece?'),
                            content: Text(
                              'Are you sure you want to delete ${_nameCtrl.text.trim().isEmpty ? 'this piece' : _nameCtrl.text.trim()} (${_skuCtrl.text.trim()})? This cannot be undone.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.redAccent,
                                ),
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );
                        if (ok != true || !mounted) return;
                        final deleted = await erp.deleteProduct(
                          widget.productId!,
                        );
                        if (deleted) {
                          await store.fetchLiveCatalog(force: true);
                          if (!context.mounted) return;
                          context.go('/owner/products');
                        } else if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                erp.lastError ??
                                    'Could not delete this stock item.',
                              ),
                            ),
                          );
                        }
                      },
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Delete Stock'),
              ),
            ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 980;
          final leftWorkspace = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_loadingExisting && widget.productId != null)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(minHeight: 3),
                ),
              // ─── 1. Auto-Generated Batch Session Bar ───────────────────────
              if (widget.productId == null)
                Card(
                  color: const Color(0xFFFAF6EE),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Icon(
                          Icons.layers_outlined,
                          color: Color(0xFF140F0B),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                activeBatch == null
                                    ? 'No Open Batch — Auto-creates on Save or "+ New Batch"'
                                    : 'Active Batch: ${activeBatch.batchNumber} (${activeBatch.itemCount} pcs · by ${activeBatch.createdByName})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                'Rule: ${erp.skuBatchConfig.batchPattern}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (allBatches.isNotEmpty)
                          SizedBox(
                            width: 270,
                            child: SearchableComboBox<String>(
                              label: 'Select / Re-open Batch',
                              selectedValue: activeBatch?.id,
                              items: allBatches
                                  .map(
                                    (b) => ComboBoxItem(
                                      value: b.id,
                                      label:
                                          '${b.batchNumber} (${b.itemCount} pcs)',
                                      badge: b.status.toUpperCase(),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (id) async {
                                final m = allBatches
                                    .where((b) => b.id == id)
                                    .firstOrNull;
                                if (m == null) return;
                                if (m.status == 'closed') {
                                  final reopened = await erp.reopenBatch(m.id);
                                  if (reopened != null && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Re-opened Batch ${reopened.batchNumber} for adding stock.',
                                        ),
                                      ),
                                    );
                                  }
                                } else {
                                  erp.selectActiveBatch(m);
                                }
                              },
                            ),
                          ),
                        FilledButton.tonal(
                          onPressed: () => erp.startBatch(
                            sourceMode: _sourceMode,
                            floorName: _floorName ?? '',
                          ),
                          child: const Text('+ New Batch'),
                        ),
                        if (activeBatch != null)
                          TextButton(
                            onPressed: () => erp.closeBatch(activeBatch.id),
                            child: const Text('Close Batch'),
                          ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),

              // ─── 2. Stock Source Mode (Normal vs Workshop Order Stock) ─────
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Stock Source Mode',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'normal',
                            label: Text('Normal Stock'),
                          ),
                          ButtonSegment(
                            value: 'workshop_order',
                            label: Text('Workshop Order Stock'),
                          ),
                        ],
                        selected: {_sourceMode},
                        onSelectionChanged: (v) =>
                            setState(() => _sourceMode = v.first),
                      ),
                      const SizedBox(height: 12),
                      if (_sourceMode == 'workshop_order') ...[
                        SearchableComboBox<String>(
                          label:
                              'Workshop Order (Only Received Orders With Pending Unstocked Items)',
                          selectedValue: _selectedWoId,
                          items: erp.unstockedOrders
                              .map(
                                (u) => ComboBoxItem(
                                  value: u.workshopOrderId,
                                  label:
                                      '${u.orderNumber} — ${u.customerName.isEmpty ? "Stock Lot" : u.customerName} (${u.kaarigarName})',
                                  badge:
                                      '${u.unstockedItems.length} item(s) pending',
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setState(() {
                            _selectedWoId = v;
                            _selectedConsumptionId = null;
                          }),
                        ),
                        if (selectedUnstockedWo != null) ...[
                          const SizedBox(height: 10),
                          SearchableComboBox<String>(
                            label:
                                'Select Received Item to Stock (Removes Item Upon Save)',
                            selectedValue: _selectedConsumptionId,
                            items: selectedUnstockedWo.unstockedItems
                                .map(
                                  (c) => ComboBoxItem(
                                    value: c.id,
                                    label:
                                        '${c.itemName} (${c.design}) · Net ${c.netWeightGrams.toStringAsFixed(3)}g',
                                    subtitle:
                                        'Gross ${c.grossWeightGrams.toStringAsFixed(3)}g · Stone ${c.stoneWeightGrams.toStringAsFixed(3)}g',
                                  ),
                                )
                                .toList(),
                            onChanged: (cid) {
                              final item = selectedUnstockedWo.unstockedItems
                                  .where((e) => e.id == cid)
                                  .firstOrNull;
                              if (item != null)
                                _applyConsumptionItem(item, store);
                            },
                          ),
                        ],
                      ] else ...[
                        SearchableComboBox<String>(
                          label:
                              'Reserve Directly for Customer? (Optional — hides piece from public catalog)',
                          selectedValue: _reservedCustomerId,
                          items: erp.erpCustomers
                              .map(
                                (c) => ComboBoxItem(
                                  value: c.id,
                                  label: '${c.name} (${c.phone})',
                                  badge: c.customerType,
                                ),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _reservedCustomerId = v),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ─── 3. Sequential Master ComboBoxes & Locked Auto-SKU ─────────
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Jewellery Master Selection & Auto SKU ID',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: 240,
                            child: SearchableComboBox<String>(
                              key: const ValueKey('product-metal-selector'),
                              label: 'Metal *',
                              selectedValue: _metalName,
                              items: _withSavedOption(
                                store.metals
                                    .map(
                                      (m) => ComboBoxItem(
                                        value: m.name,
                                        label: '${m.name} (${m.shortCode})',
                                        badge: m.purityKarat,
                                      ),
                                    )
                                    .toList(),
                                _metalName,
                              ),
                              onChanged: (v) {
                                final m = v == null
                                    ? null
                                    : store.metals
                                          .where(
                                            (e) =>
                                                e.name.trim().toLowerCase() ==
                                                v.trim().toLowerCase(),
                                          )
                                          .firstOrNull;
                                final prevItem = _itemName;
                                final prevDesign = _designName;
                                setState(() {
                                  _metalName = m?.name ?? v;
                                  final currentItemEntry = prevItem == null
                                      ? null
                                      : store.itemsMaster
                                            .where(
                                              (i) =>
                                                  i.name.trim().toLowerCase() ==
                                                  prevItem.trim().toLowerCase(),
                                            )
                                            .firstOrNull;
                                  final itemStillValid =
                                      m != null &&
                                      currentItemEntry != null &&
                                      _matchesMetal(
                                        currentItemEntry.metalId,
                                        currentItemEntry.metalName,
                                        m,
                                      );
                                  if (!itemStillValid) {
                                    _itemName = null;
                                    _designName = null;
                                    _selectedSizes.clear();
                                    if (widget.productId == null) {
                                      _skuCtrl.clear();
                                    }
                                    _syncAutoPieceTitle(
                                      prevItem: prevItem,
                                      prevDesign: prevDesign,
                                      nextItem: null,
                                      nextDesign: null,
                                    );
                                  }
                                  if (m != null) {
                                    if (m.purityKarat.isNotEmpty) {
                                      _purityKarat = _matchMasterValue(
                                        m.purityKarat,
                                        store.purities.map((p) => p.karat),
                                      );
                                    } else if (_purityKarat != null) {
                                      final pEntry = store.purities
                                          .where(
                                            (p) =>
                                                p.karat.trim().toLowerCase() ==
                                                _purityKarat!
                                                    .trim()
                                                    .toLowerCase(),
                                          )
                                          .firstOrNull;
                                      if (pEntry != null &&
                                          pEntry.metalId.trim().isNotEmpty &&
                                          !_matchesMetal(
                                            pEntry.metalId,
                                            pEntry.metalId,
                                            m,
                                          )) {
                                        _purityKarat = null;
                                      }
                                    }
                                    if (m.hsnCode.isNotEmpty) {
                                      _hsnCode = m.hsnCode;
                                    }
                                  }
                                });
                                _autoGenerateSkuIfReady();
                              },
                            ),
                          ),
                          SizedBox(
                            width: 240,
                            child: SearchableComboBox<String>(
                              key: const ValueKey('product-item-selector'),
                              label: 'Item *',
                              hint: filteredItems.isEmpty
                                  ? (_metalName == null
                                        ? 'Select an option'
                                        : 'No items for $_metalName')
                                  : 'Select item',
                              selectedValue: _itemName,
                              items: _withSavedOption(
                                filteredItems
                                    .map(
                                      (i) => ComboBoxItem(
                                        value: i.name,
                                        label: '${i.name} (${i.shortCode})',
                                        badge: i.metalName,
                                      ),
                                    )
                                    .toList(),
                                _itemName,
                              ),
                              onChanged: (v) {
                                final it = v == null
                                    ? null
                                    : store.itemsMaster
                                          .where(
                                            (e) =>
                                                e.name.trim().toLowerCase() ==
                                                v.trim().toLowerCase(),
                                          )
                                          .firstOrNull;
                                final prevItem = _itemName;
                                final prevDesign = _designName;
                                final itemChanged =
                                    prevItem?.trim().toLowerCase() !=
                                    v?.trim().toLowerCase();
                                setState(() {
                                  if (itemChanged) {
                                    _selectedSizes.clear();
                                    _designName = null;
                                  }
                                  _itemName = it?.name ?? v;
                                  if (it != null) {
                                    if (it.metalName.isNotEmpty) {
                                      _metalName = _matchMasterValue(
                                        it.metalName,
                                        store.metals.map((m) => m.name),
                                      );
                                    }
                                    if (it.purityKarat.isNotEmpty) {
                                      _purityKarat = _matchMasterValue(
                                        it.purityKarat,
                                        store.purities.map((p) => p.karat),
                                      );
                                    }
                                    if (it.hsnCode.isNotEmpty) {
                                      _hsnCode = it.hsnCode;
                                    }
                                  } else if (v == null &&
                                      widget.productId == null) {
                                    _skuCtrl.clear();
                                  }
                                  _syncAutoPieceTitle(
                                    prevItem: prevItem,
                                    prevDesign: prevDesign,
                                    nextItem: _itemName,
                                    nextDesign: _designName,
                                  );
                                });
                                _autoGenerateSkuIfReady();
                              },
                            ),
                          ),
                          SizedBox(
                            width: 240,
                            child: SearchableComboBox<String>(
                              key: const ValueKey('product-design-selector'),
                              label: 'Design',
                              hint: filteredDesigns.isEmpty
                                  ? (_itemName == null
                                        ? 'No designs available'
                                        : 'No designs for $_itemName')
                                  : 'Select design',
                              selectedValue: _designName,
                              items: _withSavedOption(
                                filteredDesigns,
                                _designName,
                              ),
                              onChanged: (v) {
                                final prevDesign = _designName;
                                setState(() {
                                  _designName = v;
                                  _syncAutoPieceTitle(
                                    prevItem: _itemName,
                                    prevDesign: prevDesign,
                                    nextItem: _itemName,
                                    nextDesign: v,
                                  );
                                });
                                _autoGenerateSkuIfReady();
                              },
                            ),
                          ),
                          SizedBox(
                            width: 240,
                            child: SearchableComboBox<String>(
                              key: const ValueKey('product-purity-selector'),
                              label: 'Purity *',
                              selectedValue: _purityKarat,
                              items: _withSavedOption(
                                filteredPurities
                                    .map(
                                      (p) => ComboBoxItem(
                                        value: p.karat,
                                        label: '${p.name} (${p.karat})',
                                        badge: '${p.fineness}',
                                      ),
                                    )
                                    .toList(),
                                _purityKarat,
                              ),
                              onChanged: (v) {
                                setState(() => _purityKarat = v);
                                _autoGenerateSkuIfReady();
                              },
                            ),
                          ),
                          SizedBox(
                            width: 240,
                            child: SearchableComboBox<String>(
                              label: 'Brand',
                              selectedValue: _brandName,
                              items: _withSavedOption(
                                store.brands
                                    .map(
                                      (b) => ComboBoxItem(
                                        value: b.name,
                                        label: '${b.name} (${b.shortCode})',
                                      ),
                                    )
                                    .toList(),
                                _brandName,
                              ),
                              onChanged: (v) {
                                setState(() => _brandName = v);
                                _autoGenerateSkuIfReady();
                              },
                            ),
                          ),
                          SizedBox(
                            width: 240,
                            child: SearchableComboBox<String>(
                              label: 'Showroom Floor / Vault',
                              selectedValue: _floorName,
                              items: _withSavedOption(
                                store.locations
                                    .map(
                                      (l) => ComboBoxItem(
                                        value: l.name,
                                        label: '${l.name} (${l.code})',
                                        badge: l.areaType,
                                      ),
                                    )
                                    .toList(),
                                _floorName,
                              ),
                              onChanged: (v) {
                                setState(() => _floorName = v);
                                _autoGenerateSkuIfReady();
                              },
                            ),
                          ),
                          SizedBox(
                            width: 240,
                            child: SearchableComboBox<String>(
                              label: 'HSN & GST Code',
                              selectedValue: _hsnCode,
                              items: _withSavedOption(
                                store.hsnCodes
                                    .map(
                                      (h) => ComboBoxItem(
                                        value: h.code,
                                        label: '${h.code} — ${h.categoryName}',
                                        badge: '${h.gstPercent}%',
                                      ),
                                    )
                                    .toList(),
                                _hsnCode,
                              ),
                              onChanged: (v) => setState(() => _hsnCode = v),
                            ),
                          ),
                          SizedBox(
                            width: 240,
                            child: SearchableComboBox<String>(
                              label: 'Shades & Finishes',
                              isMultiSelect: true,
                              selectedValues: _selectedShades,
                              items: store.shades
                                  .map(
                                    (s) => ComboBoxItem(
                                      value: s.name,
                                      label: s.name,
                                      colorSwatch: s.color,
                                    ),
                                  )
                                  .toList(),
                              onMultiChanged: (set) => setState(() {
                                _selectedShades
                                  ..clear()
                                  ..addAll(set);
                              }),
                            ),
                          ),
                          if (showSizeSelector)
                            SizedBox(
                              width: 240,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SearchableComboBox<String>(
                                    key: const ValueKey('product-size-selector'),
                                    label: 'Sizes / Dimensions',
                                    hint: 'Select size for $_itemName',
                                    isMultiSelect: true,
                                    selectedValues: _selectedSizes,
                                    items: sizeItems,
                                    onMultiChanged: (set) => setState(() {
                                      _selectedSizes
                                        ..clear()
                                        ..addAll(set);
                                    }),
                                    onAddNew: (query) async {
                                      final label = query.trim();
                                      if (label.isEmpty) return null;
                                      final category = _itemName?.trim() ?? '';
                                      if (category.isEmpty) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Choose an Item first — sizes are grouped by Item.',
                                            ),
                                          ),
                                        );
                                        return null;
                                      }
                                      final dup = store.sizes
                                          .where(
                                            (s) =>
                                                s.category.trim().toLowerCase() ==
                                                    category.toLowerCase() &&
                                                s.sizeLabel
                                                        .trim()
                                                        .toLowerCase() ==
                                                    label.toLowerCase(),
                                          )
                                          .firstOrNull;
                                      if (dup != null) return dup.sizeLabel;
                                      await store.saveSize(
                                        SizeMasterEntry(
                                          id: 'siz-${DateTime.now().millisecondsSinceEpoch}',
                                          category: category,
                                          sizeLabel: label,
                                          standardMm: '',
                                        ),
                                      );
                                      return label;
                                    },
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: 310,
                            child: TextField(
                              controller: _nameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Piece Title / Display Name *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 280,
                            child: TextField(
                              controller: _skuCtrl,
                              readOnly: true,
                              decoration: InputDecoration(
                                labelText: 'Locked Auto-Generated SKU ID',
                                filled: true,
                                fillColor: const Color(0xFFFAF6EE),
                                border: const OutlineInputBorder(),
                                isDense: true,
                                suffixIcon: IconButton(
                                  tooltip: 'Generate / Refresh SKU',
                                  icon: _generatingSku
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.lock_outline,
                                          size: 18,
                                        ),
                                  onPressed: _autoGenerateSkuIfReady,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 140,
                            child: TextField(
                              controller: _huidCtrl,
                              decoration: const InputDecoration(
                                labelText: 'BIS HUID',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ─── 4. Weights, Dual Tare, Multi-Stone & Making Charges ───────
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Weights, Dual Tare, Stones & Making Valuation',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          SizedBox(
                            width: 145,
                            child: TextField(
                              controller: _grossCtrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Gross Wt (g) *',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 135,
                            child: TextField(
                              controller: _tare1Ctrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Tare Wt 1 (g)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 135,
                            child: TextField(
                              controller: _tare2Ctrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Tare Wt 2 (g)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 120,
                            child: TextField(
                              controller: _waCtrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Wastage %',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 165,
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: _mcKind,
                              decoration: const InputDecoration(
                                labelText: 'MC Type',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'per_gram',
                                  child: Text('Per Gram (INR)'),
                                ),
                                DropdownMenuItem(
                                  value: 'percent',
                                  child: Text('Percent (%)'),
                                ),
                                DropdownMenuItem(
                                  value: 'flat',
                                  child: Text('Flat (INR)'),
                                ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _mcKind = v ?? 'per_gram'),
                            ),
                          ),
                          SizedBox(
                            width: 135,
                            child: TextField(
                              controller: _mcValCtrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'MC Value',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 165,
                            child: TextField(
                              controller: _overridePriceCtrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Base MRP (Opt.)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 120,
                            child: TextField(
                              controller: _discountPercentCtrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType: TextInputType.number,
                              maxLength: 2,
                              decoration: const InputDecoration(
                                labelText: 'Discount (%)',
                                hintText: '0–99',
                                counterText: '',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 120,
                            child: TextField(
                              controller: _ratingCtrl,
                              onChanged: (_) => setState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Rating',
                                hintText: '1–5',
                                counterText: '',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'Stones Breakdown (Weight x Rate)',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => setState(
                              () => _stoneLines.add(_StoneLineDraft()),
                            ),
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('+ Add Stone Row'),
                          ),
                        ],
                      ),
                      for (int i = 0; i < _stoneLines.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: SearchableComboBox<String>(
                                  label: 'Stone',
                                  selectedValue: _stoneLines[i].name.isEmpty
                                      ? null
                                      : _stoneLines[i].name,
                                  items: store.stones
                                      .map(
                                        (s) => ComboBoxItem(
                                          value: s.stoneType,
                                          label: s.displayLabel,
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) => setState(
                                    () => _stoneLines[i].name = v ?? '',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 75,
                                child: TextFormField(
                                  initialValue: _stoneLines[i].count.toString(),
                                  keyboardType: TextInputType.number,
                                  onChanged: (v) => setState(
                                    () => _stoneLines[i].count =
                                        int.tryParse(v) ?? 0,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Pcs',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 95,
                                child: TextFormField(
                                  initialValue: _stoneLines[i].weightGrams
                                      .toString(),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged: (v) => setState(
                                    () => _stoneLines[i].weightGrams =
                                        double.tryParse(v) ?? 0,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Wt (g)',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 105,
                                child: TextFormField(
                                  initialValue: _stoneLines[i].rate.toString(),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged: (v) => setState(
                                    () => _stoneLines[i].rate =
                                        double.tryParse(v) ?? 0,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Rate/unit',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                  color: Colors.red,
                                ),
                                onPressed: () =>
                                    setState(() => _stoneLines.removeAt(i)),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _descCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Craftsmanship Description / Notes',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );

          final rightMediaPanel = Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Media Studio (Optional — Image Not Required)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const Divider(height: 18),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: _uploadImages,
                        icon: const Icon(Icons.folder_open_outlined, size: 18),
                        label: const Text('Upload Folder'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _capturePhotoCamera,
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: const Text('Camera'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _addImageByUrl,
                        icon: const Icon(Icons.link, size: 18),
                        label: const Text('Image URL'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _uploadVideo,
                        icon: const Icon(Icons.videocam_outlined, size: 18),
                        label: const Text('Upload Video'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_images.isEmpty)
                    Container(
                      height: 110,
                      width: double.infinity,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: const Text(
                        'Optional — Photo is not required to add stock',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (int i = 0; i < _images.length; i++)
                          Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SizedBox(
                                  width: 82,
                                  height: 82,
                                  child: ProductImageTile(
                                    url: _images[i],
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: CircleAvatar(
                                  radius: 11,
                                  backgroundColor: Colors.black87,
                                  child: IconButton(
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(
                                      Icons.close,
                                      size: 12,
                                      color: Colors.white,
                                    ),
                                    onPressed: () =>
                                        setState(() => _images.removeAt(i)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  const Divider(height: 22),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF6EE),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFD4AF37)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SKU: ${_skuCtrl.text.isEmpty ? "Pending Metal+Item" : _skuCtrl.text}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF140F0B),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text('Gross Weight: ${_grossG.toStringAsFixed(3)} g'),
                        Text(
                          'Tare 1 + Tare 2: ${(_tare1G + _tare2G).toStringAsFixed(3)} g',
                        ),
                        Text(
                          'Stones: $_stoneCountTotal pcs (${_stoneWtG.toStringAsFixed(3)} g · INR ${_stoneValueTotal.toStringAsFixed(2)})',
                        ),
                        Text(
                          'Net Metal Weight: ${_netMetalG.toStringAsFixed(3)} g',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const Divider(height: 14),
                        Text(
                          liveRate > 0
                              ? 'Today Rate ($_metalName $_purityKarat): INR ${liveRate.toStringAsFixed(2)}/g'
                              : 'Today Rate: Not Published (Publish in Daily Metal Rates)',
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Est. Stock Value: INR ${estTotal.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF140F0B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Dynamic Live Bullion Pricing'),
                    value: _dynamicLivePricing,
                    onChanged: (v) => setState(() => _dynamicLivePricing = v),
                  ),
                  Text(
                    _isPublished
                        ? 'Published · manage visibility in Stock'
                        : 'Draft · publish from the Stock screen',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  if (widget.productId == null)
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: FilledButton.icon(
                        onPressed: _saving
                            ? null
                            : () => _savePiece(addAnother: true),
                        icon: const Icon(
                          Icons.playlist_add_check_outlined,
                          size: 18,
                        ),
                        label: const Text('Save & Add Next Piece'),
                      ),
                    ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 42,
                    child: OutlinedButton.icon(
                      onPressed: _saving
                          ? null
                          : () => _savePiece(addAnother: false),
                      icon: const Icon(Icons.save_outlined, size: 18),
                      label: Text(
                        widget.productId == null
                            ? 'Save & Return to Stock List'
                            : 'Save Changes',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );

          final batchStockTable = widget.productId == null
              ? Card(
                  margin: const EdgeInsets.only(top: 18),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.inventory_2_outlined,
                              size: 19,
                              color: Color(0xFF140F0B),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                activeBatch == null
                                    ? 'Batch Stock Entries'
                                    : 'Batch Stock Entries · ${activeBatch.batchNumber} (${activeBatchRows.length} pc${activeBatchRows.length == 1 ? '' : 's'})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ErpDataTable(
                          emptyMessage: activeBatch == null
                              ? 'Select or start a batch above to view pieces entered in that batch.'
                              : 'No pieces added in batch ${activeBatch.batchNumber} yet.',
                          columns: const [
                            DataColumn(label: Text('Batch #')),
                            DataColumn(label: Text('SKU')),
                            DataColumn(label: Text('Piece Name')),
                            DataColumn(label: Text('Metal · Purity')),
                            DataColumn(label: Text('Floor')),
                            DataColumn(label: Text('Gross / Net (g)')),
                            DataColumn(label: Text("Today's Value (INR)")),
                            DataColumn(label: Text('Added By')),
                            DataColumn(label: Text('Status')),
                            DataColumn(label: Text('Actions')),
                          ],
                          rows: activeBatchRows.map((r) {
                            final currentVal =
                                erp.currentStockValuation(r) ?? r.price;
                            return DataRow(
                              cells: [
                                DataCell(Text(r.batchNumber)),
                                DataCell(
                                  SelectableText(
                                    r.sku,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                DataCell(Text(r.name)),
                                DataCell(Text('${r.metal} · ${r.purity}')),
                                DataCell(
                                  Text(r.floorName.isEmpty ? '—' : r.floorName),
                                ),
                                DataCell(
                                  Text(
                                    '${r.grossWeightGrams.toStringAsFixed(3)} / ${r.netWeightGrams.toStringAsFixed(3)}',
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    currentVal > 0
                                        ? currentVal.toStringAsFixed(2)
                                        : '—',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Text(
                                    r.createdByName.isEmpty
                                        ? '—'
                                        : r.createdByName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Chip(
                                    label: Text(
                                      r.isPublished
                                          ? 'PUBLISHED'
                                          : r.stockStatus.toUpperCase(),
                                      style: const TextStyle(fontSize: 10.5),
                                    ),
                                  ),
                                ),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Edit Piece',
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                        ),
                                        onPressed: () => context.go(
                                          '/owner/products/${r.id}/edit',
                                        ),
                                      ),
                                      if (erp.isSuperAdmin)
                                        IconButton(
                                          tooltip: 'Delete Stock (Super Admin)',
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            size: 18,
                                            color: Colors.redAccent,
                                          ),
                                          onPressed: () async {
                                            final ok = await erp.deleteProduct(
                                              r.id,
                                            );
                                            if (ok) {
                                              await store.fetchLiveCatalog(
                                                force: true,
                                              );
                                              await erp.fetchBatches();
                                            }
                                          },
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                )
              : null;

          if (isWide) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: leftWorkspace),
                      const SizedBox(width: 20),
                      SizedBox(
                        width: 380,
                        height: constraints.maxHeight - 40,
                        child: SingleChildScrollView(
                          key: const ValueKey(
                            'owner-product-form-media-scroll',
                          ),
                          child: rightMediaPanel,
                        ),
                      ),
                    ],
                  ),
                  if (batchStockTable != null) batchStockTable,
                ],
              ),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                leftWorkspace,
                const SizedBox(height: 16),
                rightMediaPanel,
                if (batchStockTable != null) batchStockTable,
              ],
            ),
          );
        },
      ),
    );
  }
}
