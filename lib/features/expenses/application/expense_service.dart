import 'package:uuid/uuid.dart';

import '../../../core/audit/audit_log.dart';
import '../../../core/auth/permissions.dart';
import '../../../core/auth/session.dart';
import '../../../core/clock.dart';
import '../../accounting/domain/journal.dart';
import '../../accounting/domain/ledger_repository.dart';
import '../data/in_memory_expense_repository.dart';
import '../domain/expense.dart';

/// Records, approves, rejects and reverses expenses (PRD 4.5).
///
/// Demo-mode counterpart of the `submit_expense`, `approve_expense`,
/// `reject_expense` and `reverse_expense` database functions.
class ExpenseService {
  ExpenseService({
    required LedgerRepository ledger,
    required InMemoryExpenseRepository expenses,
    required AuditLog audit,
    required Clock clock,
    required PermissionPolicy Function() policy,
    void Function()? onChanged,
  })  : _ledger = ledger,
        _repo = expenses,
        _audit = audit,
        _clock = clock,
        _policy = policy,
        _onChanged = onChanged ?? _noop;

  static void _noop() {}
  final void Function() _onChanged;

  static const _uuid = Uuid();

  final LedgerRepository _ledger;
  final InMemoryExpenseRepository _repo;
  final AuditLog _audit;
  final Clock _clock;
  final PermissionPolicy Function() _policy;

  // Changes run one at a time, like row locks in the database, so two
  // approvals of the same expense never both post.
  Future<void> _queue = Future.value();

  Future<T> _serially<T>(Future<T> Function() body) {
    final result = _queue.then((_) => body());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<List<ExpenseCategory>> categories() => _repo.categories();

  /// Records an expense. With [approveNow], a user who may approve
  /// expenses posts it in the same step.
  Future<Expense> submit({
    required AppSession actor,
    required ExpenseInput input,
    bool approveNow = false,
    required String idempotencyKey,
  }) =>
      _serially(() => _submit(
          actor: actor, input: input, approveNow: approveNow, idempotencyKey: idempotencyKey));

  Future<Expense> _submit({
    required AppSession actor,
    required ExpenseInput input,
    required bool approveNow,
    required String idempotencyKey,
  }) async {
    final existing = _repo.idForKey('submit:$idempotencyKey');
    if (existing != null) return (await _repo.byId(existing))!;

    _require(actor, Permission.expensesCreate, 'record expenses');
    if (approveNow) _require(actor, Permission.expensesApprove, 'approve expenses');

    final category = _repo.categoryById(input.categoryId);
    final errors = <String>[
      if (input.name.trim().isEmpty) 'Enter what the expense was for.',
      if (category == null) 'Choose a category.',
      if (input.amount.isNegative || input.amount.isZero) 'The amount must be more than RM 0.00.',
      if (input.amount.rounded() != input.amount) 'The amount must be in whole sen.',
      if (dateOnly(input.date).isAfter(dateOnly(_clock()))) 'The date cannot be in the future.',
    ];
    if (errors.isNotEmpty) throw ExpenseException(ExpenseErrorCode.invalid, errors.join(' '));

    var expense = Expense(
      id: _uuid.v4(),
      expenseNo: _repo.nextNumber(),
      name: input.name.trim(),
      category: category!,
      amount: input.amount,
      date: dateOnly(input.date),
      paidFrom: input.paidFrom,
      supplierName: input.supplierName.trim(),
      description: input.description.trim(),
      createdBy: actor.user.id,
      createdByName: actor.user.fullName,
      createdAt: _clock(),
      status: ExpenseStatus.pendingApproval,
    );

    if (approveNow) {
      // Post first: if the ledger refuses (e.g. closed period), nothing is saved.
      expense = await _postApproval(expense, actor, 'approve-now:$idempotencyKey');
    }
    _repo.save(expense, idempotencyKey: 'submit:$idempotencyKey');
    _audit.record('expense.submitted', actorId: actor.user.id, recordId: expense.id, details: {
      'expense_no': expense.expenseNo,
      'amount': expense.amount.toApi(),
      'approved': approveNow,
    });
    _onChanged();
    return expense;
  }

  Future<Expense> approve({
    required AppSession actor,
    required String expenseId,
    required String idempotencyKey,
  }) =>
      _serially(() => _approve(actor, expenseId, idempotencyKey));

  Future<Expense> _approve(AppSession actor, String expenseId, String idempotencyKey) async {
    final expense = await _find(expenseId);
    if (_repo.idForKey('approve:$idempotencyKey') == expenseId) return expense;
    _require(actor, Permission.expensesApprove, 'approve expenses');
    _requireStatus(expense, ExpenseStatus.pendingApproval, 'approved');

    final approved = await _postApproval(expense, actor, 'approve:$idempotencyKey');
    _repo.save(approved, idempotencyKey: 'approve:$idempotencyKey');
    _onChanged();
    return approved;
  }

  Future<Expense> reject({
    required AppSession actor,
    required String expenseId,
    required String reason,
  }) =>
      _serially(() => _reject(actor, expenseId, reason));

  Future<Expense> _reject(AppSession actor, String expenseId, String reason) async {
    final expense = await _find(expenseId);
    _require(actor, Permission.expensesApprove, 'reject expenses');
    _requireStatus(expense, ExpenseStatus.pendingApproval, 'rejected');
    if (reason.trim().isEmpty) {
      throw const ExpenseException(ExpenseErrorCode.invalid, 'Give a reason for rejecting.');
    }
    final rejected = expense.copyWith(
      status: ExpenseStatus.rejected,
      rejectionReason: reason.trim(),
      approvedBy: actor.user.id,
      approvedAt: _clock(),
    );
    _repo.save(rejected);
    _audit.record('expense.rejected',
        actorId: actor.user.id, recordId: expense.id, details: {'reason': reason.trim()});
    _onChanged();
    return rejected;
  }

  Future<Expense> reverse({
    required AppSession actor,
    required String expenseId,
    required String reason,
    required String idempotencyKey,
  }) =>
      _serially(() => _reverse(actor, expenseId, reason, idempotencyKey));

  Future<Expense> _reverse(
      AppSession actor, String expenseId, String reason, String idempotencyKey) async {
    final expense = await _find(expenseId);
    if (_repo.idForKey('reverse:$idempotencyKey') == expenseId) return expense;
    _require(actor, Permission.expensesApprove, 'reverse expenses');
    _requireStatus(expense, ExpenseStatus.approved, 'reversed');
    if (reason.trim().isEmpty) {
      throw const ExpenseException(ExpenseErrorCode.invalid, 'Give a reason for the reversal.');
    }

    final entry = await _post(
      expense,
      actor,
      debitCode: expense.paidFrom.accountCode,
      creditCode: expense.category.accountCode,
      description: 'Reversal of expense ${expense.expenseNo}: ${reason.trim()}',
      idempotencyKey: 'expense-reverse:$idempotencyKey',
      date: _clock(),
    );
    final reversed = expense.copyWith(
      status: ExpenseStatus.reversed,
      reversalEntryId: entry.id,
      reversalReason: reason.trim(),
    );
    _repo.save(reversed, idempotencyKey: 'reverse:$idempotencyKey');
    _audit.record('expense.reversed',
        actorId: actor.user.id, recordId: expense.id, details: {'reason': reason.trim()});
    _onChanged();
    return reversed;
  }

  Future<List<Expense>> list({
    ExpenseStatus? status,
    String? categoryId,
    DateTime? from,
    DateTime? to,
    String query = '',
  }) async {
    final q = query.trim().toLowerCase();
    return (await _repo.all())
        .where((e) =>
            (status == null || e.status == status) &&
            (categoryId == null || e.category.id == categoryId) &&
            (from == null || !e.date.isBefore(dateOnly(from))) &&
            (to == null || !e.date.isAfter(dateOnly(to))) &&
            (q.isEmpty ||
                e.name.toLowerCase().contains(q) ||
                e.expenseNo.toLowerCase().contains(q) ||
                e.supplierName.toLowerCase().contains(q) ||
                e.category.name.toLowerCase().contains(q)))
        .toList()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : b.expenseNo.compareTo(a.expenseNo);
      });
  }

  // -------------------------------------------------------------------------

  Future<Expense> _postApproval(Expense expense, AppSession actor, String key) async {
    final entry = await _post(
      expense,
      actor,
      debitCode: expense.category.accountCode,
      creditCode: expense.paidFrom.accountCode,
      description: 'Expense ${expense.expenseNo}: ${expense.name}',
      idempotencyKey: 'expense:$key',
      date: expense.date,
    );
    _audit.record('expense.approved', actorId: actor.user.id, recordId: expense.id);
    return expense.copyWith(
      status: ExpenseStatus.approved,
      approvedBy: actor.user.id,
      approvedAt: _clock(),
      journalEntryId: entry.id,
    );
  }

  Future<JournalEntry> _post(
    Expense expense,
    AppSession actor, {
    required String debitCode,
    required String creditCode,
    required String description,
    required String idempotencyKey,
    required DateTime date,
  }) async {
    final debit = await _ledger.accountByCode(debitCode);
    final credit = await _ledger.accountByCode(creditCode);
    try {
      return await _ledger.post(
        JournalDraft(
          date: date,
          description: description,
          source: JournalSource.expense,
          sourceId: expense.id,
          lines: [
            JournalLineInput(accountId: debit.id, debit: expense.amount),
            JournalLineInput(accountId: credit.id, credit: expense.amount),
          ],
        ),
        idempotencyKey: idempotencyKey,
        actorId: actor.user.id,
      );
    } on LedgerException catch (e) {
      throw ExpenseException(
        e.code == LedgerErrorCode.periodClosed
            ? ExpenseErrorCode.periodClosed
            : ExpenseErrorCode.invalid,
        e.message,
      );
    }
  }

  Future<Expense> _find(String id) async {
    final e = await _repo.byId(id);
    if (e == null) throw const ExpenseException(ExpenseErrorCode.notFound, 'Expense not found.');
    return e;
  }

  void _require(AppSession actor, Permission permission, String what) {
    if (!_policy().allows(actor.role, permission)) {
      throw ExpenseException(ExpenseErrorCode.notAuthorised, 'You are not allowed to $what.');
    }
  }

  static void _requireStatus(Expense e, ExpenseStatus expected, String verb) {
    if (e.status != expected) {
      throw ExpenseException(ExpenseErrorCode.wrongStatus,
          '${e.expenseNo} is ${e.status.label.toLowerCase()} and cannot be $verb.');
    }
  }
}
