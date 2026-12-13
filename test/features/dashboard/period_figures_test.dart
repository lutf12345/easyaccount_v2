import 'package:decimal/decimal.dart';
import 'package:eazy_accounting/core/audit/audit_log.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/accounting/data/in_memory_ledger_repository.dart';
import 'package:eazy_accounting/features/accounting/domain/journal.dart';
import 'package:eazy_accounting/features/dashboard/domain/period_figures.dart';
import 'package:flutter_test/flutter_test.dart';

Money rm(String v) => Money.parse(v);

void main() {
  final day = DateTime(2026, 12, 13);
  late InMemoryLedgerRepository ledger;
  var n = 0;

  setUp(() => ledger = InMemoryLedgerRepository(audit: InMemoryAuditLog()));

  Future<void> post(String dr, String cr, String amount) async {
    await ledger.post(
      JournalDraft(date: day, description: 'test', lines: [
        JournalLineInput(
            accountId: ledger.accountByCodeSync(dr).id, debit: rm(amount)),
        JournalLineInput(
            accountId: ledger.accountByCodeSync(cr).id, credit: rm(amount)),
      ]),
      idempotencyKey: 'k${n++}',
      actorId: 'u',
    );
  }

  Future<PeriodFigures> figures() async =>
      PeriodFigures.fromBalances(await ledger.balances(asOf: day, from: day));

  test('no activity gives zeros and no percentages', () async {
    final f = await figures();
    expect(f.netRevenue, Money.zero);
    expect(f.netProfit, Money.zero);
    expect(f.foodCostPercent, isNull);
    expect(f.profitMarginPercent, isNull);
  });

  test('gross profit, net profit, food cost and margin', () async {
    await post('1000', '4000', '1000.00'); // food sales
    await post('1000', '4100', '200.00'); // beverage sales
    await post('4800', '1000', '50.00'); // discount given (contra revenue)
    await post('5000', '1300', '345.00'); // food COGS
    await post('5010', '1310', '40.00'); // beverage COGS
    await post('6000', '1100', '300.00'); // rent
    await post('6700', '1110', '15.00'); // card fees
    await post('1100', '7000', '25.00'); // other income
    await post('3100', '1100', '500.00'); // drawings: not an expense

    final f = await figures();
    expect(f.netRevenue, rm('1150.00')); // 1000 + 200 − 50
    expect(f.costOfSales, rm('385.00'));
    expect(f.grossProfit, rm('765.00'));
    expect(f.expenses, rm('315.00'));
    expect(f.netProfit, rm('475.00')); // 765 − 315 + 25
    expect(f.foodCostPercent, Decimal.parse('34.5')); // 345 / 1000
    expect(f.profitMarginPercent, Decimal.parse('41.3')); // 475 / 1150
  });

  test('a loss shows as a negative net profit', () async {
    await post('6000', '1100', '4500.00');
    final f = await figures();
    expect(f.netProfit, rm('-4500.00'));
    expect(f.profitMarginPercent, isNull);
  });
}
