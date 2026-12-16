import 'package:decimal/decimal.dart';
import 'package:uuid/uuid.dart';

import '../../../core/auth/permissions.dart';
import '../../../core/auth/session.dart';
import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../../accounting/domain/journal.dart';
import '../../accounting/domain/ledger_repository.dart';
import '../../expenses/domain/expense.dart';
import '../../sales/domain/sale_calculator.dart';
import '../domain/receivables.dart';

/// Customers who buy on credit (catering, corporate orders): invoices post
/// Dr Accounts Receivable, Cr revenue and SST; receipts post Dr cash or
/// bank, Cr Accounts Receivable. Mirrors migration 000800.
class ReceivablesService {
  ReceivablesService({
    required LedgerRepository ledger,
    required PermissionPolicy Function() policy,
    required TaxSettings Function() taxSettings,
    void Function()? onChanged,
  })  : _ledger = ledger,
        _policy = policy,
        _tax = taxSettings,
        _onChanged = onChanged ?? (() {});

  static const _uuid = Uuid();
  static const receivablesCode = '1200';
  static const sstCode = '2200';
  static const revenueCodes = {'4000': 'Food', '4100': 'Beverages', '4200': 'Other'};

  final LedgerRepository _ledger;
  final PermissionPolicy Function() _policy;
  final TaxSettings Function() _tax;
  final void Function() _onChanged;

  final _customers = <String, Customer>{};
  final _invoices = <String, CustomerInvoice>{};
  final _done = <String, Object>{};
  var _nextNo = 1;
  Future<void> _queue = Future.value();

  Future<T> _once<T extends Object>(String key, Future<T> Function() body) {
    final result = _queue.then((_) async {
      if (key.trim().isEmpty) throw const ReceivablesException(ReceivablesErrorCode.invalid, 'Missing key.');
      final done = _done[key];
      if (done != null) return done as T;
      final r = await body();
      _done[key] = r;
      _onChanged();
      return r;
    });
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  void _require(AppSession actor) {
    if (!_policy().allows(actor.role, Permission.customersManage)) {
      throw const ReceivablesException(
          ReceivablesErrorCode.notAuthorised, 'You are not allowed to invoice customers.');
    }
  }

  List<Customer> customers() => _customers.values.toList()..sort((a, b) => a.name.compareTo(b.name));
  Customer? customer(String id) => _customers[id];
  List<CustomerInvoice> invoices() => _invoices.values.toList()..sort((a, b) => b.invoiceNo.compareTo(a.invoiceNo));

  /// Unpaid invoices in total; equals the Accounts Receivable balance from
  /// credit sales.
  Money receivablesOwed() => _invoices.values.fold(Money.zero, (s, i) => s + i.outstanding);

  /// Unpaid amounts by days past the due date.
  List<ReceivableAgeing> ageing(DateTime asOf) {
    final rows = <String, ReceivableAgeing>{};
    final today = dateOnly(asOf);
    for (final i in _invoices.values) {
      if (i.isPaid) continue;
      final row = rows.putIfAbsent(i.customerId, () => ReceivableAgeing(_customers[i.customerId]!));
      final late = today.difference(i.dueDate).inDays;
      if (late <= 0) {
        row.notDue += i.outstanding;
      } else if (late <= 30) {
        row.overdue1to30 += i.outstanding;
      } else if (late <= 60) {
        row.overdue31to60 += i.outstanding;
      } else {
        row.overdueOver60 += i.outstanding;
      }
    }
    return rows.values.toList()..sort((a, b) => a.customer.name.compareTo(b.customer.name));
  }

  Future<Customer> saveCustomer({
    required AppSession actor,
    String? id,
    required String name,
    String contact = '',
    String phone = '',
    String email = '',
    int termsDays = 14,
    bool isActive = true,
  }) async {
    _require(actor);
    final n = name.trim();
    if (n.isEmpty) throw const ReceivablesException(ReceivablesErrorCode.invalid, 'Give the customer a name.');
    if (termsDays < 0 || termsDays > 365) {
      throw const ReceivablesException(ReceivablesErrorCode.invalid, 'Payment terms must be 0 to 365 days.');
    }
    if (_customers.values.any((c) => c.id != id && c.name.toLowerCase() == n.toLowerCase())) {
      throw ReceivablesException(ReceivablesErrorCode.invalid, 'There is already a customer called $n.');
    }
    final c = Customer(
      id: id ?? _uuid.v4(),
      name: n,
      contact: contact.trim(),
      phone: phone.trim(),
      email: email.trim(),
      termsDays: termsDays,
      isActive: isActive,
    );
    _customers[c.id] = c;
    _onChanged();
    return c;
  }

  /// SST in [gross] under the current settings: added on top when prices
  /// exclude tax, taken out of the price when they include it.
  ({Money revenue, Money tax}) split(Money gross) {
    final t = _tax();
    if (!t.enabled || t.rate == Decimal.zero) return (revenue: gross, tax: Money.zero);
    if (t.pricesIncludeTax) {
      final tax = Money(((gross.value * t.rate) / (Decimal.fromInt(100) + t.rate)).toDecimal(scaleOnInfinitePrecision: 10))
          .rounded();
      return (revenue: gross - tax, tax: tax);
    }
    return (revenue: gross, tax: Money(((gross.value * t.rate) / Decimal.fromInt(100)).toDecimal(scaleOnInfinitePrecision: 10)).rounded());
  }

  Future<CustomerInvoice> createInvoice({
    required AppSession actor,
    required String customerId,
    required DateTime date,
    required List<InvoiceLine> lines,
    required String idempotencyKey,
  }) =>
      _once('cinv:$idempotencyKey', () async {
        _require(actor);
        final c = _customers[customerId];
        if (c == null || !c.isActive) {
          throw const ReceivablesException(ReceivablesErrorCode.notFound, 'Choose an active customer.');
        }
        if (lines.isEmpty) throw const ReceivablesException(ReceivablesErrorCode.invalid, 'Add at least one line.');
        for (final l in lines) {
          if (l.description.trim().isEmpty || !revenueCodes.containsKey(l.revenueCode)) {
            throw const ReceivablesException(ReceivablesErrorCode.invalid, 'Each line needs a description and a kind.');
          }
          if (l.amount <= Money.zero || l.amount.rounded() != l.amount) {
            throw const ReceivablesException(ReceivablesErrorCode.invalid, 'Amounts must be more than 0, in sen.');
          }
        }
        final gross = lines.fold(Money.zero, (s, l) => s + l.amount);
        final (:revenue, :tax) = split(gross);
        final total = revenue + tax;
        final byCode = <String, Money>{};
        for (final l in lines) {
          byCode[l.revenueCode] = (byCode[l.revenueCode] ?? Money.zero) + l.amount;
        }
        if (_tax().pricesIncludeTax && !tax.isZero) {
          // Take the tax out of the largest revenue line so revenue + tax = total.
          final top = byCode.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
          byCode[top] = byCode[top]! - tax;
        }
        final id = _uuid.v4();
        final no = _nextNo++;
        final entry = await _ledger.post(
          JournalDraft(
            date: date,
            description: 'Invoice INV-$no to ${c.name}',
            source: JournalSource.sale,
            sourceId: id,
            lines: [
              JournalLineInput(accountId: (await _ledger.accountByCode(receivablesCode)).id, debit: total),
              for (final e in byCode.entries)
                JournalLineInput(accountId: (await _ledger.accountByCode(e.key)).id, credit: e.value),
              if (!tax.isZero) JournalLineInput(accountId: (await _ledger.accountByCode(sstCode)).id, credit: tax),
            ],
          ),
          idempotencyKey: 'customer-invoice:$idempotencyKey',
          actorId: actor.user.id,
        );
        final inv = CustomerInvoice(
          id: id,
          invoiceNo: no,
          customerId: c.id,
          date: dateOnly(date),
          dueDate: dateOnly(date).add(Duration(days: c.termsDays)),
          lines: lines,
          tax: tax,
          total: total,
          journalEntryId: entry.id,
        );
        _invoices[id] = inv;
        return inv;
      });

  Future<CustomerInvoice> receive({
    required AppSession actor,
    required String invoiceId,
    required Money amount,
    required ExpensePaidFrom paidTo,
    required DateTime date,
    required String idempotencyKey,
  }) =>
      _once('crec:$idempotencyKey', () async {
        _require(actor);
        final inv = _invoices[invoiceId];
        if (inv == null) throw const ReceivablesException(ReceivablesErrorCode.notFound, 'Invoice not found.');
        if (paidTo == ExpensePaidFrom.unpaid) {
          throw const ReceivablesException(ReceivablesErrorCode.invalid, 'Choose cash or bank.');
        }
        if (amount <= Money.zero || amount > inv.outstanding || amount.rounded() != amount) {
          throw ReceivablesException(
              ReceivablesErrorCode.invalid, 'Receive more than 0 and at most ${inv.outstanding.format()}.');
        }
        final id = _uuid.v4();
        final entry = await _ledger.post(
          JournalDraft(
            date: date,
            description: 'Payment from ${_customers[inv.customerId]!.name} for INV-${inv.invoiceNo}',
            source: JournalSource.sale,
            sourceId: id,
            lines: [
              JournalLineInput(accountId: (await _ledger.accountByCode(paidTo.accountCode)).id, debit: amount),
              JournalLineInput(accountId: (await _ledger.accountByCode(receivablesCode)).id, credit: amount),
            ],
          ),
          idempotencyKey: 'customer-receipt:$idempotencyKey',
          actorId: actor.user.id,
        );
        final next = inv.withReceipt(
            CustomerReceipt(id: id, date: dateOnly(date), amount: amount, paidTo: paidTo, journalEntryId: entry.id));
        _invoices[inv.id] = next;
        return next;
      });
}
