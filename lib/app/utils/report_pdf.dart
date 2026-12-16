import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../l10n/l10n.dart';
import '../model/account/account_model.dart';
import '../model/journal/journal_entry_model.dart';
import '../model/report/report_models.dart';
import '../model/report/statement_models.dart';
import '../model/sales/sales_models.dart';
import '../model/shop/payment_method_model.dart';
import 'money.dart';
import 'statement_sheets.dart';

/// Builds printable PDFs of the reports from the same models the screens
/// use, so a printout always matches what is on screen.
///
/// Strings come from [l10n], so a Malay app prints Malay reports.
class ReportPdf {
  ReportPdf({
    required this.l10n,
    required this.locale,
    required this.companyName,
    required this.theme,
    DateTime? printedAt,
  }) : printedAt = printedAt ?? DateTime.now();

  final AppLocalizations l10n;
  final String locale;
  final String companyName;
  final pw.ThemeData theme;
  final DateTime printedAt;

  /// Roboto from the app's fonts (the PDF default font lacks some glyphs).
  /// Only faces declared under `fonts:` in pubspec.yaml are bundled.
  static Future<pw.ThemeData> loadTheme() async {
    Future<pw.Font> font(String file) async => pw.Font.ttf(await rootBundle.load('assets/fonts/$file'));
    return pw.ThemeData.withFont(
      base: await font('Roboto-Regular.ttf'),
      bold: await font('Roboto-Bold.ttf'),
    );
  }

  static const PdfColor _grey = PdfColor.fromInt(0xFF5B6F8A);
  static const PdfColor _rule = PdfColor.fromInt(0xFFC9D6E8);
  static const PdfColor _highlight = PdfColor.fromInt(0xFFFCF7DF);

  String _money(int cents) => cents == 0 ? '' : Money.format(cents, locale);
  String _statement(int cents) {
    final s = Money.format(cents.abs(), locale);
    return cents < 0 ? '($s)' : s;
  }

  String _balance(int b) {
    if (b == 0) return Money.format(0, locale);
    return '${Money.format(b.abs(), locale)} ${b > 0 ? l10n.drShort : l10n.crShort}';
  }

  String _date(DateTime d) => DateFormat.yMMMd(locale).format(d);

  // ---------------------------------------------------------------------------
  // Page frame
  // ---------------------------------------------------------------------------

  Future<Uint8List> _document({
    required String title,
    required String subtitle,
    required List<pw.Widget> Function() body,
    bool landscape = false,
  }) {
    final doc = pw.Document(title: '$companyName – $title', author: companyName, creator: l10n.appTitle);
    doc.addPage(pw.MultiPage(
      theme: theme,
      pageFormat: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      header: (context) => pw.Container(
        width: double.infinity,
        margin: const pw.EdgeInsets.only(bottom: 12),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
          pw.Text(companyName, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
          pw.Text(title, style: const pw.TextStyle(fontSize: 12)),
          pw.Text(subtitle, style: const pw.TextStyle(fontSize: 9, color: _grey)),
        ]),
      ),
      footer: (context) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            '${l10n.appTitle} · ${DateFormat.yMMMd(locale).add_Hm().format(printedAt)}',
            style: const pw.TextStyle(fontSize: 7, color: _grey),
          ),
          pw.Text('${context.pageNumber} / ${context.pagesCount}', style: const pw.TextStyle(fontSize: 7, color: _grey)),
        ],
      ),
      build: (_) => body(),
    ));
    return doc.save();
  }

  /// Table with a header row; [numeric] columns are right-aligned. The last
  /// row is bold when [totalRow].
  pw.Widget _table({
    required List<String> headers,
    required List<List<String>> rows,
    required Set<int> numeric,
    Map<int, pw.TableColumnWidth>? widths,
    bool totalRow = false,
    double fontSize = 9,
    Set<int> highlightRows = const {},
  }) {
    pw.Widget cell(String text, int col, {bool bold = false}) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2.5),
          child: pw.Text(
            text,
            textAlign: numeric.contains(col) ? pw.TextAlign.right : pw.TextAlign.left,
            style: pw.TextStyle(fontSize: fontSize, fontWeight: bold ? pw.FontWeight.bold : null),
          ),
        );
    return pw.Table(
      columnWidths: widths,
      border: const pw.TableBorder(
        horizontalInside: pw.BorderSide(color: _rule, width: 0.4),
        bottom: pw.BorderSide(width: 0.8),
        top: pw.BorderSide(width: 0.8),
      ),
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: 0.8))),
          children: [for (final (i, h) in headers.indexed) cell(h, i, bold: true)],
        ),
        for (final (r, row) in rows.indexed)
          pw.TableRow(
            decoration: highlightRows.contains(r) ? const pw.BoxDecoration(color: _highlight) : null,
            children: [
              for (final (i, v) in row.indexed) cell(v, i, bold: totalRow && r == rows.length - 1),
            ],
          ),
      ],
    );
  }

  pw.Widget _check(bool ok, String okText, String failText) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 8),
        child: pw.Text(
          ok ? okText : failText, // no ✓/✗: Roboto lacks those glyphs
          style: pw.TextStyle(fontSize: 9, color: ok ? PdfColors.green800 : PdfColors.red800),
        ),
      );

  // ---------------------------------------------------------------------------
  // Reports
  // ---------------------------------------------------------------------------

  Future<Uint8List> trialBalance(TrialBalanceModel tb, {required String modeLabel, bool hideZero = true}) {
    final rows = hideZero ? tb.rows.where((r) => r.balance != 0).toList() : tb.rows;
    return _document(
      title: l10n.trialBalanceTitle,
      subtitle: '$modeLabel · ${l10n.asAtDate(tb.asOf)}',
      body: () => [
        _table(
          headers: [l10n.accountCodeLabel, l10n.accountNameLabel, l10n.balanceDebit, l10n.balanceCredit],
          numeric: {2, 3},
          widths: const {0: pw.FixedColumnWidth(50), 2: pw.FixedColumnWidth(90), 3: pw.FixedColumnWidth(90)},
          totalRow: true,
          rows: [
            for (final r in rows) [r.code, r.name, _money(r.debitColumn), _money(r.creditColumn)],
            ['', l10n.totalLabel, Money.format(tb.totalDebit, locale), Money.format(tb.totalCredit, locale)],
          ],
        ),
        _check(tb.isBalanced, l10n.trialBalanceAgrees,
            l10n.trialBalanceDisagrees(Money.format((tb.totalDebit - tb.totalCredit).abs(), locale))),
      ],
    );
  }

  Future<Uint8List> worksheet(WorksheetModel ws) {
    final net = ws.netIncome;
    final netIs = net >= 0 ? (net, 0) : (0, -net);
    final netBs = net >= 0 ? (0, net) : (-net, 0);
    List<String> pairs(List<(int, int)> ps) => [for (final p in ps) ...[_money(p.$1), _money(p.$2)]];
    final groups = [
      l10n.wsTrialBalance,
      l10n.wsAdjustments,
      l10n.wsAdjustedTrialBalance,
      l10n.wsIncomeStatement,
      l10n.wsBalanceSheet,
    ];
    final is_ = ws.incomeStatementTotal, bs = ws.balanceSheetTotal;
    return _document(
      title: l10n.worksheetTitle,
      subtitle: l10n.asAtDate(ws.asOf),
      landscape: true,
      body: () => [
        // Group headings above the Dr/Cr pairs; widths match the table below.
        pw.Row(children: [
          pw.SizedBox(width: 150),
          for (final g in groups)
            pw.Expanded(
              flex: 2,
              child: pw.Text(g, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)),
            ),
        ]),
        pw.SizedBox(height: 2),
        _table(
          fontSize: 7,
          headers: [l10n.accountNameLabel, for (var i = 0; i < 5; i++) ...[l10n.drShort, l10n.crShort]],
          numeric: {for (var i = 1; i <= 10; i++) i},
          // Equal amount columns, so the group headings line up.
          widths: {0: const pw.FixedColumnWidth(150), for (var i = 1; i <= 10; i++) i: const pw.FlexColumnWidth()},
          highlightRows: {for (final (i, r) in ws.rows.indexed) if (r.adjustment != 0) i},
          rows: [
            for (final r in ws.rows)
              [
                '${r.code}  ${r.name}',
                ...pairs([r.trialBalance, r.adjustments, r.adjustedTrialBalance, r.incomeStatement, r.balanceSheet]),
              ],
            [
              l10n.totalLabel,
              ...pairs([ws.trialBalanceTotal, ws.adjustmentsTotal, ws.adjustedTotal, is_, bs]),
            ],
            [net >= 0 ? l10n.netProfit : l10n.netLoss, ...pairs([(0, 0), (0, 0), (0, 0), netIs, netBs])],
            [
              '',
              ...pairs([
                (0, 0),
                (0, 0),
                (0, 0),
                (is_.$1 + netIs.$1, is_.$2 + netIs.$2),
                (bs.$1 + netBs.$1, bs.$2 + netBs.$2),
              ]),
            ],
          ],
        ),
        _check(ws.balances, l10n.worksheetBalances, l10n.worksheetUnbalanced),
      ],
    );
  }

  /// All four statements, each starting on its own page, from the same
  /// [StatementSheets] the screen draws.
  Future<Uint8List> financialStatements(FinancialStatements s, {required CashFlowStatement cashFlow}) {
    final doc = pw.Document(title: '$companyName – ${l10n.statementsTitle}', author: companyName);
    final sheets = StatementSheets(l10n, locale);

    pw.Widget line(SheetLine l) {
      final style = pw.TextStyle(fontSize: 10, fontWeight: l.bold ? pw.FontWeight.bold : null);
      pw.Widget amount(int? v, {bool rules = false}) => pw.Container(
            width: 95,
            padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
            decoration: rules && (l.topRule || l.doubleRule)
                ? pw.BoxDecoration(
                    border: pw.Border(
                      top: l.topRule ? const pw.BorderSide(width: 0.6) : pw.BorderSide.none,
                      bottom: l.doubleRule ? const pw.BorderSide(width: 1.6) : pw.BorderSide.none,
                    ),
                  )
                : null,
            child: pw.Text(v == null ? '' : _statement(v), textAlign: pw.TextAlign.right, style: style),
          );
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
        child: pw.Row(children: [
          pw.SizedBox(width: 14.0 * l.indent),
          pw.Expanded(child: pw.Text(l.label, style: style)),
          amount(l.inner),
          pw.SizedBox(width: 10),
          amount(l.outer, rules: true),
        ]),
      );
    }

    pw.Widget row(SheetRow r) => switch (r) {
          SheetHeading(:final text) => pw.Padding(
              padding: const pw.EdgeInsets.only(top: 8, bottom: 2),
              child: pw.Text(text, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
            ),
          SheetLine l => line(l),
          SheetGap() => pw.SizedBox(height: 6),
          SheetCheck(:final ok, :final text) => _check(ok, text, text),
        };

    for (final sheet in [
      sheets.profitOrLoss(s),
      sheets.changesInEquity(s),
      sheets.financialPosition(s),
      sheets.cashFlows(cashFlow),
    ]) {
      doc.addPage(pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(48),
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Text(companyName, textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
            pw.Text(sheet.title, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 12)),
            pw.Text(sheet.period, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 9, color: _grey)),
            pw.SizedBox(height: 12),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text('RM', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
            ),
            pw.Divider(thickness: 0.6),
          ],
        ),
        build: (_) => [for (final r in sheet.rows) row(r)],
      ));
    }
    return doc.save();
  }

  /// The ledger as a running-balance table, or as a T-account when [tAccount].
  Future<Uint8List> ledger(
    LedgerModel ledger,
    AccountModel account, {
    required DateTime from,
    required DateTime to,
    bool tAccount = false,
  }) =>
      _document(
        title: '${l10n.ledgerTitle}: ${account.code} ${account.name}',
        subtitle: l10n.fiscalYearRange(from, to),
        body: () => tAccount ? [_tAccount(ledger, from: from, to: to)] : [
          _table(
            headers: [
              l10n.entryDateLabel,
              l10n.entryNoLabel,
              l10n.explanationLabel,
              l10n.balanceDebit,
              l10n.balanceCredit,
              l10n.balanceLabel,
            ],
            numeric: {3, 4, 5},
            widths: const {
              0: pw.FixedColumnWidth(62),
              1: pw.FixedColumnWidth(50),
              3: pw.FixedColumnWidth(70),
              4: pw.FixedColumnWidth(70),
              5: pw.FixedColumnWidth(85),
            },
            totalRow: true,
            rows: [
              [_date(from), '', l10n.balanceBroughtForward, '', '', _balance(ledger.openingBalance)],
              for (final l in ledger.lines)
                [_date(l.date), formatEntryNo(l.entryNo), l.description, _money(l.debit), _money(l.credit), _balance(l.balance)],
              [
                _date(to),
                '',
                l10n.balanceCarriedDown,
                Money.format(ledger.periodDebit, locale),
                Money.format(ledger.periodCredit, locale),
                _balance(ledger.closingBalance),
              ],
            ],
          ),
        ],
      );

  /// Dr | Cr halves, each Date | Particulars | Folio | Amount, balanced off.
  pw.Widget _tAccount(LedgerModel ledger, {required DateTime from, required DateTime to}) {
    final t = TAccountModel.fromLedger(
      ledger,
      from: from,
      to: to,
      balanceBd: l10n.balanceBd,
      balanceCd: l10n.balanceCd,
      sundries: l10n.sundries,
      folio: formatEntryNo,
    );
    final rows = t.debits.length > t.credits.length ? t.debits.length : t.credits.length;
    List<String> half(List<TAccountItem> items, int i) => i < items.length
        ? [_date(items[i].date), items[i].particulars, items[i].folio ?? '', Money.format(items[i].amount, locale)]
        : ['', '', '', ''];
    final total = Money.format(t.total, locale);
    final (bdDebit, bd) = t.broughtDown;
    final bdRow = bd == null
        ? null
        : [
            ...(bdDebit ? [_date(bd.date), bd.particulars, '', Money.format(bd.amount, locale)] : ['', '', '', '']),
            ...(bdDebit ? ['', '', '', ''] : [_date(bd.date), bd.particulars, '', Money.format(bd.amount, locale)]),
          ];
    const w = pw.FixedColumnWidth(58), f = pw.FixedColumnWidth(40), a = pw.FixedColumnWidth(62);
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      pw.Row(children: [
        pw.Expanded(child: pw.Text(l10n.balanceDebit, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold))),
        pw.Expanded(
          child: pw.Text(l10n.balanceCredit,
              textAlign: pw.TextAlign.right, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
        ),
      ]),
      pw.SizedBox(height: 2),
      _table(
        headers: [
          for (var i = 0; i < 2; i++) ...[l10n.entryDateLabel, l10n.particularsLabel, l10n.folioLabel, l10n.amountLabel],
        ],
        numeric: {3, 7},
        widths: const {0: w, 2: f, 3: a, 4: w, 6: f, 7: a},
        fontSize: 8,
        rows: [
          for (var i = 0; i < rows; i++) [...half(t.debits, i), ...half(t.credits, i)],
          ['', '', '', total, '', '', '', total],
          if (bdRow != null) bdRow,
        ],
      ),
    ]);
  }

  /// The general journal in the study-guide layout: Date | Particulars |
  /// Folio | Debit | Credit, credit lines indented, then the explanation.
  Future<Uint8List> journal(List<JournalEntryModel> entries, {required String subtitle}) => _document(
        title: l10n.journalTitle,
        subtitle: subtitle,
        body: () => [
          _table(
            headers: [l10n.entryDateLabel, l10n.particularsLabel, l10n.folioLabel, l10n.balanceDebit, l10n.balanceCredit],
            numeric: {3, 4},
            widths: const {
              0: pw.FixedColumnWidth(62),
              2: pw.FixedColumnWidth(40),
              3: pw.FixedColumnWidth(75),
              4: pw.FixedColumnWidth(75),
            },
            rows: [
              for (final e in entries) ...[
                for (final (i, l) in e.linesDebitFirst.indexed)
                  [
                    i == 0 ? _date(e.date) : '',
                    '${l.isDebit ? '' : '      '}${l.accountName}',
                    l.accountCode,
                    _money(l.debit),
                    _money(l.credit),
                  ],
                [
                  '',
                  '      (${[
                    e.description,
                    if (e.reference != null) e.reference,
                    e.entryNo == null ? l10n.statusDraft : formatEntryNo(e.entryNo!),
                  ].join(' · ')})',
                  '',
                  '',
                  '',
                ],
              ],
            ],
          ),
        ],
      );
}

extension ShopReportsPdf on ReportPdf {
  /// One month's sales: totals, best sellers, payments, days.
  /// [paymentLabel] turns a row into its display name (translated kinds).
  Future<Uint8List> salesReport(
    SalesReportModel r, {
    required String period,
    required String Function(({String methodId, String name, PaymentKind? kind, int amount})) paymentLabel,
  }) {
    String rm(int c) => Money.format(c, locale);
    return _shopDocument(l10n.salesReportTitle, period, [
      _shopTable([l10n.salesReportTitle, 'RM'], [
        [l10n.rpSalesCount, '${r.count}'],
        [l10n.subtotalLabel, rm(r.gross)],
        if (r.discounts > 0) [l10n.discountLabel, rm(-r.discounts)],
        [l10n.rpNetSales, rm(r.net)],
        if (r.refunds > 0) [l10n.rpRefunds, rm(-r.refunds)],
        [l10n.rpKept, rm(r.kept)],
        [l10n.rpAverage, rm(r.average)],
      ]),
      _shopTable([l10n.rpBestSellers, l10n.qtyLabel, 'RM'], [
        for (final p in r.byProduct) [p.name, '${p.qty}', rm(p.amount)],
      ]),
      _shopTable([l10n.rpByPayment, 'RM'], [
        for (final p in r.byPayment) [paymentLabel(p), rm(p.amount)],
      ]),
      _shopTable([l10n.rpByDay, l10n.rpSalesCount, 'RM'], [
        for (final d in r.byDay) [DateFormat.yMMMEd(locale).format(d.date), '${d.count}', rm(d.net)],
      ]),
    ]);
  }

  /// One month's spending by category: (label, amount, count) rows.
  Future<Uint8List> spendingReport(List<(String, int, int)> rows, {required String period, required int total}) =>
      _shopDocument(l10n.spendingReportTitle, period, [
        _shopTable([l10n.spendByCategory, '#', 'RM'], [
          for (final (label, amount, count) in rows) [label, '$count', Money.format(amount, locale)],
          [l10n.totalLabel, '', Money.format(total, locale)],
        ]),
      ]);

  Future<Uint8List> _shopDocument(String title, String period, List<pw.Widget> sections) => _document(
        title: title,
        subtitle: period,
        body: () => [for (final s in sections) pw.Padding(padding: const pw.EdgeInsets.only(bottom: 14), child: s)],
      );

  /// First column text, the rest numbers.
  pw.Widget _shopTable(List<String> headers, List<List<String>> rows) => _table(
        headers: headers,
        rows: rows,
        numeric: {for (var i = 1; i < headers.length; i++) i},
        widths: {for (var i = 1; i < headers.length; i++) i: const pw.FixedColumnWidth(80)},
      );
}

/// File-name friendly: `Trial Balance 2026-12-31.pdf`.
String pdfFileName(String title, DateTime date) =>
    '${title.replaceAll(RegExp(r'[^\w\s-]'), '').trim()} ${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}.pdf';
