import 'package:decimal/decimal.dart';
import 'package:uuid/uuid.dart';

import '../../../core/auth/permissions.dart';
import '../../../core/auth/session.dart';
import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../../accounting/domain/journal.dart';
import '../../accounting/domain/ledger_repository.dart';
import '../../expenses/domain/expense.dart';
import '../../inventory/application/inventory_service.dart';
import '../domain/purchasing.dart';

/// Suppliers and purchasing: purchase order → goods receipt → supplier
/// invoice → payment (PRD 4.7). Receipts go through stock in as "not paid
/// yet", so Accounts Payable rises when goods arrive; an invoice only
/// posts any price difference; payments clear Accounts Payable. Mirrors
/// migration 000800.
class PurchasingService {
  PurchasingService({
    required LedgerRepository ledger,
    required InventoryService inventory,
    required PermissionPolicy Function() policy,
    Clock? clock,
    void Function()? onChanged,
  })  : _ledger = ledger,
        _inventory = inventory,
        _policy = policy,
        _clock = clock ?? DateTime.now,
        _onChanged = onChanged ?? (() {});

  static const _uuid = Uuid();
  static const payablesCode = '2000';

  final LedgerRepository _ledger;
  final InventoryService _inventory;
  final PermissionPolicy Function() _policy;
  final Clock _clock;
  final void Function() _onChanged;

  final _suppliers = <String, Supplier>{};
  final _orders = <String, PurchaseOrder>{};
  final _receipts = <GoodsReceipt>[];
  final _invoices = <String, SupplierInvoice>{};
  final _prices = <SupplierPrice>[];
  final _done = <String, Object>{};
  var _nextPo = 1;
  var _nextGr = 1;
  Future<void> _queue = Future.value();

  /// Runs changes one at a time, once per idempotency key.
  Future<T> _once<T extends Object>(String key, Future<T> Function() body) {
    final result = _queue.then((_) async {
      if (key.trim().isEmpty) throw const PurchasingException(PurchasingErrorCode.invalid, 'Missing key.');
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
    if (!_policy().allows(actor.role, Permission.suppliersManage)) {
      throw const PurchasingException(PurchasingErrorCode.notAuthorised, 'You are not allowed to manage suppliers.');
    }
  }

  // -------------------------------------------------------------------------
  // Reads
  // -------------------------------------------------------------------------

  List<Supplier> suppliers() => _suppliers.values.toList()..sort((a, b) => a.name.compareTo(b.name));
  Supplier? supplier(String id) => _suppliers[id];

  List<PurchaseOrder> purchaseOrders() => _orders.values.toList()..sort((a, b) => b.poNo.compareTo(a.poNo));
  PurchaseOrder? purchaseOrder(String id) => _orders[id];

  List<GoodsReceipt> receipts(String purchaseOrderId) =>
      [for (final r in _receipts) if (r.purchaseOrderId == purchaseOrderId) r];

  List<SupplierInvoice> invoices() => _invoices.values.toList()..sort((a, b) => b.date.compareTo(a.date));

  /// Prices paid for an ingredient, newest first.
  List<SupplierPrice> priceHistory(String ingredientId) =>
      [for (final p in _prices.reversed) if (p.ingredientId == ingredientId) p];

  /// What the purchasing records say is owed: unpaid invoices plus goods
  /// received but not invoiced yet. Equals the change in Accounts Payable
  /// from purchasing.
  Money payablesOwed() =>
      _invoices.values.fold(Money.zero, (s, i) => s + i.outstanding) +
      _orders.values.fold(Money.zero, (s, o) => s + o.uninvoiced);

  /// Unpaid invoices by supplier and age in days since the invoice date.
  List<AgeingRow> ageing(DateTime asOf) {
    final rows = <String, AgeingRow>{};
    final today = dateOnly(asOf);
    for (final i in _invoices.values) {
      if (i.isPaid) continue;
      final row = rows.putIfAbsent(i.supplierId, () => AgeingRow(_suppliers[i.supplierId]!));
      final age = today.difference(dateOnly(i.date)).inDays;
      if (age <= 30) {
        row.days0to30 += i.outstanding;
      } else if (age <= 60) {
        row.days31to60 += i.outstanding;
      } else {
        row.over60 += i.outstanding;
      }
    }
    return rows.values.toList()..sort((a, b) => a.supplier.name.compareTo(b.supplier.name));
  }

  // -------------------------------------------------------------------------
  // Suppliers
  // -------------------------------------------------------------------------

  Future<Supplier> saveSupplier({
    required AppSession actor,
    String? id,
    required String name,
    String contact = '',
    String phone = '',
    String email = '',
    int termsDays = 30,
    bool isActive = true,
  }) async {
    _require(actor);
    final n = name.trim();
    if (n.isEmpty) throw const PurchasingException(PurchasingErrorCode.invalid, 'Give the supplier a name.');
    if (termsDays < 0 || termsDays > 365) {
      throw const PurchasingException(PurchasingErrorCode.invalid, 'Payment terms must be 0 to 365 days.');
    }
    if (_suppliers.values.any((s) => s.id != id && s.name.toLowerCase() == n.toLowerCase())) {
      throw PurchasingException(PurchasingErrorCode.invalid, 'There is already a supplier called $n.');
    }
    final s = Supplier(
      id: id ?? _uuid.v4(),
      name: n,
      contact: contact.trim(),
      phone: phone.trim(),
      email: email.trim(),
      termsDays: termsDays,
      isActive: isActive,
    );
    _suppliers[s.id] = s;
    _onChanged();
    return s;
  }

  // -------------------------------------------------------------------------
  // Purchase orders and receiving
  // -------------------------------------------------------------------------

  Future<PurchaseOrder> createPurchaseOrder({
    required AppSession actor,
    required String supplierId,
    required List<({String ingredientId, Decimal quantity, Money total})> lines,
    required String idempotencyKey,
  }) =>
      _once('po:$idempotencyKey', () async {
        _require(actor);
        final s = _suppliers[supplierId];
        if (s == null || !s.isActive) {
          throw const PurchasingException(PurchasingErrorCode.notFound, 'Choose an active supplier.');
        }
        if (lines.isEmpty) throw const PurchasingException(PurchasingErrorCode.invalid, 'Add at least one item.');
        for (final l in lines) {
          if (await _inventory.ingredient(l.ingredientId) == null) {
            throw const PurchasingException(PurchasingErrorCode.notFound, 'An item is not in the ingredient list.');
          }
          if (l.quantity <= Decimal.zero || l.quantity.scale > 3) {
            throw const PurchasingException(
                PurchasingErrorCode.invalid, 'Quantities must be more than 0, with up to 3 decimals.');
          }
          if (l.total.isNegative || l.total.rounded() != l.total) {
            throw const PurchasingException(PurchasingErrorCode.invalid, 'Prices must be zero or more, in sen.');
          }
        }
        final po = PurchaseOrder(
          id: _uuid.v4(),
          poNo: _nextPo++,
          supplierId: supplierId,
          date: dateOnly(_clock()),
          lines: [
            for (var i = 0; i < lines.length; i++)
              PurchaseOrderLine(
                  lineNo: i + 1, ingredientId: lines[i].ingredientId, quantity: lines[i].quantity, total: lines[i].total),
          ],
        );
        _orders[po.id] = po;
        return po;
      });

  Future<PurchaseOrder> cancelPurchaseOrder({required AppSession actor, required String purchaseOrderId}) async {
    _require(actor);
    final po = _order(purchaseOrderId);
    if (po.status != PurchaseOrderStatus.ordered) {
      throw const PurchasingException(
          PurchasingErrorCode.invalid, 'Only an order with nothing received can be cancelled.');
    }
    final next = po.copyWith(cancelled: true);
    _orders[po.id] = next;
    _onChanged();
    return next;
  }

  /// Receives [quantities] (order line number → base units). Each line
  /// goes into stock at its share of the order price, owed to the supplier.
  /// Ingredients that track expiry need a date in [expiryDates].
  Future<GoodsReceipt> receive({
    required AppSession actor,
    required String purchaseOrderId,
    required Map<int, Decimal> quantities,
    Map<int, DateTime> expiryDates = const {},
    required String idempotencyKey,
  }) =>
      _once('gr:$idempotencyKey', () async {
        _require(actor);
        var po = _order(purchaseOrderId);
        if (po.cancelled) throw const PurchasingException(PurchasingErrorCode.invalid, 'This order was cancelled.');
        final wanted = {
          for (final e in quantities.entries)
            if (e.value != Decimal.zero) e.key: e.value
        };
        if (wanted.isEmpty) throw const PurchasingException(PurchasingErrorCode.invalid, 'Enter what arrived.');
        for (final e in wanted.entries) {
          final line = po.lines.where((l) => l.lineNo == e.key).firstOrNull;
          if (line == null || e.value < Decimal.zero || e.value > line.outstanding || e.value.scale > 3) {
            throw PurchasingException(PurchasingErrorCode.invalid,
                'Line ${e.key}: receive between 0 and what is still to come (${line?.outstanding ?? 0}).');
          }
        }
        final supplier = _suppliers[po.supplierId]!;
        final received = <({int lineNo, Decimal quantity, Money cost})>[];
        for (final e in wanted.entries) {
          final line = po.lines.firstWhere((l) => l.lineNo == e.key);
          final cost = line.costOf(e.value);
          await _inventory.stockIn(
            actor: actor,
            ingredientId: line.ingredientId,
            quantity: e.value,
            cost: cost,
            paidFrom: ExpensePaidFrom.unpaid,
            supplier: '${supplier.name} (PO-${po.poNo})',
            expiryDate: expiryDates[e.key],
            idempotencyKey: 'gr:$idempotencyKey:${e.key}',
          );
          po = po.copyWith(lines: [for (final l in po.lines) l.lineNo == e.key ? l.receive(e.value, cost) : l]);
          _orders[po.id] = po;
          _prices.add(SupplierPrice(
            supplierId: supplier.id,
            ingredientId: line.ingredientId,
            unitCost: (cost.value / e.value).toDecimal(scaleOnInfinitePrecision: 12).truncate(scale: 6),
            date: dateOnly(_clock()),
          ));
          received.add((lineNo: e.key, quantity: e.value, cost: cost));
        }
        final gr = GoodsReceipt(
            id: _uuid.v4(), grNo: _nextGr++, purchaseOrderId: po.id, date: dateOnly(_clock()), lines: received);
        _receipts.add(gr);
        return gr;
      });

  // -------------------------------------------------------------------------
  // Invoices and payments
  // -------------------------------------------------------------------------

  /// Records the supplier's invoice for goods received on [purchaseOrderId]
  /// and not invoiced yet. A difference from the received value (price
  /// change, delivery charge) goes to cost of goods sold.
  Future<SupplierInvoice> recordInvoice({
    required AppSession actor,
    required String purchaseOrderId,
    required String reference,
    required DateTime date,
    required Money amount,
    required String idempotencyKey,
  }) =>
      _once('inv:$idempotencyKey', () async {
        _require(actor);
        final po = _order(purchaseOrderId);
        final covers = po.uninvoiced;
        if (covers <= Money.zero) {
          throw const PurchasingException(
              PurchasingErrorCode.invalid, 'Nothing received on this order is waiting for an invoice.');
        }
        if (reference.trim().isEmpty) {
          throw const PurchasingException(PurchasingErrorCode.invalid, "Enter the supplier's invoice number.");
        }
        if (amount <= Money.zero || amount.rounded() != amount) {
          throw const PurchasingException(PurchasingErrorCode.invalid, 'The amount must be more than 0, in sen.');
        }
        final id = _uuid.v4();
        final variance = amount - covers;
        if (!variance.isZero) {
          final first = (await _inventory.ingredient(po.lines.first.ingredientId))!;
          final cogs = await _ledger.accountByCode(first.account.cogsCode);
          final ap = await _ledger.accountByCode(payablesCode);
          final abs = variance.isNegative ? -variance : variance;
          await _ledger.post(
            JournalDraft(
              date: date,
              description: 'Invoice ${reference.trim()} price difference (PO-${po.poNo})',
              source: JournalSource.supplierInvoice,
              sourceId: id,
              lines: [
                JournalLineInput(
                    accountId: cogs.id, debit: variance.isNegative ? null : abs, credit: variance.isNegative ? abs : null),
                JournalLineInput(
                    accountId: ap.id, debit: variance.isNegative ? abs : null, credit: variance.isNegative ? null : abs),
              ],
            ),
            idempotencyKey: 'supplier-invoice:$idempotencyKey',
            actorId: actor.user.id,
          );
        }
        final invoice = SupplierInvoice(
          id: id,
          supplierId: po.supplierId,
          reference: reference.trim(),
          date: dateOnly(date),
          dueDate: dateOnly(date).add(Duration(days: _suppliers[po.supplierId]!.termsDays)),
          amount: amount,
          purchaseOrderId: po.id,
          variance: variance,
        );
        _invoices[id] = invoice;
        _orders[po.id] = po.copyWith(invoiced: po.invoiced + covers);
        return invoice;
      });

  Future<SupplierInvoice> pay({
    required AppSession actor,
    required String invoiceId,
    required Money amount,
    required ExpensePaidFrom paidFrom,
    required DateTime date,
    required String idempotencyKey,
  }) =>
      _once('pay:$idempotencyKey', () async {
        _require(actor);
        final inv = _invoices[invoiceId];
        if (inv == null) throw const PurchasingException(PurchasingErrorCode.notFound, 'Invoice not found.');
        if (paidFrom == ExpensePaidFrom.unpaid) {
          throw const PurchasingException(PurchasingErrorCode.invalid, 'Choose cash or bank.');
        }
        if (amount <= Money.zero || amount > inv.outstanding || amount.rounded() != amount) {
          throw PurchasingException(
              PurchasingErrorCode.invalid, 'Pay more than 0 and at most ${inv.outstanding.format()}.');
        }
        final id = _uuid.v4();
        final entry = await _ledger.post(
          JournalDraft(
            date: date,
            description: 'Payment to ${_suppliers[inv.supplierId]!.name} for invoice ${inv.reference}',
            source: JournalSource.supplierPayment,
            sourceId: id,
            lines: [
              JournalLineInput(accountId: (await _ledger.accountByCode(payablesCode)).id, debit: amount),
              JournalLineInput(accountId: (await _ledger.accountByCode(paidFrom.accountCode)).id, credit: amount),
            ],
          ),
          idempotencyKey: 'supplier-payment:$idempotencyKey',
          actorId: actor.user.id,
        );
        final next = inv.withPayment(SupplierPayment(
            id: id, date: dateOnly(date), amount: amount, paidFrom: paidFrom, journalEntryId: entry.id));
        _invoices[inv.id] = next;
        return next;
      });

  PurchaseOrder _order(String id) =>
      _orders[id] ?? (throw const PurchasingException(PurchasingErrorCode.notFound, 'Purchase order not found.'));
}
