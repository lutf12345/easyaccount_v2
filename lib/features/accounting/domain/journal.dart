import '../../../core/money/money.dart';
import 'account.dart';

/// What created a journal entry. Matches `journal_entries.source_type`.
enum JournalSource {
  sale,
  refund,
  voidSale,
  expense,
  stockIn,
  adjustment,
  waste,
  supplierInvoice,
  supplierPayment,
  payroll,
  manual,
  opening,
  reversal,
  closing,
}

class JournalLineInput {
  JournalLineInput({
    required this.accountId,
    Money? debit,
    Money? credit,
    this.description,
  })  : debit = debit ?? Money.zero,
        credit = credit ?? Money.zero;

  final String accountId;
  final Money debit;
  final Money credit;
  final String? description;
}

/// A journal entry before posting.
class JournalDraft {
  const JournalDraft({
    required this.date,
    required this.description,
    required this.lines,
    this.source = JournalSource.manual,
    this.sourceId,
  });

  final DateTime date;
  final String description;
  final List<JournalLineInput> lines;
  final JournalSource source;
  final String? sourceId;
}

class JournalLine {
  const JournalLine({
    required this.lineNo,
    required this.accountId,
    required this.debit,
    required this.credit,
    this.description,
  });

  final int lineNo;
  final String accountId;
  final Money debit;
  final Money credit;
  final String? description;
}

/// A posted, immutable journal entry.
class JournalEntry {
  const JournalEntry({
    required this.id,
    required this.entryNo,
    required this.date,
    required this.description,
    required this.source,
    required this.lines,
    required this.postedAt,
    required this.postedBy,
    this.sourceId,
    this.reversesEntryId,
    this.reversedByEntryId,
  });

  final String id;
  final int entryNo;
  final DateTime date;
  final String description;
  final JournalSource source;
  final String? sourceId;
  final List<JournalLine> lines;
  final DateTime postedAt;
  final String postedBy;
  final String? reversesEntryId;
  final String? reversedByEntryId;

  Money get totalDebit => lines.fold(Money.zero, (s, l) => s + l.debit);
  Money get totalCredit => lines.fold(Money.zero, (s, l) => s + l.credit);
  bool get isReversed => reversedByEntryId != null;

  JournalEntry markReversedBy(String reversalId) => JournalEntry(
        id: id,
        entryNo: entryNo,
        date: date,
        description: description,
        source: source,
        sourceId: sourceId,
        lines: lines,
        postedAt: postedAt,
        postedBy: postedBy,
        reversesEntryId: reversesEntryId,
        reversedByEntryId: reversalId,
      );
}

/// Problems that stop a draft from being posted.
enum JournalProblem {
  tooFewLines('An entry needs at least two lines.'),
  lineBothSides('A line cannot have both a debit and a credit.'),
  lineEmpty('Each line needs a debit or a credit.'),
  negativeAmount('Amounts cannot be negative.'),
  tooManyDecimals('Amounts must be in whole sen (2 decimal places).'),
  unknownAccount('A line uses an account that does not exist.'),
  inactiveAccount('A line uses an inactive account.'),
  unbalanced('Total debits must equal total credits.'),
  missingDescription('Add a description.');

  const JournalProblem(this.message);

  final String message;
}

/// Checks the double-entry rules (PRD 4.4). The database enforces the same
/// rules again with constraints and triggers.
List<JournalProblem> validateJournal(
    JournalDraft draft, Map<String, Account> accountsById) {
  final problems = <JournalProblem>{};
  if (draft.description.trim().isEmpty) {
    problems.add(JournalProblem.missingDescription);
  }
  if (draft.lines.length < 2) problems.add(JournalProblem.tooFewLines);

  var debit = Money.zero;
  var credit = Money.zero;
  for (final line in draft.lines) {
    final d = line.debit, c = line.credit;
    if (d.isNegative || c.isNegative) problems.add(JournalProblem.negativeAmount);
    if (d.rounded() != d || c.rounded() != c) {
      problems.add(JournalProblem.tooManyDecimals);
    }
    if (!d.isZero && !c.isZero) problems.add(JournalProblem.lineBothSides);
    if (d.isZero && c.isZero) problems.add(JournalProblem.lineEmpty);

    final account = accountsById[line.accountId];
    if (account == null) {
      problems.add(JournalProblem.unknownAccount);
    } else if (!account.isActive) {
      problems.add(JournalProblem.inactiveAccount);
    }
    debit += d;
    credit += c;
  }
  if (debit != credit) problems.add(JournalProblem.unbalanced);
  return problems.toList();
}
