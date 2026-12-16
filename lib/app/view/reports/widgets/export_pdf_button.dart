import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:logging/logging.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/l10n.dart';
import '../../../utils/report_pdf.dart';
import '../../../viewmodel/company/company_view_model.dart';

/// App-bar button: builds a report PDF and opens the system share sheet
/// (save to Files, print, email, WhatsApp…).
class ExportPdfButton extends StatefulWidget {
  const ExportPdfButton({required this.fileName, required this.build, super.key});

  final String fileName;

  /// Null while the report isn't loaded: the button is disabled.
  final Future<Uint8List> Function(ReportPdf pdf)? build;

  /// Replaced in tests, where the platform share sheet doesn't exist.
  static Future<void> Function(Uint8List bytes, String fileName) share =
      (bytes, fileName) => Printing.sharePdf(bytes: bytes, filename: fileName);

  /// Fonts are loaded once per app run.
  static Future<pw.ThemeData>? _theme;

  @override
  State<ExportPdfButton> createState() => _ExportPdfButtonState();
}

class _ExportPdfButtonState extends State<ExportPdfButton> {
  static final Logger _logger = Logger('ExportPdfButton');
  bool _busy = false;

  Future<void> _export() async {
    final build = widget.build;
    if (build == null || _busy) return;
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final company = context.read<CompanyViewModel>().state.company?.name ?? '';
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final theme = await (ExportPdfButton._theme ??= ReportPdf.loadTheme());
      final bytes = await build(ReportPdf(l10n: l10n, locale: locale, companyName: company, theme: theme));
      await ExportPdfButton.share(bytes, widget.fileName);
    } catch (e, st) {
      _logger.warning('PDF export failed', e, st);
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: context.l10n.actionExportPdf,
        onPressed: widget.build == null || _busy ? null : _export,
        icon: _busy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : const Icon(Icons.picture_as_pdf_outlined),
      );
}
