import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:common_widgets/common_widgets.dart';

import '../../../core/models/cms.dart';
import '../../../core/navigation/menu_data.dart';
import '../../../core/store/commerce_store.dart';

/// SPEC-18 "Categories & Menu": enterprise customer-facing navigation console.
///
/// Edits labels, icons, reorders entries, and toggles live storefront visibility
/// for the desktop top navigation bar and mobile drawer with real-time preview.
class OwnerCategoriesScreen extends StatefulWidget {
  const OwnerCategoriesScreen({super.key});

  @override
  State<OwnerCategoriesScreen> createState() => _OwnerCategoriesScreenState();
}

class _OwnerCategoriesScreenState extends State<OwnerCategoriesScreen> {
  /// `header` = desktop top menu, `drawer` = mobile drawer.
  String _view = 'header';
  String _searchQuery = '';
  String _filter = 'all'; // 'all', 'active', 'hidden'
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final isHeader = _view == 'header';
    final keys = isHeader ? store.navHeaderKeys : store.navDrawerKeys;
    final menus = {for (final menu in store.allMenus) menu.route: menu};

    final allItems =
        <({String key, NavMenu menu, NavMenuState patch, int index})>[];
    for (var i = 0; i < keys.length; i++) {
      final k = keys[i];
      final m = menus[k] ?? store.menuForRoute(k);
      if (m != null) {
        final p = store.navPatchFor(k);
        allItems.add((key: k, menu: m, patch: p, index: i));
      }
    }

    final totalCount = allItems.length;
    final activeCount = allItems.where((item) => item.patch.visible).length;
    final hiddenCount = totalCount - activeCount;

    final filteredItems = allItems.where((item) {
      if (_filter == 'active' && !item.patch.visible) return false;
      if (_filter == 'hidden' && item.patch.visible) return false;
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        final label = (item.patch.label ?? item.menu.label).toLowerCase();
        final route = item.menu.route.toLowerCase();
        if (!label.contains(q) && !route.contains(q)) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppPalette.background,
      body: LayoutBuilder(
        builder: (context, viewport) {
          final horizontalPadding = viewport.maxWidth >= 900 ? 24.0 : 14.0;
          return ListView(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: 24,
            ),
            children: [
              _buildHeaderBanner(context),
              const SizedBox(height: 18),
              _buildStatsRow(totalCount, activeCount, hiddenCount, isHeader),
              const SizedBox(height: 18),
              _buildControlsToolbar(context, isHeader),
              const SizedBox(height: 18),
              if (filteredItems.isEmpty)
                _buildEmptyState(
                  hasFilters:
                      _searchQuery.trim().isNotEmpty || _filter != 'all',
                )
              else
                _buildMenuTable(filteredItems, keys.length, store),
              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeaderBanner(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.border.withValues(alpha: 0.75)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final heading = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppPalette.goldDark.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.account_tree_outlined,
                  color: AppPalette.goldDark,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Storefront navigation',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 20,
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Manage the links shoppers see across desktop and mobile. '
                      'Open Storefront to browse the live customer experience.',
                      style: TextStyle(
                        color: AppPalette.textSecondary,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
          final resetButton = OutlinedButton.icon(
            onPressed: _confirmReset,
            icon: const Icon(Icons.restart_alt_outlined, size: 18),
            label: const Text('Reset to defaults'),
          );

          if (constraints.maxWidth < 640) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading,
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerRight, child: resetButton),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: heading),
              const SizedBox(width: 20),
              resetButton,
            ],
          );
        },
      ),
    );
  }

  Widget _buildStatsRow(int total, int active, int hidden, bool isHeader) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cards = [
          _StatTile(
            label: 'Total Nav Items',
            value: '$total',
            icon: Icons.list_alt_rounded,
            color: AppPalette.textPrimary,
          ),
          _StatTile(
            label: 'Active on Storefront',
            value: '$active',
            icon: Icons.check_circle_outline,
            color: const Color(0xFF1E8E3E),
          ),
          _StatTile(
            label: 'Hidden from Buyers',
            value: '$hidden',
            icon: Icons.visibility_off_outlined,
            color: const Color(0xFFB8860B),
          ),
          _StatTile(
            label: 'Target Navigation',
            value: isHeader ? 'Desktop Menu' : 'Mobile Drawer',
            icon: isHeader
                ? Icons.desktop_windows_outlined
                : Icons.smartphone_outlined,
            color: AppPalette.goldDark,
          ),
        ];

        final int columns;
        if (constraints.maxWidth >= 900) {
          columns = 4;
        } else if (constraints.maxWidth >= 500) {
          columns = 2;
        } else {
          columns = 1;
        }
        const spacing = 12.0;
        final tileWidth =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final card in cards) SizedBox(width: tileWidth, child: card),
          ],
        );
      },
    );
  }

  Widget _buildControlsToolbar(BuildContext context, bool isHeader) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppPalette.border.withValues(alpha: 0.7)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                avatar: const Icon(Icons.desktop_windows_outlined, size: 16),
                label: const Text('Desktop Top Menu'),
                selected: _view == 'header',
                onSelected: (_) => setState(() => _view = 'header'),
              ),
              ChoiceChip(
                avatar: const Icon(Icons.menu, size: 16),
                label: const Text('Mobile Drawer'),
                selected: _view == 'drawer',
                onSelected: (_) => setState(() => _view = 'drawer'),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _filter == 'all',
                onSelected: (_) => setState(() => _filter = 'all'),
              ),
              ChoiceChip(
                label: const Text('Active'),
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
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 180, maxWidth: 240),
            child: SizedBox(
              height: 40,
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val),
                decoration: InputDecoration(
                  hintText: isHeader
                      ? 'Search desktop menu'
                      : 'Search mobile drawer',
                  hintStyle: const TextStyle(fontSize: 13),
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        ),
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
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1F2A2E),
              foregroundColor: const Color(0xFFF3DFA2),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: _pickMenuToAdd,
            icon: const Icon(Icons.add, size: 18),
            label: const Text(
              'Add Menu',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({required bool hasFilters}) {
    return Container(
      padding: const EdgeInsets.all(40),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppPalette.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: [
          Icon(
            hasFilters ? Icons.search_off : Icons.menu_open_rounded,
            size: 40,
            color: AppPalette.textSecondary,
          ),
          const SizedBox(height: 12),
          Text(
            hasFilters ? 'No matching menu items' : 'No menu items configured',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 4),
          Text(
            hasFilters
                ? 'Try another search or clear the current filters.'
                : 'Add a navigation link to start building this menu.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppPalette.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),
          if (hasFilters)
            OutlinedButton(
              onPressed: () {
                _searchController.clear();
                setState(() {
                  _searchQuery = '';
                  _filter = 'all';
                });
              },
              child: const Text('Clear filters'),
            )
          else
            FilledButton.icon(
              onPressed: _pickMenuToAdd,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add menu item'),
            ),
        ],
      ),
    );
  }

  Widget _buildMenuTable(
    List<({String key, NavMenu menu, NavMenuState patch, int index})> items,
    int itemCount,
    CommerceStore store,
  ) {
    final theme = Theme.of(context);
    final headerStyle = theme.textTheme.labelMedium?.copyWith(
      color: AppPalette.textSecondary,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.35,
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppPalette.border.withValues(alpha: 0.8)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final tableWidth = constraints.maxWidth < 900
                ? 900.0
                : constraints.maxWidth;
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: tableWidth,
                child: DataTable(
                  horizontalMargin: 12,
                  columnSpacing: 12,
                  headingRowHeight: 52,
                  dataRowMinHeight: 68,
                  dataRowMaxHeight: 76,
                  dividerThickness: 1,
                  headingRowColor: WidgetStatePropertyAll(
                    AppPalette.surfaceMuted.withValues(alpha: 0.7),
                  ),
                  columns: [
                    DataColumn(
                      columnWidth: const FixedColumnWidth(84),
                      label: Text('ORDER', style: headerStyle),
                    ),
                    DataColumn(
                      columnWidth: const FlexColumnWidth(3.2),
                      label: Text('MENU ITEM', style: headerStyle),
                    ),
                    DataColumn(
                      columnWidth: const FlexColumnWidth(2.4),
                      label: Text('ROUTE', style: headerStyle),
                    ),
                    DataColumn(
                      columnWidth: const FlexColumnWidth(2.6),
                      label: Text('VISIBILITY', style: headerStyle),
                    ),
                    DataColumn(
                      columnWidth: const FlexColumnWidth(1.6),
                      label: Text('REORDER', style: headerStyle),
                    ),
                    DataColumn(
                      columnWidth: const FlexColumnWidth(1.6),
                      label: Text('ACTIONS', style: headerStyle),
                    ),
                  ],
                  rows: [
                    for (final item in items)
                      DataRow(
                        cells: [
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppPalette.surfaceMuted,
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: AppPalette.border.withValues(
                                    alpha: 0.7,
                                  ),
                                ),
                              ),
                              child: Text(
                                (item.index + 1).toString().padLeft(2, '0'),
                                style: const TextStyle(
                                  color: AppPalette.textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: AppPalette.goldDark.withValues(
                                      alpha: item.patch.visible ? 0.12 : 0.07,
                                    ),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Icon(
                                    navIconFor(
                                      item.patch.iconCode,
                                      item.menu.icon,
                                    ),
                                    size: 19,
                                    color: item.patch.visible
                                        ? AppPalette.goldDark
                                        : AppPalette.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.patch.label ?? item.menu.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: item.patch.visible
                                              ? AppPalette.textPrimary
                                              : AppPalette.textSecondary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      if (item.patch.label != null)
                                        Text(
                                          'Default: ${item.menu.label}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppPalette.textSecondary,
                                            fontSize: 11,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DataCell(
                            Text(
                              item.menu.route,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppPalette.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          DataCell(
                            Wrap(
                              spacing: 5,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Switch(
                                  value: item.patch.visible,
                                  activeThumbColor: Colors.white,
                                  activeTrackColor: const Color(0xFF1F2A2E),
                                  inactiveThumbColor: Colors.white,
                                  inactiveTrackColor: AppPalette.border,
                                  onChanged: (visible) =>
                                      store.setNavVisible(item.key, visible),
                                ),
                                Text(
                                  item.patch.visible ? 'Active' : 'Hidden',
                                  style: TextStyle(
                                    color: item.patch.visible
                                        ? const Color(0xFF1E8E3E)
                                        : AppPalette.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DataCell(
                            Row(
                              children: [
                                IconButton(
                                  tooltip: 'Move up',
                                  visualDensity: VisualDensity.compact,
                                  iconSize: 19,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(
                                    width: 36,
                                    height: 36,
                                  ),
                                  onPressed: item.index == 0
                                      ? null
                                      : () => store.moveNavEntry(
                                          _view,
                                          item.index,
                                          -1,
                                        ),
                                  icon: const Icon(
                                    Icons.keyboard_arrow_up_rounded,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Move down',
                                  visualDensity: VisualDensity.compact,
                                  iconSize: 19,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(
                                    width: 36,
                                    height: 36,
                                  ),
                                  onPressed: item.index == itemCount - 1
                                      ? null
                                      : () => store.moveNavEntry(
                                          _view,
                                          item.index,
                                          1,
                                        ),
                                  icon: const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DataCell(
                            Row(
                              children: [
                                IconButton(
                                  tooltip: 'Edit menu item',
                                  visualDensity: VisualDensity.compact,
                                  iconSize: 18,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(
                                    width: 36,
                                    height: 36,
                                  ),
                                  onPressed: () => _editEntry(item.key),
                                  icon: const Icon(Icons.edit_outlined),
                                ),
                                IconButton(
                                  tooltip: 'Remove from menu',
                                  visualDensity: VisualDensity.compact,
                                  iconSize: 18,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(
                                    width: 36,
                                    height: 36,
                                  ),
                                  onPressed: () => _confirmRemove(item.key),
                                  color: Colors.redAccent,
                                  icon: const Icon(Icons.delete_outline),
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
      ),
    );
  }

  Future<void> _editEntry(String route) async {
    final store = context.read<CommerceStore>();
    final menu = store.menuForRoute(route);
    if (menu == null) return;
    final patch = store.navPatchFor(route);

    final labelController = TextEditingController(
      text: patch.label ?? menu.label,
    );
    var iconCode = patch.iconCode;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text('Edit Navigation Item: ${menu.label}'),
              content: AppDialog.constrainContent(
                dialogContext,
                maxWidth: 440,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: labelController,
                      decoration: InputDecoration(
                        labelText: 'Display Label',
                        hintText: menu.label,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Select Category Icon',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final choice in navIconChoices)
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => setDialogState(
                              () => iconCode = choice.codePoint,
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                color: iconCode == choice.codePoint
                                    ? AppPalette.goldDark.withValues(
                                        alpha: 0.15,
                                      )
                                    : AppPalette.surfaceMuted,
                                border: Border.all(
                                  color: iconCode == choice.codePoint
                                      ? AppPalette.goldDark
                                      : AppPalette.border,
                                  width: iconCode == choice.codePoint ? 1.5 : 1,
                                ),
                              ),
                              child: Icon(
                                choice,
                                size: 22,
                                color: iconCode == choice.codePoint
                                    ? AppPalette.goldDark
                                    : AppPalette.textPrimary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        OutlinedButton(
                          onPressed: () => setDialogState(() => iconCode = 0),
                          child: const Text('Reset to Default Icon'),
                        ),
                        Text(
                          'Route: ${menu.route}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppPalette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    ],
                  ),
                ),
              ),
              actions: [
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
                    final trimmed = labelController.text.trim();
                    store.setNavLabel(
                      route,
                      trimmed.isEmpty || trimmed == menu.label ? '' : trimmed,
                    );
                    store.setNavIcon(route, iconCode ?? 0);
                    Navigator.of(dialogContext).pop();
                  },
                  child: const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _pickMenuToAdd() async {
    final store = context.read<CommerceStore>();
    await showDialog<void>(
      context: context,
      builder: (_) => _CreateOrAddMenuDialog(store: store, initialView: _view),
    );
  }

  Future<void> _confirmRemove(String route) async {
    final store = context.read<CommerceStore>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Remove from Navigation?'),
        content: Text(
          'Shoppers will no longer see this item in the ${_view == 'header' ? 'Top Menu' : 'Drawer'}. '
          'You can add it back anytime using "+ Add Menu".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      final ok = await store.removeNavEntry(_view, route);
      if (!mounted) return;
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade800,
            content: Text(
              store.lastPersistError ??
                  'Could not save navigation removal. Please try again.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _confirmReset() async {
    final store = context.read<CommerceStore>();
    final isDemo = store.seedDemoData;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          isDemo ? 'Reset Navigation to Defaults?' : 'Clear All Navigation Menus?',
        ),
        content: Text(
          isDemo
              ? 'All labels, category icons, reordering, and visibility overrides will be restored to factory default settings.'
              : 'All custom menus, labels, icons, and navigation entries will be cleared so you can rebuild from scratch.',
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
            child: Text(isDemo ? 'Reset to Defaults' : 'Clear Menus'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) store.resetNav();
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppPalette.border.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 19, color: color),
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
                    fontSize: 11.5,
                    color: AppPalette.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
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

class _CreateOrAddMenuDialog extends StatefulWidget {
  const _CreateOrAddMenuDialog({
    required this.store,
    required this.initialView,
  });

  final CommerceStore store;
  final String initialView;

  @override
  State<_CreateOrAddMenuDialog> createState() => _CreateOrAddMenuDialogState();
}

class _CreateOrAddMenuDialogState extends State<_CreateOrAddMenuDialog> {
  final _labelCtrl = TextEditingController();
  final _routeCtrl = TextEditingController();
  final _quickSearchCtrl = TextEditingController();
  bool _routeEdited = false;
  late String _targetView = widget.initialView;
  int _selectedIconCode = navIconChoices.first.codePoint;

  @override
  void dispose() {
    _labelCtrl.dispose();
    _routeCtrl.dispose();
    _quickSearchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final current = widget.initialView == 'header'
        ? store.navHeaderKeys
        : store.navDrawerKeys;
    final missing = store.allMenus
        .where((m) => !current.contains(m.route))
        .toList();
    final q = _quickSearchCtrl.text.trim().toLowerCase();
    final filteredMissing = q.isEmpty
        ? missing
        : missing
              .where(
                (m) =>
                    m.label.toLowerCase().contains(q) ||
                    m.route.toLowerCase().contains(q),
              )
              .toList();

    final viewport = MediaQuery.sizeOf(context);
    final dialogWidth = math.max(300.0, math.min(820.0, viewport.width - 28));
    final dialogHeight = math.max(380.0, math.min(700.0, viewport.height * 0.84));
    final isWide = dialogWidth >= 560;

    final labelField = TextField(
      controller: _labelCtrl,
      onChanged: (val) {
        if (!_routeEdited) {
          final trimmed = val.trim();
          _routeCtrl.text = trimmed.isEmpty
              ? ''
              : '/catalogue?search=${Uri.encodeQueryComponent(trimmed)}';
        }
        setState(() {});
      },
      decoration: InputDecoration(
        labelText: 'Menu Label (e.g. Rings, Bridal, Chains) *',
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        isDense: true,
      ),
    );
    final routeField = TextField(
      controller: _routeCtrl,
      onChanged: (_) => _routeEdited = true,
      decoration: InputDecoration(
        labelText: 'Target Route / URL *',
        hintText: '/catalogue?search=Ring',
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        isDense: true,
      ),
    );

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Create or Add Menu Item'),
      content: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Sticky top section: Create Custom Menu / Category + Icon + Action
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppPalette.surfaceMuted.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppPalette.border.withValues(alpha: 0.8),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Create Custom Menu / Category',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  const SizedBox(height: 10),
                  if (isWide)
                    Row(
                      children: [
                        Expanded(child: labelField),
                        const SizedBox(width: 10),
                        Expanded(child: routeField),
                      ],
                    )
                  else ...[
                    labelField,
                    const SizedBox(height: 8),
                    routeField,
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          ChoiceChip(
                            label: const Text('Desktop Top Menu'),
                            selected: _targetView == 'header',
                            onSelected: (_) =>
                                setState(() => _targetView = 'header'),
                          ),
                          ChoiceChip(
                            label: const Text('Mobile Drawer'),
                            selected: _targetView == 'drawer',
                            onSelected: (_) =>
                                setState(() => _targetView = 'drawer'),
                          ),
                          ChoiceChip(
                            label: const Text('Both'),
                            selected: _targetView == 'both',
                            onSelected: (_) =>
                                setState(() => _targetView = 'both'),
                          ),
                        ],
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1F2A2E),
                          foregroundColor: const Color(0xFFF3DFA2),
                        ),
                        onPressed: _labelCtrl.text.trim().isEmpty
                            ? null
                            : () {
                                store.createCustomNavMenu(
                                  label: _labelCtrl.text.trim(),
                                  route: _routeCtrl.text.trim(),
                                  iconCode: _selectedIconCode,
                                  targetView: _targetView,
                                );
                                Navigator.of(context).pop();
                              },
                        icon: const Icon(Icons.add_circle_outline, size: 18),
                        label: const Text('Create & Add Menu'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Text(
                        'Icon: ',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final choice in navIconChoices) ...[
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => setState(
                                    () => _selectedIconCode = choice.codePoint,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(7),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                      color:
                                          _selectedIconCode == choice.codePoint
                                          ? AppPalette.goldDark.withValues(
                                              alpha: 0.15,
                                            )
                                          : AppPalette.surfaceMuted,
                                      border: Border.all(
                                        color:
                                            _selectedIconCode == choice.codePoint
                                            ? AppPalette.goldDark
                                            : AppPalette.border,
                                      ),
                                    ),
                                    child: Icon(
                                      choice,
                                      size: 18,
                                      color:
                                          _selectedIconCode == choice.codePoint
                                          ? AppPalette.goldDark
                                          : AppPalette.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Sticky search header for Quick Add items below
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Quick Add from Your Master Data & Collections (${filteredMissing.length})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('menu-quick-add-search'),
              controller: _quickSearchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search items, categories, collections or routes...',
                prefixIcon: const Icon(Icons.search, size: 19),
                suffixIcon: q.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _quickSearchCtrl.clear();
                          setState(() {});
                        },
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            // Only this bottom section scrolls
            Expanded(
              child: filteredMissing.isEmpty
                  ? Center(
                      child: Text(
                        missing.isEmpty
                            ? 'All Master Data & Collection menus are already added.'
                            : 'No matching menus found for "${_quickSearchCtrl.text.trim()}".',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppPalette.textSecondary,
                        ),
                      ),
                    )
                  : Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppPalette.border.withValues(alpha: 0.65),
                        ),
                      ),
                      child: ListView.separated(
                        itemCount: filteredMissing.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, indent: 12, endIndent: 12),
                        itemBuilder: (_, index) {
                          final menu = filteredMissing[index];
                          return ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 2,
                            ),
                            leading: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: AppPalette.goldDark.withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                menu.icon,
                                size: 18,
                                color: AppPalette.goldDark,
                              ),
                            ),
                            title: Text(
                              menu.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              menu.route,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppPalette.textSecondary,
                              ),
                            ),
                            trailing: const Icon(
                              Icons.add_circle_outline,
                              color: AppPalette.goldDark,
                            ),
                            onTap: () {
                              store.appendNavEntry(
                                widget.initialView,
                                menu.route,
                              );
                              Navigator.of(context).pop();
                            },
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
