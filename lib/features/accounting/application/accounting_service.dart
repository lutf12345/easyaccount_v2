import '../../../core/auth/permissions.dart';
import '../../../core/auth/session.dart';
import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../domain/account.dart';
import '../domain/journal.dart';
import '../domain/ledger_repository.dart';
import '../domain/statements.dart';

/// The bookkeeping a person does by hand: the chart of accounts, manual and
/// opening entries, reversals, locking periods and closing the year.
/// Mirrors the RPCs in migrations 000200 and 000700.
class AccountingService {
  AccountingService({
    required LedgerRepository ledger,
    required PermissionPolicy Function() policy,
    Clock? clock,
    void Function()? onChanged,
  })  : _ledger = ledger,
        _policy = policy,
        _clock = clock ?? DateTime.now,
        _onChanged = onChanged ?? _noop;

  static void _noop() {}

  final LedgerRepository _ledger;
  final PermissionPolicy Function() _policy;
  final Clock _clock;
  final void Function() _onChanged;

  static const retainedEarnings = '3200';
  static const openingBalanceEquity = '3900';

  Future<Books> books() async => Books(await _ledger.accounts(), await _ledger.entries());

  // -------------------------------------------------------------------------
  // Chart of accounts
  // -------------------------------------------------------------------------

  Future<Account> addAccount({
    required AppSession actor,
    required String code,
    required String name,
    required AccountSubtype subtype,
    required CashFlowCategory cashFlowCategory,
  }) async {
    _require(actor);
    final c = code.trim();
    if (c.isNotEmpty && !subtype.codePrefixes.contains(c[0])) {
      throw LedgerException(LedgerErrorCode.invalidEntry,
          '${subtype.label} codes start with ${subtype.codePrefixes.join(' or ')}.');
    }
    final a = await _ledger.addAccount(
        code: c, name: name, subtype: subtype, cashFlowCategory: cashFlowCategory, actorId: actor.user.id);
    _onChanged();
    return a;
  }

  Future<Account> renameAccount({required AppSession actor, required String accountId, required String name}) async {
    _require(actor);
    final a = await _ledger.updateAccount(accountId, name: name, actorId: actor.user.id);
    _onChanged();
    return a;
  }

  Future<Account> setAccountActive(
      {required AppSession actor, required String accountId, required bool active}) async {
    _require(actor);
    if (!active) {
      final balance = (await _ledger.balances(asOf: DateTime(9999)))
          .where((b) => b.account.id == accountId)
          .firstOrNull;
      if (balance != null && !balance.net.isZero) {
        throw LedgerException(LedgerErrorCode.invalidEntry,
            '${balance.account.label} has a balance of ${balance.normalBalance.format()}. Move it to another account first.');
      }
    }
    final a = await _ledger.updateAccount(accountId, isActive: active, actorId: actor.user.id);
    _onChanged();
    return a;
  }

  // -------------------------------------------------------------------------
  // Journals
  // -------------------------------------------------------------------------

  Future<JournalEntry> postManual({
    required AppSession actor,
    required DateTime date,
    required String description,
    required List<JournalLineInput> lines,
    required String idempotencyKey,
  }) =>
      _post(actor, JournalDraft(date: date, description: description, lines: lines), idempotencyKey);

  Future<JournalEntry> reverse({
    required AppSession actor,
    required String entryId,
    required DateTime date,
    required String reason,
    required String idempotencyKey,
  }) async {
    _require(actor);
    final e = await _ledger.reverse(entryId,
        date: date, reason: reason, idempotencyKey: 'reverse:$idempotencyKey', actorId: actor.user.id);
    _onChanged();
    return e;
  }

  /// Posts balances brought over from another system. [balances] maps an
  /// account id to its balance, debit positive and credit negative. Any
  /// difference goes to Opening Balance Equity.
  Future<JournalEntry> postOpeningBalances({
    required AppSession actor,
    required DateTime date,
    required Map<String, Money> balances,
    required String idempotencyKey,
  }) async {
    _require(actor);
    final lines = <JournalLineInput>[
      for (final e in balances.entries)
        if (!e.value.isZero)
          JournalLineInput(
            accountId: e.key,
            debit: e.value.isNegative ? Money.zero : e.value,
            credit: e.value.isNegative ? -e.value : Money.zero,
          ),
    ];
    if (lines.isEmpty) {
      throw const LedgerException(LedgerErrorCode.invalidEntry, 'Enter at least one balance.');
    }
    final difference = balances.values.fold(Money.zero, (s, v) => s + v);
    if (!difference.isZero) {
      final equity = await _ledger.accountByCode(openingBalanceEquity);
      lines.add(JournalLineInput(
        accountId: equity.id,
        debit: difference.isNegative ? -difference : Money.zero,
        credit: difference.isNegative ? Money.zero : difference,
      ));
    }
    return _post(
        actor,
        JournalDraft(date: date, description: 'Opening balances', lines: lines, source: JournalSource.opening),
        'opening:$idempotencyKey');
  }

  Future<JournalEntry> _post(AppSession actor, JournalDraft draft, String key) async {
    _require(actor);
    final e = await _ledger.post(draft, idempotencyKey: 'manual:$key', actorId: actor.user.id);
    _onChanged();
    return e;
  }

  // -------------------------------------------------------------------------
  // Periods
  // -------------------------------------------------------------------------

  Future<void> lockThrough({required AppSession actor, required DateTime date}) async {
    _require(actor);
    await _ledger.lockThrough(date, actorId: actor.user.id);
    _onChanged();
  }

  /// Closes revenue and expense balances up to [yearEnd] into Retained
  /// Earnings, then locks everything up to [yearEnd]. Returns the closing
  /// entry, or null when there was nothing to close.
  Future<JournalEntry?> closeYear({required AppSession actor, required DateTime yearEnd}) async {
    _require(actor);
    final day = dateOnly(yearEnd);
    if (day.isAfter(dateOnly(_clock()))) {
      throw const LedgerException(LedgerErrorCode.invalidEntry, 'A year can only be closed once it has ended.');
    }
    final lines = <JournalLineInput>[];
    var profit = Money.zero;
    for (final b in await _ledger.balances(asOf: day)) {
      final t = b.account.type;
      if ((t != AccountType.revenue && t != AccountType.expense) || b.net.isZero) continue;
      profit -= b.net;
      lines.add(JournalLineInput(
        accountId: b.account.id,
        debit: b.net.isNegative ? -b.net : Money.zero,
        credit: b.net.isNegative ? Money.zero : b.net,
      ));
    }
    JournalEntry? entry;
    if (lines.isNotEmpty) {
      if (!profit.isZero) {
        final re = await _ledger.accountByCode(retainedEarnings);
        lines.add(JournalLineInput(
          accountId: re.id,
          debit: profit.isNegative ? -profit : Money.zero,
          credit: profit.isNegative ? Money.zero : profit,
        ));
      }
      entry = await _ledger.post(
        JournalDraft(
          date: day,
          description: 'Year-end close to ${formatDate(day)}',
          lines: lines,
          source: JournalSource.closing,
        ),
        idempotencyKey: 'close:${day.toIso8601String()}',
        actorId: actor.user.id,
      );
    }
    await _ledger.lockThrough(day, actorId: actor.user.id);
    _onChanged();
    return entry;
  }

  void _require(AppSession actor) {
    if (!_policy().allows(actor.role, Permission.accountingPostManual)) {
      throw const LedgerException(
          LedgerErrorCode.notAuthorised, 'Only someone who can post journal entries can do this.');
    }
  }
}

String formatDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
