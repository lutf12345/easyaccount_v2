import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import 'account.dart';
import 'journal.dart';

/// One line of a statement: an account (or a named figure) and its amount.
class StatementLine {
  const StatementLine(this.label, this.amount, {this.account});

  final String label;
  final Money amount;
  final Account? account;
}

class StatementSection {
  const StatementSection(this.lines);

  final List<StatementLine> lines;

  Money get total => lines.fold(Money.zero, (s, l) => s + l.amount);
  bool get isEmpty => lines.isEmpty;
}

/// Statement of profit or loss for a date range (study guide layout).
class ProfitAndLoss {
  const ProfitAndLoss({
    required this.from,
    required this.to,
    required this.revenue,
    required this.returns,
    required this.costOfSales,
    required this.otherIncome,
    required this.expenses,
  });

  final DateTime from;
  final DateTime to;
  final StatementSection revenue;

  /// Sales returns and discounts, shown as a positive amount to deduct.
  final StatementSection returns;
  final StatementSection costOfSales;
  final StatementSection otherIncome;

  /// Operating and other expenses.
  final StatementSection expenses;

  Money get netRevenue => revenue.total - returns.total;
  Money get grossProfit => netRevenue - costOfSales.total;
  Money get profit => grossProfit + otherIncome.total - expenses.total;
}

/// Statement of financial position at a date.
class BalanceSheet {
  const BalanceSheet({
    required this.asOf,
    required this.nonCurrentAssets,
    required this.accumulatedDepreciation,
    required this.currentAssets,
    required this.equity,
    required this.profit,
    required this.drawings,
    required this.nonCurrentLiabilities,
    required this.currentLiabilities,
  });

  final DateTime asOf;
  final StatementSection nonCurrentAssets;

  /// Contra-asset balances, positive, to deduct from non-current assets.
  final Money accumulatedDepreciation;
  final StatementSection currentAssets;

  /// Capital, retained earnings and opening balance equity.
  final StatementSection equity;

  /// Profit not yet closed to retained earnings.
  final Money profit;
  final Money drawings;
  final StatementSection nonCurrentLiabilities;
  final StatementSection currentLiabilities;

  Money get netNonCurrentAssets => nonCurrentAssets.total - accumulatedDepreciation;
  Money get totalAssets => netNonCurrentAssets + currentAssets.total;
  Money get totalEquity => equity.total + profit - drawings;
  Money get totalLiabilities => nonCurrentLiabilities.total + currentLiabilities.total;
  bool get isBalanced => totalAssets == totalEquity + totalLiabilities;
}

/// Statement of changes in equity for a date range.
class EquityChanges {
  const EquityChanges({
    required this.opening,
    required this.capitalIntroduced,
    required this.profit,
    required this.drawings,
    required this.otherMovements,
  });

  final Money opening;

  /// Owner's capital and opening balances put in during the period.
  final Money capitalIntroduced;
  final Money profit;
  final Money drawings;

  /// Entries posted straight to retained earnings (not closing entries).
  final Money otherMovements;

  Money get closing => opening + capitalIntroduced + profit - drawings + otherMovements;
}

/// Statement of cash flows, direct method. Amounts are signed: money in is
/// positive.
class CashFlowStatement {
  const CashFlowStatement({
    required this.opening,
    required this.receivedFromCustomers,
    required this.paidToSuppliers,
    required this.paidToEmployees,
    required this.investing,
    required this.financing,
  });

  final Money opening;
  final Money receivedFromCustomers;

  /// Suppliers and other operating expenses (negative when paid out).
  final Money paidToSuppliers;
  final Money paidToEmployees;
  final StatementSection investing;
  final StatementSection financing;

  Money get operating => receivedFromCustomers + paidToSuppliers + paidToEmployees;
  Money get netChange => operating + investing.total + financing.total;
  Money get closing => opening + netChange;
}

class LedgerRow {
  const LedgerRow({
    required this.date,
    required this.entry,
    required this.particulars,
    required this.debit,
    required this.credit,
    required this.balance,
  });

  final DateTime date;
  final JournalEntry entry;
  final String particulars;
  final Money debit;
  final Money credit;

  /// Running balance on the account's normal side.
  final Money balance;
}

/// One account's general ledger for a date range.
class AccountLedger {
  const AccountLedger(this.account, this.opening, this.rows);

  final Account account;
  final Money opening;
  final List<LedgerRow> rows;

  Money get closing => rows.isEmpty ? opening : rows.last.balance;
}

/// Builds the financial statements from posted entries. The same rules run
/// in the database report functions (migration 000700).
class Books {
  Books(List<Account> accounts, List<JournalEntry> entries)
      : _accounts = {for (final a in accounts) a.id: a},
        _entries = [...entries]
          ..sort((a, b) {
            final d = a.date.compareTo(b.date);
            return d != 0 ? d : a.entryNo.compareTo(b.entryNo);
          });

  final Map<String, Account> _accounts;
  final List<JournalEntry> _entries;

  /// Accounts whose lines count as people paid for their work.
  static const employeeCodes = {'2110', '2300', '2310', '2320'};

  /// Accounts settled by customers, besides revenue.
  static const customerCodes = {'1200', '1110', '1120', '2400'};

  /// Entries dated within the range, oldest first.
  List<JournalEntry> entries({DateTime? from, DateTime? to}) =>
      [for (final e in _entries) if (_within(e.date, from, to)) e];

  List<Account> get accounts => _accounts.values.toList()..sort((a, b) => a.code.compareTo(b.code));

  /// Debit minus credit per account id, for entries dated within the range.
  Map<String, Money> _net({DateTime? from, DateTime? to, bool includeClosing = true}) {
    final out = <String, Money>{};
    for (final e in _entries) {
      if (!includeClosing && e.source == JournalSource.closing) continue;
      if (!_within(e.date, from, to)) continue;
      for (final l in e.lines) {
        out[l.accountId] = (out[l.accountId] ?? Money.zero) + l.debit - l.credit;
      }
    }
    return out;
  }

  StatementSection _section(Map<String, Money> net, bool Function(Account) test, {bool credit = false}) {
    final lines = <StatementLine>[];
    for (final a in accounts) {
      if (!test(a)) continue;
      final n = net[a.id] ?? Money.zero;
      if (n.isZero) continue;
      lines.add(StatementLine(a.name, credit ? -n : n, account: a));
    }
    return StatementSection(lines);
  }

  ProfitAndLoss profitAndLoss({required DateTime from, required DateTime to}) {
    final net = _net(from: from, to: to, includeClosing: false);
    bool sub(Account a, AccountSubtype s) => a.subtype == s;
    return ProfitAndLoss(
      from: dateOnly(from),
      to: dateOnly(to),
      revenue: _section(net, (a) => sub(a, AccountSubtype.operatingRevenue), credit: true),
      returns: _section(net, (a) => sub(a, AccountSubtype.contraRevenue)),
      costOfSales: _section(net, (a) => sub(a, AccountSubtype.costOfSales)),
      otherIncome: _section(net, (a) => sub(a, AccountSubtype.otherIncome), credit: true),
      expenses: _section(net,
          (a) => sub(a, AccountSubtype.operatingExpense) || sub(a, AccountSubtype.otherExpense)),
    );
  }

  BalanceSheet balanceSheet({required DateTime asOf}) {
    final net = _net(to: asOf);
    Money sum(bool Function(Account) test) =>
        _section(net, test).total;
    final incomeAndExpenses =
        sum((a) => a.type == AccountType.revenue || a.type == AccountType.expense);
    return BalanceSheet(
      asOf: dateOnly(asOf),
      nonCurrentAssets: _section(net, (a) => a.subtype == AccountSubtype.nonCurrentAsset),
      accumulatedDepreciation: -sum((a) => a.subtype == AccountSubtype.contraAsset),
      currentAssets: _section(net, (a) => a.subtype == AccountSubtype.currentAsset),
      equity: _section(net, (a) => a.subtype == AccountSubtype.equity, credit: true),
      profit: -incomeAndExpenses,
      drawings: sum((a) => a.subtype == AccountSubtype.contraEquity),
      nonCurrentLiabilities:
          _section(net, (a) => a.subtype == AccountSubtype.nonCurrentLiability, credit: true),
      currentLiabilities:
          _section(net, (a) => a.subtype == AccountSubtype.currentLiability, credit: true),
    );
  }

  EquityChanges equityChanges({required DateTime from, required DateTime to}) {
    final dayBefore = dateOnly(from).subtract(const Duration(days: 1));
    final opening = balanceSheet(asOf: dayBefore).totalEquity;
    final net = _net(from: from, to: to, includeClosing: false);
    Money credits(bool Function(Account) test) => -_section(net, test).total;
    return EquityChanges(
      opening: opening,
      capitalIntroduced: credits((a) => a.subtype == AccountSubtype.equity && a.code != '3200'),
      profit: profitAndLoss(from: from, to: to).profit,
      drawings: _section(net, (a) => a.subtype == AccountSubtype.contraEquity).total,
      otherMovements: credits((a) => a.code == '3200'),
    );
  }

  bool _isCash(String accountId) => _accounts[accountId]?.cashFlowCategory == CashFlowCategory.cash;

  Money cashBalance({required DateTime asOf}) {
    final net = _net(to: asOf);
    return net.entries.where((e) => _isCash(e.key)).fold(Money.zero, (s, e) => s + e.value);
  }

  CashFlowStatement cashFlow({required DateTime from, required DateTime to}) {
    final opening = cashBalance(asOf: dateOnly(from).subtract(const Duration(days: 1)));
    var customers = Money.zero;
    var suppliers = Money.zero;
    var employees = Money.zero;
    final investing = <String, Money>{};
    final financing = <String, Money>{};
    for (final e in _entries) {
      if (!_within(e.date, from, to)) continue;
      final cash = e.lines
          .where((l) => _isCash(l.accountId))
          .fold(Money.zero, (s, l) => s + l.debit - l.credit);
      if (cash.isZero) continue;
      // Each other line explains part of the cash: credit minus debit.
      var operating = Money.zero;
      var kind = 0; // 0 suppliers, 1 employees, 2 customers
      for (final l in e.lines) {
        final a = _accounts[l.accountId]!;
        if (a.cashFlowCategory == CashFlowCategory.cash) continue;
        final amount = l.credit - l.debit;
        switch (a.cashFlowCategory) {
          case CashFlowCategory.investing:
            investing[a.id] = (investing[a.id] ?? Money.zero) + amount;
          case CashFlowCategory.financing:
            financing[a.id] = (financing[a.id] ?? Money.zero) + amount;
          case CashFlowCategory.operating || CashFlowCategory.cash:
            operating += amount;
        }
        if (a.type == AccountType.revenue || customerCodes.contains(a.code)) {
          kind = 2;
        } else if (kind == 0 && (a.code.startsWith('62') || employeeCodes.contains(a.code))) {
          kind = 1;
        }
      }
      switch (kind) {
        case 2:
          customers += operating;
        case 1:
          employees += operating;
        default:
          suppliers += operating;
      }
    }
    StatementSection section(Map<String, Money> m) => StatementSection([
          for (final a in accounts)
            if (m[a.id] case final v? when !v.isZero) StatementLine(a.name, v, account: a),
        ]);
    return CashFlowStatement(
      opening: opening,
      receivedFromCustomers: customers,
      paidToSuppliers: suppliers,
      paidToEmployees: employees,
      investing: section(investing),
      financing: section(financing),
    );
  }

  AccountLedger generalLedger(Account account, {DateTime? from, DateTime? to}) {
    final sign = account.normalBalance == NormalBalance.debit;
    Money normal(Money debitMinusCredit) => sign ? debitMinusCredit : -debitMinusCredit;
    final opening = from == null
        ? Money.zero
        : normal(_net(to: dateOnly(from).subtract(const Duration(days: 1)))[account.id] ?? Money.zero);
    var balance = opening;
    final rows = <LedgerRow>[];
    for (final e in _entries) {
      if (!_within(e.date, from, to)) continue;
      final others = {
        for (final l in e.lines)
          if (l.accountId != account.id) l.accountId,
      };
      for (final l in e.lines) {
        if (l.accountId != account.id) continue;
        balance += normal(l.debit - l.credit);
        rows.add(LedgerRow(
          date: e.date,
          entry: e,
          particulars: others.length == 1 ? _accounts[others.single]!.label : e.description,
          debit: l.debit,
          credit: l.credit,
          balance: balance,
        ));
      }
    }
    return AccountLedger(account, opening, rows);
  }

  static bool _within(DateTime d, DateTime? from, DateTime? to) {
    final day = dateOnly(d);
    if (from != null && day.isBefore(dateOnly(from))) return false;
    if (to != null && day.isAfter(dateOnly(to))) return false;
    return true;
  }
}
