import 'dart:convert';
import 'dart:typed_data';

import 'package:decimal/decimal.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/money/money.dart';
import '../domain/report_table.dart';

/// The report as CSV: plain numbers and ISO dates, so spreadsheets can
/// calculate with them.
String reportToCsv(ReportTable t, {required String businessName}) {
  String cell(Object? c) => switch (c) {
        null => '',
        Money m => m.toApi(),
        Decimal() || int() => '$c',
        DateTime d => DateFormat('yyyy-MM-dd').format(d),
        _ => _text('$c'),
      };
  final lines = [
    [_text(businessName)],
    [_text(t.title)],
    [_text(t.period)],
    <String>[],
    [for (final c in t.columns) _text(c.label)],
    for (final r in t.rows) [for (final c in r.cells) cell(c)],
    if (t.notes.isNotEmpty) <String>[],
    for (final n in t.notes) [_text(n)],
  ];
  return '${lines.map((l) => l.join(',')).join('\r\n')}\r\n';
}

/// Quotes where CSV needs it. Text that a spreadsheet would run as a formula
/// (a supplier named "=...") gets a leading apostrophe.
String _text(String s) {
  final safe = RegExp(r'^[=+\-@\t\r]').hasMatch(s) ? "'$s" : s;
  return RegExp('[",\r\n]').hasMatch(safe) ? '"${safe.replaceAll('"', '""')}"' : safe;
}

/// UTF-8 with a byte order mark, so Excel reads every character correctly.
Uint8List csvBytes(String csv) => Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]);

/// The report as an A4 PDF, landscape when it has many columns.
Future<Uint8List> reportToPdf(
  ReportTable t, {
  required String businessName,
  required DateTime printedAt,
}) async {
  final regular = pw.Font.ttf(await rootBundle.load('assets/pdf/Roboto-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/pdf/Roboto-Bold.ttf'));
  final doc = pw.Document(title: t.title, author: businessName);
  const grey = PdfColors.grey700;
  const line = pw.BorderSide(color: PdfColors.grey400, width: 0.5);

  pw.Widget cell(String text, ReportColumn c, {bool strong = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: pw.Text(
          text,
          textAlign: c.numeric ? pw.TextAlign.right : pw.TextAlign.left,
          style: pw.TextStyle(fontSize: 8.5, font: strong ? bold : regular),
        ),
      );

  doc.addPage(pw.MultiPage(
    pageFormat: t.columns.length > 6 ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(32),
    maxPages: 2000,
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
    footer: (c) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 8),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text('Printed ${DateFormat('d MMM yyyy, h:mm a').format(printedAt)}',
            style: const pw.TextStyle(fontSize: 8, color: grey)),
        pw.Text('Page ${c.pageNumber} of ${c.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: grey)),
      ]),
    ),
    build: (_) => [
      pw.Text(businessName, style: const pw.TextStyle(fontSize: 10, color: grey)),
      pw.Text(t.title, style: pw.TextStyle(fontSize: 16, font: bold)),
      pw.Text('${t.period} · amounts in RM', style: const pw.TextStyle(fontSize: 10, color: grey)),
      pw.SizedBox(height: 12),
      pw.Table(
        columnWidths: {
          for (final (i, c) in t.columns.indexed)
            i: c.numeric ? const pw.IntrinsicColumnWidth() : const pw.IntrinsicColumnWidth(flex: 1),
        },
        children: [
          pw.TableRow(
            repeat: true,
            decoration: const pw.BoxDecoration(color: PdfColors.grey200, border: pw.Border(bottom: line)),
            children: [for (final c in t.columns) cell(c.label, c, strong: true)],
          ),
          for (final r in t.rows)
            pw.TableRow(
              decoration: r.style == ReportRowStyle.total
                  ? const pw.BoxDecoration(border: pw.Border(top: line))
                  : null,
              children: [
                for (final (i, c) in r.cells.indexed)
                  cell(formatCell(c, style: r.style), t.columns[i], strong: r.style != ReportRowStyle.normal),
              ],
            ),
        ],
      ),
      if (t.notes.isNotEmpty) pw.SizedBox(height: 10),
      for (final n in t.notes) pw.Text(n, style: const pw.TextStyle(fontSize: 8, color: grey)),
    ],
  ));
  return doc.save();
}

/// File name such as `trial-balance-as-at-13-dec-2026.csv`.
String reportFileName(ReportTable t, String extension) {
  final base = '${t.title} ${t.period}'.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-');
  return '$base.$extension';
}

/// Saving and printing through the operating system; replaced in tests.
abstract interface class ReportOutput {
  /// Returns false when the user cancels.
  Future<bool> save(String fileName, String mimeType, Uint8List bytes);

  Future<bool> printPdf(String name, Uint8List bytes);
}

class SystemReportOutput implements ReportOutput {
  const SystemReportOutput();

  @override
  Future<bool> save(String fileName, String mimeType, Uint8List bytes) async =>
      await FilePicker.saveFile(fileName: fileName, mimeType: mimeType, bytes: bytes) != null;

  @override
  Future<bool> printPdf(String name, Uint8List bytes) =>
      Printing.layoutPdf(name: name, onLayout: (_) async => bytes, dynamicLayout: false);
}

final reportOutputProvider = Provider<ReportOutput>((ref) => const SystemReportOutput());
