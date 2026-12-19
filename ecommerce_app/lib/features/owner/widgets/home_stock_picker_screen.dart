import 'dart:async';

import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';

import '../../../constants/api_constants.dart';
import '../../../core/models/erp_models.dart';
import '../../../core/store/commerce_store.dart';
import '../../../core/store/erp_store.dart';

/// Resolved stock row presented in Home Builder's stock picker.
@immutable
class HomeStockOption {
  const HomeStockOption({
    required this.id,
    required this.name,
    required this.sku,
    required this.brand,
    required this.category,
    required this.isPublished,
    required this.isAvailable,
    required this.onHand,
    required this.hasStockRow,
    required this.searchBlob,
    this.legacyIds = const {},
    this.imageUrl,
  });

  final String id;
  final String name;
  final String sku;
  final String brand;
  final String category;
  final String? imageUrl;
  final bool isPublished;
  final bool isAvailable;
  final int onHand;

  /// True when backed by a real `ErpStockRowModel` (`catalog.stock`).
  final bool hasStockRow;
  final String searchBlob;
  final Set<String> legacyIds;
}

enum HomeStockSourceKind { live, partial, mock, empty }

/// Source verdict answering whether the loaded stock options come from real
/// Postgres `catalog.stock` rows, partial/orphaned rows, or demo data.
@immutable
class HomeStockVerdict {
  const HomeStockVerdict({
    required this.kind,
    required this.total,
    required this.inTable,
    required this.orphan,
    required this.draftOrUnavailable,
    required this.selected,
    required this.seedDemoData,
  });

  final HomeStockSourceKind kind;
  final int total;
  final int inTable;
  final int orphan;
  final int draftOrUnavailable;
  final int selected;
  final bool seedDemoData;

  int get matchPercent => total == 0 ? 0 : ((inTable * 100) / total).round();
  int get orphanPercent => total == 0 ? 0 : (100 - matchPercent);

  String get badgeLabel => switch (kind) {
    HomeStockSourceKind.live => '● LIVE — Postgres',
    HomeStockSourceKind.partial => '● PARTIAL — Mixed DB',
    HomeStockSourceKind.mock => '● MOCK — demo data',
    HomeStockSourceKind.empty => '○ EMPTY',
  };

  factory HomeStockVerdict.compute(
    List<HomeStockOption> options, {
    required Set<String> selectedIds,
    required bool seedDemoData,
  }) {
    final total = options.length;
    var inTable = 0;
    var draftOrUnavailable = 0;
    for (final opt in options) {
      if (opt.hasStockRow) inTable++;
      if (!opt.isPublished || !opt.isAvailable) draftOrUnavailable++;
    }
    final orphan = total - inTable;
    final HomeStockSourceKind kind;
    if (total == 0) {
      kind = HomeStockSourceKind.empty;
    } else if (seedDemoData || inTable == 0) {
      kind = HomeStockSourceKind.mock;
    } else if (inTable < total) {
      kind = HomeStockSourceKind.partial;
    } else {
      kind = HomeStockSourceKind.live;
    }
    return HomeStockVerdict(
      kind: kind,
      total: total,
      inTable: inTable,
      orphan: orphan,
      draftOrUnavailable: draftOrUnavailable,
      selected: selectedIds.length,
      seedDemoData: seedDemoData,
    );
  }
}

/// Revision-keyed lazy builder/cache so opening non-product section dialogs
/// performs zero stock join/sort work and repeated opens reuse the cache (`W1`, `W2`).
class HomeStockLoader {
  HomeStockLoader();

  List<HomeStockOption>? _cached;
  Object? _cacheSignature;

  /// Counter exposed for widget/unit tests asserting lazy load & caching (`W2`).
  int debugBuildCount = 0;

  List<HomeStockOption> load(CommerceStore store, ErpStore? erpStore) {
    final products = store.allProducts;
    final stockRows = erpStore?.stockRows ?? const <ErpStockRowModel>[];
    final sig = Object.hash(
      products.length,
      stockRows.length,
      erpStore?.stockRowsRevision ?? 0,
      store.seedDemoData,
    );
    if (_cached != null && _cacheSignature == sig) {
      return _cached!;
    }
    debugBuildCount += 1;

    final stockRowsById = {for (final row in stockRows) row.id: row};
    final stockRowsBySku = {
      for (final row in stockRows)
        if (row.sku.trim().isNotEmpty) row.sku.trim().toLowerCase(): row,
    };

    final options = <HomeStockOption>[];
    for (final product in products) {
      final stockRow =
          stockRowsById[product.id] ??
          stockRowsBySku[product.sku.trim().toLowerCase()];
      final mediaId = stockRow?.imageMediaId?.trim();
      final legacyIds = stockRow == null || stockRow.id == product.id
          ? const <String>{}
          : {stockRow.id};
      options.add(
        HomeStockOption(
          id: product.id,
          name: product.name,
          sku: product.sku,
          brand: product.brand,
          category: product.category,
          imageUrl:
              product.images
                  .where((image) => image.trim().isNotEmpty)
                  .firstOrNull ??
              (mediaId != null && mediaId.isNotEmpty
                  ? '${ApiConstants.baseUrl}/api/images/$mediaId'
                  : null),
          isPublished: product.isPublished,
          isAvailable: product.isAvailable,
          onHand: stockRow?.onHand ?? product.stock,
          hasStockRow: stockRow != null,
          searchBlob:
              '${product.name} ${product.sku} ${product.brand} ${product.category}'
                  .toLowerCase(),
          legacyIds: legacyIds,
        ),
      );
    }
    options.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    _cached = options;
    _cacheSignature = sig;
    return options;
  }

  /// Normalizes saved legacy stock-row UUIDs to canonical product IDs (`W3`).
  static void migrateLegacyIds(
    Set<String> productIds,
    List<HomeStockOption> options,
  ) {
    if (productIds.isEmpty) return;
    for (final option in options) {
      if (option.legacyIds.isEmpty) continue;
      final hits = option.legacyIds.where(productIds.contains).toList();
      if (hits.isEmpty) continue;
      productIds
        ..removeAll(hits)
        ..add(option.id);
    }
  }
}

/// Compact or detailed source verdict card displayed in Zone D & the picker route (`W7`).
class HomeStockVerdictCard extends StatelessWidget {
  const HomeStockVerdictCard({
    super.key,
    required this.verdict,
    this.compact = false,
  });

  final HomeStockVerdict verdict;
  final bool compact;

  Color _accentFor(BuildContext context) => switch (verdict.kind) {
    HomeStockSourceKind.live => AppPalette.success,
    HomeStockSourceKind.partial => AppPalette.warning,
    HomeStockSourceKind.mock => AppPalette.error,
    HomeStockSourceKind.empty => Theme.of(context).colorScheme.onSurfaceVariant,
  };

  @override
  Widget build(BuildContext context) {
    final accent = _accentFor(context);
    final bg = accent.withValues(alpha: 0.08);
    return Container(
      key: const ValueKey('home-stock-verdict-card'),
      padding: EdgeInsets.all(compact ? 10 : 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      verdict.badgeLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                    Text(
                      'seedDemoData = ${verdict.seedDemoData}',
                      style: AppTypography.caption,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    Text('Total ${verdict.total}', style: AppTypography.label),
                    Text(
                      'In stock table ${verdict.inTable}',
                      style: AppTypography.label,
                    ),
                    Text(
                      'Selected ${verdict.selected}',
                      style: AppTypography.label,
                    ),
                    Text(
                      verdict.orphan > 0
                          ? 'Orphan ${verdict.orphan} ⚠'
                          : 'Orphan ${verdict.orphan}',
                      style: AppTypography.label.copyWith(
                        color: verdict.orphan > 0 ? accent : null,
                      ),
                    ),
                  ],
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        verdict.badgeLabel,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                    Text(
                      'seedDemoData = ${verdict.seedDemoData}',
                      style: AppTypography.caption,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 18,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Total: ${verdict.total}',
                      style: AppTypography.caption,
                    ),
                    Text(
                      'Matched to stock table: ${verdict.inTable} (${verdict.matchPercent}%)',
                      style: AppTypography.caption,
                    ),
                    Text(
                      verdict.orphan > 0
                          ? 'Orphaned (no stock row): ${verdict.orphan} (${verdict.orphanPercent}%) ⚠'
                          : 'Orphaned (no stock row): 0 (0%) ✓',
                      style: AppTypography.caption.copyWith(
                        color: verdict.orphan > 0 ? accent : null,
                        fontWeight: verdict.orphan > 0
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                    Text(
                      'Draft / unavailable: ${verdict.draftOrUnavailable}',
                      style: AppTypography.caption,
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

/// Dedicated full-screen virtualised stock picker route (`A1`, `W8`, `W9`, `W10`).
class HomeStockPickerScreen extends StatefulWidget {
  const HomeStockPickerScreen({
    super.key,
    required this.sectionId,
    required this.sectionTitle,
    required this.options,
    required this.initialSelectedIds,
    required this.seedDemoData,
  });

  final String sectionId;
  final String sectionTitle;
  final List<HomeStockOption> options;
  final Set<String> initialSelectedIds;
  final bool seedDemoData;

  static Future<Set<String>?> open(
    BuildContext context, {
    required String sectionId,
    required String sectionTitle,
    required List<HomeStockOption> options,
    required Set<String> initialSelectedIds,
    required bool seedDemoData,
  }) {
    return Navigator.of(context, rootNavigator: true).push<Set<String>>(
      MaterialPageRoute<Set<String>>(
        builder: (_) => HomeStockPickerScreen(
          sectionId: sectionId,
          sectionTitle: sectionTitle,
          options: options,
          initialSelectedIds: initialSelectedIds,
          seedDemoData: seedDemoData,
        ),
      ),
    );
  }

  @override
  State<HomeStockPickerScreen> createState() => _HomeStockPickerScreenState();
}

class _HomeStockPickerScreenState extends State<HomeStockPickerScreen> {
  final TextEditingController _searchController = TextEditingController();
  late final Set<String> _selectedIds;
  Timer? _debounce;
  String _debouncedQuery = '';
  bool _onlySelected = false;

  @override
  void initState() {
    super.initState();
    _selectedIds = Set<String>.from(widget.initialSelectedIds);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    _debounce?.cancel();
    final trimmed = raw.trim().toLowerCase();
    // Apply immediately when cleared or apply with 250ms debounce for large catalogs (`W9`).
    if (trimmed.isEmpty) {
      setState(() => _debouncedQuery = '');
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        setState(() => _debouncedQuery = trimmed);
      }
    });
  }

  List<HomeStockOption> get _filteredOptions {
    return widget.options.where((opt) {
      if (_onlySelected && !_selectedIds.contains(opt.id)) return false;
      if (_debouncedQuery.isNotEmpty &&
          !opt.searchBlob.contains(_debouncedQuery)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredOptions;
    final visibleAvailable = filtered
        .where((opt) => opt.isPublished && opt.isAvailable)
        .toList();
    final allVisibleAvailableSelected =
        visibleAvailable.isNotEmpty &&
        visibleAvailable.every((opt) => _selectedIds.contains(opt.id));
    final verdict = HomeStockVerdict.compute(
      widget.options,
      selectedIds: _selectedIds,
      seedDemoData: widget.seedDemoData,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Choose stock — ${widget.sectionTitle}',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Center(
              child: Text(
                '${_selectedIds.length} / ${widget.options.length}',
                style: AppTypography.label,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    labelText: 'Search stock',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              _onSearchChanged('');
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilterChip(
                      label: Text(
                        allVisibleAvailableSelected
                            ? 'Deselect visible (${visibleAvailable.length})'
                            : 'Select available (${visibleAvailable.length})',
                      ),
                      selected: allVisibleAvailableSelected,
                      onSelected: visibleAvailable.isEmpty
                          ? null
                          : (_) => setState(() {
                              if (allVisibleAvailableSelected) {
                                _selectedIds.removeAll(
                                  visibleAvailable.map((o) => o.id),
                                );
                              } else {
                                _selectedIds.addAll(
                                  visibleAvailable.map((o) => o.id),
                                );
                              }
                            }),
                    ),
                    FilterChip(
                      label: Text('Only selected (${_selectedIds.length})'),
                      selected: _onlySelected,
                      onSelected: (v) => setState(() => _onlySelected = v),
                    ),
                    TextButton(
                      onPressed: _selectedIds.isEmpty
                          ? null
                          : () => setState(_selectedIds.clear),
                      child: const Text('Clear selection'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                HomeStockVerdictCard(verdict: verdict),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No matching stock items. Add stock from the Stock screen first.',
                      ),
                    ),
                  )
                : ListView.separated(
                    key: ValueKey('home-stock-list-${widget.sectionId}'),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final option = filtered[index];
                      final status = !option.isPublished
                          ? 'Draft'
                          : option.isAvailable
                          ? 'Published'
                          : 'Published · unavailable';
                      return CheckboxListTile(
                        key: ValueKey('home-stock-${option.id}'),
                        value: _selectedIds.contains(option.id),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        secondary: SizedBox(
                          width: 44,
                          height: 44,
                          child: option.imageUrl == null
                              ? const Icon(Icons.diamond_outlined)
                              : ProductImageTile(
                                  url: option.imageUrl!,
                                  fit: BoxFit.contain,
                                  decodeWidth: 88,
                                ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                option.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (!option.hasStockRow) ...[
                              const SizedBox(width: 6),
                              Container(
                                key: ValueKey('home-stock-orphan-${option.id}'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppPalette.warning.withValues(
                                    alpha: 0.14,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppPalette.warning.withValues(
                                      alpha: 0.4,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  '⚠ No stock row',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppPalette.warning,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          '${option.sku} · ${option.brand}\n'
                          '${option.category} · On hand: ${option.onHand} · $status',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onChanged: (selected) => setState(() {
                          if (selected == true) {
                            _selectedIds.add(option.id);
                          } else {
                            _selectedIds.remove(option.id);
                          }
                        }),
                      );
                    },
                  ),
          ),
          const Divider(height: 1),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Selected ${_selectedIds.length} / ${widget.options.length}',
                      style: AppTypography.label,
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const ValueKey('home-stock-picker-apply'),
                    onPressed: () => Navigator.of(context).pop(_selectedIds),
                    child: const Text('Apply'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
