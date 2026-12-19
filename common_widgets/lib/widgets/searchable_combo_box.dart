import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/design_tokens.dart';

/// Single option inside the [SearchableComboBox].
class ComboBoxItem<T> {
  const ComboBoxItem({
    required this.value,
    required this.label,
    this.subtitle,
    this.colorSwatch,
    this.secondarySwatch,
    this.badge,
    this.icon,
  });

  final T value;
  final String label;
  final String? subtitle;
  final Color? colorSwatch;
  final Color? secondarySwatch;
  final String? badge;
  final IconData? icon;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ComboBoxItem<T> &&
          runtimeType == other.runtimeType &&
          value == other.value;

  @override
  int get hashCode => value.hashCode;
}

/// Unified, luxury Searchable ComboBox (Anchored Dropdown + Typeahead Search).
///
/// Anchors an inline floating dropdown menu directly beneath the field with
/// live typeahead search, color swatches, badges, and optional "+ Add New" callback.
/// Zero popups, zero modal bottom sheets.
class SearchableComboBox<T> extends StatefulWidget {
  const SearchableComboBox({
    super.key,
    required this.label,
    required this.items,
    this.selectedValue,
    this.selectedValues = const {},
    this.isMultiSelect = false,
    this.onChanged,
    this.onMultiChanged,
    this.hint = 'Select an option',
    this.searchHint = 'Type to search...',
    this.enabled = true,
    this.onAddNew,
    this.prefixIcon,
    this.accentColor = AppPalette.goldDark,
  });

  final String label;
  final List<ComboBoxItem<T>> items;
  final T? selectedValue;
  final Set<T> selectedValues;
  final bool isMultiSelect;
  final ValueChanged<T?>? onChanged;
  final ValueChanged<Set<T>>? onMultiChanged;
  final String hint;
  final String searchHint;
  final bool enabled;
  final Future<T?> Function(String query)? onAddNew;
  final Widget? prefixIcon;
  final Color accentColor;

  @override
  State<SearchableComboBox<T>> createState() => _SearchableComboBoxState<T>();
}

class _SearchableComboBoxState<T> extends State<SearchableComboBox<T>> {
  final _overlayController = OverlayPortalController();
  final _link = LayerLink();
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  final _targetKey = GlobalKey();

  String _searchQuery = '';
  double _targetWidth = 320;
  double _horizontalShift = 0;
  double _dropdownMaxHeight = 290;
  bool _openAbove = false;
  bool _isAddingNew = false;

  @override
  void didUpdateWidget(covariant SearchableComboBox<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedValue != oldWidget.selectedValue ||
        widget.items != oldWidget.items) {
      if (!_overlayController.isShowing && _searchQuery.isNotEmpty) {
        _searchQuery = '';
        _searchController.clear();
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  ComboBoxItem<T>? get _selectedItem {
    if (widget.selectedValue == null) return null;
    try {
      return widget.items.firstWhere(
        (item) => item.value == widget.selectedValue,
      );
    } catch (_) {
      return null;
    }
  }

  Color _accentFor(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.dark
        ? theme.colorScheme.primary
        : widget.accentColor;
  }

  void _recomputePlacement(BuildContext context) {
    final renderBox =
        _targetKey.currentContext?.findRenderObject() as RenderBox?;
    final media = MediaQuery.maybeOf(context);
    final screenSize = media?.size ?? const Size(1280, 800);
    final viewInsetsBottom = media?.viewInsets.bottom ?? 0.0;
    final padding = media?.padding ?? EdgeInsets.zero;

    if (renderBox != null && renderBox.hasSize) {
      _targetWidth = renderBox.size.width;
      final topLeft = renderBox.localToGlobal(Offset.zero);
      final fieldTop = topLeft.dy;
      final fieldBottom = topLeft.dy + renderBox.size.height;
      final spaceBelow =
          (screenSize.height - viewInsetsBottom - padding.bottom) -
          fieldBottom -
          8.0;
      final spaceAbove = fieldTop - padding.top - 8.0;
      _openAbove = spaceBelow < 210 && spaceAbove > spaceBelow;
      final available = _openAbove ? spaceAbove : spaceBelow;
      _dropdownMaxHeight = available.clamp(140.0, 290.0);

      final maxAllowedWidth = (screenSize.width - 24.0).clamp(180.0, 600.0);
      final clampedWidth = _targetWidth.clamp(
        math.min(240.0, maxAllowedWidth),
        maxAllowedWidth,
      );
      final overflowRight = (topLeft.dx + clampedWidth) - (screenSize.width - 12.0);
      _horizontalShift = overflowRight > 0
          ? -overflowRight.clamp(0.0, math.max(0.0, topLeft.dx - 12.0)).toDouble()
          : 0.0;
    }
  }

  void _toggleDropdown() {
    if (!widget.enabled) return;

    if (_overlayController.isShowing) {
      _hideDropdown();
    } else {
      _recomputePlacement(context);
      _searchController.clear();
      _searchQuery = '';
      _overlayController.show();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _searchFocusNode.canRequestFocus) {
          _searchFocusNode.requestFocus();
        }
      });
      setState(() {});
    }
  }

  void _hideDropdown() {
    if (_overlayController.isShowing) {
      _overlayController.hide();
      _searchFocusNode.unfocus();
      setState(() {});
    }
  }

  Future<void> _handleAddNew(String query) async {
    if (widget.onAddNew == null || query.trim().isEmpty) return;
    setState(() => _isAddingNew = true);
    try {
      final created = await widget.onAddNew!(query.trim());
      if (created != null && mounted) {
        if (widget.isMultiSelect) {
          final next = Set<T>.from(widget.selectedValues)..add(created);
          widget.onMultiChanged?.call(next);
        } else {
          widget.onChanged?.call(created);
        }
        _hideDropdown();
      }
    } finally {
      if (mounted) setState(() => _isAddingNew = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedItem;
    final isOpen = _overlayController.isShowing;
    final colors = Theme.of(context).colorScheme;
    final accentColor = _accentFor(context);

    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _overlayController,
        overlayChildBuilder: _buildDropdownOverlay,
        child: Column(
          key: _targetKey,
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.label.isNotEmpty) ...[
              Text(
                widget.label.toUpperCase(),
                style: AppTypography.overline.copyWith(
                  color: colors.onSurfaceVariant,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 6),
            ],
            InkWell(
              onTap: widget.enabled ? _toggleDropdown : null,
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: widget.enabled
                      ? colors.surface
                      : colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isOpen
                        ? accentColor
                        : (selected != null || widget.selectedValues.isNotEmpty
                              ? accentColor.withValues(alpha: 0.5)
                              : colors.outline),
                    width: isOpen ? 1.6 : 1.2,
                  ),
                  boxShadow: isOpen
                      ? [
                          BoxShadow(
                            color: accentColor.withValues(alpha: 0.12),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  children: [
                    if (widget.prefixIcon != null) ...[
                      widget.prefixIcon!,
                      const SizedBox(width: 8),
                    ],
                    if (!widget.isMultiSelect &&
                        selected?.colorSwatch != null) ...[
                      _SwatchCircle(
                        color: selected!.colorSwatch!,
                        secondary: selected.secondarySwatch,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: widget.isMultiSelect
                          ? _buildMultiDisplay()
                          : _buildSingleDisplay(selected),
                    ),
                    if (!widget.isMultiSelect &&
                        selected != null &&
                        widget.enabled) ...[
                      InkWell(
                        onTap: () => widget.onChanged?.call(null),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(
                            Icons.close,
                            size: 16,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                    AnimatedRotation(
                      turns: isOpen ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: isOpen ? accentColor : colors.onSurfaceVariant,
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
  }

  Widget _buildDropdownOverlay(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accentColor = _accentFor(context);
    final query = _searchQuery.trim().toLowerCase();
    final filtered = widget.items.where((item) {
      if (query.isEmpty) return true;
      final labelMatch = item.label.toLowerCase().contains(query);
      final subMatch = item.subtitle?.toLowerCase().contains(query) ?? false;
      final badgeMatch = item.badge?.toLowerCase().contains(query) ?? false;
      return labelMatch || subMatch || badgeMatch;
    }).toList();

    // Name the field in the empty state so a cascading picker never renders a
    // silent blank list — the operator can see WHICH parent has no children.
    final fieldLabel = widget.label
        .replaceAll(RegExp(r'[*:]+$'), '')
        .trim()
        .toLowerCase();

    final canAddNew =
        widget.onAddNew != null &&
        query.isNotEmpty &&
        !widget.items.any((item) => item.label.toLowerCase() == query);

    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxAllowedWidth = (screenWidth - 24.0).clamp(180.0, 600.0).toDouble();
    final width = _targetWidth
        .clamp(math.min(240.0, maxAllowedWidth), maxAllowedWidth)
        .toDouble();

    return Stack(
      children: [
        // Transparent outside tap detector
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _hideDropdown,
          ),
        ),
        CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: _openAbove ? Alignment.topLeft : Alignment.bottomLeft,
          followerAnchor: _openAbove ? Alignment.bottomLeft : Alignment.topLeft,
          offset: Offset(_horizontalShift, _openAbove ? -4 : 4),
          child: Material(
            elevation: 8,
            shadowColor: Colors.black.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(10),
            color: colors.surface,
            child: Container(
              width: width,
              constraints: BoxConstraints(maxHeight: _dropdownMaxHeight),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: accentColor.withValues(alpha: 0.4),
                  width: 1.2,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Typeahead search bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      style: TextStyle(fontSize: 13, color: colors.onSurface),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: widget.searchHint,
                        hintStyle: TextStyle(
                          fontSize: 12.5,
                          color: colors.onSurfaceVariant,
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 16),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        filled: true,
                        fillColor: colors.surfaceContainerHighest,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: colors.outline.withValues(alpha: 0.8),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: colors.outline.withValues(alpha: 0.8),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: accentColor,
                            width: 1.5,
                          ),
                        ),
                      ),
                      onChanged: (text) => setState(() => _searchQuery = text),
                    ),
                  ),

                  // Divider
                  const Divider(height: 1, thickness: 0.8),

                  // Options list
                  Flexible(
                    child: filtered.isEmpty && !canAddNew
                        ? Padding(
                            padding: const EdgeInsets.all(18),
                            child: Text(
                              _searchQuery.trim().isEmpty
                                  ? (fieldLabel.isEmpty
                                        ? 'No options available'
                                        : 'No $fieldLabel options available')
                                  : 'No options match “$_searchQuery”',
                              style: TextStyle(
                                color: colors.onSurfaceVariant,
                                fontSize: 12.5,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            itemCount: filtered.length + (canAddNew ? 1 : 0),
                            separatorBuilder: (_, _) => const Divider(
                              height: 1,
                              indent: 12,
                              endIndent: 12,
                            ),
                            itemBuilder: (context, index) {
                              if (canAddNew && index == filtered.length) {
                                return ListTile(
                                  dense: true,
                                  visualDensity: VisualDensity.compact,
                                  leading: _isAddingNew
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Icon(
                                          Icons.add_circle_outline,
                                          size: 18,
                                          color: accentColor,
                                        ),
                                  title: Text(
                                    'Add “$_searchQuery”',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: accentColor,
                                      fontSize: 13,
                                    ),
                                  ),
                                  onTap: _isAddingNew
                                      ? null
                                      : () => _handleAddNew(_searchQuery),
                                );
                              }

                              final item = filtered[index];
                              final isSelected = widget.isMultiSelect
                                  ? widget.selectedValues.contains(item.value)
                                  : widget.selectedValue == item.value;

                              return InkWell(
                                key: ValueKey(item.value),
                                onTap: () {
                                  if (widget.isMultiSelect) {
                                    final next = Set<T>.from(
                                      widget.selectedValues,
                                    );
                                    if (isSelected) {
                                      next.remove(item.value);
                                    } else {
                                      next.add(item.value);
                                    }
                                    widget.onMultiChanged?.call(next);
                                    setState(() {});
                                  } else {
                                    widget.onChanged?.call(item.value);
                                    _hideDropdown();
                                  }
                                },
                                child: Container(
                                  color: isSelected
                                      ? accentColor.withValues(alpha: 0.08)
                                      : Colors.transparent,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      if (widget.isMultiSelect) ...[
                                        SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: Checkbox(
                                            value: isSelected,
                                            activeColor: accentColor,
                                            materialTapTargetSize:
                                                MaterialTapTargetSize
                                                    .shrinkWrap,
                                            onChanged: (_) {
                                              final next = Set<T>.from(
                                                widget.selectedValues,
                                              );
                                              if (isSelected) {
                                                next.remove(item.value);
                                              } else {
                                                next.add(item.value);
                                              }
                                              widget.onMultiChanged?.call(next);
                                              setState(() {});
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      if (item.colorSwatch != null) ...[
                                        _SwatchCircle(
                                          color: item.colorSwatch!,
                                          secondary: item.secondarySwatch,
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              item.label,
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: isSelected
                                                    ? FontWeight.bold
                                                    : FontWeight.w500,
                                                color: isSelected
                                                    ? accentColor
                                                    : colors.onSurface,
                                              ),
                                            ),
                                            if (item.subtitle != null) ...[
                                              const SizedBox(height: 1),
                                              Text(
                                                item.subtitle!,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color:
                                                      colors.onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      if (item.badge != null) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: accentColor.withValues(
                                              alpha: 0.12,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            item.badge!,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.bold,
                                              color: accentColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (!widget.isMultiSelect &&
                                          isSelected) ...[
                                        const SizedBox(width: 6),
                                        Icon(
                                          Icons.check,
                                          size: 16,
                                          color: accentColor,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),

                  // Multi-select footer
                  if (widget.isMultiSelect) ...[
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${widget.selectedValues.length} selected',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                            ),
                            onPressed: _hideDropdown,
                            child: const Text(
                              'Done',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSingleDisplay(ComboBoxItem<T>? item) {
    final colors = Theme.of(context).colorScheme;
    final accentColor = _accentFor(context);
    if (item == null) {
      return Text(
        widget.hint,
        style: AppTypography.body.copyWith(
          color: colors.onSurfaceVariant,
          fontSize: 13,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                item.label,
                style: AppTypography.body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.onSurface,
                  fontSize: 13.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (item.badge != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  item.badge!,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ],
        ),
        if (item.subtitle != null) ...[
          const SizedBox(height: 1),
          Text(
            item.subtitle!,
            style: AppTypography.caption.copyWith(
              fontSize: 11,
              color: colors.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }

  Widget _buildMultiDisplay() {
    final colors = Theme.of(context).colorScheme;
    final accentColor = _accentFor(context);
    if (widget.selectedValues.isEmpty) {
      return Text(
        widget.hint,
        style: AppTypography.body.copyWith(
          color: colors.onSurfaceVariant,
          fontSize: 13,
        ),
      );
    }

    final selectedItems = widget.items
        .where((item) => widget.selectedValues.contains(item.value))
        .toList();

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final item in selectedItems.take(5))
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: accentColor.withValues(alpha: 0.35)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (item.colorSwatch != null) ...[
                  _SwatchCircle(
                    color: item.colorSwatch!,
                    secondary: item.secondarySwatch,
                    radius: 4,
                  ),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: () {
                    final next = Set<T>.from(widget.selectedValues)
                      ..remove(item.value);
                    widget.onMultiChanged?.call(next);
                  },
                  child: Icon(
                    Icons.close,
                    size: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        if (selectedItems.length > 5)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '+${selectedItems.length - 5} more',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

class _SwatchCircle extends StatelessWidget {
  const _SwatchCircle({required this.color, this.secondary, this.radius = 6});

  final Color color;
  final Color? secondary;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outlineVariant;
    if (secondary != null) {
      return Container(
        width: radius * 2,
        height: radius * 2,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: [color, secondary!],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: outline, width: 0.5),
        ),
      );
    }
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: outline, width: 0.5),
      ),
    );
  }
}
