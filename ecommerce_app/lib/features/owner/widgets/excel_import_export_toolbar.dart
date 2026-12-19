import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/excel_pdf_service.dart';
import '../../../core/store/erp_store.dart';
import '../../../core/ui_messages.dart';

/// Standard 3-button ERP Excel Toolbar:
/// - Download Template (.xlsx)
/// - Import Excel (.xlsx) (with row preview / confirmation & server import)
/// - Export Excel (.xlsx)
class ExcelImportExportToolbar extends StatefulWidget {
  const ExcelImportExportToolbar({
    super.key,
    required this.entityKey,
    required this.templateFilename,
    required this.exportFilename,
    required this.sheetName,
    required this.headers,
    required this.exportRowsBuilder,
    this.instructions,
    this.onImported,
  });

  final String entityKey;
  final String templateFilename;
  final String exportFilename;
  final String sheetName;
  final List<String> headers;
  final List<List<dynamic>> Function() exportRowsBuilder;
  final List<String>? instructions;
  final Future<void> Function()? onImported;

  @override
  State<ExcelImportExportToolbar> createState() => _ExcelImportExportToolbarState();
}

class _ExcelImportExportToolbarState extends State<ExcelImportExportToolbar> {
  bool _busy = false;

  Future<void> _downloadTemplate() async {
    await ExcelPdfService.downloadTemplate(
      filename: widget.templateFilename,
      headers: widget.headers,
      instructions: widget.instructions,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Template downloaded: ${widget.templateFilename}')),
    );
  }

  Future<void> _exportExcel() async {
    final rows = widget.exportRowsBuilder();
    await ExcelPdfService.exportRowsToExcel(
      filename: widget.exportFilename,
      sheetName: widget.sheetName,
      headers: widget.headers,
      rows: rows,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Exported ${rows.length} row(s) to ${widget.exportFilename}')),
    );
  }

  Future<void> _importExcel() async {
    final parsed = await ExcelPdfService.pickAndParseExcel();
    if (parsed == null) return;
    if (parsed.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No data rows found below the header row.')),
      );
      return;
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        title: Text('Import ${parsed.length} row(s) into ${widget.sheetName}?'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('First 3 rows detected:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
              const SizedBox(height: 8),
              ...parsed.take(3).map(
                (r) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    r.entries.map((e) => '${e.key}: ${e.value}').take(4).join(' • '),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm Import')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final res = await context.read<ErpStore>().importExcel(widget.entityKey, parsed);
      final okCount = (res['imported'] as num?)?.toInt() ?? 0;
      final failCount = (res['failed'] as num?)?.toInt() ?? 0;
      final errors = (res['errors'] as List? ?? const []).join('\n');
      if (widget.onImported != null) await widget.onImported!();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failCount == 0
                ? '${UiMessages.saved('$okCount row${okCount == 1 ? '' : 's'}')} '
                    'Imported into ${widget.sheetName}.'
                : 'Imported $okCount of ${okCount + failCount} row(s) — '
                    '$failCount failed. ${_rowErrorSummary(errors)}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Row-level import errors are genuinely useful, but they arrive as one
  /// newline-joined blob that can contain raw exceptions. Keep the first few
  /// *safe* lines and never let a stack trace reach the screen.
  static String _rowErrorSummary(String raw) {
    final lines = raw
        .split('\n')
        .map(UiMessages.safeDetail)
        .whereType<String>()
        .take(3)
        .toList();
    if (lines.isEmpty) return 'Fix the highlighted rows and re-import.';
    final joined = lines.join(' · ');
    return joined.length > 200 ? '${joined.substring(0, 200)}…' : joined;
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: _busy ? null : _downloadTemplate,
          icon: const Icon(Icons.download_for_offline_outlined, size: 16),
          label: const Text('Download Template (.xlsx)'),
        ),
        OutlinedButton.icon(
          onPressed: _busy ? null : _importExcel,
          icon: _busy
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.upload_file_outlined, size: 16),
          label: const Text('Import Excel (.xlsx)'),
        ),
        FilledButton.tonalIcon(
          onPressed: _busy ? null : _exportExcel,
          icon: const Icon(Icons.table_view_outlined, size: 16),
          label: const Text('Export Excel (.xlsx)'),
        ),
      ],
    );
  }
}
