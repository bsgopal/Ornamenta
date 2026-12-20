import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:common_widgets/common_widgets.dart';

import '../../../core/models/cms.dart';
import '../../../core/navigation/menu_data.dart';
import '../../../core/services/universal_media_picker.dart';
import '../../../core/store/commerce_store.dart';

/// SPEC-18 "Collections": enterprise collection manager for home rails and showcase grids.
///
/// Name, route, hero image, assigned products, display order, and live storefront visibility.
class OwnerCollectionsScreen extends StatefulWidget {
  const OwnerCollectionsScreen({super.key});

  @override
  State<OwnerCollectionsScreen> createState() => _OwnerCollectionsScreenState();
}

class _OwnerCollectionsScreenState extends State<OwnerCollectionsScreen> {
  String _searchQuery = '';
  String _filter = 'all'; // 'all', 'active', 'hidden'

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final collections = store.collections;

    final totalCount = collections.length;
    final activeCount = collections.where((c) => c.visible).length;
    final totalAssignedProducts = collections.fold<int>(
      0,
      (sum, c) => sum + c.productIds.length,
    );

    final filtered = collections.asMap().entries.where((entry) {
      final c = entry.value;
      if (_filter == 'active' && !c.visible) return false;
      if (_filter == 'hidden' && c.visible) return false;
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        if (!c.name.toLowerCase().contains(q) &&
            !c.route.toLowerCase().contains(q))
          return false;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: AppBarWidget(
        title: 'Curated Collections & Home Showcase',
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'New collection',
            icon: const Icon(Icons.add),
            onPressed: _createCollection,
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppPalette.textPrimary,
        foregroundColor: const Color(0xFFB08D57),
        onPressed: _createCollection,
        icon: const Icon(Icons.add, size: 20),
        label: const Text(
          'New Collection',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        children: [
          // Header descriptive banner
          _buildHeaderBanner(context),
          const SizedBox(height: 20),

          // Stats Ribbon
          _buildStatsRow(totalCount, activeCount, totalAssignedProducts),
          const SizedBox(height: 20),

          // Controls & Filter toolbar
          _buildControlsToolbar(context),
          const SizedBox(height: 20),

          // Responsive Grid of Collection Cards
          if (filtered.isEmpty)
            _buildEmptyState()
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final int columns;
                if (constraints.maxWidth > 1200) {
                  columns = 3;
                } else if (constraints.maxWidth > 750) {
                  columns = 2;
                } else {
                  columns = 1;
                }

                const double spacing = 16;
                final double cardWidth =
                    (constraints.maxWidth - (spacing * (columns - 1))) /
                    columns;

                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    for (final entry in filtered)
                      SizedBox(
                        width: cardWidth,
                        child: _LuxuryCollectionCard(
                          collection: entry.value,
                          index: entry.key,
                          count: collections.length,
                          onEdit: () => _editCollection(entry.value),
                          onMove: (delta) =>
                              store.moveCollection(entry.key, delta),
                          onToggleVisible: (visible) => store.upsertCollection(
                            entry.value.copyWith(visible: visible),
                          ),
                          onDelete: () => _confirmDelete(entry.value),
                        ),
                      ),
                  ],
                );
              },
            ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildHeaderBanner(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppPalette.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppPalette.border.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppPalette.goldDark.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.grid_view_rounded,
              color: AppPalette.goldDark,
              size: 26,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Editorial Fine Jewellery Collections',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                SizedBox(height: 4),
                Text(
                  'Curate themed jewellery lines, festive edit capsules, and hero rail tiles. '
                  'Assign products, customize hero cover media, and manage live storefront visibility.',
                  style: TextStyle(
                    color: AppPalette.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(int total, int active, int totalProducts) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isSmall = constraints.maxWidth < 600;
        final cards = [
          _StatTile(
            label: 'Total Collections',
            value: '$total',
            icon: Icons.auto_awesome_motion_outlined,
            color: AppPalette.textPrimary,
          ),
          _StatTile(
            label: 'Live in Storefront',
            value: '$active',
            icon: Icons.check_circle_outline,
            color: const Color(0xFF1E8E3E),
          ),
          _StatTile(
            label: 'Total Products Assigned',
            value: '$totalProducts',
            icon: Icons.diamond_outlined,
            color: AppPalette.goldDark,
          ),
        ];

        if (isSmall) {
          return Column(
            children: [
              for (final card in cards)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: card,
                ),
            ],
          );
        }

        return Row(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: cards[i]),
            ],
          ],
        );
      },
    );
  }

  Widget _buildControlsToolbar(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        // Filter tabs
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('All Collections'),
              selected: _filter == 'all',
              onSelected: (_) => setState(() => _filter = 'all'),
            ),
            ChoiceChip(
              label: const Text('Live Only'),
              selected: _filter == 'active',
              onSelected: (_) => setState(() => _filter = 'active'),
            ),
            ChoiceChip(
              label: const Text('Hidden'),
              selected: _filter == 'hidden',
              onSelected: (_) => setState(() => _filter = 'hidden'),
            ),
          ],
        ),

        // Search & Add
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SizedBox(
                width: 240,
                height: 40,
                child: TextField(
                  onChanged: (val) => setState(() => _searchQuery = val),
                  decoration: InputDecoration(
                    hintText: 'Search collection...',
                    hintStyle: const TextStyle(fontSize: 13),
                    prefixIcon: const Icon(Icons.search, size: 18),
                    contentPadding: EdgeInsets.zero,
                    filled: true,
                    fillColor: AppPalette.surfaceMuted,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: AppPalette.border.withValues(alpha: 0.6),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: AppPalette.border.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppPalette.textPrimary,
                foregroundColor: const Color(0xFFB08D57),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: _createCollection,
              icon: const Icon(Icons.add, size: 18),
              label: const Text(
                'Create Collection',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(40),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppPalette.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: const [
          Icon(
            Icons.category_outlined,
            size: 40,
            color: AppPalette.textSecondary,
          ),
          SizedBox(height: 12),
          Text(
            'No matching collections found',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          SizedBox(height: 4),
          Text(
            'Try adjusting your search query or tap "+ Create Collection" to start one.',
            style: TextStyle(color: AppPalette.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Future<void> _createCollection() async {
    final store = context.read<CommerceStore>();
    final nameController = TextEditingController();
    final routeController = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Create New Collection'),
        content: AppDialog.constrainContent(
          dialogContext,
          maxWidth: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Collection Name',
                  hintText: 'e.g. Royal Heritage Wedding',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: routeController,
                decoration: InputDecoration(
                  labelText: 'Storefront Route Slug',
                  hintText: '/royal-heritage-wedding',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.textPrimary,
              foregroundColor: const Color(0xFFB08D57),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Create Collection'),
          ),
        ],
      ),
    );

    if (saved ?? false) {
      final name = nameController.text.trim();
      if (name.isNotEmpty) {
        final route = routeController.text.trim().isEmpty
            ? '/${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}'
            : (routeController.text.trim().startsWith('/')
                  ? routeController.text.trim()
                  : '/${routeController.text.trim()}');
        store.upsertCollection(
          ShopCollection(
            id: store.collectionIdFor(route),
            name: name,
            route: route,
          ),
        );
      }
    }
    nameController.dispose();
    routeController.dispose();
  }

  Future<void> _editCollection(ShopCollection collection) async {
    final store = context.read<CommerceStore>();
    final nameController = TextEditingController(text: collection.name);
    final routeController = TextEditingController(text: collection.route);
    final imageController = TextEditingController(text: collection.imageUrl);
    var productIds = List<String>.of(collection.productIds);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text('Edit Collection: ${collection.name}'),
            content: AppDialog.constrainContent(
              dialogContext,
              maxWidth: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Collection Name',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: routeController,
                    decoration: InputDecoration(
                      labelText: 'Route Slug',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: imageController,
                    decoration: InputDecoration(
                      labelText: 'Hero Banner Media URL (PNG, JPG, GIF, AVIF, WebP, MP4)',
                      hintText: 'https://.../banner.jpg (optional)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      suffixIcon: IconButton(
                        tooltip: 'Upload image or video (PNG, JPG, GIF, AVIF, WebP, MP4)',
                        icon: const Icon(Icons.upload_file),
                        onPressed: () async {
                          final urls = await UniversalMediaPicker.pickAndUpload(
                            allowMultiple: false,
                          );
                          if (urls.isNotEmpty) {
                            imageController.text = urls.first;
                            setDialogState(() {});
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppPalette.surfaceMuted,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppPalette.border.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.diamond_outlined,
                          size: 20,
                          color: AppPalette.goldDark,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${productIds.length} Products Assigned',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              const Text(
                                'Products linked will display on this collection landing rail',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppPalette.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.tonal(
                          onPressed: () async {
                            final picked = await _pickProducts(productIds);
                            if (picked != null) {
                              setDialogState(() => productIds = picked);
                            }
                          },
                          child: const Text('Manage'),
                        ),
                      ],
                    ),
                  ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  _confirmDelete(collection);
                },
                child: const Text(
                  'Delete',
                  style: TextStyle(color: Colors.redAccent),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppPalette.textPrimary,
                  foregroundColor: const Color(0xFFB08D57),
                ),
                onPressed: () {
                  final name = nameController.text.trim();
                  if (name.isNotEmpty) {
                    store.upsertCollection(
                      collection.copyWith(
                        name: name,
                        route: routeController.text.trim().isEmpty
                            ? collection.route
                            : routeController.text.trim(),
                        imageUrl: imageController.text.trim(),
                        productIds: productIds,
                      ),
                    );
                  }
                  Navigator.of(dialogContext).pop();
                },
                child: const Text('Save Changes'),
              ),
            ],
          );
        },
      ),
    );
    nameController.dispose();
    routeController.dispose();
    imageController.dispose();
  }

  Future<List<String>?> _pickProducts(List<String> selected) async {
    final store = context.read<CommerceStore>();
    final next = List<String>.of(selected);
    final products = store.allProducts;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Assign Products to Collection'),
        content: AppDialog.constrainContent(
          dialogContext,
          maxWidth: 480,
          child: SizedBox(
            height: 380,
            child: ListView.separated(
            itemCount: products.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, idx) {
              final product = products[idx];
              final isChecked = next.contains(product.id);
              return CheckboxListTile(
                dense: true,
                activeColor: AppPalette.goldDark,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  '${product.brand} · ${product.category} · ₹${product.price}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppPalette.textSecondary,
                  ),
                ),
                value: isChecked,
                onChanged: (checked) {
                  if (checked ?? false) {
                    next.add(product.id);
                  } else {
                    next.remove(product.id);
                  }
                  (dialogContext as Element).markNeedsBuild();
                },
              );
            },
          ),
        ),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppPalette.textPrimary,
              foregroundColor: const Color(0xFFB08D57),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text('Done (${next.length} Selected)'),
          ),
        ],
      ),
    );
    return next;
  }

  Future<void> _confirmDelete(ShopCollection collection) async {
    final store = context.read<CommerceStore>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Delete "${collection.name}"?'),
        content: const Text(
          'This collection and its banner will be permanently removed from '
          'the storefront home rails and category filters.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete Collection'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      final ok = await store.removeCollection(collection.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: ok ? null : Colors.red.shade800,
          content: Text(
            ok
                ? '"${collection.name}" deleted.'
                : (store.lastPersistError ??
                      store.lastSyncError ??
                      'Could not delete collection. Please try again.'),
          ),
        ),
      );
    }
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppPalette.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppPalette.border.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppPalette.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LuxuryCollectionCard extends StatelessWidget {
  const _LuxuryCollectionCard({
    required this.collection,
    required this.index,
    required this.count,
    required this.onEdit,
    required this.onMove,
    required this.onToggleVisible,
    required this.onDelete,
  });

  final ShopCollection collection;
  final int index;
  final int count;
  final VoidCallback onEdit;
  final ValueChanged<int> onMove;
  final ValueChanged<bool> onToggleVisible;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isVisible = collection.visible;

    return Container(
      decoration: BoxDecoration(
        color: isVisible
            ? Colors.white
            : AppPalette.surfaceMuted.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isVisible
              ? AppPalette.border
              : AppPalette.border.withValues(alpha: 0.4),
          width: 1.2,
        ),
        boxShadow: isVisible
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Index pill, photo/icon, Title, Slug & Switch
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Position pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: AppPalette.surfaceMuted,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '#${(index + 1).toString().padLeft(2, '0')}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Image / Icon avatar
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 44,
                  height: 44,
                  color: AppPalette.goldDark.withValues(alpha: 0.12),
                  child: collection.imageUrl.isNotEmpty
                      ? Image.network(
                          collection.imageUrl,
                          cacheWidth: 120,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Icon(
                            StoreNav.categoryIcon(collection.name),
                            color: AppPalette.goldDark,
                            size: 22,
                          ),
                        )
                      : Icon(
                          StoreNav.categoryIcon(collection.name),
                          color: AppPalette.goldDark,
                          size: 22,
                        ),
                ),
              ),
              const SizedBox(width: 12),

              // Title and slug
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      collection.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: isVisible
                            ? AppPalette.textPrimary
                            : AppPalette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      collection.route,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppPalette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              // Switch
              Switch(
                value: isVisible,
                activeThumbColor: const Color(0xFF1E8E3E),
                onChanged: onToggleVisible,
              ),
            ],
          ),

          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 10),

          // Bottom Action Toolbar: Products count badge + Reorder & Action buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Product count badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppPalette.goldDark.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.diamond_outlined,
                      size: 12,
                      color: AppPalette.goldDark,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${collection.productIds.length} Products',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppPalette.goldDark,
                      ),
                    ),
                  ],
                ),
              ),

              // Toolbar buttons
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    iconSize: 18,
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Move Up',
                    icon: const Icon(Icons.arrow_upward_rounded),
                    onPressed: index == 0 ? null : () => onMove(-1),
                  ),
                  IconButton(
                    iconSize: 18,
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Move Down',
                    icon: const Icon(Icons.arrow_downward_rounded),
                    onPressed: index == count - 1 ? null : () => onMove(1),
                  ),
                  IconButton(
                    iconSize: 18,
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Edit Collection',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: onEdit,
                  ),
                  IconButton(
                    iconSize: 18,
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Delete Collection',
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.redAccent,
                    ),
                    onPressed: onDelete,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
