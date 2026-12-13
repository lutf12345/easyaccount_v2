import 'package:eazy_accounting/core/audit/audit_log.dart';
import 'package:eazy_accounting/core/auth/permissions.dart';
import 'package:eazy_accounting/core/auth/session.dart';
import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/accounting/data/in_memory_ledger_repository.dart';
import 'package:eazy_accounting/features/expenses/application/expense_service.dart';
import 'package:eazy_accounting/features/expenses/data/in_memory_expense_repository.dart';
import 'package:eazy_accounting/features/expenses/domain/expense.dart';
import 'package:flutter_test/flutter_test.dart';

Money rm(String v) => Money.parse(v);

void main() {
  final sessions = DemoAuthRepository().demoSessions;
  final owner = sessions.firstWhere((s) => s.role == Role.owner);
  final manager = sessions.firstWhere((s) => s.role == Role.manager);
  final cashier = sessions.firstWhere((s) => s.role == Role.cashier);
  final today = DateTime(2026, 12, 13);

  late InMemoryLedgerRepository ledger;
  late InMemoryExpenseRepository repo;
  late ExpenseService service;
  late PermissionPolicy policy;
  var n = 0;
  String k() => 'k${n++}';

  setUp(() {
    DateTime clock() => DateTime(2026, 12, 13, 15);
    final audit = InMemoryAuditLog(clock: clock);
    ledger = InMemoryLedgerRepository(audit: audit, clock: clock);
    repo = InMemoryExpenseRepository();
    policy = PermissionPolicy.defaults();
    service = ExpenseService(
        ledger: ledger, expenses: repo, audit: audit, clock: clock, policy: () => policy);
  });

  Future<ExpenseCategory> category(String name) async =>
      (await repo.categories()).firstWhere((c) => c.name == name);

  Future<ExpenseInput> input({
    String name = 'TNB electricity bill',
    String categoryName = 'Electricity',
    String amount = '845.60',
    DateTime? date,
    ExpensePaidFrom paidFrom = ExpensePaidFrom.bank,
  }) async =>
      ExpenseInput(
        name: name,
        categoryId: (await category(categoryName)).id,
        amount: rm(amount),
        date: date ?? today,
        paidFrom: paidFrom,
        supplierName: 'Tenaga Nasional',
        description: '',
      );

  Future<Map<String, List<Money>>> journal(String entryId) async {
    final codes = {for (final a in await ledger.accounts()) a.id: a.code};
    final e = (await ledger.entries()).firstWhere((e) => e.id == entryId);
    return {for (final l in e.lines) codes[l.accountId]!: [l.debit, l.credit]};
  }

  test('default categories map to the right expense accounts', () async {
    final cats = {for (final c in await repo.categories()) c.name: c.accountCode};
    expect(cats, {
      'Ingredients': '5000',
      'Rent': '6000',
      'Electricity': '6100',
      'Water': '6110',
      'Salaries': '6200',
      'Packaging': '6600',
      'Transportation': '6400',
      'Maintenance': '6500',
      'Marketing': '6300',
      'Miscellaneous': '6990',
    });
  });

  test('a manager submits; it waits for approval and posts nothing', () async {
    final e = await service.submit(actor: manager, input: await input(), idempotencyKey: k());
    expect(e.expenseNo, 'E-000001');
    expect(e.status, ExpenseStatus.pendingApproval);
    expect(e.journalEntryId, isNull);
    expect(await ledger.entries(), isEmpty);
  });

  test('owner approval posts Dr expense / Cr paid-from account', () async {
    final e = await service.submit(actor: manager, input: await input(), idempotencyKey: k());
    final approved = await service.approve(actor: owner, expenseId: e.id, idempotencyKey: k());
    expect(approved.status, ExpenseStatus.approved);
    expect(approved.approvedBy, owner.user.id);
    final j = await journal(approved.journalEntryId!);
    expect(j['6100'], [rm('845.60'), Money.zero]);
    expect(j['1100'], [Money.zero, rm('845.60')]);
  });

  test('paid in cash credits Cash; unpaid credits Accounts Payable', () async {
    final cash = await service.submit(
        actor: owner,
        input: await input(categoryName: 'Packaging', paidFrom: ExpensePaidFrom.cash, amount: '120.00'),
        approveNow: true,
        idempotencyKey: k());
    expect((await journal(cash.journalEntryId!))['1000'], [Money.zero, rm('120.00')]);

    final owed = await service.submit(
        actor: owner,
        input: await input(categoryName: 'Maintenance', paidFrom: ExpensePaidFrom.unpaid, amount: '350.00'),
        approveNow: true,
        idempotencyKey: k());
    final j = await journal(owed.journalEntryId!);
    expect(j['6500'], [rm('350.00'), Money.zero]);
    expect(j['2000'], [Money.zero, rm('350.00')]);
  });

  test('two approvals at once post the expense once', () async {
    final e = await service.submit(actor: manager, input: await input(), idempotencyKey: k());
    final results = await Future.wait([
      service.approve(actor: owner, expenseId: e.id, idempotencyKey: k())
          .then<Object>((x) => x, onError: (Object err) => err),
      service.approve(actor: owner, expenseId: e.id, idempotencyKey: k())
          .then<Object>((x) => x, onError: (Object err) => err),
    ]);
    expect(results.whereType<Expense>(), hasLength(1));
    expect(results.whereType<ExpenseException>(), hasLength(1));
    expect(await ledger.entries(), hasLength(1));
  });

  test('approving needs expenses.approve; save-and-approve too', () async {
    final e = await service.submit(actor: manager, input: await input(), idempotencyKey: k());
    await expectLater(service.approve(actor: manager, expenseId: e.id, idempotencyKey: k()),
        throwsA(isA<ExpenseException>()
            .having((x) => x.code, 'code', ExpenseErrorCode.notAuthorised)));
    final i = await input();
    await expectLater(
        service.submit(actor: manager, input: i, approveNow: true, idempotencyKey: k()),
        throwsA(isA<ExpenseException>()));

    policy = policy.withGrant(Role.manager, Permission.expensesApprove, true);
    final ok = await service.approve(actor: manager, expenseId: e.id, idempotencyKey: k());
    expect(ok.status, ExpenseStatus.approved);
  });

  test('cashiers cannot record expenses', () async {
    expect(() async => service.submit(actor: cashier, input: await input(), idempotencyKey: k()),
        throwsA(isA<ExpenseException>()
            .having((x) => x.code, 'code', ExpenseErrorCode.notAuthorised)));
  });

  test('validates name, amount and date', () async {
    Future<void> bad(ExpenseInput i) => expectLater(
        service.submit(actor: owner, input: i, idempotencyKey: k()),
        throwsA(isA<ExpenseException>()
            .having((x) => x.code, 'code', ExpenseErrorCode.invalid)));
    await bad(await input(name: ' '));
    await bad(await input(amount: '0'));
    await bad(await input(amount: '-5'));
    await bad(await input(amount: '1.234'));
    await bad(await input(date: DateTime(2026, 12, 14)));
  });

  test('reject needs a reason and posts nothing; cannot approve afterwards', () async {
    final e = await service.submit(actor: manager, input: await input(), idempotencyKey: k());
    expect(() => service.reject(actor: owner, expenseId: e.id, reason: ''),
        throwsA(isA<ExpenseException>()));
    final r = await service.reject(actor: owner, expenseId: e.id, reason: 'Duplicate bill');
    expect(r.status, ExpenseStatus.rejected);
    expect(await ledger.entries(), isEmpty);
    expect(() => service.approve(actor: owner, expenseId: e.id, idempotencyKey: k()),
        throwsA(isA<ExpenseException>()
            .having((x) => x.code, 'code', ExpenseErrorCode.wrongStatus)));
  });

  test('approval is idempotent and cannot happen twice', () async {
    final e = await service.submit(actor: manager, input: await input(), idempotencyKey: k());
    final a = await service.approve(actor: owner, expenseId: e.id, idempotencyKey: 'ap');
    final b = await service.approve(actor: owner, expenseId: e.id, idempotencyKey: 'ap');
    expect(b.journalEntryId, a.journalEntryId);
    expect(await ledger.entries(), hasLength(1));
    expect(() => service.approve(actor: owner, expenseId: e.id, idempotencyKey: 'other'),
        throwsA(isA<ExpenseException>()));
  });

  test('submit is idempotent', () async {
    final i = await input();
    final a = await service.submit(actor: manager, input: i, idempotencyKey: 'same');
    final b = await service.submit(actor: manager, input: i, idempotencyKey: 'same');
    expect(b.id, a.id);
    expect(await service.list(), hasLength(1));
  });

  test('reversing a posted expense posts a mirror entry', () async {
    final e = await service.submit(
        actor: owner, input: await input(), approveNow: true, idempotencyKey: k());
    final r = await service.reverse(
        actor: owner, expenseId: e.id, reason: 'Wrong amount', idempotencyKey: k());
    expect(r.status, ExpenseStatus.reversed);
    final bal = (await ledger.balances(asOf: today)).firstWhere((b) => b.account.code == '6100');
    expect(bal.net, Money.zero);
    expect(() => service.reverse(actor: owner, expenseId: e.id, reason: 'x', idempotencyKey: k()),
        throwsA(isA<ExpenseException>()));
  });

  test('cannot approve into a closed period', () async {
    await ledger.lockThrough(DateTime(2026, 11, 30), actorId: owner.user.id);
    final e = await service.submit(
        actor: manager, input: await input(date: DateTime(2026, 11, 20)), idempotencyKey: k());
    expect(() => service.approve(actor: owner, expenseId: e.id, idempotencyKey: k()),
        throwsA(isA<ExpenseException>()
            .having((x) => x.code, 'code', ExpenseErrorCode.periodClosed)));
    expect((await repo.byId(e.id))!.status, ExpenseStatus.pendingApproval);
  });

  test('list filters by status, category, dates and text', () async {
    await service.submit(actor: manager, input: await input(), idempotencyKey: k());
    await service.submit(
        actor: owner,
        input: await input(name: 'Shop rent', categoryName: 'Rent', amount: '4500.00', date: DateTime(2026, 12, 1)),
        approveNow: true,
        idempotencyKey: k());

    expect(await service.list(status: ExpenseStatus.pendingApproval), hasLength(1));
    expect(await service.list(categoryId: (await category('Rent')).id), hasLength(1));
    expect(await service.list(from: DateTime(2026, 12, 2)), hasLength(1));
    expect(await service.list(query: 'rent'), hasLength(1));
    expect(await service.list(query: 'tenaga'), hasLength(2));
  });
}
