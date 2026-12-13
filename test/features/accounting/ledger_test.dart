import 'package:eazy_accounting/core/audit/audit_log.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/accounting/data/demo_ledger_seed.dart';
import 'package:eazy_accounting/features/accounting/data/in_memory_ledger_repository.dart';
import 'package:eazy_accounting/features/accounting/domain/journal.dart';
import 'package:eazy_accounting/features/accounting/domain/ledger_repository.dart';
import 'package:flutter_test/flutter_test.dart';

Money rm(String v) => Money.parse(v);

void main() {
  late InMemoryAuditLog audit;
  late InMemoryLedgerRepository ledger;
  final day = DateTime(2026, 12, 13);
  const actor = 'user-1';

  setUp(() {
    DateTime clock() => DateTime(2026, 12, 13, 10);
    audit = InMemoryAuditLog(clock: clock);
    ledger = InMemoryLedgerRepository(audit: audit, clock: clock);
  });

  String id(String code) => ledger.accountByCodeSync(code).id;

  JournalDraft cashSale(String amount) => JournalDraft(
        date: day,
        description: 'Cash sale',
        lines: [
          JournalLineInput(accountId: id('1000'), debit: rm(amount)),
          JournalLineInput(accountId: id('4000'), credit: rm(amount)),
        ],
      );

  group('validation', () {
    test('rejects an unbalanced entry', () async {
      final draft = JournalDraft(date: day, description: 'Bad', lines: [
        JournalLineInput(accountId: id('1000'), debit: rm('10.00')),
        JournalLineInput(accountId: id('4000'), credit: rm('9.99')),
      ]);
      await expectLater(
        ledger.post(draft, idempotencyKey: 'k', actorId: actor),
        throwsA(isA<LedgerException>()
            .having((e) => e.problems, 'problems', [JournalProblem.unbalanced])),
      );
      expect(await ledger.entries(), isEmpty);
    });

    test('flags each kind of bad line', () {
      final accounts = {
        for (final a in [ledger.accountByCodeSync('1000')]) a.id: a,
      };
      List<JournalProblem> check(List<JournalLineInput> lines,
              {String description = 'x'}) =>
          validateJournal(
              JournalDraft(date: day, description: description, lines: lines),
              accounts);
      final cash = id('1000');

      expect(check([JournalLineInput(accountId: cash, debit: rm('1'))]),
          contains(JournalProblem.tooFewLines));
      expect(
          check([
            JournalLineInput(accountId: cash, debit: rm('1'), credit: rm('1')),
            JournalLineInput(accountId: cash),
          ]),
          containsAll([JournalProblem.lineBothSides, JournalProblem.lineEmpty]));
      expect(
          check([
            JournalLineInput(accountId: cash, debit: rm('-1')),
            JournalLineInput(accountId: cash, credit: rm('-1')),
          ]),
          contains(JournalProblem.negativeAmount));
      expect(
          check([
            JournalLineInput(accountId: cash, debit: rm('1.005')),
            JournalLineInput(accountId: cash, credit: rm('1.005')),
          ]),
          contains(JournalProblem.tooManyDecimals));
      expect(
          check([
            JournalLineInput(accountId: 'nope', debit: rm('1')),
            JournalLineInput(accountId: cash, credit: rm('1')),
          ]),
          contains(JournalProblem.unknownAccount));
      expect(
          check([
            JournalLineInput(accountId: cash, debit: rm('1')),
            JournalLineInput(accountId: cash, credit: rm('1')),
          ], description: '  '),
          [JournalProblem.missingDescription]);
    });
  });

  group('posting', () {
    test('posts a balanced entry with sequential numbers', () async {
      final a = await ledger.post(cashSale('12.90'), idempotencyKey: 'a', actorId: actor);
      final b = await ledger.post(cashSale('8.50'), idempotencyKey: 'b', actorId: actor);
      expect(a.entryNo, 1);
      expect(b.entryNo, 2);
      expect(a.totalDebit, rm('12.90'));
      expect(a.totalCredit, rm('12.90'));
      expect(audit.events.where((e) => e.action == 'journal.posted'), hasLength(2));
    });

    test('retrying with the same idempotency key posts once', () async {
      final first = await ledger.post(cashSale('12.90'), idempotencyKey: 'same', actorId: actor);
      final retry = await ledger.post(cashSale('12.90'), idempotencyKey: 'same', actorId: actor);
      expect(retry.id, first.id);
      expect(await ledger.entries(), hasLength(1));
    });

    test('rejects posting into a locked period', () async {
      await ledger.lockThrough(DateTime(2026, 11, 30), actorId: actor);
      final late = JournalDraft(
          date: DateTime(2026, 11, 30),
          description: 'Back-dated',
          lines: cashSale('5.00').lines);
      await expectLater(
        ledger.post(late, idempotencyKey: 'x', actorId: actor),
        throwsA(isA<LedgerException>()
            .having((e) => e.code, 'code', LedgerErrorCode.periodClosed)),
      );
      // December is still open.
      await ledger.post(cashSale('5.00'), idempotencyKey: 'y', actorId: actor);
    });

    test('a locked period cannot be moved backwards', () async {
      await ledger.lockThrough(DateTime(2026, 11, 30), actorId: actor);
      expect(() => ledger.lockThrough(DateTime(2026, 10, 31), actorId: actor),
          throwsA(isA<LedgerException>()));
    });
  });

  group('reversal', () {
    test('creates a mirror entry and links both ways', () async {
      final original = await ledger.post(cashSale('20.00'), idempotencyKey: 'o', actorId: actor);
      final reversal = await ledger.reverse(original.id,
          date: day, reason: 'Keyed twice', idempotencyKey: 'r', actorId: actor);

      expect(reversal.reversesEntryId, original.id);
      expect(reversal.source, JournalSource.reversal);
      expect(reversal.lines.first.credit, rm('20.00'));
      expect(reversal.lines.last.debit, rm('20.00'));

      final entries = await ledger.entries();
      expect(entries.firstWhere((e) => e.id == original.id).reversedByEntryId,
          reversal.id);

      final cash = (await ledger.balances(asOf: day))
          .firstWhere((b) => b.account.code == '1000');
      expect(cash.net, Money.zero);
    });

    test('cannot reverse twice', () async {
      final original = await ledger.post(cashSale('20.00'), idempotencyKey: 'o', actorId: actor);
      await ledger.reverse(original.id,
          date: day, reason: 'x', idempotencyKey: 'r1', actorId: actor);
      expect(
        () => ledger.reverse(original.id,
            date: day, reason: 'x', idempotencyKey: 'r2', actorId: actor),
        throwsA(isA<LedgerException>()
            .having((e) => e.code, 'code', LedgerErrorCode.alreadyReversed)),
      );
    });

    test('entries from other modules are not reversible here', () async {
      final sale = await ledger.post(
          JournalDraft(
              date: day,
              description: 'POS sale',
              source: JournalSource.sale,
              lines: cashSale('9.90').lines),
          idempotencyKey: 's',
          actorId: actor);
      expect(
        () => ledger.reverse(sale.id,
            date: day, reason: 'x', idempotencyKey: 'r', actorId: actor),
        throwsA(isA<LedgerException>()
            .having((e) => e.code, 'code', LedgerErrorCode.notReversible)),
      );
    });

    test('requires a reason', () async {
      final original = await ledger.post(cashSale('1.00'), idempotencyKey: 'o', actorId: actor);
      expect(
        () => ledger.reverse(original.id,
            date: day, reason: ' ', idempotencyKey: 'r', actorId: actor),
        throwsA(isA<LedgerException>()),
      );
    });
  });

  group('trial balance', () {
    test('balances after the demo seed and lists debit/credit columns', () async {
      seedDemoLedger(ledger, today: day);
      final tb = await ledger.trialBalance(day);

      expect(tb.isBalanced, isTrue);
      expect(tb.totalDebit, rm('60000.00'));

      final bank = tb.rows.firstWhere((r) => r.account.code == '1100');
      // 60,000 − 18,450 − 3,280 − 9,000 − 4,500 − 300
      expect(bank.debit, rm('24470.00'));
      final capital = tb.rows.firstWhere((r) => r.account.code == '3000');
      expect(capital.credit, rm('60000.00'));
      expect(tb.rows.any((r) => r.account.code == '4000'), isFalse,
          reason: 'zero-balance accounts are left out');
    });

    test('seeding twice does not double the entries', () async {
      seedDemoLedger(ledger, today: day);
      seedDemoLedger(ledger, today: day);
      expect(await ledger.entries(), hasLength(6));
    });

    test('balances respect the date range', () async {
      await ledger.post(
          JournalDraft(
              date: DateTime(2026, 12, 1),
              description: 'Earlier sale',
              lines: cashSale('100.00').lines),
          idempotencyKey: 'early',
          actorId: actor);
      await ledger.post(cashSale('30.00'), idempotencyKey: 'today', actorId: actor);

      final todayOnly = await ledger.balances(asOf: day, from: day);
      expect(todayOnly.firstWhere((b) => b.account.code == '4000').normalBalance,
          rm('30.00'));
      final all = await ledger.balances(asOf: day);
      expect(all.firstWhere((b) => b.account.code == '4000').normalBalance,
          rm('130.00'));
    });
  });
}
