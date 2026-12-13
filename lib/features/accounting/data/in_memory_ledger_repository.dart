import 'package:uuid/uuid.dart';

import '../../../core/audit/audit_log.dart';
import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../domain/account.dart';
import '../domain/default_chart.dart';
import '../domain/journal.dart';
import '../domain/ledger_repository.dart';

/// Ledger held in memory. Used until the Supabase database is connected,
/// and as the reference implementation in tests. It applies the same rules
/// the database functions and triggers enforce.
class InMemoryLedgerRepository implements LedgerRepository {
  InMemoryLedgerRepository({
    required AuditLog audit,
    Clock? clock,
    List<ChartTemplate> chart = defaultChartOfAccounts,
  })  : _audit = audit,
        _clock = clock ?? DateTime.now {
    for (final t in chart) {
      final account = Account(
        id: _uuid.v4(),
        code: t.code,
        name: t.name,
        type: t.type,
        subtype: t.subtype,
        normalBalance: t.normal,
        cashFlowCategory: t.cashFlow,
        isSystem: t.system,
      );
      _accounts[account.id] = account;
    }
  }

  static const _uuid = Uuid();

  final AuditLog _audit;
  final Clock _clock;
  final _accounts = <String, Account>{};
  final _entries = <String, JournalEntry>{};
  final _order = <String>[];
  final _byIdempotencyKey = <String, String>{};
  DateTime? _lockedThrough;
  int _nextEntryNo = 1;

  @override
  Future<List<Account>> accounts() async =>
      _accounts.values.toList()..sort((a, b) => a.code.compareTo(b.code));

  @override
  Future<Account> accountByCode(String code) async => accountByCodeSync(code);

  @override
  Future<Account> addAccount({
    required String code,
    required String name,
    required AccountSubtype subtype,
    required CashFlowCategory cashFlowCategory,
    required String actorId,
  }) async {
    if (!RegExp(r'^[0-9]{4}$').hasMatch(code)) {
      throw const LedgerException(LedgerErrorCode.invalidEntry, 'The code must be 4 digits.');
    }
    if (_accounts.values.any((a) => a.code == code)) {
      throw LedgerException(LedgerErrorCode.duplicate, 'Code $code is already used.');
    }
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 120) {
      throw const LedgerException(LedgerErrorCode.invalidEntry, 'Give the account a name (up to 120 characters).');
    }
    final account = Account(
      id: _uuid.v4(),
      code: code,
      name: trimmed,
      type: subtype.type,
      subtype: subtype,
      normalBalance: subtype.normalBalance,
      cashFlowCategory: cashFlowCategory,
    );
    _accounts[account.id] = account;
    _audit.record('account.created', actorId: actorId, recordId: account.id, details: {'code': code, 'name': trimmed});
    return account;
  }

  @override
  Future<Account> updateAccount(String id, {String? name, bool? isActive, required String actorId}) async {
    final account = _accounts[id];
    if (account == null) throw const LedgerException(LedgerErrorCode.notFound, 'Account not found.');
    final trimmed = name?.trim();
    if (trimmed != null && (trimmed.isEmpty || trimmed.length > 120)) {
      throw const LedgerException(LedgerErrorCode.invalidEntry, 'Give the account a name (up to 120 characters).');
    }
    if (isActive == false && account.isSystem) {
      throw LedgerException(LedgerErrorCode.notAuthorised,
          '${account.label} is used by the app; it can be renamed but not deactivated.');
    }
    final updated = account.copyWith(name: trimmed, isActive: isActive);
    _accounts[id] = updated;
    _audit.record('account.updated', actorId: actorId, recordId: id, details: {
      'name': ?trimmed,
      'is_active': ?isActive,
    });
    return updated;
  }

  /// Synchronous lookup, for seeding demo data.
  Account accountByCodeSync(String code) {
    for (final a in _accounts.values) {
      if (a.code == code) return a;
    }
    throw LedgerException(LedgerErrorCode.notFound, 'No account $code.');
  }

  @override
  Future<JournalEntry> post(JournalDraft draft,
          {required String idempotencyKey, required String actorId}) async =>
      postSync(draft, idempotencyKey: idempotencyKey, actorId: actorId);

  /// Synchronous [post], for seeding demo data.
  JournalEntry postSync(JournalDraft draft,
      {required String idempotencyKey, required String actorId}) {
    final existing = _byIdempotencyKey[idempotencyKey];
    if (existing != null) return _entries[existing]!;
    final entry = _post(draft, actorId: actorId);
    _byIdempotencyKey[idempotencyKey] = entry.id;
    return entry;
  }

  JournalEntry _post(JournalDraft draft,
      {required String actorId, String? reversesEntryId}) {
    final problems = validateJournal(draft, _accounts);
    if (problems.isNotEmpty) {
      throw LedgerException(
        LedgerErrorCode.invalidEntry,
        problems.map((p) => p.message).join(' '),
        problems: problems,
      );
    }
    final date = dateOnly(draft.date);
    final locked = _lockedThrough;
    if (locked != null && !date.isAfter(locked)) {
      throw const LedgerException(LedgerErrorCode.periodClosed,
          'The books are closed for that date.');
    }

    final entry = JournalEntry(
      id: _uuid.v4(),
      entryNo: _nextEntryNo++,
      date: date,
      description: draft.description.trim(),
      source: draft.source,
      sourceId: draft.sourceId,
      postedAt: _clock(),
      postedBy: actorId,
      reversesEntryId: reversesEntryId,
      lines: [
        for (var i = 0; i < draft.lines.length; i++)
          JournalLine(
            lineNo: i + 1,
            accountId: draft.lines[i].accountId,
            debit: draft.lines[i].debit,
            credit: draft.lines[i].credit,
            description: draft.lines[i].description,
          ),
      ],
    );
    _entries[entry.id] = entry;
    _order.add(entry.id);
    _audit.record('journal.posted', actorId: actorId, recordId: entry.id, details: {
      'entry_no': entry.entryNo,
      'source': entry.source.name,
      'total': entry.totalDebit.toApi(),
    });
    return entry;
  }

  @override
  Future<JournalEntry> reverse(String entryId,
      {required DateTime date,
      required String reason,
      required String idempotencyKey,
      required String actorId}) async {
    final existing = _byIdempotencyKey[idempotencyKey];
    if (existing != null) return _entries[existing]!;

    final original = _entries[entryId];
    if (original == null) {
      throw const LedgerException(LedgerErrorCode.notFound, 'Entry not found.');
    }
    if (original.isReversed) {
      throw const LedgerException(LedgerErrorCode.alreadyReversed,
          'This entry has already been reversed.');
    }
    if (original.source != JournalSource.manual &&
        original.source != JournalSource.opening) {
      throw const LedgerException(LedgerErrorCode.notReversible,
          'Entries from sales, expenses and stock are corrected in their own screens.');
    }
    if (reason.trim().isEmpty) {
      throw const LedgerException(
          LedgerErrorCode.invalidEntry, 'Give a reason for the reversal.');
    }

    final reversal = _post(
      JournalDraft(
        date: date,
        description: 'Reversal of #${original.entryNo}: ${reason.trim()}',
        source: JournalSource.reversal,
        sourceId: original.id,
        lines: [
          for (final l in original.lines)
            JournalLineInput(
              accountId: l.accountId,
              debit: l.credit,
              credit: l.debit,
              description: l.description,
            ),
        ],
      ),
      actorId: actorId,
      reversesEntryId: original.id,
    );
    _entries[original.id] = original.markReversedBy(reversal.id);
    _byIdempotencyKey[idempotencyKey] = reversal.id;
    _audit.record('journal.reversed',
        actorId: actorId,
        recordId: original.id,
        details: {'reversal_id': reversal.id, 'reason': reason.trim()});
    return reversal;
  }

  @override
  Future<List<JournalEntry>> entries({DateTime? from, DateTime? to}) async => [
        for (final id in _order)
          if (_inRange(_entries[id]!.date, from, to)) _entries[id]!,
      ];

  @override
  Future<List<AccountBalance>> balances(
      {required DateTime asOf, DateTime? from}) async {
    final debit = <String, Money>{};
    final credit = <String, Money>{};
    for (final e in _entries.values) {
      if (!_inRange(e.date, from, asOf)) continue;
      for (final l in e.lines) {
        debit[l.accountId] = (debit[l.accountId] ?? Money.zero) + l.debit;
        credit[l.accountId] = (credit[l.accountId] ?? Money.zero) + l.credit;
      }
    }
    return [
      for (final a in await accounts())
        AccountBalance(
          account: a,
          totalDebit: debit[a.id] ?? Money.zero,
          totalCredit: credit[a.id] ?? Money.zero,
        ),
    ];
  }

  @override
  Future<TrialBalance> trialBalance(DateTime asOf) async =>
      TrialBalance.fromBalances(dateOnly(asOf), await balances(asOf: asOf));

  @override
  Future<DateTime?> lockedThrough() async => _lockedThrough;

  @override
  Future<void> lockThrough(DateTime date, {required String actorId}) async {
    final d = dateOnly(date);
    final current = _lockedThrough;
    if (current != null && d.isBefore(current)) {
      throw const LedgerException(LedgerErrorCode.periodClosed,
          'A closed period cannot be reopened here.');
    }
    _lockedThrough = d;
    _audit.record('period.locked',
        actorId: actorId, details: {'through': d.toIso8601String()});
  }

  static bool _inRange(DateTime d, DateTime? from, DateTime? to) {
    final day = dateOnly(d);
    if (from != null && day.isBefore(dateOnly(from))) return false;
    if (to != null && day.isAfter(dateOnly(to))) return false;
    return true;
  }
}
