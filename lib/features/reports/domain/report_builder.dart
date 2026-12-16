import 'package:decimal/decimal.dart';
import 'package:intl/intl.dart';

import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../../accounting/domain/account.dart';
import '../../accounting/domain/statements.dart';
import '../../customers/domain/receivables.dart';
import '../../expenses/domain/expense.dart';
import '../../inventory/domain/inventory.dart';
import '../../sales/domain/sale.dart';
import '../../suppliers/domain/purchasing.dart';
import 'report_kind.dart';
import 'report_table.dart';

/// The records reports are built from.
class ReportData {
  const ReportData({
    required this.books,
    required this.sales,
    required this.refunds,
    required this.expenses,
    required this.ingredients,
    required this.movements,
    required this.suppliers,
    required this.supplierInvoices,
    required this.purchaseOrders,
    required this.customers,
    required this.customerInvoices,
  });

  final Books books;
  final List<Sale> sales;
  final List<Refund> refunds;
  final List<Expense> expenses;
  final List<Ingredient> ingredients;
  final List<StockMovement> movements;
  final List<Supplier> suppliers;
  final List<SupplierInvoice> supplierInvoices;
  final List<PurchaseOrder> purchaseOrders;
  final List<Customer> customers;
  final List<CustomerInvoice> customerInvoices;
}

const _h = ReportRowStyle.heading;
const _t = ReportRowStyle.total;

ReportColumn _col(String label) => ReportColumn(label);
ReportColumn _num(String label) => ReportColumn(label, numeric: true);

Money sumMoney(Iterable<Money> amounts) => amounts.fold(Money.zero, (a, b) => a + b);

/// Builds one report for the days [from] to [to], both included.
ReportTable buildReport(ReportKind kind, ReportData data, {required DateTime from, required DateTime to}) =>
    _Builder(kind, data, dateOnly(from), dateOnly(to)).build();

class _Builder {
  _Builder(this.kind, this.data, this.from, this.to);

  final ReportKind kind;
  final ReportData data;
  final DateTime from;
  final DateTime to;

  bool _upTo(DateTime d) => !dateOnly(d).isAfter(to);
  bool _in(DateTime d) => !dateOnly(d).isBefore(from) && _upTo(d);

  ReportTable _table(List<ReportColumn> columns, List<ReportRow> rows, {List<String> notes = const []}) =>
      ReportTable(
        title: kind.label,
        period: kind.asAt
            ? 'As at ${reportDate.format(to)}'
            : '${reportDate.format(from)} to ${reportDate.format(to)}',
        columns: columns,
        rows: rows,
        notes: notes,
      );

  ReportTable build() => switch (kind) {
        ReportKind.salesDaily => _sales('Day', (t, _) => (_iso(t), DateFormat('EEE d MMM yyyy').format(t))),
        ReportKind.salesWeekly => _sales('Week', (t, _) {
            final monday = DateTime(t.year, t.month, t.day - (t.weekday - 1));
            final sunday = DateTime(monday.year, monday.month, monday.day + 6);
            return (_iso(monday), '${DateFormat('d MMM').format(monday)} – ${reportDate.format(sunday)}');
          }),
        ReportKind.salesMonthly =>
          _sales('Month', (t, _) => (_iso(t).substring(0, 7), DateFormat('MMMM yyyy').format(t))),
        ReportKind.salesHourly => _sales('Hour', (t, _) {
            String h(int v) => '${(v % 24).toString().padLeft(2, '0')}:00';
            return (h(t.hour), '${h(t.hour)} – ${h(t.hour + 1)}');
          }),
        ReportKind.salesByPayment =>
          _sales('Payment method', (_, s) => ('${s.paymentMethod.index}', s.paymentMethod.label)),
        ReportKind.salesByCashier =>
          _sales('Cashier', (_, s) => ('${s.cashierName}|${s.cashierId}', s.cashierName)),
        ReportKind.productPerformance => _products(),
        ReportKind.expensesByCategory => _expensesBy('Category', (e) => e.category.name),
        ReportKind.expensesBySupplier =>
          _expensesBy('Supplier', (e) => e.supplierName.isEmpty ? 'No supplier' : e.supplierName),
        ReportKind.expenseList => _expenseList(),
        ReportKind.stockValuation => _valuation(),
        ReportKind.stockMovements => _movements(),
        ReportKind.supplierBalances => _supplierBalances(),
        ReportKind.supplierPayments => _supplierPayments(),
        ReportKind.customerBalances => _customerBalances(),
        ReportKind.customerPayments => _customerPayments(),
        ReportKind.profitAndLoss => _profitAndLoss(),
        ReportKind.balanceSheet => _balanceSheet(),
        ReportKind.equityChanges => _equity(),
        ReportKind.cashFlow => _cashFlow(),
        ReportKind.trialBalance => _trialBalance(),
        ReportKind.generalLedger => _ledger(),
        ReportKind.generalJournal => _journal(),
      };

  static String _iso(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  // --- Sales -----------------------------------------------------------------

  /// Voided sales are left out. A refund counts on the day it was paid,
  /// as in the ledger. [keyOf] gives a sort key and the label to show.
  ReportTable _sales(String label, (String, String) Function(DateTime, Sale) keyOf) {
    final groups = <String, _SalesFigures>{};
    _SalesFigures at(DateTime t, Sale s) {
      final (key, name) = keyOf(t, s);
      return groups.putIfAbsent(key, () => _SalesFigures(name));
    }

    final byId = <String, Sale>{};
    for (final s in data.sales) {
      if (s.status == SaleStatus.voided) continue;
      byId[s.id] = s;
      if (!_in(s.businessDate)) continue;
      at(s.createdAt, s)
        ..orders += 1
        ..items += s.itemCount
        ..gross += sumMoney(s.lines.map((l) => l.revenue))
        ..discounts += s.discount
        ..tax += s.tax
        ..taken += s.total;
    }
    for (final r in data.refunds) {
      final s = byId[r.saleId];
      if (s == null || !_in(r.createdAt)) continue;
      final tax = sumMoney(r.lines.map((l) => l.tax));
      at(r.createdAt, s)
        ..items -= r.lines.fold(0, (n, l) => n + l.quantity)
        ..refunds += r.amountBeforeRounding - tax
        ..tax -= tax
        ..taken -= r.amountPaid;
    }
    final total = _SalesFigures('Total');
    groups.values.forEach(total.add);
    return _table(
      [
        _col(label),
        for (final c in const [
          'Orders', 'Items', 'Sales', 'Discounts', 'Refunds', 'Net sales', 'SST', 'Rounding', 'Money taken',
        ])
          _num(c),
      ],
      [
        for (final k in groups.keys.toList()..sort()) ReportRow(groups[k]!.cells),
        ReportRow(total.cells, style: _t),
      ],
      notes: const [
        'Counter sales only, without voided sales. Invoices to credit customers are in the customer reports.',
        'Net sales = sales − discounts − refunds, before SST. Money taken = net sales + SST + cash rounding.',
      ],
    );
  }

  ReportTable _products() {
    final rows = <String, _ProductFigures>{};
    _ProductFigures at(SaleLine l) => rows.putIfAbsent(l.productId, () => _ProductFigures(l.productName));
    SaleLine line(Sale s, int? no) => s.lines.firstWhere((l) => l.lineNo == no);

    final live = {for (final s in data.sales) if (s.status != SaleStatus.voided) s.id: s};
    for (final s in live.values) {
      if (!_in(s.businessDate)) continue;
      for (final l in s.lines) {
        at(l)
          ..quantity += l.quantity
          ..net += l.total - l.tax;
      }
    }
    for (final r in data.refunds) {
      final s = live[r.saleId];
      if (s == null || !_in(r.createdAt)) continue;
      for (final rl in r.lines) {
        at(line(s, rl.saleLineNo))
          ..quantity -= rl.quantity
          ..net -= rl.total - rl.tax;
      }
    }
    for (final m in data.movements) {
      if (m.type != MovementType.sale && m.type != MovementType.refundReturn) continue;
      final s = live[m.sourceId];
      if (s == null || !_in(m.date)) continue;
      final p = at(line(s, m.saleLineNo));
      p.cost = (p.cost ?? Money.zero) - m.cost;
    }

    final sorted = rows.values.toList()
      ..sort((a, b) {
        final byNet = b.net.compareTo(a.net);
        return byNet != 0 ? byNet : a.name.compareTo(b.name);
      });
    final net = sumMoney(sorted.map((p) => p.net));
    final cost = sumMoney(sorted.map((p) => p.cost ?? Money.zero));
    return _table(
      [
        _num('Rank'), _col('Product'), _num('Sold'), _num('Net sales'), _num('Ingredient cost'),
        _num('Margin'), _num('Margin %'), _num('Share %'),
      ],
      [
        for (final (i, p) in sorted.indexed)
          ReportRow([
            i + 1,
            p.name,
            p.quantity,
            p.net,
            p.cost,
            p.cost == null ? null : p.net - p.cost!,
            p.cost == null ? null : _pct(p.net - p.cost!, p.net),
            _pct(p.net, net),
          ]),
        ReportRow([
          null, 'Total', sorted.fold<int>(0, (n, p) => n + p.quantity), net, cost, net - cost,
          _pct(net - cost, net), null,
        ], style: _t),
      ],
      notes: [
        'Sold and net sales are after refunds and discounts, before SST.',
        if (sorted.any((p) => p.cost == null))
          'Products without a recipe have no ingredient cost, so the total margin is higher than it should be.',
      ],
    );
  }

  static Decimal? _pct(Money part, Money whole) => safePercent(part, whole, scale: 1);

  // --- Expenses --------------------------------------------------------------

  ReportTable _expensesBy(String label, String Function(Expense) keyOf) {
    final groups = <String, List<Expense>>{};
    for (final e in data.expenses) {
      if (e.status == ExpenseStatus.approved && _in(e.date)) (groups[keyOf(e)] ??= []).add(e);
    }
    final totals = {for (final g in groups.entries) g.key: sumMoney(g.value.map((e) => e.amount))};
    final keys = totals.keys.toList()
      ..sort((a, b) {
        final c = totals[b]!.compareTo(totals[a]!);
        return c != 0 ? c : a.compareTo(b);
      });
    final total = sumMoney(totals.values);
    return _table(
      [_col(label), _num('Expenses'), _num('Amount'), _num('Share %')],
      [
        for (final k in keys) ReportRow([k, groups[k]!.length, totals[k], _pct(totals[k]!, total)]),
        ReportRow(['Total', groups.values.fold<int>(0, (n, g) => n + g.length), total, null], style: _t),
      ],
      notes: const [
        'Approved expenses only. Goods received on purchase orders are in the inventory and supplier reports.',
      ],
    );
  }

  ReportTable _expenseList() {
    final list = [for (final e in data.expenses) if (_in(e.date)) e]
      ..sort((a, b) {
        final c = a.date.compareTo(b.date);
        return c != 0 ? c : a.expenseNo.compareTo(b.expenseNo);
      });
    Money of(ExpenseStatus s) => sumMoney(list.where((e) => e.status == s).map((e) => e.amount));
    return _table(
      [
        _col('Date'), _col('No.'), _col('Expense'), _col('Category'), _col('Supplier'), _col('Paid from'),
        _col('Status'), _num('Amount'),
      ],
      [
        for (final e in list)
          ReportRow([
            e.date, e.expenseNo, e.name, e.category.name, e.supplierName, e.paidFrom.label, e.status.label, e.amount,
          ]),
        for (final s in ExpenseStatus.values)
          if (s != ExpenseStatus.approved && list.any((e) => e.status == s))
            ReportRow([null, null, '${s.label} (not counted)', null, null, null, null, of(s)], style: _h),
        ReportRow([null, null, 'Total approved', null, null, null, null, of(ExpenseStatus.approved)], style: _t),
      ],
    );
  }

  // --- Inventory -------------------------------------------------------------

  ReportTable _valuation() {
    final rows = <ReportRow>[];
    var total = Money.zero;
    final items = [...data.ingredients]..sort((a, b) => a.name.compareTo(b.name));
    for (final account in InventoryAccount.values) {
      final group = items.where((i) => i.account == account).toList();
      if (group.isEmpty) continue;
      rows.add(ReportRow([account.label, null, null, null, null, null], style: _h));
      var subtotal = Money.zero;
      for (final i in group) {
        var qty = Decimal.zero;
        var value = Money.zero;
        for (final m in data.movements) {
          if (m.ingredientId != i.id || !_upTo(m.date)) continue;
          qty += m.quantity;
          value += m.cost;
        }
        subtotal += value;
        final status = qty <= Decimal.zero
            ? StockStatus.out
            : qty <= i.minStock
                ? StockStatus.low
                : StockStatus.ok;
        final average = qty > Decimal.zero
            ? (value.value / qty).toDecimal(scaleOnInfinitePrecision: 10).round(scale: 4)
            : null;
        rows.add(ReportRow([i.name, qty, i.baseUnit.symbol, average, value, status.label]));
      }
      rows.add(ReportRow(['Total ${account.label.toLowerCase()}', null, null, null, subtotal, null], style: _t));
      total += subtotal;
    }
    rows.add(ReportRow(['Total inventory', null, null, null, total, null], style: _t));
    return _table(
      [_col('Item'), _num('Quantity'), _col('Unit'), _num('Average cost'), _num('Value'), _col('Status')],
      rows,
    );
  }

  ReportTable _movements() {
    final items = {for (final i in data.ingredients) i.id: i};
    final list = [for (final m in data.movements) if (_in(m.date)) m]
      ..sort((a, b) {
        final c = items[a.ingredientId]!.name.compareTo(items[b.ingredientId]!.name);
        if (c != 0) return c;
        final d = a.date.compareTo(b.date);
        return d != 0 ? d : a.createdAt.compareTo(b.createdAt);
      });
    return _table(
      [
        _col('Item'), _col('Date'), _col('Movement'), _num('Quantity'), _col('Unit'), _num('Value'), _col('Note'),
      ],
      [
        for (final m in list)
          ReportRow([
            items[m.ingredientId]!.name, m.date, m.type.label, m.quantity, items[m.ingredientId]!.baseUnit.symbol,
            m.cost, m.reason,
          ]),
        ReportRow(['Net change in value', null, null, null, null, sumMoney(list.map((m) => m.cost)), null],
            style: _t),
      ],
    );
  }

  // --- Suppliers and customers -----------------------------------------------

  /// Whole calendar days, unaffected by clock changes.
  static int _days(DateTime a, DateTime b) =>
      DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

  ReportTable _supplierBalances() {
    final names = {for (final s in data.suppliers) s.id: s.name};
    final list = [for (final i in data.supplierInvoices) if (_upTo(i.date)) i]
      ..sort((a, b) {
        final c = names[a.supplierId]!.compareTo(names[b.supplierId]!);
        return c != 0 ? c : a.date.compareTo(b.date);
      });
    final rows = <ReportRow>[];
    final totals = List.filled(5, Money.zero);
    for (final i in list) {
      final paid = sumMoney(i.payments.where((p) => _upTo(p.date)).map((p) => p.amount));
      final owed = i.amount - paid;
      final age = _days(i.date, to);
      final cells = [
        i.amount,
        paid,
        age <= 30 ? owed : Money.zero,
        age > 30 && age <= 60 ? owed : Money.zero,
        age > 60 ? owed : Money.zero,
      ];
      for (final (c, m) in cells.indexed) {
        totals[c] += m;
      }
      rows.add(ReportRow([names[i.supplierId], i.reference, i.date, i.dueDate, ...cells]));
    }
    rows.add(ReportRow(['Total', null, null, null, ...totals], style: _t));
    final waiting = sumMoney(data.purchaseOrders.map((o) => o.uninvoiced));
    return _table(
      [
        _col('Supplier'), _col('Invoice'), _col('Date'), _col('Due'), _num('Amount'), _num('Paid'),
        _num('Owed 0–30 days'), _num('31–60 days'), _num('Over 60 days'),
      ],
      rows,
      notes: [
        'Days are counted from the invoice date.',
        if (!waiting.isZero) 'Goods received and not invoiced yet, as of now: ${waiting.format()}.',
      ],
    );
  }

  ReportTable _customerBalances() {
    final names = {for (final c in data.customers) c.id: c.name};
    final list = [for (final i in data.customerInvoices) if (_upTo(i.date)) i]
      ..sort((a, b) {
        final c = names[a.customerId]!.compareTo(names[b.customerId]!);
        return c != 0 ? c : a.invoiceNo.compareTo(b.invoiceNo);
      });
    final rows = <ReportRow>[];
    final totals = List.filled(6, Money.zero);
    for (final i in list) {
      final received = sumMoney(i.receipts.where((r) => _upTo(r.date)).map((r) => r.amount));
      final owed = i.total - received;
      final late = _days(i.dueDate, to);
      final cells = [
        i.total,
        received,
        late <= 0 ? owed : Money.zero,
        late > 0 && late <= 30 ? owed : Money.zero,
        late > 30 && late <= 60 ? owed : Money.zero,
        late > 60 ? owed : Money.zero,
      ];
      for (final (c, m) in cells.indexed) {
        totals[c] += m;
      }
      rows.add(ReportRow([names[i.customerId], 'INV-${i.invoiceNo}', i.date, i.dueDate, ...cells]));
    }
    rows.add(ReportRow(['Total', null, null, null, ...totals], style: _t));
    return _table(
      [
        _col('Customer'), _col('Invoice'), _col('Date'), _col('Due'), _num('Amount'), _num('Received'),
        _num('Not due'), _num('1–30 late'), _num('31–60 late'), _num('Over 60 late'),
      ],
      rows,
    );
  }

  ReportTable _payments(String who, String how, List<(DateTime, String, String, String, Money)> list) {
    list.sort((a, b) => a.$1.compareTo(b.$1));
    return _table(
      [_col('Date'), _col(who), _col('Invoice'), _col(how), _num('Amount')],
      [
        for (final p in list) ReportRow([p.$1, p.$2, p.$3, p.$4, p.$5]),
        ReportRow(['Total', null, null, null, sumMoney(list.map((p) => p.$5))], style: _t),
      ],
    );
  }

  ReportTable _supplierPayments() {
    final names = {for (final s in data.suppliers) s.id: s.name};
    return _payments('Supplier', 'Paid from', [
      for (final i in data.supplierInvoices)
        for (final p in i.payments)
          if (_in(p.date)) (p.date, names[i.supplierId]!, i.reference, p.paidFrom.label, p.amount),
    ]);
  }

  ReportTable _customerPayments() {
    final names = {for (final c in data.customers) c.id: c.name};
    return _payments('Customer', 'Received into', [
      for (final i in data.customerInvoices)
        for (final r in i.receipts)
          if (_in(r.date)) (r.date, names[i.customerId]!, 'INV-${i.invoiceNo}', r.paidTo.label, r.amount),
    ]);
  }

  // --- Accounting ------------------------------------------------------------

  ReportTable _statement(List<ReportRow> rows) => _table([_col('Item'), _num('RM')], rows);

  static ReportRow _head(String s) => ReportRow([s, null], style: _h);
  static ReportRow _line(String s, Money m) => ReportRow([s, m]);
  static ReportRow _total(String s, Money m) => ReportRow([s, m], style: _t);
  static List<ReportRow> _lines(StatementSection s, {bool negate = false}) =>
      [for (final l in s.lines) _line(l.label, negate ? -l.amount : l.amount)];

  ReportTable _profitAndLoss() {
    final p = data.books.profitAndLoss(from: from, to: to);
    return _statement([
      _head('Revenue'),
      ..._lines(p.revenue),
      ..._lines(p.returns, negate: true),
      _total('Net revenue', p.netRevenue),
      _head('Less: cost of sales'),
      ..._lines(p.costOfSales),
      _total('Total cost of sales', p.costOfSales.total),
      _total('Gross profit', p.grossProfit),
      if (!p.otherIncome.isEmpty) ...[_head('Other income'), ..._lines(p.otherIncome)],
      _head('Less: expenses'),
      ..._lines(p.expenses),
      _total('Total expenses', p.expenses.total),
      _total(p.profit.isNegative ? 'Loss for the period' : 'Profit for the period', p.profit),
    ]);
  }

  ReportTable _balanceSheet() {
    final b = data.books.balanceSheet(asOf: to);
    return _statement([
      _head('Non-current assets'),
      ..._lines(b.nonCurrentAssets),
      if (!b.accumulatedDepreciation.isZero) _line('Less: accumulated depreciation', -b.accumulatedDepreciation),
      _total('Total non-current assets', b.netNonCurrentAssets),
      _head('Current assets'),
      ..._lines(b.currentAssets),
      _total('Total current assets', b.currentAssets.total),
      _total('Total assets', b.totalAssets),
      _head('Equity'),
      ..._lines(b.equity),
      _line('Profit not yet closed', b.profit),
      if (!b.drawings.isZero) _line('Less: drawings', -b.drawings),
      _total('Total equity', b.totalEquity),
      _head('Non-current liabilities'),
      ..._lines(b.nonCurrentLiabilities),
      _total('Total non-current liabilities', b.nonCurrentLiabilities.total),
      _head('Current liabilities'),
      ..._lines(b.currentLiabilities),
      _total('Total current liabilities', b.currentLiabilities.total),
      _total('Total equity and liabilities', b.totalEquity + b.totalLiabilities),
    ]);
  }

  ReportTable _equity() {
    final e = data.books.equityChanges(from: from, to: to);
    return _statement([
      _line('Opening equity', e.opening),
      _line('Capital introduced and opening balances', e.capitalIntroduced),
      _line(e.profit.isNegative ? 'Loss for the period' : 'Profit for the period', e.profit),
      _line('Less: drawings', -e.drawings),
      if (!e.otherMovements.isZero) _line('Other movements in retained earnings', e.otherMovements),
      _total('Closing equity', e.closing),
    ]);
  }

  ReportTable _cashFlow() {
    final c = data.books.cashFlow(from: from, to: to);
    return _statement([
      _head('Operating activities'),
      _line('Received from customers', c.receivedFromCustomers),
      _line('Paid to suppliers and for expenses', c.paidToSuppliers),
      if (!c.paidToEmployees.isZero) _line('Paid to employees', c.paidToEmployees),
      _total('Net cash from operating activities', c.operating),
      _head('Investing activities'),
      ..._lines(c.investing),
      _total('Net cash from investing activities', c.investing.total),
      _head('Financing activities'),
      ..._lines(c.financing),
      _total('Net cash from financing activities', c.financing.total),
      _total('Net change in cash and bank', c.netChange),
      _line('Cash and bank at the start', c.opening),
      _total('Cash and bank at the end', c.closing),
    ]);
  }

  ReportTable _trialBalance() {
    final balances = trialBalanceRows(data.books, to);
    return _table(
      [_col('Folio'), _col('Account'), _num('Debit (RM)'), _num('Credit (RM)')],
      [
        for (final b in balances)
          ReportRow([
            b.account.code, b.account.name, b.net.isNegative ? null : b.net, b.net.isNegative ? -b.net : null,
          ]),
        ReportRow([
          null,
          'Total',
          sumMoney([for (final b in balances) if (!b.net.isNegative) b.net]),
          sumMoney([for (final b in balances) if (b.net.isNegative) -b.net]),
        ], style: _t),
      ],
    );
  }

  static Money? _orNull(Money m) => m.isZero ? null : m;

  ReportTable _ledger() {
    final rows = <ReportRow>[];
    for (final a in data.books.accounts) {
      final l = data.books.generalLedger(a, from: from, to: to);
      if (l.rows.isEmpty && l.opening.isZero) continue;
      rows.add(ReportRow([null, null, a.label, null, null, null], style: _h));
      rows.add(ReportRow([from, null, 'Opening balance', null, null, l.opening]));
      for (final r in l.rows) {
        rows.add(ReportRow(
            [r.date, 'J-${r.entry.entryNo}', r.particulars, _orNull(r.debit), _orNull(r.credit), r.balance]));
      }
      rows.add(ReportRow([
        null, null, 'Closing balance', sumMoney(l.rows.map((r) => r.debit)), sumMoney(l.rows.map((r) => r.credit)),
        l.closing,
      ], style: _t));
    }
    return _table(
      [
        _col('Date'), _col('Entry'), _col('Particulars'), _num('Debit (RM)'), _num('Credit (RM)'),
        _num('Balance (RM)'),
      ],
      rows,
    );
  }

  ReportTable _journal() {
    final accounts = {for (final a in data.books.accounts) a.id: a};
    final entries = data.books.entries(from: from, to: to);
    return _table(
      [_col('Date'), _col('Particulars'), _col('Folio'), _num('Debit (RM)'), _num('Credit (RM)')],
      [
        for (final e in entries) ...[
          ReportRow([e.date, 'J-${e.entryNo} ${e.description}', null, null, null], style: _h),
          for (final l in e.lines)
            ReportRow([
              null, accounts[l.accountId]!.name, accounts[l.accountId]!.code, _orNull(l.debit), _orNull(l.credit),
            ]),
        ],
        ReportRow([
          null, 'Total', null, sumMoney(entries.map((e) => e.totalDebit)), sumMoney(entries.map((e) => e.totalCredit)),
        ], style: _t),
      ],
    );
  }
}

/// Every account with a balance at [asOf], as debit minus credit.
List<({Account account, Money net})> trialBalanceRows(Books books, DateTime asOf) {
  final net = <String, Money>{};
  for (final e in books.entries(to: asOf)) {
    for (final l in e.lines) {
      net[l.accountId] = (net[l.accountId] ?? Money.zero) + l.debit - l.credit;
    }
  }
  return [
    for (final a in books.accounts)
      if (net[a.id] case final n? when !n.isZero) (account: a, net: n),
  ];
}

class _SalesFigures {
  _SalesFigures(this.name);

  final String name;
  var orders = 0;
  var items = 0;
  var gross = Money.zero;
  var discounts = Money.zero;
  var refunds = Money.zero;
  var tax = Money.zero;
  var taken = Money.zero;

  Money get net => gross - discounts - refunds;

  void add(_SalesFigures o) {
    orders += o.orders;
    items += o.items;
    gross += o.gross;
    discounts += o.discounts;
    refunds += o.refunds;
    tax += o.tax;
    taken += o.taken;
  }

  List<Object?> get cells =>
      [name, orders, items, gross, discounts, refunds, net, tax, taken - net - tax, taken];
}

class _ProductFigures {
  _ProductFigures(this.name);

  final String name;
  var quantity = 0;
  var net = Money.zero;

  /// Null while nothing sold had a recipe.
  Money? cost;
}
