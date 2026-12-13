import 'package:decimal/decimal.dart';
import 'package:eazy_accounting/core/audit/audit_log.dart';
import 'package:eazy_accounting/core/auth/permissions.dart';
import 'package:eazy_accounting/core/auth/session.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/accounting/application/accounting_service.dart';
import 'package:eazy_accounting/features/accounting/data/in_memory_ledger_repository.dart';
import 'package:eazy_accounting/features/accounting/domain/account.dart';
import 'package:eazy_accounting/features/accounting/domain/journal.dart';
import 'package:eazy_accounting/features/accounting/domain/ledger_repository.dart';
import 'package:flutter_test/flutter_test.dart';

Money rm(String v) => Money(Decimal.parse(v));

void main() {
  late InMemoryLedgerRepository ledger;
  late AccountingService service;
  late AppSession owner;
  late AppSession manager;
  var n = 0;
  String k() => 'key-${n++}';

  setUp(() async {
    ledger = InMemoryLedgerRepository(audit: InMemoryAuditLog());
    service = AccountingService(
      ledger: ledger,
      policy: PermissionPolicy.defaults,
      clock: () => DateTime(2026, 12, 13, 12),
    );
    final auth = DemoAuthRepository();
    owner = await auth.signInAsDemo(Role.owner);
    manager = await auth.signInAsDemo(Role.manager);
  });

  Future<String> id(String code) async => (await ledger.accountByCode(code)).id;

  group('chart of accounts', () {
    test('adds an account with type and side from its kind', () async {
      final a = await service.addAccount(
          actor: owner, code: '6850', name: 'Music Licence', subtype: AccountSubtype.operatingExpense,
          cashFlowCategory: CashFlowCategory.operating);
      expect(a.type, AccountType.expense);
      expect(a.normalBalance, NormalBalance.debit);
      expect((await ledger.accountByCode('6850')).name, 'Music Licence');
    });

    test('refuses duplicate codes, wrong ranges and managers', () async {
      Future<void> add(AppSession who, String code, AccountSubtype s) => service.addAccount(
          actor: who, code: code, name: 'X', subtype: s, cashFlowCategory: CashFlowCategory.operating);
      await expectLater(add(owner, '6000', AccountSubtype.operatingExpense), throwsA(isA<LedgerException>()));
      await expectLater(add(owner, '1999', AccountSubtype.operatingExpense), throwsA(isA<LedgerException>()));
      await expectLater(add(manager, '6851', AccountSubtype.operatingExpense), throwsA(isA<LedgerException>()));
    });

    test('system accounts can be renamed but not deactivated', () async {
      final cash = await ledger.accountByCode('1000');
      await service.renameAccount(actor: owner, accountId: cash.id, name: 'Till Cash');
      expect((await ledger.accountByCode('1000')).name, 'Till Cash');
      await expectLater(service.setAccountActive(actor: owner, accountId: cash.id, active: false),
          throwsA(isA<LedgerException>()));
    });

    test('an account with a balance cannot be deactivated', () async {
      final petty = await ledger.accountByCode('1010');
      await service.postManual(actor: owner, date: DateTime(2026, 12, 1), description: 'Top up petty cash',
          lines: [
            JournalLineInput(accountId: petty.id, debit: rm('100.00')),
            JournalLineInput(accountId: await id('1100'), credit: rm('100.00')),
          ], idempotencyKey: k());
      await expectLater(service.setAccountActive(actor: owner, accountId: petty.id, active: false),
          throwsA(isA<LedgerException>()));
      final fuel = await ledger.accountByCode('6410');
      await service.setAccountActive(actor: owner, accountId: fuel.id, active: false);
      expect((await ledger.accountByCode('6410')).isActive, isFalse);
    });
  });

  group('journals', () {
    test('manual entries need the permission and post once per key', () async {
      final lines = [
        JournalLineInput(accountId: await id('6500'), debit: rm('250.00')),
        JournalLineInput(accountId: await id('1000'), credit: rm('250.00')),
      ];
      await expectLater(
          service.postManual(actor: manager, date: DateTime(2026, 12, 2), description: 'Fix fryer',
              lines: lines, idempotencyKey: 'a'),
          throwsA(isA<LedgerException>()));
      final e1 = await service.postManual(
          actor: owner, date: DateTime(2026, 12, 2), description: 'Fix fryer', lines: lines, idempotencyKey: 'a');
      final e2 = await service.postManual(
          actor: owner, date: DateTime(2026, 12, 2), description: 'Fix fryer', lines: lines, idempotencyKey: 'a');
      expect(e2.id, e1.id);
      expect(e1.source, JournalSource.manual);
      final r = await service.reverse(
          actor: owner, entryId: e1.id, date: DateTime(2026, 12, 3), reason: 'Wrong account', idempotencyKey: k());
      expect(r.reversesEntryId, e1.id);
      expect((await ledger.trialBalance(DateTime(2026, 12, 31))).rows, isEmpty);
    });

    test('opening balances post one entry with the difference to opening balance equity', () async {
      final entry = await service.postOpeningBalances(
        actor: owner,
        date: DateTime(2026, 11, 30),
        balances: {
          await id('1100'): rm('12000.00'),
          await id('1500'): rm('8000.00'),
          await id('2600'): rm('-5000.00'),
        },
        idempotencyKey: k(),
      );
      expect(entry.source, JournalSource.opening);
      final tb = await ledger.trialBalance(DateTime(2026, 11, 30));
      expect(tb.isBalanced, isTrue);
      final equity = tb.rows.singleWhere((r) => r.account.code == '3900');
      expect(equity.credit, rm('15000.00'));
    });
  });

  group('period close', () {
    setUp(() async {
      await service.postManual(actor: owner, date: DateTime(2026, 6, 1), description: 'Capital', lines: [
        JournalLineInput(accountId: await id('1100'), debit: rm('10000.00')),
        JournalLineInput(accountId: await id('3000'), credit: rm('10000.00')),
      ], idempotencyKey: k());
      await service.postManual(actor: owner, date: DateTime(2026, 7, 1), description: 'Catering', lines: [
        JournalLineInput(accountId: await id('1100'), debit: rm('3000.00')),
        JournalLineInput(accountId: await id('4200'), credit: rm('3000.00')),
      ], idempotencyKey: k());
      await service.postManual(actor: owner, date: DateTime(2026, 7, 2), description: 'Rent', lines: [
        JournalLineInput(accountId: await id('6000'), debit: rm('1200.00')),
        JournalLineInput(accountId: await id('1100'), credit: rm('1200.00')),
      ], idempotencyKey: k());
    });

    test('locking stops posting on or before the date', () async {
      await service.lockThrough(actor: owner, date: DateTime(2026, 6, 30));
      await expectLater(
          service.postManual(actor: owner, date: DateTime(2026, 6, 30), description: 'Late', lines: [
            JournalLineInput(accountId: await id('6000'), debit: rm('1.00')),
            JournalLineInput(accountId: await id('1100'), credit: rm('1.00')),
          ], idempotencyKey: k()),
          throwsA(isA<LedgerException>()));
      await expectLater(service.lockThrough(actor: manager, date: DateTime(2026, 7, 31)),
          throwsA(isA<LedgerException>()));
    });

    test('year-end close moves profit to retained earnings and locks the year', () async {
      final yearEnd = DateTime(2026, 7, 31);
      final entry = await service.closeYear(actor: owner, yearEnd: yearEnd);
      expect(entry!.source, JournalSource.closing);
      final tb = await ledger.trialBalance(yearEnd);
      expect(tb.rows.map((r) => r.account.code), ['1100', '3000', '3200']);
      expect(tb.rows.last.credit, rm('1800.00'));
      expect(await ledger.lockedThrough(), DateTime(2026, 7, 31));
      final books = await service.books();
      expect(books.profitAndLoss(from: DateTime(2026, 1, 1), to: yearEnd).profit, rm('1800.00'),
          reason: 'the closing entry is left out of profit or loss');
      expect(books.balanceSheet(asOf: yearEnd).isBalanced, isTrue);
    });
  });
}
