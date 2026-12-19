import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:common_widgets/common_widgets.dart';

import '../../../core/models/masters.dart';
import '../../../core/store/commerce_store.dart';

export '../../../core/models/masters.dart' show HsnMasterEntry;

/// Dedicated HSN Code & GST Tax Master Creation Screen (PostgreSQL-backed).
class OwnerHsnMasterScreen extends StatefulWidget {
  const OwnerHsnMasterScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<OwnerHsnMasterScreen> createState() => _OwnerHsnMasterScreenState();
}

class _OwnerHsnMasterScreenState extends State<OwnerHsnMasterScreen> {
  String _search = '';

  void _addOrEditEntry([HsnMasterEntry? existing]) {
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final catCtrl = TextEditingController(text: existing?.categoryName ?? '');
    final gstCtrl = TextEditingController(
      text: existing != null && existing.gstPercent > 0
          ? existing.gstPercent.toString()
          : (existing != null ? '0' : ''),
    );

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(existing == null ? 'Create New HSN Code' : 'Edit HSN Code'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: codeCtrl,
                decoration: const InputDecoration(
                  labelText: 'HSN / SAC Code (e.g. 7113 19 10)',
                  hintText: 'e.g. 7113 19 10',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: catCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tax Category Label',
                  hintText: 'e.g. Plain Gold Jewellery',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Legal GST Description',
                  hintText: 'Statutory classification description',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: gstCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'GST Rate %',
                  hintText: '3.0',
                  suffixText: '%',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final code = codeCtrl.text.trim();
              final desc = descCtrl.text.trim();
              final cat = catCtrl.text.trim();
              final gstText = gstCtrl.text.trim();
              final parsedRate = gstText.isEmpty ? 0.0 : double.tryParse(gstText);
              if (code.isEmpty ||
                  (gstText.isNotEmpty &&
                      (parsedRate == null || parsedRate < 0))) {
                return;
              }
              final rate = parsedRate ?? 0.0;

              final half = rate / 2;
              final entry = HsnMasterEntry(
                id: existing?.id.isNotEmpty == true
                    ? existing!.id
                    : 'hsn-${code.replaceAll(RegExp(r"\s+"), "-")}',
                code: code,
                description: desc,
                categoryName: cat,
                gstPercent: rate,
                cgstPercent: half,
                sgstPercent: half,
                igstPercent: rate,
              );

              await context.read<CommerceStore>().saveHsn(entry);
              if (!dialogCtx.mounted) return;
              Navigator.pop(dialogCtx);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Saved HSN $code ($rate% GST).'),
                  backgroundColor: const Color(0xFF1E8E3E),
                ),
              );
            },
            child: const Text('Save HSN Code'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<CommerceStore>();
    final entries = store.hsnCodes;
    final query = _search.trim().toLowerCase();
    final filtered = entries.where((e) {
      if (query.isEmpty) return true;
      return e.code.toLowerCase().contains(query) ||
          e.description.toLowerCase().contains(query) ||
          e.categoryName.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: AppPalette.surfaceMuted,
      appBar: widget.embedded
          ? null
          : AppBar(
              title: const Text('HSN & GST Tax Master'),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: FilledButton.icon(
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Create HSN Code'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppPalette.textPrimary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => _addOrEditEntry(),
                  ),
                ),
              ],
            ),
      floatingActionButton: widget.embedded
          ? FloatingActionButton.extended(
              backgroundColor: AppPalette.textPrimary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Add HSN Code'),
              onPressed: () => _addOrEditEntry(),
            )
          : null,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'Search by HSN code (e.g. 7113) or description',
                    filled: true,
                    fillColor: AppPalette.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppPalette.border),
                    ),
                  ),
                  onChanged: (val) => setState(() => _search = val),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.receipt_long_outlined, size: 48, color: AppPalette.textMuted),
                              const SizedBox(height: 12),
                              Text(
                                entries.isEmpty
                                    ? 'No HSN / GST Tax Masters created yet.'
                                    : 'No matching HSN codes found.',
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Tap "Add HSN Code" to create GST tax slabs (e.g. 7113 19 10 @ 3%).',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12.5, color: AppPalette.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, idx) {
                          final item = filtered[idx];
                          return Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppPalette.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppPalette.border),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppPalette.goldDark.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    item.code,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: AppPalette.goldDark,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.categoryName,
                                              style: AppTypography.title.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF1E8E3E).withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              'GST ${item.gstPercent}% (CGST ${item.cgstPercent}% + SGST ${item.sgstPercent}%)',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF1E8E3E),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        item.description,
                                        style: AppTypography.caption.copyWith(color: AppPalette.textSecondary, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  color: AppPalette.textSecondary,
                                  onPressed: () => _addOrEditEntry(item),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                  onPressed: () async {
                                    final confirmed = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        title: Text('Delete HSN ${item.code}?'),
                                        content: const Text(
                                          'Are you sure you want to delete this HSN code?',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(ctx, false),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            style: FilledButton.styleFrom(
                                              backgroundColor: Colors.red.shade700,
                                            ),
                                            onPressed: () => Navigator.pop(ctx, true),
                                            child: const Text('Delete'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirmed != true || !context.mounted) return;
                                    final ok = await store.deleteHsn(
                                      item.id.isNotEmpty ? item.id : item.code,
                                    );
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: ok ? null : Colors.red.shade800,
                                        content: Text(
                                          ok
                                              ? 'HSN ${item.code} deleted.'
                                              : (store.lastMasterSyncError ??
                                                    'Could not delete HSN code.'),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
