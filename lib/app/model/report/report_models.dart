import '../../utils/money.dart';
import '../account/account_model.dart';
import '../journal/journal_entry_model.dart';

/// All balances in sen, signed debit-positive (debit − credit).
/// Display with `formatBalance` (absolute value + Dr/Cr).

/// One posted line in an account's ledger.
class LedgerLine {
  const LedgerLine({
    required this.entryId,
    required this.entryNo,
    required this.date,
    required this.description,
    required this.type,
    required this.debit,
    required this.credit,
    required this.balance,
    this.reference,
    this.contraAccounts = const [],
  });

  final String entryId;
  final int entryNo;
  final DateTime date;
  final String description;
  final String? reference;
  final EntryType type;
  final int debit;
  final int credit;

  /// Running balance after this line, including the opening balance.
  final int balance;

  /// T-account "particulars": the accounts on the other side of the entry.
  /// More than one is shown as "Sundries".
  final List<String> contraAccounts;

  static LedgerLine? fromJson(Map<String, dynamic> json) {
    final rawDate = json['entry_date'];
    final date = rawDate is String ? DateTime.tryParse(rawDate) : null;
    final no = json['entry_no'];
    if (date == null || no is! int) return null;
    final reference = json['reference'];
    return LedgerLine(
      entryId: json['entry_id']?.toString() ?? '',
      entryNo: no,
      date: date,
      description: json['description'] is String ? json['description'] as String : '',
      reference: reference is String && reference.isNotEmpty ? reference : null,
      type: EntryType.fromJson(json['entry_type']),
      debit: Money.fromJson(json['debit']),
      credit: Money.fromJson(json['credit']),
      balance: Money.fromJson(json['balance']),
      contraAccounts: [
        if (json['contra_accounts'] case final List names) ...names.whereType<String>(),
      ],
    );
  }
}

/// An account's ledger for a date range.
class LedgerModel {
  const LedgerModel({
    required this.openingBalance,
    required this.closingBalance,
    this.lines = const [],
  });

  /// Balance brought forward from before the range.
  final int openingBalance;

  /// Balance at the end of the range.
  final int closingBalance;
  final List<LedgerLine> lines;

  int get periodDebit => lines.fold(0, (sum, l) => sum + l.debit);
  int get periodCredit => lines.fold(0, (sum, l) => sum + l.credit);

  factory LedgerModel.fromJson(Map<String, dynamic> json) {
    final rawLines = json['lines'];
    return LedgerModel(
      openingBalance: Money.fromJson(json['opening_balance']),
      closingBalance: Money.fromJson(json['closing_balance']),
      lines: rawLines is List
          ? rawLines.whereType<Map<String, dynamic>>().map(LedgerLine.fromJson).whereType<LedgerLine>().toList()
          : const [],
    );
  }
}

/// One account in the trial balance.
class TrialBalanceRow {
  const TrialBalanceRow({
    required this.accountId,
    required this.code,
    required this.name,
    required this.type,
    required this.normalBalance,
    required this.totalDebit,
    required this.totalCredit,
    required this.balance,
    AccountSubtype? subtype,
    this.isCash = false,
    CashFlowActivity? activity,
  })  : _subtype = subtype,
        _activity = activity;

  final String accountId;
  final String code;
  final String name;
  final AccountType type;
  final AccountSubtype? _subtype;
  AccountSubtype get subtype => _subtype ?? AccountSubtype.defaultFor(type);
  final BalanceSide normalBalance;
  final bool isCash;
  final CashFlowActivity? _activity;
  CashFlowActivity get activity => _activity ?? subtype.defaultActivity;
  final int totalDebit;
  final int totalCredit;

  /// Debit − credit.
  final int balance;

  /// What the trial balance prints in its Debit / Credit columns.
  int get debitColumn => balance > 0 ? balance : 0;
  int get creditColumn => balance < 0 ? -balance : 0;

  /// Balance on the side opposite to the account's normal balance, e.g. a
  /// cash account in credit. Worth a second look in coursework.
  bool get isAbnormal =>
      (balance > 0 && normalBalance == BalanceSide.credit) || (balance < 0 && normalBalance == BalanceSide.debit);

  static TrialBalanceRow? fromJson(Map<String, dynamic> json) {
    final cls = accountClassOf(json);
    if (cls == null) return null;
    final (type, subtype) = cls;
    return TrialBalanceRow(
      accountId: json['account_id']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      name: json['name'] is String ? json['name'] as String : '',
      type: type,
      subtype: subtype,
      isCash: json['is_cash'] == true,
      activity: CashFlowActivity.tryFromJson(json['cash_flow_activity']),
      normalBalance: json['normal_balance'] == null
          ? type.normalBalance
          : BalanceSide.fromJson(json['normal_balance']),
      totalDebit: Money.fromJson(json['total_debit']),
      totalCredit: Money.fromJson(json['total_credit']),
      balance: Money.fromJson(json['balance']),
    );
  }
}

/// The trial balance as at a date, in account code order.
class TrialBalanceModel {
  const TrialBalanceModel({required this.asOf, this.rows = const []});

  final DateTime asOf;
  final List<TrialBalanceRow> rows;

  int get totalDebit => rows.fold(0, (sum, r) => sum + r.debitColumn);
  int get totalCredit => rows.fold(0, (sum, r) => sum + r.creditColumn);

  /// Always true when the journal is double-entry; shown as a check.
  bool get isBalanced => totalDebit == totalCredit;

  /// Sum of balances of one type, signed so the normal side is positive
  /// (assets 5,000 Dr → 5,000; liabilities 2,000 Cr → 2,000).
  int totalOf(AccountType type) {
    final sum = rows.where((r) => r.type == type).fold(0, (s, r) => s + r.balance);
    return type.normalBalance == BalanceSide.debit ? sum : -sum;
  }

  int get assets => totalOf(AccountType.asset);
  int get liabilities => totalOf(AccountType.liability);
  int get equity => totalOf(AccountType.equity);
  int get revenue => totalOf(AccountType.revenue);
  int get expenses => totalOf(AccountType.expense);

  /// Revenue − expenses not yet closed to capital.
  int get netIncome => revenue - expenses;
}

/// One line on either side of a T-account.
class TAccountItem {
  const TAccountItem({required this.date, required this.particulars, required this.amount, this.folio, this.isBalance = false});

  final DateTime date;
  final String particulars;

  /// Journal entry number, as a folio reference.
  final String? folio;
  final int amount;

  /// Balance b/d or c/d rather than a posting.
  final bool isBalance;
}

/// A ledger in textbook T-account form: debits on the left, credits on the
/// right, balanced off with "Balance c/d" and brought down again.
///
/// Labels come from the caller so this stays free of localisation.
class TAccountModel {
  TAccountModel._(this.debits, this.credits, this.total, this.broughtDown);

  factory TAccountModel.fromLedger(
    LedgerModel ledger, {
    required DateTime from,
    required DateTime to,
    required String balanceBd,
    required String balanceCd,
    required String sundries,
    required String Function(int entryNo) folio,
  }) {
    final debits = <TAccountItem>[], credits = <TAccountItem>[];
    final opening = ledger.openingBalance;
    if (opening != 0) {
      final item = TAccountItem(date: from, particulars: balanceBd, amount: opening.abs(), isBalance: true);
      (opening > 0 ? debits : credits).add(item);
    }
    for (final l in ledger.lines) {
      final particulars = switch (l.contraAccounts) {
        [final only] => only,
        [] => l.description,
        _ => sundries,
      };
      if (l.debit > 0) {
        debits.add(TAccountItem(date: l.date, particulars: particulars, amount: l.debit, folio: folio(l.entryNo)));
      }
      if (l.credit > 0) {
        credits.add(TAccountItem(date: l.date, particulars: particulars, amount: l.credit, folio: folio(l.entryNo)));
      }
    }
    final closing = ledger.closingBalance;
    TAccountItem? broughtDown;
    if (closing != 0) {
      // Balance c/d goes on the smaller side, then comes back down on the other.
      final cd = TAccountItem(date: to, particulars: balanceCd, amount: closing.abs(), isBalance: true);
      (closing > 0 ? credits : debits).add(cd);
      broughtDown = TAccountItem(
        date: to.add(const Duration(days: 1)),
        particulars: balanceBd,
        amount: closing.abs(),
        isBalance: true,
      );
    }
    int sum(List<TAccountItem> items) => items.fold(0, (s, i) => s + i.amount);
    return TAccountModel._(debits, credits, sum(debits), (closing > 0, broughtDown));
  }

  final List<TAccountItem> debits;
  final List<TAccountItem> credits;

  /// Both sides add up to this once balanced off.
  final int total;

  /// Balance b/d after the totals: (true = debit side, item), item null when
  /// the account is nil.
  final (bool, TAccountItem?) broughtDown;
}

/// What moved through each account between two dates (closing entries left
/// out), as [TrialBalanceRow]s whose balance is the period's net movement.
/// Feeds the Home cards: today's sales, this month's profit, cash in and out.
class PeriodActivityModel {
  const PeriodActivityModel({required this.from, required this.to, this.rows = const []});

  final DateTime from;
  final DateTime to;
  final List<TrialBalanceRow> rows;

  /// Credit-positive movement of the rows in [subtypes].
  int _credit(Set<AccountSubtype> subtypes) =>
      rows.where((r) => subtypes.contains(r.subtype)).fold(0, (s, r) => s - r.balance);

  /// Sales less returns and discounts.
  int get netSales => _credit({AccountSubtype.sales, AccountSubtype.salesContra});
  int get otherIncome => _credit({AccountSubtype.otherIncome});
  int get costOfSales => -_credit({AccountSubtype.costOfSales});
  int get expenses => -_credit({AccountSubtype.operatingExpense, AccountSubtype.financeCost, AccountSubtype.taxExpense});
  int get grossProfit => netSales - costOfSales;
  int get profit => grossProfit + otherIncome - expenses;

  /// Money into and out of cash and bank accounts (transfers between them
  /// count on both sides).
  int get cashIn => rows.where((r) => r.isCash).fold(0, (s, r) => s + r.totalDebit);
  int get cashOut => rows.where((r) => r.isCash).fold(0, (s, r) => s + r.totalCredit);

  static PeriodActivityModel fromRows(List<dynamic> data, {required DateTime from, required DateTime to}) =>
      PeriodActivityModel(
        from: from,
        to: to,
        rows: [
          for (final json in data.whereType<Map<String, dynamic>>())
            if (TrialBalanceRow.fromJson({
              ...json,
              'balance': (Money.fromJson(json['total_debit']) - Money.fromJson(json['total_credit'])) / 100,
            }) case final row?)
              row,
        ],
      );
}
