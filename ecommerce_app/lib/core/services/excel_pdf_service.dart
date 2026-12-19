import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/erp_models.dart';
import 'file_download_helper.dart';

/// Unified Excel (.xlsx) Template, Bulk Import Parser, Data-Table Export,
/// and Zero-Fallback Company-Branded PDF Export service.
class ExcelPdfService {
  static Future<void> downloadTemplate({
    required String filename,
    required List<String> headers,
    List<String>? instructions,
  }) async {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet() ?? 'Sheet1';
    final sheet = excel[defaultSheet];
    sheet.appendRow(headers.map((h) => TextCellValue(h)).toList());
    if (instructions != null && instructions.isNotEmpty) {
      final notesSheet = excel['Instructions'];
      notesSheet.appendRow([TextCellValue('Import Instructions (Leave Data Sheet Header Intact)')]);
      for (final line in instructions) {
        notesSheet.appendRow([TextCellValue(line)]);
      }
    }
    final bytes = excel.encode();
    if (bytes != null) {
      await triggerFileDownload(
        Uint8List.fromList(bytes),
        filename.endsWith('.xlsx') ? filename : '$filename.xlsx',
        mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
    }
  }

  static Future<void> exportRowsToExcel({
    required String filename,
    required String sheetName,
    required List<String> headers,
    required List<List<dynamic>> rows,
  }) async {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet() ?? 'Sheet1';
    excel.rename(defaultSheet, sheetName);
    final sheet = excel[sheetName];
    sheet.appendRow(headers.map((h) => TextCellValue(h)).toList());
    for (final row in rows) {
      sheet.appendRow(
        row.map<CellValue>((v) {
          if (v == null) return TextCellValue('');
          if (v is int) return IntCellValue(v);
          if (v is double) return DoubleCellValue(v);
          if (v is num) return DoubleCellValue(v.toDouble());
          if (v is bool) return BoolCellValue(v);
          return TextCellValue(v.toString());
        }).toList(),
      );
    }
    final bytes = excel.encode();
    if (bytes != null) {
      await triggerFileDownload(
        Uint8List.fromList(bytes),
        filename.endsWith('.xlsx') ? filename : '$filename.xlsx',
        mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
    }
  }

  /// Opens native FilePicker for .xlsx and returns parsed rows mapped by column header.
  static Future<List<Map<String, dynamic>>?> pickAndParseExcel() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );
    if (picked == null) return null;
    final bytes = await picked.xFile.readAsBytes();
    if (bytes.isEmpty) return null;

    final excel = Excel.decodeBytes(bytes);
    if (excel.tables.isEmpty) return [];
    final sheet = excel.tables.values.first;
    if (sheet.rows.isEmpty) return [];

    final headerCells = sheet.rows.first;
    final headers = <String>[
      for (final cell in headerCells) (cell?.value?.toString() ?? '').trim(),
    ];
    final out = <Map<String, dynamic>>[];
    for (var r = 1; r < sheet.rows.length; r++) {
      final row = sheet.rows[r];
      final map = <String, dynamic>{};
      var hasValue = false;
      for (var c = 0; c < headers.length && c < row.length; c++) {
        final key = headers[c];
        if (key.isEmpty) continue;
        final val = row[c]?.value?.toString().trim() ?? '';
        if (val.isNotEmpty) hasValue = true;
        map[key] = val;
      }
      if (hasValue) out.add(map);
    }
    return out;
  }

  /// Exports a zero-fallback Company-Branded PDF Table Report.
  static Future<void> exportTablePdf({
    required String filename,
    required String reportTitle,
    required CompanySettingsModel company,
    required List<String> headers,
    required List<List<String>> rows,
    String subtitle = '',
  }) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (company.companyName.trim().isNotEmpty)
              pw.Text(
                company.companyName,
                style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
              ),
            if (company.address.trim().isNotEmpty || company.gstin.trim().isNotEmpty)
              pw.Text(
                [
                  if (company.address.trim().isNotEmpty) company.address,
                  if (company.gstin.trim().isNotEmpty) 'GSTIN: ${company.gstin}',
                  if (company.phone.trim().isNotEmpty) 'Tel: ${company.phone}',
                ].join('  |  '),
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
              ),
            pw.SizedBox(height: 6),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  reportTitle,
                  style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  subtitle.isEmpty ? DateTime.now().toIso8601String().substring(0, 10) : subtitle,
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                ),
              ],
            ),
            pw.Divider(),
          ],
        ),
        footer: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (company.termsAndConditions.trim().isNotEmpty) ...[
              pw.Divider(color: PdfColors.grey300),
              pw.Text(
                company.termsAndConditions,
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
              ),
            ],
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text(
                'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
              ),
            ),
          ],
        ),
        build: (ctx) => rows.isEmpty
            ? [pw.Center(child: pw.Text('No data records available.', style: const pw.TextStyle(fontSize: 11)))]
            : [
                pw.TableHelper.fromTextArray(
                  headers: headers,
                  data: rows,
                  headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                  headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF222222)),
                  cellStyle: const pw.TextStyle(fontSize: 8),
                  cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                  border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
                ),
              ],
      ),
    );

    final bytes = await pdf.save();
    await Printing.sharePdf(
      bytes: bytes,
      filename: filename.endsWith('.pdf') ? filename : '$filename.pdf',
    );
  }

  /// Generates a strict Zero-Fallback Document PDF (Invoice / Advance Receipt / Workshop Memo / Wage Slip / Credit Note).
  static Future<void> exportDocumentPdf({
    required CustomInvoiceModel invoice,
    required CompanySettingsModel company,
    InvoiceTemplateConfigModel? template,
  }) async {
    final pdf = pw.Document();
    final cfg = template ?? InvoiceTemplateConfigModel(docType: invoice.docType, title: invoice.docType.toUpperCase());
    final isThermal = cfg.paperFormat.toLowerCase().contains('thermal');
    final format = isThermal ? PdfPageFormat.roll80 : PdfPageFormat.a4;

    final linesRaw = invoice.payload['lines'];
    final lines = linesRaw is List
        ? linesRaw.map((e) => Map<String, dynamic>.from(e as Map)).toList()
        : <Map<String, dynamic>>[];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: pw.EdgeInsets.all(isThermal ? 10 : 28),
        build: (ctx) => [
          if (company.companyName.trim().isNotEmpty) ...[
            pw.Text(
              company.companyName,
              style: pw.TextStyle(fontSize: isThermal ? 13 : 18, fontWeight: pw.FontWeight.bold),
            ),
            if (company.tagline.trim().isNotEmpty)
              pw.Text(company.tagline, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
            if (company.address.trim().isNotEmpty || (cfg.showGstin && company.gstin.trim().isNotEmpty))
              pw.Text(
                [
                  if (company.address.trim().isNotEmpty) company.address,
                  if (company.city.trim().isNotEmpty) company.city,
                  if (company.state.trim().isNotEmpty) company.state,
                  if (cfg.showGstin && company.gstin.trim().isNotEmpty) 'GSTIN: ${company.gstin}',
                  if (company.bisRegNo.trim().isNotEmpty) 'BIS: ${company.bisRegNo}',
                  if (company.phone.trim().isNotEmpty) 'Ph: ${company.phone}',
                ].join(' • '),
                style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
              ),
            pw.Divider(),
          ],
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                cfg.title.isEmpty ? invoice.docType.toUpperCase() : cfg.title,
                style: pw.TextStyle(fontSize: isThermal ? 11 : 14, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text('No: ${invoice.invoiceNumber}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Text('Date: ${invoice.createdAt.toLocal().toString().substring(0, 16)}', style: const pw.TextStyle(fontSize: 9)),
          if (invoice.customerOrPartyName.trim().isNotEmpty)
            pw.Text('Party / Customer: ${invoice.customerOrPartyName}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          if (invoice.partyPhone.trim().isNotEmpty)
            pw.Text('Phone: ${invoice.partyPhone}', style: const pw.TextStyle(fontSize: 9)),
          if (invoice.partyGstin.trim().isNotEmpty)
            pw.Text('Party GSTIN: ${invoice.partyGstin}', style: const pw.TextStyle(fontSize: 9)),
          if (invoice.partyAddress.trim().isNotEmpty)
            pw.Text('Address: ${invoice.partyAddress}', style: const pw.TextStyle(fontSize: 9)),
          pw.SizedBox(height: 12),
          if (lines.isNotEmpty)
            pw.TableHelper.fromTextArray(
              headers: ['SKU', 'Item', 'HSN', 'Net (g)', 'Total (INR)'],
              data: lines.map((l) => [
                (l['sku'] ?? '').toString(),
                (l['name'] ?? '').toString(),
                (l['hsnCode'] ?? '').toString(),
                (l['netWeightGrams'] ?? '').toString(),
                (l['lineTotal'] ?? '').toString(),
              ]).toList(),
              headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF222222)),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
            ),
          pw.SizedBox(height: 12),
          if (invoice.total > 0 || invoice.paid > 0 || invoice.due > 0) ...[
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Grand Total: INR ${invoice.total.toStringAsFixed(2)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                  pw.Text('Paid: INR ${invoice.paid.toStringAsFixed(2)}', style: const pw.TextStyle(fontSize: 10)),
                  if (cfg.showDues)
                    pw.Text('Balance Due: INR ${invoice.due.toStringAsFixed(2)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                ],
              ),
            ),
          ],
          if (company.bankName.trim().isNotEmpty || company.upiId.trim().isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Text(
              [
                if (company.bankName.trim().isNotEmpty) 'Bank: ${company.bankName}',
                if (company.accountNo.trim().isNotEmpty) 'A/C: ${company.accountNo}',
                if (company.ifsc.trim().isNotEmpty) 'IFSC: ${company.ifsc}',
                if (company.upiId.trim().isNotEmpty) 'UPI: ${company.upiId}',
              ].join('  |  '),
              style: const pw.TextStyle(fontSize: 8.5),
            ),
          ],
          if (cfg.showTerms && company.termsAndConditions.trim().isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Divider(),
            pw.Text('Terms & Conditions:', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
            pw.Text(company.termsAndConditions, style: const pw.TextStyle(fontSize: 8.5)),
          ],
          if (company.signatoryLabel.trim().isNotEmpty) ...[
            pw.SizedBox(height: 20),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text(company.signatoryLabel, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
            ),
          ],
        ],
      ),
    );

    final bytes = await pdf.save();
    await Printing.sharePdf(
      bytes: bytes,
      filename: '${invoice.invoiceNumber}.pdf',
    );
  }
}
