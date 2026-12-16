import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:upsi_accounting/app/model/account/account_model.dart';
import 'package:upsi_accounting/app/model/journal/journal_entry_model.dart';
import 'package:upsi_accounting/app/model/report/report_models.dart';
import 'package:upsi_accounting/app/model/report/statement_models.dart';
import 'package:upsi_accounting/app/model/sales/sales_models.dart';
import 'package:upsi_accounting/app/utils/report_pdf.dart';
import 'package:upsi_accounting/l10n/gen/app_localizations.dart';

import '../viewmodel/journal_view_models_test.dart' show entry;
import 'statement_models_test.dart' show adjustedRows, tb, unadjustedRows;

void expectPdf(Uint8List bytes) {
  expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
  expect(bytes.length, greaterThan(1000));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The app gets these from flutter_localizations; plain tests must load them.
  setUpAll(initializeDateFormatting);

  for (final lang in ['en', 'ms']) {
    group('ReportPdf ($lang)', () {
      late ReportPdf pdf;
      setUpAll(() async {
        pdf = ReportPdf(
          l10n: lookupAppLocalizations(Locale(lang)),
          locale: lang,
          companyName: 'Kedai Ali',
          // The real app fonts, from the asset bundle.
          theme: await ReportPdf.loadTheme(),
          printedAt: DateTime(2027, 1, 5, 9, 30),
        );
      });

      test('trial balance', () async => expectPdf(await pdf.trialBalance(tb(adjustedRows), modeLabel: 'Adjusted')));

      test('worksheet (landscape)', () async =>
          expectPdf(await pdf.worksheet(WorksheetModel(unadjusted: tb(unadjustedRows), adjusted: tb(adjustedRows)))));

      test('four financial statements', () async => expectPdf(await pdf.financialStatements(
            FinancialStatements(adjusted: tb(adjustedRows), opening: tb(const [], DateTime(2025, 12, 31))),
            cashFlow: CashFlowStatement(
              from: DateTime(2026),
              to: DateTime(2026, 12, 31),
              openingCash: 0,
              closingCash: 1000,
              lines: [
                const CashFlowLine(
                  accountId: 'c',
                  code: '3000',
                  name: 'Capital',
                  subtype: AccountSubtype.capital,
                  activity: CashFlowActivity.financing,
                  amount: 1000,
                ),
              ],
            ),
          )));

      test('ledger', () async {
        const cash = AccountModel(
            id: '1', code: '1000', name: 'Cash', type: AccountType.asset, normalBalance: BalanceSide.debit);
        final ledger = LedgerModel(openingBalance: 0, closingBalance: 1000, lines: [
          LedgerLine(
            entryId: 'e',
            entryNo: 1,
            date: DateTime(2026, 1, 2),
            description: 'Capital',
            type: EntryType.general,
            debit: 1000,
            credit: 0,
            balance: 1000,
          ),
        ]);
        expectPdf(await pdf.ledger(ledger, cash, from: DateTime(2026), to: DateTime(2026, 12, 31)));
        expectPdf(await pdf.ledger(ledger, cash, from: DateTime(2026), to: DateTime(2026, 12, 31), tAccount: true));
      });

      test('sales and spending reports', () async {
        final r = SalesReportModel.fromJson({
          'count': 2,
          'gross': 20,
          'discounts': 1,
          'net': 19,
          'refunds': 0,
          'by_product': [
            {'product_id': 'b', 'name': 'Beef Burger', 'qty': 3, 'amount': 18},
          ],
          'by_payment': [
            {'payment_method_id': 'm', 'name': 'Cash', 'kind': 'cash', 'amount': 19},
          ],
          'by_day': [
            {'date': '2026-12-15', 'count': 2, 'net': 19},
          ],
        }, from: DateTime(2026, 12), to: DateTime(2026, 12, 31));
        expectPdf(await pdf.salesReport(r, period: 'December 2026', paymentLabel: (p) => p.name));
        expectPdf(await pdf.spendingReport([('Rent', 80000, 1), ('Electricity', 18040, 2)], period: 'December 2026', total: 98040));
      });

      test('journal, many entries over several pages', () async {
        final entries = [
          for (var i = 0; i < 80; i++) entry('e$i', no: i + 1, date: DateTime(2026, 1, 1).add(Duration(days: i))),
          entry('draft', status: EntryStatus.draft),
        ];
        expectPdf(await pdf.journal(entries, subtitle: 'All'));
      });
    });
  }

  test('also works with the built-in PDF font', () async {
    final pdf = ReportPdf(
      l10n: lookupAppLocalizations(const Locale('en')),
      locale: 'en',
      companyName: 'X',
      theme: pw.ThemeData.base(),
    );
    expectPdf(await pdf.trialBalance(TrialBalanceModel(asOf: DateTime(2026)), modeLabel: 'Adjusted'));
  });

  test('file names are safe', () {
    expect(pdfFileName('Trial Balance', DateTime(2026, 3, 5)), 'Trial Balance 2026-03-05.pdf');
    expect(pdfFileName('Lejar Am: 1000/x', DateTime(2026, 12, 31)), 'Lejar Am 1000x 2026-12-31.pdf');
  });
}
