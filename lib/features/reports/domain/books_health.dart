import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../../accounting/domain/journal.dart';
import '../../expenses/domain/expense.dart';
import '../../inventory/domain/inventory.dart';
import 'report_builder.dart';

/// One reconciliation: two figures that must be equal.
class HealthCheck {
  const HealthCheck({
    required this.title,
    required this.leftLabel,
    required this.left,
    required this.rightLabel,
    required this.right,
    this.manual,
  });

  final String title;
  final String leftLabel;
  final Money left;
  final String rightLabel;
  final Money right;

  /// Manual journals and opening balances on a control account. They have no
  /// supplier, customer or stock record, so they are shown separately.
  final Money? manual;

  Money get difference => left - right - (manual ?? Money.zero);
  bool get passed => difference.isZero;
}

/// The reconciliations of docs/PLAN.md section 8, on everything posted.
List<HealthCheck> checkBooks(ReportData data, {required DateTime today}) {
  final books = data.books;
  // Entries can be dated ahead, so check through the last one.
  final entries = books.entries();
  final day = dateOnly(today);
  final asOf = entries.isEmpty || entries.last.date.isBefore(day) ? day : dateOnly(entries.last.date);
  final from = entries.isEmpty ? day : dateOnly(entries.first.date);

  final codes = {for (final a in books.accounts) a.id: a.code};
  final byId = {for (final e in entries) e.id: e};

  /// Debit minus credit the entry posts to these accounts.
  Money posted(JournalEntry e, Set<String> accountCodes) => sumMoney([
        for (final l in e.lines)
          if (accountCodes.contains(codes[l.accountId])) l.debit - l.credit,
      ]);

  bool isManual(JournalEntry e) {
    if (e.source == JournalSource.manual) return true;
    // Opening stock has a stock record; opening balances do not.
    if (e.source == JournalSource.opening) return e.sourceId == null;
    final original = byId[e.reversesEntryId];
    return original != null && isManual(original);
  }

  Money control(Set<String> c) => sumMoney(entries.map((e) => posted(e, c)));
  Money manual(Set<String> c) => sumMoney(entries.where(isManual).map((e) => posted(e, c)));

  final trial = trialBalanceRows(books, asOf);
  final sheet = books.balanceSheet(asOf: asOf);
  final equity = books.equityChanges(from: from, to: asOf);
  final cash = books.cashFlow(from: from, to: asOf);

  final stock = {for (final a in InventoryAccount.values) a.code};
  const payables = {'2000'};
  const receivables = {'1200'};

  // Stock bought on credit without a purchase order has no invoice to pay,
  // so it is taken from the stock-in entries: all of them less the orders.
  final stockOnCredit = -sumMoney([
    for (final e in entries)
      if (e.source == JournalSource.stockIn) posted(e, payables),
  ]);
  final ordersReceived = sumMoney(data.purchaseOrders.map((o) => o.receivedValue));
  final owedToSuppliers = sumMoney(data.supplierInvoices.map((i) => i.outstanding)) +
      sumMoney(data.purchaseOrders.map((o) => o.uninvoiced)) +
      (stockOnCredit - ordersReceived) +
      sumMoney([
        for (final e in data.expenses)
          if (e.status == ExpenseStatus.approved && e.paidFrom == ExpensePaidFrom.unpaid) e.amount,
      ]);

  return [
    HealthCheck(
      title: 'Debits equal credits',
      leftLabel: 'Trial balance debits',
      left: sumMoney([for (final b in trial) if (!b.net.isNegative) b.net]),
      rightLabel: 'Trial balance credits',
      right: sumMoney([for (final b in trial) if (b.net.isNegative) -b.net]),
    ),
    HealthCheck(
      title: 'The balance sheet balances',
      leftLabel: 'Total assets',
      left: sheet.totalAssets,
      rightLabel: 'Equity and liabilities',
      right: sheet.totalEquity + sheet.totalLiabilities,
    ),
    HealthCheck(
      title: 'Profit agrees with equity',
      leftLabel: 'Equity from profit, capital and drawings',
      left: equity.closing,
      rightLabel: 'Equity on the balance sheet',
      right: sheet.totalEquity,
    ),
    HealthCheck(
      title: 'Cash flow agrees with cash and bank',
      leftLabel: 'Closing cash on the cash flow statement',
      left: cash.closing,
      rightLabel: 'Cash and bank in the ledger',
      right: books.cashBalance(asOf: asOf),
    ),
    HealthCheck(
      title: 'Inventory agrees with stock records',
      leftLabel: 'Inventory accounts',
      left: control(stock),
      rightLabel: 'Value of stock on hand',
      right: sumMoney(data.ingredients.map((i) => i.stock.value)),
      manual: manual(stock),
    ),
    HealthCheck(
      title: 'Accounts payable agrees with what you owe suppliers',
      leftLabel: 'Accounts Payable (2000)',
      left: -control(payables),
      rightLabel: 'Unpaid supplier invoices, goods and expenses',
      right: owedToSuppliers,
      manual: -manual(payables),
    ),
    HealthCheck(
      title: 'Accounts receivable agrees with what customers owe',
      leftLabel: 'Accounts Receivable (1200)',
      left: control(receivables),
      rightLabel: 'Unpaid customer invoices',
      right: sumMoney(data.customerInvoices.map((i) => i.outstanding)),
      manual: manual(receivables),
    ),
  ];
}
