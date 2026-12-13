import '../../../core/money/money.dart';
import 'account.dart';
import 'journal.dart';

/// Why a ledger operation was refused.
enum LedgerErrorCode {
  invalidEntry,
  periodClosed,
  notFound,
  alreadyReversed,
  notReversible,
  notAuthorised,
  duplicate,
}

class LedgerException implements Exception {
  const LedgerException(this.code, this.message, {this.problems = const []});

  final LedgerErrorCode code;
  final String message;
  final List<JournalProblem> problems;

  @override
  String toString() => 'LedgerException(${code.name}): $message';
}

/// Balance of one account up to a date.
class AccountBalance {
  const AccountBalance({
    required this.account,
    required this.totalDebit,
    required this.totalCredit,
  });

  final Account account;
  final Money totalDebit;
  final Money totalCredit;

  /// Debit minus credit: positive means a debit balance.
  Money get net => totalDebit - totalCredit;

  /// Balance on the account's normal side (positive = normal).
  Money get normalBalance =>
      account.normalBalance == NormalBalance.debit ? net : -net;
}

class TrialBalanceRow {
  const TrialBalanceRow(this.account, this.debit, this.credit);

  final Account account;
  final Money debit;
  final Money credit;
}

class TrialBalance {
  TrialBalance(this.asOf, this.rows)
      : totalDebit = rows.fold(Money.zero, (s, r) => s + r.debit),
        totalCredit = rows.fold(Money.zero, (s, r) => s + r.credit);

  final DateTime asOf;
  final List<TrialBalanceRow> rows;
  final Money totalDebit;
  final Money totalCredit;

  bool get isBalanced => totalDebit == totalCredit;

  /// Lists each account with a non-zero balance in its debit or credit
  /// column (study guide format 3).
  factory TrialBalance.fromBalances(
      DateTime asOf, Iterable<AccountBalance> balances) {
    final rows = <TrialBalanceRow>[];
    final sorted = balances.toList()
      ..sort((a, b) => a.account.code.compareTo(b.account.code));
    for (final b in sorted) {
      if (b.net.isZero) continue;
      rows.add(b.net.isNegative
          ? TrialBalanceRow(b.account, Money.zero, -b.net)
          : TrialBalanceRow(b.account, b.net, Money.zero));
    }
    return TrialBalance(asOf, rows);
  }
}

/// The general ledger for one business. Posting is the only way in;
/// posted entries are never edited or deleted, only reversed.
abstract interface class LedgerRepository {
  Future<List<Account>> accounts();

  Future<Account> accountByCode(String code);

  /// Adds an account to the chart. Type and normal side follow [subtype].
  Future<Account> addAccount({
    required String code,
    required String name,
    required AccountSubtype subtype,
    required CashFlowCategory cashFlowCategory,
    required String actorId,
  });

  /// Renames or (de)activates an account. Code and type never change.
  Future<Account> updateAccount(String id, {String? name, bool? isActive, required String actorId});

  /// Posts a balanced entry. Calling again with the same [idempotencyKey]
  /// returns the original entry and posts nothing.
  Future<JournalEntry> post(JournalDraft draft,
      {required String idempotencyKey, required String actorId});

  /// Posts a mirror-image entry that cancels [entryId] and links the two.
  /// Only manual and opening entries can be reversed this way; entries from
  /// sales, expenses and stock are reversed by their own flows.
  Future<JournalEntry> reverse(String entryId,
      {required DateTime date,
      required String reason,
      required String idempotencyKey,
      required String actorId});

  Future<List<JournalEntry>> entries({DateTime? from, DateTime? to});

  /// Balances of every account from entries dated on or before [asOf]
  /// (and on or after [from], when given).
  Future<List<AccountBalance>> balances({required DateTime asOf, DateTime? from});

  Future<TrialBalance> trialBalance(DateTime asOf);

  /// No entry may be posted on or before this date (null = all open).
  Future<DateTime?> lockedThrough();

  Future<void> lockThrough(DateTime date, {required String actorId});
}
