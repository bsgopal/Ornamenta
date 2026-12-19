import 'package:flutter/material.dart';
import 'package:common_widgets/common_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../constants/api_constants.dart';
import '../../../core/models/erp_models.dart';
import '../../../core/product.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';
import '../widgets/erp_data_table.dart';
import '../widgets/excel_import_export_toolbar.dart';
import '../widgets/publish_card_options_dialog.dart';

/// Strict ERP Data-Table Stock / Inventory Screen with First-Column Hover-Zoom
/// Images, Multi-Select Storefront Publishing + Card Visibility Controls,
/// Live Today-Rate Valuation, Batch, Floor, Weights, Stones, and Excel Import/Export.
class OwnerProductsScreen extends StatefulWidget {
  const OwnerProductsScreen({super.key});

  @override
  State<OwnerProductsScreen> createState() => _OwnerProductsScreenState();
}

class _OwnerProductsScreenState extends State<OwnerProductsScreen> {
  String _statusFilter = '';
  String _search = '';
  final Set<String> _selectedProductIds = {};
  bool _updatingPublication = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final erp = context.read<ErpStore>();
      erp.fetchGoldRates();
      erp.fetchStockRows();
      erp.fetchCompanySettings();
    });
  }

  Future<void> _updateSelectedPublication({
    required bool publish,
    required CommerceStore? commerce,
    required ErpStore erp,
  }) async {
    if (_updatingPublication) return;
    final selectedRows = erp.stockRows
        .where((row) => _selectedProductIds.contains(row.id))
        .toList();
    if (selectedRows.isEmpty) return;

    StorefrontCardDisplayConfig? cardConfig;
    if (publish) {
      cardConfig = await promptPublishCardOptions(
        context,
        count: selectedRows.length,
        initial: erp.companySettings.cardDisplayConfig,
      );
      if (cardConfig == null || !mounted) return;
    }

    setState(() => _updatingPublication = true);
    try {
      final ok = await erp.bulkSetProductPublication(
        productIds: selectedRows.map((r) => r.id).toList(),
        isPublished: publish,
        cardDisplayConfig: cardConfig,
      );
      if (ok && commerce != null) {
        await commerce.fetchLiveCatalog(force: true);
      }
      if (!mounted) return;
      if (ok) {
        setState(() => _selectedProductIds.clear());
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? '${selectedRows.length} item${selectedRows.length == 1 ? '' : 's'} ${publish ? 'published to storefront.' : 'unpublished from storefront.'}'
                : (erp.lastError ?? 'Could not update storefront visibility right now. Please try again.'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _updatingPublication = false);
    }
  }

  Future<void> _toggleSinglePublication({
    required ErpStockRowModel row,
    required CommerceStore? commerce,
    required ErpStore erp,
  }) async {
    if (_updatingPublication) return;
    final targetPublish = !row.isPublished;
    StorefrontCardDisplayConfig? cardConfig;
    if (targetPublish) {
      cardConfig = await promptPublishCardOptions(
        context,
        count: 1,
        initial: erp.companySettings.cardDisplayConfig,
      );
      if (cardConfig == null || !mounted) return;
    }

    setState(() => _updatingPublication = true);
    try {
      final ok = await erp.bulkSetProductPublication(
        productIds: [row.id],
        isPublished: targetPublish,
        cardDisplayConfig: cardConfig,
      );
      if (ok && commerce != null) {
        await commerce.fetchLiveCatalog(force: true);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? '${row.sku} ${targetPublish ? 'published to storefront.' : 'unpublished from storefront.'}'
                : (erp.lastError ?? 'Could not update storefront visibility right now. Please try again.'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _updatingPublication = false);
    }
  }

  Future<void> _confirmDeleteStock({
    required ErpStockRowModel row,
    required CommerceStore? commerce,
    required ErpStore erp,
  }) async {
    if (!erp.isSuperAdmin) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Stock Piece?'),
        content: Text(
          'Are you sure you want to remove ${row.name} (${row.sku}) from inventory? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await erp.deleteProduct(row.id);
    if (ok && commerce != null) {
      await commerce.fetchLiveCatalog(force: true);
    }
    if (!mounted) return;
    setState(() => _selectedProductIds.remove(row.id));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '${row.sku} removed from inventory.'
              : (erp.lastError ?? 'Could not delete stock piece right now. Please try again.'),
        ),
      ),
    );
  }

  String? _resolveImageUrl(ErpStockRowModel row, Product? product) {
    if (row.imageMediaId != null && row.imageMediaId!.isNotEmpty) {
      return '${ApiConstants.baseUrl}/api/images/${row.imageMediaId}';
    }
    if (product != null && product.images.isNotEmpty) {
      return product.images.first;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final erp = context.watch<ErpStore>();
    final commerce = context.watch<CommerceStore?>();
    final rows = erp.stockRows.where((r) {
      if (_statusFilter.isNotEmpty &&
          r.stockStatus.toLowerCase() != _statusFilter) {
        return false;
      }
      if (_search.trim().isNotEmpty) {
        final q = _search.trim().toLowerCase();
        return r.sku.toLowerCase().contains(q) ||
            r.name.toLowerCase().contains(q) ||
            r.batchNumber.toLowerCase().contains(q) ||
            r.reservedForCustomerName.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBarWidget(
        title: 'Stock / Jewellery Inventory',
        centerTitle: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: () => context.go('/owner/products/new'),
              icon: const Icon(Icons.add_box_outlined, size: 18),
              label: const Text('+ Add Stock'),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 300,
                  child: TextField(
                    onChanged: (v) => setState(() => _search = v),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search, size: 18),
                      hintText: 'Search SKU, Item, Batch #, Customer...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                ChoiceChip(
                  label: const Text('All'),
                  selected: _statusFilter.isEmpty,
                  onSelected: (_) => setState(() => _statusFilter = ''),
                ),
                ChoiceChip(
                  label: const Text('Available'),
                  selected: _statusFilter == 'available',
                  onSelected: (_) =>
                      setState(() => _statusFilter = 'available'),
                ),
                ChoiceChip(
                  label: const Text('Reserved'),
                  selected: _statusFilter == 'reserved',
                  onSelected: (_) => setState(() => _statusFilter = 'reserved'),
                ),
                ChoiceChip(
                  label: const Text('Sold'),
                  selected: _statusFilter == 'sold',
                  onSelected: (_) => setState(() => _statusFilter = 'sold'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ExcelImportExportToolbar(
              entityKey: 'products',
              templateFilename: 'stock_import_template.xlsx',
              exportFilename: 'stock_inventory.xlsx',
              sheetName: 'StockInventory',
              headers: const [
                'Name',
                'SKU',
                'Metal',
                'Purity',
                'ItemName',
                'DesignName',
                'Brand',
                'Floor',
                'GrossWeightGrams',
                'TareWeight1Grams',
                'TareWeight2Grams',
                'StoneWeightGrams',
                'WastagePercent',
                'MakingCharge',
                'StoneValue',
                'LiveValuation',
                'HSNCode',
                'HUID',
                'ImageUrl',
              ],
              exportRowsBuilder: () => rows
                  .map(
                    (r) => [
                      r.name,
                      r.sku,
                      r.metal,
                      r.purity,
                      r.itemName,
                      r.designName,
                      r.brandName,
                      r.floorName,
                      r.grossWeightGrams,
                      r.tare1Grams,
                      r.tare2Grams,
                      r.stoneWeightGrams,
                      r.wastagePercent,
                      r.makingChargeValue,
                      r.stoneValue,
                      (erp.currentStockValuation(r) ?? r.price).toStringAsFixed(2),
                      r.hsnCode,
                      r.huid,
                      r.imageMediaId == null || r.imageMediaId!.isEmpty
                          ? ''
                          : '/api/images/${r.imageMediaId}',
                    ],
                  )
                  .toList(),
              onImported: () async {
                await erp.fetchStockRows();
                await erp.fetchBatches();
              },
            ),
            const SizedBox(height: 14),
            if (_selectedProductIds.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAF6EE),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFD4AF37)),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${_selectedProductIds.length} stock piece(s) selected',
                      style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF380B13)),
                    ),
                    OutlinedButton.icon(
                      onPressed: _updatingPublication
                          ? null
                          : () => _updateSelectedPublication(
                              publish: false,
                              commerce: commerce,
                              erp: erp,
                            ),
                      icon: const Icon(Icons.visibility_off_outlined, size: 17),
                      label: const Text('Unpublish Selected'),
                    ),
                    FilledButton.icon(
                      onPressed: _updatingPublication
                          ? null
                          : () => _updateSelectedPublication(
                              publish: true,
                              commerce: commerce,
                              erp: erp,
                            ),
                      icon: _updatingPublication
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.publish_outlined, size: 17),
                      label: const Text('Publish & Set Card Layout...'),
                    ),
                    TextButton(
                      onPressed: _updatingPublication
                          ? null
                          : () => setState(_selectedProductIds.clear),
                      child: const Text('Clear selection'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            ErpDataTable(
              emptyMessage:
                  'No jewellery stock pieces yet. Click "+ Add Stock" or import via Excel.',
              onSelectAll: (selected) {
                setState(() {
                  if (selected == true) {
                    _selectedProductIds.addAll(rows.map((row) => row.id));
                  } else {
                    _selectedProductIds.removeAll(rows.map((row) => row.id));
                  }
                });
              },
              columns: const [
                DataColumn(label: Text('Image')),
                DataColumn(label: Text('SKU')),
                DataColumn(label: Text('Item / Name')),
                DataColumn(label: Text('Metal · Purity')),
                DataColumn(label: Text('Design')),
                DataColumn(label: Text('Floor')),
                DataColumn(label: Text('Batch #')),
                DataColumn(label: Text('Added By')),
                DataColumn(label: Text('Status')),
                DataColumn(label: Text('Storefront')),
                DataColumn(label: Text('Reserved Customer')),
                DataColumn(label: Text('Gross / Net (g)')),
                DataColumn(label: Text("Today's Value (INR)")),
                DataColumn(label: Text('Actions')),
              ],
              rows: rows.map((r) {
                Color statusBg = Colors.green.shade50;
                if (r.stockStatus == 'reserved') {
                  statusBg = Colors.amber.shade100;
                }
                if (r.stockStatus == 'sold') {
                  statusBg = Colors.grey.shade200;
                }
                final liveRateEntry = erp.latestRateEntryFor(r.metal, r.purity);
                final currentValue = erp.currentStockValuation(r);
                final displayValue = currentValue ?? r.price;
                final product = commerce?.productById(r.id);
                final imageUrl = _resolveImageUrl(r, product);

                return DataRow(
                  selected: _selectedProductIds.contains(r.id),
                  onSelectChanged: (selected) {
                    setState(() {
                      if (selected == true) {
                        _selectedProductIds.add(r.id);
                      } else {
                        _selectedProductIds.remove(r.id);
                      }
                    });
                  },
                  cells: [
                    DataCell(
                      _HoverMagnifiedStockImage(
                        imageUrl: imageUrl,
                        title: r.name,
                        sku: r.sku,
                      ),
                    ),
                    DataCell(
                      SelectableText(
                        r.sku,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    DataCell(Text(r.name)),
                    DataCell(Text('${r.metal} · ${r.purity}')),
                    DataCell(
                      Text(
                        r.designName.isEmpty ? r.categoryName : r.designName,
                      ),
                    ),
                    DataCell(Text(r.floorName.isEmpty ? '—' : r.floorName)),
                    DataCell(Text(r.batchNumber.isEmpty ? '—' : r.batchNumber)),
                    DataCell(
                      Text(r.createdByName.isEmpty ? '—' : r.createdByName),
                    ),
                    DataCell(
                      Chip(
                        label: Text(
                          r.stockStatus.toUpperCase(),
                          style: const TextStyle(fontSize: 10.5),
                        ),
                        backgroundColor: statusBg,
                      ),
                    ),
                    DataCell(
                      Tooltip(
                        message: r.isPublished
                            ? 'Click to unpublish from Storefront'
                            : 'Click to choose card content & publish',
                        child: ActionChip(
                          onPressed: _updatingPublication
                              ? null
                              : () => _toggleSinglePublication(
                                  row: r,
                                  commerce: commerce,
                                  erp: erp,
                                ),
                          label: Text(
                            r.isPublished ? 'PUBLISHED' : 'UNPUBLISHED',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: r.isPublished
                                  ? Colors.green.shade900
                                  : Colors.grey.shade800,
                            ),
                          ),
                          backgroundColor: r.isPublished
                              ? Colors.green.shade50
                              : Colors.grey.shade200,
                        ),
                      ),
                    ),
                    DataCell(
                      Text(
                        r.reservedForCustomerName.isEmpty
                            ? '—'
                            : r.reservedForCustomerName,
                      ),
                    ),
                    DataCell(
                      Text(
                        '${r.grossWeightGrams.toStringAsFixed(3)} / ${r.netWeightGrams.toStringAsFixed(3)}',
                      ),
                    ),
                    DataCell(
                      Tooltip(
                        message: liveRateEntry == null
                            ? 'Using saved piece price until a ${r.metal} ${r.purity} rate is published.'
                            : 'Live today valuation @ INR ${liveRateEntry.ratePerGram.toStringAsFixed(2)}/g (${liveRateEntry.effectiveAt.toLocal().toString().substring(0, 10)})',
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayValue > 0
                                  ? displayValue.toStringAsFixed(2)
                                  : '—',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            if (liveRateEntry != null)
                              Text(
                                '@ ₹${liveRateEntry.ratePerGram.toStringAsFixed(0)}/g · Today',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.green.shade800,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: r.isPublished
                                ? 'Unpublish from Storefront'
                                : 'Publish & Set Card Layout',
                            icon: Icon(
                              r.isPublished
                                  ? Icons.visibility_off_outlined
                                  : Icons.publish_outlined,
                              size: 18,
                              color: r.isPublished
                                  ? const Color(0xFF8C6D2E)
                                  : const Color(0xFF15803D),
                            ),
                            onPressed: _updatingPublication
                                ? null
                                : () => _toggleSinglePublication(
                                    row: r,
                                    commerce: commerce,
                                    erp: erp,
                                  ),
                          ),
                          IconButton(
                            tooltip: 'Edit Piece',
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () =>
                                context.go('/owner/products/${r.id}/edit'),
                          ),
                          if (erp.isSuperAdmin)
                            IconButton(
                              tooltip: 'Delete Stock (Super Admin)',
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: Colors.redAccent,
                              ),
                              onPressed: () => _confirmDeleteStock(
                                row: r,
                                commerce: commerce,
                                erp: erp,
                              ),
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
    );
  }
}

/// First-column thumbnail that expands into a crisp floating 220x220 preview on hover
/// via OverlayPortal so it is never clipped inside DataTable row bounds.
class _HoverMagnifiedStockImage extends StatefulWidget {
  const _HoverMagnifiedStockImage({
    required this.imageUrl,
    required this.title,
    required this.sku,
  });

  final String? imageUrl;
  final String title;
  final String sku;

  @override
  State<_HoverMagnifiedStockImage> createState() =>
      _HoverMagnifiedStockImageState();
}

class _HoverMagnifiedStockImageState extends State<_HoverMagnifiedStockImage> {
  final OverlayPortalController _overlay = OverlayPortalController();
  final LayerLink _link = LayerLink();

  void _show() {
    if (widget.imageUrl == null || widget.imageUrl!.isEmpty) return;
    if (!_overlay.isShowing) _overlay.show();
  }

  void _hide() {
    if (_overlay.isShowing) _overlay.hide();
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.imageUrl;
    if (url == null || url.isEmpty) {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFFF6F4F0),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.black12),
        ),
        child: const Icon(Icons.diamond_outlined, size: 20, color: Color(0xFF8C6D2E)),
      );
    }

    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _overlay,
        overlayChildBuilder: (ctx) => Positioned.fill(
          child: IgnorePointer(
            child: CompositedTransformFollower(
              link: _link,
              showWhenUnlinked: false,
              targetAnchor: Alignment.centerRight,
              followerAnchor: Alignment.centerLeft,
              offset: const Offset(10, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Material(
                  elevation: 14,
                  borderRadius: BorderRadius.circular(14),
                  color: Colors.white,
                  child: Container(
                    width: 232,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFD4AF37), width: 1.3),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 214,
                            height: 214,
                            child: Image.network(
                              url,
                              cacheWidth: 440,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Center(
                                child: Icon(Icons.diamond_outlined, size: 42),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          widget.sku,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 10.5, color: Color(0xFF6B4C1E)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        child: MouseRegion(
          cursor: SystemMouseCursors.zoomIn,
          onEnter: (_) => _show(),
          onExit: (_) => _hide(),
          child: Container(
            width: 44,
            height: 44,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFFF6F4F0),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.black12),
            ),
            child: Image.network(
              url,
              cacheWidth: 120,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Icon(Icons.diamond_outlined, size: 20),
            ),
          ),
        ),
      ),
    );
  }
}
