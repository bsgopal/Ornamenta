import 'dart:async';

import 'package:common_widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/masters.dart';
import '../../../core/store/commerce_store.dart';
import '../widgets/erp_data_table.dart';
import '../widgets/excel_import_export_toolbar.dart';

/// Jewellery Master Data Hub organized in strict operational dependency order:
/// 1. Purity -> 2. Floor -> 3. HSN & GST Tax -> 4. Metal -> 5. Item ->
/// 6. Design -> 7. Brands -> 8. Stones -> 9. Shades -> 10. Sizes.
/// Every tab renders as an ERP Data Table with Excel Template/Import/Export.
class OwnerMastersScreen extends StatefulWidget {
  const OwnerMastersScreen({super.key});

  @override
  State<OwnerMastersScreen> createState() => _OwnerMastersScreenState();
}

class _OwnerMastersScreenState extends State<OwnerMastersScreen>
    with SingleTickerProviderStateMixin {
  static const _metalIconOptions = <({String value, String label})>[
    (value: '', label: 'No icon'),
    (value: '🪙', label: 'Coin'),
    (value: '🥇', label: 'Gold Medal'),
    (value: '🥈', label: 'Silver Medal'),
    (value: '🥉', label: 'Bronze'),
    (value: '💎', label: 'Gem'),
    (value: '💍', label: 'Ring'),
    (value: '✨', label: 'Sparkle'),
    (value: '📿', label: 'Beads'),
    (value: '👑', label: 'Crown'),
    (value: '🔶', label: 'Crystal'),
    (value: '🔷', label: 'Facet'),
    (value: '🪨', label: 'Ore'),
    (value: '⚙️', label: 'Metalwork'),
    (value: '⚜️', label: 'Fleur'),
    (value: '🌟', label: 'Star'),
    (value: '💫', label: 'Twinkle'),
    (value: '🪷', label: 'Lotus'),
    (value: '🧿', label: 'Charm'),
    (value: '🔮', label: 'Orb'),
    (value: '🪄', label: 'Brilliance'),
    (value: '⌚', label: 'Watch'),
    (value: '🏷️', label: 'Hallmark'),
    (value: '🏺', label: 'Antique'),
  ];

  static const _shadePalette = <({String label, String hex})>[
    (label: 'Gold', hex: '#D4AF37'),
    (label: 'Champagne', hex: '#E8C77B'),
    (label: 'Rose gold', hex: '#B76E79'),
    (label: 'Copper', hex: '#C87D55'),
    (label: 'Antique bronze', hex: '#8B5E3C'),
    (label: 'Silver', hex: '#C0C0C0'),
    (label: 'Platinum', hex: '#E5E4E2'),
    (label: 'White gold', hex: '#ECEAE4'),
    (label: 'Rhodium', hex: '#D6D9DE'),
    (label: 'Gunmetal', hex: '#525760'),
    (label: 'Pearl', hex: '#F6F1E7'),
    (label: 'Onyx', hex: '#222222'),
    (label: 'Ruby', hex: '#B51F38'),
    (label: 'Emerald', hex: '#177D55'),
    (label: 'Sapphire', hex: '#2457A7'),
    (label: 'Amethyst', hex: '#7A4E9D'),
  ];

  static const _sizeGenders = <String>['Unisex', 'Women', 'Men', 'Kids'];

  String _colorToHex(Color color) =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

  Widget _buildColorPickerSection(
    BuildContext context, {
    required String label,
    required TextEditingController hexCtrl,
    required void Function(VoidCallback) setDlg,
    required String keyPrefix,
  }) {
    final normalizedHex = hexCtrl.text.trim().toUpperCase();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            TextButton.icon(
              key: ValueKey('${keyPrefix}custom-picker'),
              onPressed: () async {
                final initial = _colorFromHex(hexCtrl.text);
                final picked = await showAppColorPicker(
                  context,
                  initialColor: initial == Colors.transparent
                      ? AppPalette.gold
                      : initial,
                  title: label,
                );
                if (picked != null) {
                  setDlg(() => hexCtrl.text = _colorToHex(picked));
                }
              },
              icon: const Icon(Icons.palette_outlined, size: 17),
              label: const Text('Color Wheel'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final swatch in _shadePalette)
              Tooltip(
                message: swatch.label,
                child: InkWell(
                  key: ValueKey('$keyPrefix${swatch.label}'),
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => setDlg(() => hexCtrl.text = swatch.hex),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: _colorFromHex(swatch.hex),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: normalizedHex == swatch.hex
                            ? AppPalette.textPrimary
                            : AppPalette.border,
                        width: normalizedHex == swatch.hex ? 2.5 : 1,
                      ),
                    ),
                    child: normalizedHex == swatch.hex
                        ? Icon(
                            Icons.check,
                            size: 16,
                            color:
                                _colorFromHex(swatch.hex).computeLuminance() >
                                    0.45
                                ? Colors.black
                                : Colors.white,
                          )
                        : null,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: hexCtrl,
          onChanged: (_) => setDlg(() {}),
          decoration: InputDecoration(
            labelText: 'Color Hex Code',
            hintText: 'Optional e.g. #D4AF37',
            border: const OutlineInputBorder(),
            isDense: true,
            prefixIcon: Padding(
              padding: const EdgeInsets.all(10),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _colorFromHex(hexCtrl.text),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppPalette.border),
                ),
                child: const SizedBox(width: 16, height: 16),
              ),
            ),
            suffixIcon: hexCtrl.text.trim().isNotEmpty
                ? IconButton(
                    tooltip: 'Clear color',
                    icon: const Icon(Icons.clear, size: 16),
                    onPressed: () => setDlg(() => hexCtrl.clear()),
                  )
                : null,
          ),
        ),
      ],
    );
  }

  late final TabController _tabs;
  String _search = '';
  String? _stripeMessage;
  bool _stripeIsError = false;
  Timer? _stripeTimer;

  Color _colorFromHex(String value) {
    var hex = value.trim().replaceFirst('#', '');
    if (hex.isEmpty) return Colors.transparent;
    if (hex.length == 6) hex = 'FF$hex';
    return Color(int.tryParse(hex, radix: 16) ?? 0x00000000);
  }

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 10, vsync: this);
    _tabs.addListener(() {
      if (mounted) setState(() => _search = '');
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CommerceStore>().fetchLiveMasters(force: true);
    });
  }

  @override
  void dispose() {
    _stripeTimer?.cancel();
    _tabs.dispose();
    super.dispose();
  }

  bool _matches(String text) =>
      _search.trim().isEmpty ||
      text.toLowerCase().contains(_search.trim().toLowerCase());

  static String _normMasterText(String value) =>
      value.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  static String _normMasterCode(String value) =>
      value.trim().replaceAll(RegExp(r'\s+'), '').toUpperCase();

  void _showMessageStripe(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    _stripeTimer?.cancel();
    if (mounted) {
      setState(() {
        _stripeMessage = message;
        _stripeIsError = isError;
      });
      _stripeTimer = Timer(const Duration(seconds: 5), () {
        if (mounted) setState(() => _stripeMessage = null);
      });
    }
    final bg = isError ? const Color(0xFFFDF0EE) : const Color(0xFFECF7F0);
    final border = isError ? const Color(0xFFC62828) : const Color(0xFF1E8E3E);
    final fg = isError ? const Color(0xFF8B1D1D) : const Color(0xFF135D29);
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: bg,
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: border, width: 1.2),
          ),
          content: Row(
            children: [
              Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                size: 18,
                color: border,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  Widget _dialogMessageStripe(String? message) {
    if (message == null || message.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFFDF0EE),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFC62828), width: 1.1),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: Color(0xFFC62828),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Color(0xFF8B1D1D),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<bool> _finishMasterSave(
    BuildContext rootContext,
    BuildContext dialogContext,
    CommerceStore store, {
    required String savedLabel,
    required void Function(String err) onDialogError,
  }) async {
    final err = store.lastMasterSyncError;
    if (err != null && err.isNotEmpty) {
      onDialogError(err);
      if (rootContext.mounted) {
        _showMessageStripe(rootContext, err, isError: true);
      }
      return false;
    }
    if (dialogContext.mounted) Navigator.pop(dialogContext);
    if (rootContext.mounted) {
      _showMessageStripe(rootContext, '"$savedLabel" saved cleanly.');
    }
    return true;
  }

  /// Read-only summary under the Item picker in the Size dialog, so the sizes
  /// related to the chosen Item appear the moment the Item is selected.
  Widget _relatedSizesNote(CommerceStore store, String itemName) {
    final related = store.sizes
        .where(
          (s) =>
              s.isActive &&
              _normMasterText(s.category) == _normMasterText(itemName),
        )
        .map((s) => s.sizeLabel)
        .toList();
    return Container(
      key: const ValueKey('size-related-sizes'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF9F6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Item: $itemName',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            related.isEmpty
                ? 'No sizes yet for $itemName — this will be the first one.'
                : 'Existing sizes (${related.length}): ${related.join(', ')}',
            style: const TextStyle(fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  /// Read-only summary under the HSN picker in the Metal dialog, so the
  /// Purity/HSN defaults resolved by that selection are visible immediately.
  Widget _metalDefaultsNote(
    CommerceStore store,
    String? purityKarat,
    String? hsnCode,
  ) {
    final hsnCodeValue = (hsnCode ?? '').trim();
    final hsn = store.hsnCodes
        .where((h) => h.code == hsnCodeValue)
        .firstOrNull;
    final gst = hsn?.gstPercent;
    final gstLabel = gst == null
        ? null
        : (gst == gst.roundToDouble() ? '${gst.toInt()}%' : '$gst%');
    final parts = <String>[
      if ((purityKarat ?? '').trim().isNotEmpty)
        'Purity ${purityKarat!.trim()}',
      if (hsnCodeValue.isNotEmpty)
        'HSN $hsnCodeValue${gstLabel == null ? '' : ' · $gstLabel GST'}',
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('metal-defaults'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF9F6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'This metal will default to: ${parts.join('   |   ')}',
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    String label,
    Future<void> Function() onDelete,
  ) async {
    final store = context.read<CommerceStore>();
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete $label?'),
        content: const Text(
          'Are you sure you want to delete this entry? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes == true) {
      await onDelete();
      if (!context.mounted) return;
      final err = store.lastMasterSyncError;
      if (err != null && err.isNotEmpty) {
        _showMessageStripe(context, err, isError: true);
      } else {
        _showMessageStripe(context, '"$label" deleted.');
      }
    }
  }

  void _openAddDialogForCurrentTab(BuildContext context, CommerceStore store) {
    switch (_tabs.index) {
      case 0:
        _openPurityDialog(context, store);
      case 1:
        _openFloorDialog(context, store);
      case 2:
        _openHsnDialog(context, store);
      case 3:
        _openMetalDialog(context, store);
      case 4:
        _openItemDialog(context, store);
      case 5:
        _openDesignDialog(context, store);
      case 6:
        _openBrandDialog(context, store);
      case 7:
        _openStoneDialog(context, store);
      case 8:
        _openShadeDialog(context, store);
      case 9:
        _openSizeDialog(context, store);
    }
  }

  // ─── 1. Purity Dialog ─────────────────────────────────────────────────────
  void _openPurityDialog(
    BuildContext context,
    CommerceStore store, {
    PurityMasterEntry? existing,
  }) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final scCtrl = TextEditingController(text: existing?.karat ?? '');
    final fineCtrl = TextEditingController(
      text: existing != null && existing.fineness > 0
          ? existing.fineness.toString()
          : '',
    );
    final hallmarkCtrl = TextEditingController(
      text: existing?.hallmarkStandard ?? '',
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String? dialogError;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(existing == null ? 'Add Purity' : 'Edit Purity'),
          content: AppDialog.constrainContent(
            ctx,
            maxWidth: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _dialogMessageStripe(dialogError),
                  TextField(
                    controller: nameCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Purity Name (e.g. 22K BIS Hallmark Gold) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: scCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Short Code (e.g. 22K)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: fineCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText:
                          'Fineness / Melt % per 1000 (e.g. 916 for 22K)',
                      helperText:
                          'Used for pure bullion weight & wastage conversion.',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: hallmarkCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Hallmark Standard (e.g. BIS 916)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final purityName = nameCtrl.text.trim();
                if (purityName.isEmpty) {
                  const msg = 'Please enter a purity name.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final normName = _normMasterText(purityName);
                final fineText = fineCtrl.text.trim();
                final parsedFine = fineText.isEmpty ? 0 : int.tryParse(fineText);
                if (fineText.isNotEmpty &&
                    (parsedFine == null ||
                        parsedFine <= 0 ||
                        parsedFine > 1000)) {
                  const msg =
                      'Please enter a numeric fineness between 1 and 1000 (e.g. 916, 999).';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final fine = parsedFine ?? 0;
                final metalScope = _normMasterText(existing?.metalId ?? '');
                final dup = store.purities.any((p) {
                  if (p.id == existing?.id) return false;
                  final sameScope = metalScope.isEmpty ||
                      _normMasterText(p.metalId).isEmpty ||
                      _normMasterText(p.metalId) == metalScope;
                  return sameScope &&
                      _normMasterText(p.name) == normName &&
                      p.fineness == fine;
                });
                if (dup) {
                  final msg = fine > 0
                      ? 'Purity "$purityName" ($fine) already exists.'
                      : 'Purity "$purityName" already exists.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                await store.savePurity(
                  PurityMasterEntry(
                    id:
                        existing?.id ??
                        'pur-${DateTime.now().millisecondsSinceEpoch}',
                    metalId: existing?.metalId ?? '',
                    name: purityName,
                    karat: scCtrl.text.trim(),
                    fineness: fine,
                    hallmarkStandard: hallmarkCtrl.text.trim(),
                    description: descCtrl.text.trim(),
                  ),
                );
                await _finishMasterSave(
                  context,
                  ctx,
                  store,
                  savedLabel: purityName,
                  onDialogError: (err) => setDlg(() => dialogError = err),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 2. Floor Dialog ──────────────────────────────────────────────────────
  void _openFloorDialog(
    BuildContext context,
    CommerceStore store, {
    LocationMasterEntry? existing,
  }) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final areaCtrl = TextEditingController(text: existing?.areaType ?? '');
    final capCtrl = TextEditingController(
      text: existing != null && existing.capacityKg > 0
          ? existing.capacityKg.toString()
          : '',
    );
    String? dialogError;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(existing == null ? 'Add Floor' : 'Edit Floor'),
          content: AppDialog.constrainContent(
            ctx,
            maxWidth: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _dialogMessageStripe(dialogError),
                  TextField(
                    controller: nameCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Floor Name (e.g. Ground Floor, Stock Room) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: codeCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Short Code (e.g. FL1)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: areaCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Area Type (e.g. Showroom Floor, Vault)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: capCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Capacity (Kg)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) {
                  const msg = 'Please enter a floor name.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final capText = capCtrl.text.trim();
                final cap = capText.isEmpty ? 0.0 : double.tryParse(capText);
                if (capText.isNotEmpty && (cap == null || cap < 0)) {
                  const msg = 'Please enter a valid capacity in kg.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final sc = codeCtrl.text.trim().toUpperCase();
                final dup = store.locations.any(
                  (l) =>
                      l.id != existing?.id &&
                      (_normMasterText(l.name) == _normMasterText(name) ||
                          (sc.isNotEmpty &&
                              _normMasterCode(l.code) == _normMasterCode(sc))),
                );
                if (dup) {
                  final msg = sc.isNotEmpty
                      ? 'Floor "$name" or code "$sc" already exists.'
                      : 'Floor "$name" already exists.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                await store.saveLocation(
                  LocationMasterEntry(
                    id:
                        existing?.id ??
                        'loc-${DateTime.now().millisecondsSinceEpoch}',
                    code: sc,
                    name: name,
                    areaType: areaCtrl.text.trim(),
                    capacityKg: cap ?? 0.0,
                  ),
                );
                await _finishMasterSave(
                  context,
                  ctx,
                  store,
                  savedLabel: name,
                  onDialogError: (err) => setDlg(() => dialogError = err),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 3. HSN & GST Tax Dialog ──────────────────────────────────────────────
  void _openHsnDialog(
    BuildContext context,
    CommerceStore store, {
    HsnMasterEntry? existing,
  }) {
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final nameCtrl = TextEditingController(text: existing?.categoryName ?? '');
    final gstCtrl = TextEditingController(
      text: existing != null && existing.gstPercent > 0
          ? existing.gstPercent.toString()
          : (existing != null ? '0' : ''),
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String? dialogError;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(existing == null ? 'Add HSN & GST Tax Code' : 'Edit HSN'),
          content: AppDialog.constrainContent(
            ctx,
            maxWidth: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _dialogMessageStripe(dialogError),
                  TextField(
                    controller: codeCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'HSN Code (e.g. 7113) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Name / Heading (e.g. Gold Jewellery)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: gstCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'GST % (Auto-splits CGST & SGST) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final hsnCode = codeCtrl.text.trim();
                if (hsnCode.isEmpty) {
                  const msg = 'Please enter an HSN code.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final gstText = gstCtrl.text.trim();
                final parsedGst = gstText.isEmpty ? 0.0 : double.tryParse(gstText);
                if (gstText.isNotEmpty && (parsedGst == null || parsedGst < 0)) {
                  const msg = 'Please enter a valid GST %.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final dup = store.hsnCodes.any(
                  (h) =>
                      h.id != existing?.id &&
                      _normMasterCode(h.code) == _normMasterCode(hsnCode),
                );
                if (dup) {
                  final msg = 'HSN Code "$hsnCode" already exists.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final gst = parsedGst ?? 0.0;
                await store.saveHsn(
                  HsnMasterEntry(
                    id:
                        existing?.id ??
                        'hsn-${DateTime.now().millisecondsSinceEpoch}',
                    code: hsnCode,
                    categoryName: nameCtrl.text.trim(),
                    description: descCtrl.text.trim(),
                    gstPercent: gst,
                    cgstPercent: gst / 2,
                    sgstPercent: gst / 2,
                    igstPercent: gst,
                  ),
                );
                await _finishMasterSave(
                  context,
                  ctx,
                  store,
                  savedLabel: 'HSN $hsnCode',
                  onDialogError: (err) => setDlg(() => dialogError = err),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 4. Metal Dialog (No Symbol Au/Ag & No Fixed Rate) ────────────────────
  void _openMetalDialog(
    BuildContext context,
    CommerceStore store, {
    MetalMasterEntry? existing,
  }) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final scCtrl = TextEditingController(text: existing?.shortCode ?? '');
    String selectedIcon = existing?.iconEmoji ?? '';
    final customIconCtrl = TextEditingController(text: selectedIcon);
    final hexCtrl = TextEditingController(
      text: existing?.colorHex ?? '',
    );
    String? purityId = existing?.purityId.isNotEmpty == true
        ? existing!.purityId
        : null;
    String? purityKarat = existing?.purityKarat;
    String? hsnCode = existing?.hsnCode.isNotEmpty == true
        ? existing!.hsnCode
        : null;
    String? dialogError;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(existing == null ? 'Add Metal Master' : 'Edit Metal'),
          content: AppDialog.constrainContent(
            ctx,
            maxWidth: 500,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _dialogMessageStripe(dialogError),
                  TextField(
                    controller: nameCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Metal Name (e.g. Gold, Silver) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: scCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Short Code (Used for SKU e.g. GLD) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildColorPickerSection(
                    ctx,
                    label: 'Metal Colour (Optional)',
                    hexCtrl: hexCtrl,
                    setDlg: setDlg,
                    keyPrefix: 'metal-color-',
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Metal Icon (Optional)',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      if (selectedIcon.isNotEmpty)
                        TextButton(
                          onPressed: () => setDlg(() {
                            selectedIcon = '';
                            customIconCtrl.clear();
                          }),
                          child: const Text('Clear icon'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final option in [
                        if (selectedIcon.isNotEmpty &&
                            !_metalIconOptions.any(
                              (item) => item.value == selectedIcon,
                            ))
                          (value: selectedIcon, label: 'Current icon'),
                        ..._metalIconOptions,
                      ])
                        Tooltip(
                          message: option.label,
                          child: InkWell(
                            key: ValueKey('metal-icon-${option.label}'),
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => setDlg(() {
                              if (option.value.isNotEmpty &&
                                  selectedIcon == option.value) {
                                selectedIcon = '';
                                customIconCtrl.clear();
                              } else {
                                selectedIcon = option.value;
                                customIconCtrl.text = option.value;
                              }
                            }),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: selectedIcon == option.value
                                    ? const Color(0xFFFFF3D8)
                                    : Colors.transparent,
                                border: Border.all(
                                  color: selectedIcon == option.value
                                      ? AppPalette.goldDark
                                      : AppPalette.border,
                                  width: selectedIcon == option.value ? 1.8 : 1,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              alignment: Alignment.center,
                              child: option.value.isEmpty
                                  ? const Icon(Icons.block_outlined, size: 18)
                                  : Text(
                                      option.value,
                                      style: const TextStyle(fontSize: 20),
                                    ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: customIconCtrl,
                    onChanged: (v) => setDlg(() => selectedIcon = v.trim()),
                    decoration: const InputDecoration(
                      labelText: 'Or type custom emoji / symbol (Optional)',
                      hintText: 'Leave blank for no icon',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SearchableComboBox<String>(
                    label: 'Default Purity *',
                    selectedValue: purityId,
                    items: store.purities
                        .map(
                          (p) => ComboBoxItem(
                            value: p.id,
                            label: p.karat.isEmpty
                                ? p.name
                                : '${p.name} (${p.karat})',
                            badge: p.fineness > 0 ? '${p.fineness}' : null,
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      final match = store.purities
                          .where((p) => p.id == v)
                          .firstOrNull;
                      setDlg(() {
                        purityId = v;
                        purityKarat = match?.karat;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  SearchableComboBox<String>(
                    label: 'Default HSN Code *',
                    selectedValue: hsnCode,
                    items: store.hsnCodes
                        .map(
                          (h) => ComboBoxItem(
                            value: h.code,
                            label: '${h.code} — ${h.categoryName}',
                            badge: '${h.gstPercent}% GST',
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setDlg(() => hsnCode = v),
                  ),
                  const SizedBox(height: 12),
                  _metalDefaultsNote(store, purityKarat, hsnCode),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final metalName = nameCtrl.text.trim();
                final metalSc = scCtrl.text.trim().toUpperCase();
                if (metalName.isEmpty || metalSc.isEmpty) {
                  const msg = 'Please enter Metal Name and Short Code.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final dup = store.metals.any(
                  (m) =>
                      m.id != existing?.id &&
                      (_normMasterText(m.name) == _normMasterText(metalName) ||
                          _normMasterCode(m.shortCode) ==
                              _normMasterCode(metalSc)),
                );
                if (dup) {
                  final msg = 'Metal "$metalName" or code "$metalSc" already exists.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final hexValue = hexCtrl.text.trim();
                await store.saveMetal(
                  MetalMasterEntry(
                    id:
                        existing?.id ??
                        'met-${DateTime.now().millisecondsSinceEpoch}',
                    name: metalName,
                    shortCode: metalSc,
                    iconEmoji: selectedIcon,
                    colorHex: hexValue,
                    purityId: purityId ?? '',
                    purityKarat: purityKarat ?? '',
                    hsnCode: hsnCode ?? '',
                  ),
                );
                await _finishMasterSave(
                  context,
                  ctx,
                  store,
                  savedLabel: metalName,
                  onDialogError: (err) => setDlg(() => dialogError = err),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 5. Item Dialog (Select Metal -> Auto Purity + HSN) ───────────────────
  void _openItemDialog(
    BuildContext context,
    CommerceStore store, {
    ItemMasterEntry? existing,
  }) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final scCtrl = TextEditingController(text: existing?.shortCode ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String? metalId = existing?.metalId.isNotEmpty == true
        ? existing!.metalId
        : null;
    String metalName = existing?.metalName ?? '';
    String purity = existing?.purityKarat ?? '';
    String hsn = existing?.hsnCode ?? '';
    String? dialogError;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(existing == null ? 'Add Item Master' : 'Edit Item'),
          content: AppDialog.constrainContent(
            ctx,
            maxWidth: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _dialogMessageStripe(dialogError),
                  TextField(
                    controller: nameCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Item Name (e.g. Ring, Necklace) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: scCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Short Code (For SKU e.g. RNG) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SearchableComboBox<String>(
                    label: 'Metal *',
                    selectedValue: metalId,
                    items: store.metals
                        .map(
                          (m) => ComboBoxItem(
                            value: m.id,
                            label: '${m.name} (${m.shortCode})',
                            badge: m.purityKarat,
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      final m = store.metals
                          .where((e) => e.id == v)
                          .firstOrNull;
                      setDlg(() {
                        metalId = v;
                        metalName = m?.name ?? '';
                        purity = m?.purityKarat ?? '';
                        hsn = m?.hsnCode ?? '';
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  if (metalName.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFAF9F6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Auto-inherited from Metal: Purity ${purity.isEmpty ? "—" : purity}  |  HSN ${hsn.isEmpty ? "—" : hsn}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final itemNameVal = nameCtrl.text.trim();
                final itemSc = scCtrl.text.trim().toUpperCase();
                if (itemNameVal.isEmpty || itemSc.isEmpty) {
                  const msg = 'Please enter Item Name and Short Code.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final dup = store.itemsMaster.any(
                  (i) =>
                      i.id != existing?.id &&
                      (_normMasterText(i.name) == _normMasterText(itemNameVal) ||
                          _normMasterCode(i.shortCode) ==
                              _normMasterCode(itemSc)),
                );
                if (dup) {
                  final msg = 'Item "$itemNameVal" or code "$itemSc" already exists.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                await store.saveItemMaster(
                  ItemMasterEntry(
                    id:
                        existing?.id ??
                        'ite-${DateTime.now().millisecondsSinceEpoch}',
                    name: itemNameVal,
                    shortCode: itemSc,
                    metalId: metalId ?? '',
                    metalName: metalName,
                    purityKarat: purity,
                    hsnCode: hsn,
                    description: descCtrl.text.trim(),
                  ),
                );
                await _finishMasterSave(
                  context,
                  ctx,
                  store,
                  savedLabel: itemNameVal,
                  onDialogError: (err) => setDlg(() => dialogError = err),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 6. Design / Category Dialog (Select Item -> Auto Metal/Purity/HSN) ───
  void _openDesignDialog(
    BuildContext context,
    CommerceStore store, {
    CategoryMasterEntry? existing,
  }) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final scCtrl = TextEditingController(text: existing?.shortCode ?? '');
    String? itemId = existing?.itemId.isNotEmpty == true
        ? existing!.itemId
        : null;
    String itemName = existing?.itemName ?? '';
    String metalName = existing?.metalName ?? '';
    String purity = existing?.purityKarat ?? '';
    String hsn = existing?.hsnCode ?? '';
    String? dialogError;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(existing == null ? 'Add Design Master' : 'Edit Design'),
          content: AppDialog.constrainContent(
            ctx,
            maxWidth: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _dialogMessageStripe(dialogError),
                  TextField(
                    controller: nameCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText:
                          'Design Name (e.g. Temple Nakshi, Solitaire) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: scCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Short Code (For SKU e.g. NAK) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SearchableComboBox<String>(
                    label: 'Item *',
                    selectedValue: itemId,
                    items: store.itemsMaster
                        .map(
                          (it) => ComboBoxItem(
                            value: it.id,
                            label: '${it.name} (${it.shortCode})',
                            badge: it.metalName,
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      final it = store.itemsMaster
                          .where((e) => e.id == v)
                          .firstOrNull;
                      setDlg(() {
                        itemId = v;
                        itemName = it?.name ?? '';
                        metalName = it?.metalName ?? '';
                        purity = it?.purityKarat ?? '';
                        hsn = it?.hsnCode ?? '';
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  if (itemName.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFAF9F6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Auto-inherited: Metal $metalName  |  Purity $purity  |  HSN $hsn',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final designName = nameCtrl.text.trim();
                final designSc = scCtrl.text.trim().toUpperCase();
                if (designName.isEmpty || designSc.isEmpty) {
                  const msg = 'Please enter Design Name and Short Code.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final dup = store.categoriesMaster.any(
                  (c) =>
                      c.id != existing?.id &&
                      (_normMasterText(c.name) == _normMasterText(designName) ||
                          _normMasterCode(c.shortCode) ==
                              _normMasterCode(designSc)),
                );
                if (dup) {
                  final msg =
                      'Design "$designName" or code "$designSc" already exists.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                await store.saveCategoryMaster(
                  CategoryMasterEntry(
                    id: existing?.id ?? '',
                    name: designName,
                    shortCode: designSc,
                    iconEmoji: existing?.iconEmoji ?? '',
                    displayOrder:
                        existing?.displayOrder ??
                        (store.categoriesMaster.length + 1),
                    itemId: itemId ?? '',
                    itemName: itemName,
                    metalName: metalName,
                    purityKarat: purity,
                    hsnCode: hsn,
                  ),
                );
                await _finishMasterSave(
                  context,
                  ctx,
                  store,
                  savedLabel: designName,
                  onDialogError: (err) => setDlg(() => dialogError = err),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 7. Brand Dialog (Name + Short Code) ──────────────────────────────────
  void _openBrandDialog(
    BuildContext context,
    CommerceStore store, {
    BrandMasterEntry? existing,
  }) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final scCtrl = TextEditingController(text: existing?.shortCode ?? '');
    String? dialogError;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(existing == null ? 'Add Brand Master' : 'Edit Brand'),
          content: AppDialog.constrainContent(
            ctx,
            maxWidth: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _dialogMessageStripe(dialogError),
                  TextField(
                    controller: nameCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Brand Name *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: scCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Short Code (For SKU e.g. AUR) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final brandName = nameCtrl.text.trim();
                final brandSc = scCtrl.text.trim().toUpperCase();
                if (brandName.isEmpty || brandSc.isEmpty) {
                  const msg = 'Please enter Brand Name and Short Code.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final dup = store.brands.any(
                  (b) =>
                      b.id != existing?.id &&
                      (_normMasterText(b.name) == _normMasterText(brandName) ||
                          _normMasterCode(b.shortCode) ==
                              _normMasterCode(brandSc)),
                );
                if (dup) {
                  final msg =
                      'Brand "$brandName" or code "$brandSc" already exists.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                await store.saveBrand(
                  BrandMasterEntry(
                    id: existing?.id ?? '',
                    name: brandName,
                    shortCode: brandSc,
                  ),
                );
                await _finishMasterSave(
                  context,
                  ctx,
                  store,
                  savedLabel: brandName,
                  onDialogError: (err) => setDlg(() => dialogError = err),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 8. Stone Dialog ──────────────────────────────────────────────────────
  void _openStoneDialog(
    BuildContext context,
    CommerceStore store, {
    StoneMasterEntry? existing,
  }) {
    final typeCtrl = TextEditingController(text: existing?.stoneType ?? '');
    final clarityCtrl = TextEditingController(text: existing?.clarity ?? '');
    final colorCtrl = TextEditingController(text: existing?.colorGrade ?? '');
    final cutCtrl = TextEditingController(text: existing?.cutGrade ?? '');
    final certCtrl = TextEditingController(
      text: existing?.defaultCertAgency ?? '',
    );
    String? dialogError;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(existing == null ? 'Add Stone / Gem Master' : 'Edit Stone'),
          content: AppDialog.constrainContent(
            ctx,
            maxWidth: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _dialogMessageStripe(dialogError),
                  TextField(
                    controller: typeCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Stone Type (e.g. Natural Diamond, Kemp) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: clarityCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Clarity (e.g. VVS1)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: colorCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Color Grade (e.g. EF)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: cutCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Cut Grade (e.g. Ideal)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: certCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Cert Agency (e.g. IGI / GIA)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final stoneName = typeCtrl.text.trim();
                if (stoneName.isEmpty) {
                  const msg = 'Please enter Stone Type.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final dup = store.stones.any(
                  (s) =>
                      s.id != existing?.id &&
                      _normMasterText(s.stoneType) ==
                          _normMasterText(stoneName),
                );
                if (dup) {
                  final msg = 'Stone "$stoneName" already exists.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                await store.saveStone(
                  StoneMasterEntry(
                    id:
                        existing?.id ??
                        'stn-${DateTime.now().millisecondsSinceEpoch}',
                    stoneType: stoneName,
                    clarity: clarityCtrl.text.trim(),
                    colorGrade: colorCtrl.text.trim(),
                    cutGrade: cutCtrl.text.trim(),
                    defaultCertAgency: certCtrl.text.trim(),
                  ),
                );
                await _finishMasterSave(
                  context,
                  ctx,
                  store,
                  savedLabel: stoneName,
                  onDialogError: (err) => setDlg(() => dialogError = err),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 9. Shade Dialog ──────────────────────────────────────────────────────
  void _openShadeDialog(
    BuildContext context,
    CommerceStore store, {
    ShadeMasterEntry? existing,
  }) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final finishCtrl = TextEditingController(text: existing?.finishType ?? '');
    final hexCtrl = TextEditingController(
      text: existing?.colorHex ?? '',
    );
    String? dialogError;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(existing == null ? 'Add Shade & Finish' : 'Edit Shade'),
          content: AppDialog.constrainContent(
            ctx,
            maxWidth: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _dialogMessageStripe(dialogError),
                  TextField(
                    controller: nameCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Shade Name (e.g. Antique, Rose Gold) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: finishCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Surface Finish Type',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildColorPickerSection(
                    ctx,
                    label: 'Select a color',
                    hexCtrl: hexCtrl,
                    setDlg: setDlg,
                    keyPrefix: 'shade-color-',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final shadeName = nameCtrl.text.trim();
                if (shadeName.isEmpty) {
                  const msg = 'Please enter Shade Name.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final dup = store.shades.any(
                  (s) =>
                      s.id != existing?.id &&
                      _normMasterText(s.name) == _normMasterText(shadeName),
                );
                if (dup) {
                  final msg = 'Shade "$shadeName" already exists.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                await store.saveShade(
                  ShadeMasterEntry(
                    id:
                        existing?.id ??
                        'shd-${DateTime.now().millisecondsSinceEpoch}',
                    name: shadeName,
                    finishType: finishCtrl.text.trim(),
                    colorHex: hexCtrl.text.trim(),
                  ),
                );
                await _finishMasterSave(
                  context,
                  ctx,
                  store,
                  savedLabel: shadeName,
                  onDialogError: (err) => setDlg(() => dialogError = err),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 10. Size Dialog ──────────────────────────────────────────────────────
  void _openSizeDialog(
    BuildContext context,
    CommerceStore store, {
    SizeMasterEntry? existing,
  }) {
    final existingItem = store.itemsMaster
        .where((item) => item.isActive && item.name == existing?.category)
        .firstOrNull;
    String? selectedItemId = existingItem?.id;
    String selectedItemName = existingItem?.name ?? '';
    String selectedGender = existing?.gender ?? '';
    final labelCtrl = TextEditingController(text: existing?.sizeLabel ?? '');
    final mmCtrl = TextEditingController(text: existing?.standardMm ?? '');
    String? dialogError;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          title: Text(existing == null ? 'Add Size & Dimension' : 'Edit Size'),
          content: AppDialog.constrainContent(
            ctx,
            maxWidth: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _dialogMessageStripe(dialogError),
                  SearchableComboBox<String>(
                    key: const ValueKey('size-item-selector'),
                    label: 'Item *',
                    hint: store.itemsMaster.any((item) => item.isActive)
                        ? 'Select an item'
                        : 'Create an item first',
                    enabled: store.itemsMaster.any((item) => item.isActive),
                    selectedValue: selectedItemId,
                    items: store.itemsMaster
                        .where((item) => item.isActive)
                        .map(
                          (item) => ComboBoxItem(
                            value: item.id,
                            label: item.shortCode.isEmpty
                                ? item.name
                                : '${item.name} (${item.shortCode})',
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      final selected = store.itemsMaster
                          .where((item) => item.id == value && item.isActive)
                          .firstOrNull;
                      setDlg(() {
                        dialogError = null;
                        selectedItemId = value;
                        selectedItemName = selected?.name ?? '';
                      });
                    },
                  ),
                  if (selectedItemName.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _relatedSizesNote(store, selectedItemName),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'Gender *',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final g in _sizeGenders)
                        ChoiceChip(
                          key: ValueKey('size-gender-$g'),
                          label: Text(g),
                          selected: selectedGender == g,
                          onSelected: (_) => setDlg(() {
                            dialogError = null;
                            selectedGender = g;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: labelCtrl,
                    onChanged: (_) {
                      if (dialogError != null) setDlg(() => dialogError = null);
                    },
                    decoration: const InputDecoration(
                      labelText: 'Size Label (e.g. 14, 2.4, 18 inch) *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: mmCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Measurement (mm / inches)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final sizeLabel = labelCtrl.text.trim();
                if (selectedItemId == null ||
                    selectedItemName.isEmpty ||
                    sizeLabel.isEmpty) {
                  const msg = 'Please select an Item and enter Size Label.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                final dup = store.sizes.any(
                  (s) =>
                      s.id != existing?.id &&
                      _normMasterText(s.category) ==
                          _normMasterText(selectedItemName) &&
                      _normMasterText(s.gender) ==
                          _normMasterText(selectedGender) &&
                      _normMasterText(s.sizeLabel) ==
                          _normMasterText(sizeLabel),
                );
                if (dup) {
                  final genderSuffix = selectedGender.isEmpty ? '' : ' ($selectedGender)';
                  final msg =
                      'Size "$sizeLabel"$genderSuffix already exists for $selectedItemName.';
                  setDlg(() => dialogError = msg);
                  _showMessageStripe(context, msg, isError: true);
                  return;
                }
                await store.saveSize(
                  SizeMasterEntry(
                    id:
                        existing?.id ??
                        'siz-${DateTime.now().millisecondsSinceEpoch}',
                    category: selectedItemName,
                    sizeLabel: sizeLabel,
                    standardMm: mmCtrl.text.trim(),
                    gender: selectedGender,
                  ),
                );
                await _finishMasterSave(
                  context,
                  ctx,
                  store,
                  savedLabel: '$selectedItemName $sizeLabel',
                  onDialogError: (err) => setDlg(() => dialogError = err),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 540;
        return Scaffold(
          appBar: AppBarWidget(
            title: compact
                ? 'Master Data Hub'
                : 'Master Data Hub (Sequential ERP Dependency Flow)',
            centerTitle: false,
            actions: [
              Padding(
                padding: EdgeInsets.only(right: compact ? 8 : 16),
                child: FilledButton.icon(
                  style: compact
                      ? FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          visualDensity: VisualDensity.compact,
                        )
                      : null,
                  onPressed: () => _openAddDialogForCurrentTab(context, store),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(compact ? 'Add' : 'Add Master'),
                ),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(46),
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: AppPalette.surface,
                  border: Border(
                    top: BorderSide(color: AppPalette.divider),
                    bottom: BorderSide(color: AppPalette.divider),
                  ),
                ),
                child: TabBar(
                  controller: _tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  indicatorColor: AppPalette.tealPrimary,
                  indicatorWeight: 2.5,
                  labelColor: AppPalette.textPrimary,
                  unselectedLabelColor: AppPalette.textSecondary,
                  tabs: [
                    _masterCountTab('Purity', store.purities.length),
                    _masterCountTab('Floor', store.locations.length),
                    _masterCountTab('HSN & GST', store.hsnCodes.length),
                    _masterCountTab('Metal', store.metals.length),
                    _masterCountTab('Item', store.itemsMaster.length),
                    _masterCountTab('Design', store.categoriesMaster.length),
                    _masterCountTab('Brands', store.brands.length),
                    _masterCountTab('Stones', store.stones.length),
                    _masterCountTab('Shades', store.shades.length),
                    _masterCountTab('Sizes', store.sizes.length),
                  ],
                ),
              ),
            ),
          ),
          body: Padding(
            padding: EdgeInsets.all(compact ? 12 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: TextField(
                        onChanged: (v) => setState(() => _search = v),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search, size: 18),
                          hintText: 'Filter rows in current master table...',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    _buildToolbarForCurrentTab(store),
                  ],
                ),
                const SizedBox(height: 12),
                if (_stripeMessage != null) ...[
                  Container(
                    key: const ValueKey('masters-message-stripe'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: _stripeIsError
                          ? const Color(0xFFFDF0EE)
                          : const Color(0xFFECF7F0),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _stripeIsError
                            ? const Color(0xFFC62828)
                            : const Color(0xFF1E8E3E),
                        width: 1.1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _stripeIsError
                              ? Icons.error_outline_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 18,
                          color: _stripeIsError
                              ? const Color(0xFFC62828)
                              : const Color(0xFF1E8E3E),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _stripeMessage!,
                            style: TextStyle(
                              color: _stripeIsError
                                  ? const Color(0xFF8B1D1D)
                                  : const Color(0xFF135D29),
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Dismiss',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: () =>
                              setState(() => _stripeMessage = null),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else
                  const SizedBox(height: 4),
                Expanded(
                  child: TabBarView(
                    controller: _tabs,
                    children: [
                      _buildPurityTable(context, store),
                      _buildFloorTable(context, store),
                      _buildHsnTable(context, store),
                      _buildMetalTable(context, store),
                      _buildItemTable(context, store),
                      _buildDesignTable(context, store),
                      _buildBrandTable(context, store),
                      _buildStoneTable(context, store),
                      _buildShadeTable(context, store),
                      _buildSizeTable(context, store),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _masterCountTab(String label, int count) {
    return Tab(
      height: 44,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
            decoration: BoxDecoration(
              color: AppPalette.tealSoft,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: AppPalette.divider),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppPalette.tealDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbarForCurrentTab(CommerceStore store) {
    Future<void> refresh() => store.fetchLiveMasters(force: true);
    return switch (_tabs.index) {
      0 => ExcelImportExportToolbar(
        entityKey: 'purity',
        templateFilename: 'purity_template.xlsx',
        exportFilename: 'purity_masters.xlsx',
        sheetName: 'Purity',
        headers: const [
          'Name',
          'ShortCode',
          'Fineness',
          'HallmarkStandard',
          'Description',
        ],
        exportRowsBuilder: () => store.purities
            .map(
              (p) => [
                p.name,
                p.karat,
                p.fineness,
                p.hallmarkStandard,
                p.description,
              ],
            )
            .toList(),
        onImported: refresh,
      ),
      1 => ExcelImportExportToolbar(
        entityKey: 'location',
        templateFilename: 'floor_template.xlsx',
        exportFilename: 'floor_masters.xlsx',
        sheetName: 'Floor',
        headers: const ['Name', 'ShortCode', 'AreaType', 'CapacityKg'],
        exportRowsBuilder: () => store.locations
            .map((l) => [l.name, l.code, l.areaType, l.capacityKg])
            .toList(),
        onImported: refresh,
      ),
      2 => ExcelImportExportToolbar(
        entityKey: 'hsn',
        templateFilename: 'hsn_template.xlsx',
        exportFilename: 'hsn_masters.xlsx',
        sheetName: 'HSN',
        headers: const ['Code', 'Name', 'GstPercent', 'Description'],
        exportRowsBuilder: () => store.hsnCodes
            .map((h) => [h.code, h.categoryName, h.gstPercent, h.description])
            .toList(),
        onImported: refresh,
      ),
      3 => ExcelImportExportToolbar(
        entityKey: 'metal',
        templateFilename: 'metal_template.xlsx',
        exportFilename: 'metal_masters.xlsx',
        sheetName: 'Metal',
        headers: const [
          'Name',
          'ShortCode',
          'IconEmoji',
          'ColorHex',
          'PurityKarat',
          'HsnCode',
        ],
        exportRowsBuilder: () => store.metals
            .map(
              (m) => [
                m.name,
                m.shortCode,
                m.iconEmoji,
                m.colorHex,
                m.purityKarat,
                m.hsnCode,
              ],
            )
            .toList(),
        onImported: refresh,
      ),
      4 => ExcelImportExportToolbar(
        entityKey: 'item',
        templateFilename: 'item_template.xlsx',
        exportFilename: 'item_masters.xlsx',
        sheetName: 'Item',
        headers: const [
          'Name',
          'ShortCode',
          'MetalName',
          'PurityKarat',
          'HsnCode',
          'Description',
        ],
        exportRowsBuilder: () => store.itemsMaster
            .map(
              (i) => [
                i.name,
                i.shortCode,
                i.metalName,
                i.purityKarat,
                i.hsnCode,
                i.description,
              ],
            )
            .toList(),
        onImported: refresh,
      ),
      5 => ExcelImportExportToolbar(
        entityKey: 'design',
        templateFilename: 'design_template.xlsx',
        exportFilename: 'design_masters.xlsx',
        sheetName: 'Design',
        headers: const [
          'Name',
          'ShortCode',
          'ItemName',
          'MetalName',
          'PurityKarat',
          'HsnCode',
        ],
        exportRowsBuilder: () => store.categoriesMaster
            .map(
              (c) => [
                c.name,
                c.shortCode,
                c.itemName,
                c.metalName,
                c.purityKarat,
                c.hsnCode,
              ],
            )
            .toList(),
        onImported: refresh,
      ),
      6 => ExcelImportExportToolbar(
        entityKey: 'brand',
        templateFilename: 'brand_template.xlsx',
        exportFilename: 'brand_masters.xlsx',
        sheetName: 'Brands',
        headers: const ['Name', 'ShortCode'],
        exportRowsBuilder: () =>
            store.brands.map((b) => [b.name, b.shortCode]).toList(),
        onImported: refresh,
      ),
      7 => ExcelImportExportToolbar(
        entityKey: 'stone',
        templateFilename: 'stone_template.xlsx',
        exportFilename: 'stone_masters.xlsx',
        sheetName: 'Stones',
        headers: const [
          'Name',
          'Clarity',
          'ColorGrade',
          'CutGrade',
          'DefaultCertAgency',
        ],
        exportRowsBuilder: () => store.stones
            .map(
              (s) => [
                s.stoneType,
                s.clarity,
                s.colorGrade,
                s.cutGrade,
                s.defaultCertAgency,
              ],
            )
            .toList(),
        onImported: refresh,
      ),
      8 => ExcelImportExportToolbar(
        entityKey: 'shade',
        templateFilename: 'shade_template.xlsx',
        exportFilename: 'shade_masters.xlsx',
        sheetName: 'Shades',
        headers: const ['Name', 'FinishType', 'ColorHex'],
        exportRowsBuilder: () => store.shades
            .map((s) => [s.name, s.finishType, s.colorHex])
            .toList(),
        onImported: refresh,
      ),
      _ => ExcelImportExportToolbar(
        entityKey: 'size',
        templateFilename: 'size_template.xlsx',
        exportFilename: 'size_masters.xlsx',
        sheetName: 'Sizes',
        headers: const ['Category', 'Name', 'StandardMm', 'Gender'],
        exportRowsBuilder: () => store.sizes
            .map((s) => [s.category, s.sizeLabel, s.standardMm, s.gender])
            .toList(),
        onImported: refresh,
      ),
    };
  }

  Widget _buildPurityTable(BuildContext context, CommerceStore store) {
    final rows = store.purities
        .where(
          (p) => _matches(
            '${p.name} ${p.karat} ${p.fineness} ${p.hallmarkStandard} ${p.description}',
          ),
        )
        .toList();
    return SingleChildScrollView(
      child: ErpDataTable(
        columns: const [
          DataColumn(label: Text('Purity Name')),
          DataColumn(label: Text('Short Code')),
          DataColumn(label: Text('Fineness')),
          DataColumn(label: Text('Hallmark Standard')),
          DataColumn(label: Text('Description')),
          DataColumn(label: Text('Actions')),
        ],
        rows: rows
            .map(
              (p) => DataRow(
                cells: [
                  DataCell(
                    Text(
                      p.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(Text(p.karat.isEmpty ? '—' : p.karat)),
                  DataCell(Text(p.fineness > 0 ? '${p.fineness}' : '—')),
                  DataCell(
                    Text(p.hallmarkStandard.isEmpty ? '—' : p.hallmarkStandard),
                  ),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Text(
                        p.description.trim().isEmpty ? '—' : p.description,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 2,
                      ),
                    ),
                  ),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () =>
                              _openPurityDialog(context, store, existing: p),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.red,
                          ),
                          onPressed: () => _confirmDelete(
                            context,
                            p.name,
                            () => store.deletePurity(p.id),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildFloorTable(BuildContext context, CommerceStore store) {
    final rows = store.locations
        .where((l) => _matches('${l.name} ${l.code} ${l.areaType}'))
        .toList();
    return SingleChildScrollView(
      child: ErpDataTable(
        columns: const [
          DataColumn(label: Text('Floor Name')),
          DataColumn(label: Text('Short Code')),
          DataColumn(label: Text('Area Type')),
          DataColumn(label: Text('Capacity (Kg)')),
          DataColumn(label: Text('Actions')),
        ],
        rows: rows
            .map(
              (l) => DataRow(
                cells: [
                  DataCell(
                    Text(
                      l.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(Text(l.code.isEmpty ? '—' : l.code)),
                  DataCell(Text(l.areaType.isEmpty ? '—' : l.areaType)),
                  DataCell(Text(l.capacityKg > 0 ? '${l.capacityKg}' : '—')),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () =>
                              _openFloorDialog(context, store, existing: l),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.red,
                          ),
                          onPressed: () => _confirmDelete(
                            context,
                            l.name,
                            () => store.deleteLocation(l.id),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildHsnTable(BuildContext context, CommerceStore store) {
    final rows = store.hsnCodes
        .where(
          (h) => _matches('${h.code} ${h.categoryName} ${h.description}'),
        )
        .toList();
    return SingleChildScrollView(
      child: ErpDataTable(
        columns: const [
          DataColumn(label: Text('HSN Code')),
          DataColumn(label: Text('Name')),
          DataColumn(label: Text('GST %')),
          DataColumn(label: Text('CGST + SGST')),
          DataColumn(label: Text('Description')),
          DataColumn(label: Text('Actions')),
        ],
        rows: rows
            .map(
              (h) => DataRow(
                cells: [
                  DataCell(
                    Text(
                      h.code,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(
                    Text(h.categoryName.isEmpty ? '—' : h.categoryName),
                  ),
                  DataCell(Text('${h.gstPercent}%')),
                  DataCell(Text('${h.cgstPercent}% + ${h.sgstPercent}%')),
                  DataCell(
                    Text(h.description.isEmpty ? '—' : h.description),
                  ),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () =>
                              _openHsnDialog(context, store, existing: h),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.red,
                          ),
                          onPressed: () => _confirmDelete(
                            context,
                            h.code,
                            () => store.deleteHsn(h.id),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildMetalTable(BuildContext context, CommerceStore store) {
    final rows = store.metals
        .where((m) => _matches('${m.name} ${m.shortCode} ${m.colorHex}'))
        .toList();
    return SingleChildScrollView(
      child: ErpDataTable(
        columns: const [
          DataColumn(label: Text('Metal Name')),
          DataColumn(label: Text('Short Code')),
          DataColumn(label: Text('Color')),
          DataColumn(label: Text('Icon')),
          DataColumn(label: Text('Default Purity')),
          DataColumn(label: Text('Default HSN')),
          DataColumn(label: Text('Actions')),
        ],
        rows: rows
            .map(
              (m) => DataRow(
                cells: [
                  DataCell(
                    Text(
                      m.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(
                    Chip(
                      label: Text(
                        m.shortCode,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                  DataCell(
                    m.colorHex.trim().isEmpty
                        ? const Text('—')
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: _colorFromHex(m.colorHex),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppPalette.border),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(m.colorHex),
                            ],
                          ),
                  ),
                  DataCell(Text(m.iconEmoji.isEmpty ? '—' : m.iconEmoji)),
                  DataCell(Text(m.purityKarat.isEmpty ? '—' : m.purityKarat)),
                  DataCell(Text(m.hsnCode.isEmpty ? '—' : m.hsnCode)),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () =>
                              _openMetalDialog(context, store, existing: m),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.red,
                          ),
                          onPressed: () => _confirmDelete(
                            context,
                            m.name,
                            () => store.deleteMetal(m.id),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildItemTable(BuildContext context, CommerceStore store) {
    final rows = store.itemsMaster
        .where(
          (i) => _matches(
            '${i.name} ${i.shortCode} ${i.metalName} ${i.description}',
          ),
        )
        .toList();
    return SingleChildScrollView(
      child: ErpDataTable(
        columns: const [
          DataColumn(label: Text('Item Name')),
          DataColumn(label: Text('Short Code')),
          DataColumn(label: Text('Metal')),
          DataColumn(label: Text('Auto Purity')),
          DataColumn(label: Text('Auto HSN')),
          DataColumn(label: Text('Description')),
          DataColumn(label: Text('Actions')),
        ],
        rows: rows
            .map(
              (i) => DataRow(
                cells: [
                  DataCell(
                    Text(
                      i.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(
                    Chip(
                      label: Text(
                        i.shortCode,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                  DataCell(Text(i.metalName.isEmpty ? '—' : i.metalName)),
                  DataCell(Text(i.purityKarat.isEmpty ? '—' : i.purityKarat)),
                  DataCell(Text(i.hsnCode.isEmpty ? '—' : i.hsnCode)),
                  DataCell(Text(i.description.isEmpty ? '—' : i.description)),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () =>
                              _openItemDialog(context, store, existing: i),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.red,
                          ),
                          onPressed: () => _confirmDelete(
                            context,
                            i.name,
                            () => store.deleteItemMaster(i.id),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildDesignTable(BuildContext context, CommerceStore store) {
    final rows = store.categoriesMaster
        .where((c) => _matches('${c.name} ${c.shortCode} ${c.itemName}'))
        .toList();
    return SingleChildScrollView(
      child: ErpDataTable(
        columns: const [
          DataColumn(label: Text('Design Name')),
          DataColumn(label: Text('Short Code')),
          DataColumn(label: Text('Mapped Item')),
          DataColumn(label: Text('Auto Metal / Purity')),
          DataColumn(label: Text('Auto HSN')),
          DataColumn(label: Text('Actions')),
        ],
        rows: rows
            .map(
              (c) => DataRow(
                cells: [
                  DataCell(
                    Text(
                      c.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(
                    Chip(
                      label: Text(
                        c.shortCode.isEmpty ? '—' : c.shortCode,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                  DataCell(Text(c.itemName.isEmpty ? '—' : c.itemName)),
                  DataCell(
                    Text(
                      [
                            if (c.metalName.isNotEmpty) c.metalName,
                            if (c.purityKarat.isNotEmpty) c.purityKarat,
                          ].join(' · ').isEmpty
                          ? '—'
                          : '${c.metalName} ${c.purityKarat}',
                    ),
                  ),
                  DataCell(Text(c.hsnCode.isEmpty ? '—' : c.hsnCode)),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () =>
                              _openDesignDialog(context, store, existing: c),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.red,
                          ),
                          onPressed: () => _confirmDelete(
                            context,
                            c.name,
                            () => store.deleteCategoryMaster(c.id),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildBrandTable(BuildContext context, CommerceStore store) {
    final rows = store.brands
        .where((b) => _matches('${b.name} ${b.shortCode}'))
        .toList();
    return SingleChildScrollView(
      child: ErpDataTable(
        columns: const [
          DataColumn(label: Text('Brand Name')),
          DataColumn(label: Text('Short Code')),
          DataColumn(label: Text('Slug')),
          DataColumn(label: Text('Actions')),
        ],
        rows: rows
            .map(
              (b) => DataRow(
                cells: [
                  DataCell(
                    Text(
                      b.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(
                    Chip(
                      label: Text(
                        b.shortCode.isEmpty ? '—' : b.shortCode,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                  DataCell(Text(b.slug)),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () =>
                              _openBrandDialog(context, store, existing: b),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.red,
                          ),
                          onPressed: () => _confirmDelete(
                            context,
                            b.name,
                            () => store.deleteBrand(b.id),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildStoneTable(BuildContext context, CommerceStore store) {
    final rows = store.stones
        .where((s) => _matches('${s.stoneType} ${s.clarity}'))
        .toList();
    return SingleChildScrollView(
      child: ErpDataTable(
        columns: const [
          DataColumn(label: Text('Stone Type')),
          DataColumn(label: Text('Clarity')),
          DataColumn(label: Text('Color')),
          DataColumn(label: Text('Cut')),
          DataColumn(label: Text('Cert Agency')),
          DataColumn(label: Text('Actions')),
        ],
        rows: rows
            .map(
              (s) => DataRow(
                cells: [
                  DataCell(
                    Text(
                      s.stoneType,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(Text(s.clarity.isEmpty ? '—' : s.clarity)),
                  DataCell(Text(s.colorGrade.isEmpty ? '—' : s.colorGrade)),
                  DataCell(Text(s.cutGrade.isEmpty ? '—' : s.cutGrade)),
                  DataCell(
                    Text(
                      s.defaultCertAgency.isEmpty ? '—' : s.defaultCertAgency,
                    ),
                  ),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () =>
                              _openStoneDialog(context, store, existing: s),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.red,
                          ),
                          onPressed: () => _confirmDelete(
                            context,
                            s.stoneType,
                            () => store.deleteStone(s.id),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildShadeTable(BuildContext context, CommerceStore store) {
    final rows = store.shades
        .where((s) => _matches('${s.name} ${s.finishType}'))
        .toList();
    return SingleChildScrollView(
      child: ErpDataTable(
        columns: const [
          DataColumn(label: Text('Shade')),
          DataColumn(label: Text('Finish Type')),
          DataColumn(label: Text('Swatch Hex')),
          DataColumn(label: Text('Actions')),
        ],
        rows: rows
            .map(
              (s) => DataRow(
                cells: [
                  DataCell(
                    Text(
                      s.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(Text(s.finishType.isEmpty ? '—' : s.finishType)),
                  DataCell(
                    s.colorHex.trim().isEmpty
                        ? const Text('—')
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: s.color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(s.colorHex),
                            ],
                          ),
                  ),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () =>
                              _openShadeDialog(context, store, existing: s),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.red,
                          ),
                          onPressed: () => _confirmDelete(
                            context,
                            s.name,
                            () => store.deleteShade(s.id),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildSizeTable(BuildContext context, CommerceStore store) {
    final rows = store.sizes
        .where((s) => _matches('${s.category} ${s.sizeLabel} ${s.gender}'))
        .toList();
    return SingleChildScrollView(
      child: ErpDataTable(
        columns: const [
          DataColumn(label: Text('Category')),
          DataColumn(label: Text('Size Label')),
          DataColumn(label: Text('Gender')),
          DataColumn(label: Text('Standard mm')),
          DataColumn(label: Text('Actions')),
        ],
        rows: rows
            .map(
              (s) => DataRow(
                cells: [
                  DataCell(Text(s.category)),
                  DataCell(
                    Text(
                      s.sizeLabel,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(
                    s.gender.isEmpty
                        ? const Text('—')
                        : Chip(
                            label: Text(
                              s.gender,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                  ),
                  DataCell(Text(s.standardMm.isEmpty ? '—' : s.standardMm)),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () =>
                              _openSizeDialog(context, store, existing: s),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.red,
                          ),
                          onPressed: () => _confirmDelete(
                            context,
                            s.sizeLabel,
                            () => store.deleteSize(s.id),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }
}
