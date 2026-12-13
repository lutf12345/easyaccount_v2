import 'package:decimal/decimal.dart';
import 'package:uuid/uuid.dart';

import '../../../core/audit/audit_log.dart';
import '../../../core/auth/approval.dart';
import '../../../core/auth/permissions.dart';
import '../../../core/auth/session.dart';
import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../../accounting/domain/journal.dart';
import '../../accounting/domain/ledger_repository.dart';
import '../../inventory/application/inventory_service.dart';
import '../../inventory/domain/inventory.dart';
import '../../products/domain/product.dart';
import '../data/in_memory_sales_repository.dart';
import '../domain/sale.dart';
import '../domain/sale_calculator.dart';

/// Completes, voids and refunds sales, posting each to the ledger.
///
/// Demo-mode counterpart of the `complete_sale`, `void_sale` and
/// `refund_sale` database functions. Each method validates everything
/// first, then posts one journal entry, then stores the record, so a
/// failure leaves nothing behind. Every method is idempotent on its key.
class SalesService {
  SalesService({
    required LedgerRepository ledger,
    required InMemorySalesRepository sales,
    required ProductRepository products,
    InventoryService? inventory,
    required ApprovalService approvals,
    required AuditLog audit,
    required Clock clock,
    required TaxSettings Function() taxSettings,
    required PermissionPolicy Function() policy,
    void Function()? onChanged,
  })  : _ledger = ledger,
        _sales = sales,
        _products = products,
        _inventory = inventory,
        _approvals = approvals,
        _audit = audit,
        _clock = clock,
        _taxSettings = taxSettings,
        _policy = policy,
        _onChanged = onChanged ?? _noop;

  static void _noop() {}
  final void Function() _onChanged;

  static const _uuid = Uuid();
  static const _discountAccount = '4800';
  static const _returnsAccount = '4900';
  static const _taxAccount = '2200';
  static const _roundingAccount = '7200';

  final LedgerRepository _ledger;
  final InMemorySalesRepository _sales;
  final ProductRepository _products;

  /// Null when stock is not tracked (tests of Phase 2 behaviour).
  final InventoryService? _inventory;
  final ApprovalService _approvals;
  final AuditLog _audit;
  final Clock _clock;
  final TaxSettings Function() _taxSettings;
  final PermissionPolicy Function() _policy;

  // Changes run one at a time, as the database does with row locks, so
  // two taps with the same key, or two refunds of the same sale, never
  // both get past the checks.
  Future<void> _queue = Future.value();

  Future<T> _serially<T>(Future<T> Function() body) {
    final result = _queue.then((_) => body());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  // -------------------------------------------------------------------------
  // Complete
  // -------------------------------------------------------------------------

  /// Records a sale. [expectedTotal] is the amount the cashier was shown;
  /// if prices or tax changed since, the sale is refused so the money
  /// taken always matches the books.
  Future<Sale> completeSale({
    required AppSession actor,
    required List<SaleItemRequest> items,
    required PaymentMethod method,
    Money? tendered,
    OrderDiscount discount = OrderDiscount.none,
    Money? expectedTotal,
    required String idempotencyKey,
  }) =>
      _serially(() => _completeSale(
            actor: actor,
            items: items,
            method: method,
            tendered: tendered,
            discount: discount,
            expectedTotal: expectedTotal,
            idempotencyKey: idempotencyKey,
          ));

  Future<Sale> _completeSale({
    required AppSession actor,
    required List<SaleItemRequest> items,
    required PaymentMethod method,
    Money? tendered,
    OrderDiscount discount = OrderDiscount.none,
    Money? expectedTotal,
    required String idempotencyKey,
  }) async {
    final existing = _sales.idForKey(idempotencyKey);
    if (existing != null) return (await _sales.byId(existing))!;

    if (!_policy().allows(actor.role, Permission.salesCreate)) {
      throw const SaleException(
          SaleErrorCode.notAuthorised, 'You are not allowed to record sales.');
    }
    if (items.isEmpty) {
      throw const SaleException(SaleErrorCode.invalid, 'The cart is empty.');
    }

    final categories = {for (final c in await _products.categories()) c.id: c};
    final cart = <CartLine>[];
    final restocks = <bool>[];
    for (final item in items) {
      final product = await _products.productById(item.productId);
      if (product == null || product.isArchived || !product.isAvailable) {
        throw SaleException(SaleErrorCode.productUnavailable,
            '${product?.name ?? 'A product'} is not available.');
      }
      cart.add(CartLine(
        productId: product.id,
        productName: product.name,
        revenueAccountCode: categories[product.categoryId]!.revenueAccountCode,
        unitPrice: product.sellingPrice,
        quantity: item.quantity,
      ));
      restocks.add(categories[product.categoryId]!.restockOnRefund);
    }

    final tax = _taxSettings();
    final SaleTotals totals;
    try {
      totals = calculateSale(cart, discount: discount, tax: tax, method: method);
    } on SaleCalculationError catch (e) {
      throw SaleException(SaleErrorCode.invalid, e.message);
    }
    if (expectedTotal != null && expectedTotal != totals.total) {
      throw SaleException(SaleErrorCode.totalChanged,
          'Prices or tax changed. The total is now ${totals.total.format()}; check it with the customer.');
    }

    var paidIn = totals.total;
    var change = Money.zero;
    if (method == PaymentMethod.cash) {
      if (tendered == null || tendered < totals.total) {
        throw SaleException(SaleErrorCode.insufficientPayment,
            'Cash received must be at least ${totals.total.format()}.');
      }
      paidIn = tendered;
      change = tendered - totals.total;
    }

    final saleId = _uuid.v4();
    final now = _clock();
    final saleNo = _sales.nextNumber('S');

    final posting = _Posting()
      ..debit(method.accountCode, totals.total)
      ..debit(_discountAccount, totals.discount)
      ..credit(_taxAccount, totals.tax);
    for (final l in totals.lines) {
      posting.credit(l.line.revenueAccountCode, l.revenue);
    }
    posting.rounding(_roundingAccount, totals.roundingAdjustment);

    // Stock is planned, posted and applied while no other stock change
    // can run, so the cost posted is the cost taken out.
    final (entry, plan, shortages) = await _withStock(() async {
      final plan = await _inventory?.planSale([
        for (var i = 0; i < totals.lines.length; i++)
          (lineNo: i + 1, productId: totals.lines[i].line.productId, quantity: totals.lines[i].line.quantity),
      ]);
      if (plan != null) posting.cogs(plan);
      final entry = await _post(
        posting,
        date: now,
        description: 'Sale $saleNo (${method.label})',
        source: JournalSource.sale,
        sourceId: saleId,
        idempotencyKey: 'sale:$idempotencyKey',
        actorId: actor.user.id,
      );
      final shortages = plan == null
          ? const <String>[]
          : _inventory!.applyPlan(plan,
              type: MovementType.sale,
              sourceId: saleId,
              journalEntryId: entry.id,
              actorId: actor.user.id,
              idempotencyKey: 'sale:$idempotencyKey',
              at: now);
      return (entry, plan, shortages);
    });
    final lineCosts = plan?.costByLine ?? const <int, Money>{};

    final sale = Sale(
      id: saleId,
      saleNo: saleNo,
      businessDate: dateOnly(now),
      createdAt: now,
      cashierId: actor.user.id,
      cashierName: actor.user.fullName,
      lines: [
        for (var i = 0; i < totals.lines.length; i++)
          SaleLine(
            lineNo: i + 1,
            productId: totals.lines[i].line.productId,
            productName: totals.lines[i].line.productName,
            revenueAccountCode: totals.lines[i].line.revenueAccountCode,
            quantity: totals.lines[i].line.quantity,
            unitPrice: totals.lines[i].line.unitPrice,
            gross: totals.lines[i].gross,
            discount: totals.lines[i].discount,
            tax: totals.lines[i].tax,
            revenue: totals.lines[i].revenue,
            total: totals.lines[i].total,
            cost: lineCosts[i + 1],
            recipeVersion: plan?.recipeVersions[i + 1],
            restockOnRefund: restocks[i],
          ),
      ],
      stockShortages: shortages,
      subtotal: totals.subtotal,
      discount: totals.discount,
      tax: totals.tax,
      pricesIncludeTax: tax.enabled && tax.pricesIncludeTax,
      roundingAdjustment: totals.roundingAdjustment,
      total: totals.total,
      paymentMethod: method,
      tendered: paidIn,
      change: change,
      status: SaleStatus.completed,
      journalEntryId: entry.id,
    );
    _sales.insertSale(sale, idempotencyKey);
    _audit.record('sale.completed', actorId: actor.user.id, recordId: sale.id, details: {
      'sale_no': saleNo,
      'total': sale.total.toApi(),
      'method': method.name,
    });
    _onChanged();
    return sale;
  }

  // -------------------------------------------------------------------------
  // Void
  // -------------------------------------------------------------------------

  Future<Sale> voidSale({
    required AppSession actor,
    required String saleId,
    required String reason,
    String? approverPin,
    required String idempotencyKey,
  }) =>
      _serially(() => _voidSale(
            actor: actor,
            saleId: saleId,
            reason: reason,
            approverPin: approverPin,
            idempotencyKey: idempotencyKey,
          ));

  Future<Sale> _voidSale({
    required AppSession actor,
    required String saleId,
    required String reason,
    String? approverPin,
    required String idempotencyKey,
  }) async {
    final sale = await _require(saleId);
    if (_sales.idForKey(idempotencyKey) == saleId && sale.status == SaleStatus.voided) {
      return sale;
    }
    if (reason.trim().isEmpty) {
      throw const SaleException(SaleErrorCode.invalid, 'Give a reason for the void.');
    }
    if (sale.status != SaleStatus.completed) {
      throw SaleException(SaleErrorCode.voidNotAllowed,
          'Only completed sales can be voided (this one is ${sale.status.label.toLowerCase()}). Use a refund instead.');
    }
    if (sale.businessDate != dateOnly(_clock())) {
      throw const SaleException(SaleErrorCode.voidNotAllowed,
          'Sales can only be voided on the day they were made. Use a refund instead.');
    }
    final approver = _authorise(actor, Permission.salesVoid, approverPin);

    // The void mirrors the sale entry: money back, and every ingredient
    // back into stock at the cost it left at.
    final entry = await _withStock(() async {
      final plan = await _inventory?.planVoidReturn(sale.id);
      final posting = _salePosting(sale).mirrored();
      if (plan != null) posting.cogs(plan);
      final entry = await _post(
        posting,
        date: _clock(),
        description: 'Void of sale ${sale.saleNo}: ${reason.trim()}',
        source: JournalSource.voidSale,
        sourceId: sale.id,
        idempotencyKey: 'void:$idempotencyKey',
        actorId: actor.user.id,
      );
      if (plan != null) {
        _inventory!.applyPlan(plan,
            type: MovementType.voidReturn,
            sourceId: sale.id,
            journalEntryId: entry.id,
            actorId: actor.user.id,
            idempotencyKey: 'void:$idempotencyKey',
            reason: 'Void of ${sale.saleNo}');
      }
      return entry;
    });

    final voided = sale.copyWith(
      status: SaleStatus.voided,
      voidedBy: approver,
      voidReason: reason.trim(),
      voidJournalEntryId: entry.id,
    );
    _sales.updateSale(voided, idempotencyKey: idempotencyKey);
    _audit.record('sale.voided', actorId: actor.user.id, recordId: sale.id, details: {
      'approved_by': approver,
      'reason': reason.trim(),
    });
    _onChanged();
    return voided;
  }

  // -------------------------------------------------------------------------
  // Refund
  // -------------------------------------------------------------------------

  /// [quantities] maps sale line number → quantity to refund.
  Future<Refund> refundSale({
    required AppSession actor,
    required String saleId,
    required Map<int, int> quantities,
    required String reason,
    String? approverPin,
    required String idempotencyKey,
  }) =>
      _serially(() => _refundSale(
            actor: actor,
            saleId: saleId,
            quantities: quantities,
            reason: reason,
            approverPin: approverPin,
            idempotencyKey: idempotencyKey,
          ));

  Future<Refund> _refundSale({
    required AppSession actor,
    required String saleId,
    required Map<int, int> quantities,
    required String reason,
    String? approverPin,
    required String idempotencyKey,
  }) async {
    final existing = _sales.idForKey(idempotencyKey);
    if (existing != null) {
      final refund = _sales.refundById(existing);
      if (refund != null) return refund;
    }

    final sale = await _require(saleId);
    if (reason.trim().isEmpty) {
      throw const SaleException(SaleErrorCode.invalid, 'Give a reason for the refund.');
    }
    final quote = quoteRefund(sale, quantities);
    final requested = quote.quantities;
    final refundLines = quote.lines;
    final approver = _authorise(actor, Permission.salesRefund, approverPin);
    final before = quote.amountBeforeRounding;
    final taxBack = quote.tax;
    final paid = quote.amountPaid;
    final alreadyPaid = sale.amountRefunded ?? Money.zero;
    // Positive when more cash goes out than the line amounts.
    final roundingOut = paid - before;

    final refundId = _uuid.v4();
    final refundNo = _sales.nextNumber('R');
    final posting = _Posting()
      ..debit(_returnsAccount, before - taxBack)
      ..debit(_taxAccount, taxBack)
      ..credit(sale.paymentMethod.accountCode, paid)
      ..rounding(_roundingAccount, -roundingOut);

    // Sealed items (categories marked "restock on refund") go back into
    // stock at the cost they left at; cooked food does not.
    final restock = <int, ({int now, int sold, int before})>{
      if (_inventory != null)
        for (final l in sale.lines)
          if (l.restockOnRefund && requested[l.lineNo] != null)
            l.lineNo: (now: requested[l.lineNo]!, sold: l.quantity, before: l.refundedQuantity),
    };
    final (entry, restockedCost) = await _withStock(() async {
      final plan =
          restock.isEmpty ? null : await _inventory!.planRefundReturn(sale.id, restock);
      if (plan != null) posting.cogs(plan);
      final entry = await _post(
        posting,
        date: _clock(),
        description: 'Refund $refundNo for sale ${sale.saleNo}: ${reason.trim()}',
        source: JournalSource.refund,
        sourceId: refundId,
        idempotencyKey: 'refund:$idempotencyKey',
        actorId: actor.user.id,
      );
      if (plan != null) {
        _inventory!.applyPlan(plan,
            type: MovementType.refundReturn,
            sourceId: sale.id,
            journalEntryId: entry.id,
            actorId: actor.user.id,
            idempotencyKey: 'refund:$idempotencyKey',
            reason: 'Refund $refundNo');
      }
      final back = plan == null
          ? Money.zero
          : plan.moves.fold(Money.zero, (s, m) => s + m.cost);
      return (entry, back);
    });

    final refund = Refund(
      id: refundId,
      refundNo: refundNo,
      saleId: sale.id,
      createdAt: _clock(),
      createdBy: actor.user.id,
      approvedBy: approver,
      reason: reason.trim(),
      lines: refundLines,
      amountBeforeRounding: before,
      amountPaid: paid,
      journalEntryId: entry.id,
      restockedCost: restockedCost,
    );

    final updatedLines = [
      for (final l in sale.lines)
        if (requested.containsKey(l.lineNo))
          () {
            final r = refundLines.firstWhere((x) => x.saleLineNo == l.lineNo);
            return l.withRefund(r.quantity, r.total, r.tax);
          }()
        else
          l,
    ];
    final allDone = updatedLines.every((l) => l.remainingQuantity == 0);
    _sales.updateSale(sale.copyWith(
      lines: updatedLines,
      status: allDone ? SaleStatus.refunded : SaleStatus.partiallyRefunded,
      amountRefunded: alreadyPaid + paid,
    ));
    _sales.insertRefund(refund, idempotencyKey);
    _audit.record('sale.refunded', actorId: actor.user.id, recordId: sale.id, details: {
      'refund_no': refundNo,
      'amount': paid.toApi(),
      'approved_by': approver,
      'reason': reason.trim(),
    });
    _onChanged();
    return refund;
  }

  // -------------------------------------------------------------------------
  // History
  // -------------------------------------------------------------------------

  /// Sales visible to [actor], newest first. Users without
  /// `sales.view_all` see only their own.
  Future<List<Sale>> history({
    required AppSession actor,
    DateTime? from,
    DateTime? to,
    String query = '',
  }) async {
    final seeAll = _policy().allows(actor.role, Permission.salesViewAll);
    final q = query.trim().toLowerCase();
    return [
      for (final s in await _sales.list())
        if ((seeAll || s.cashierId == actor.user.id) &&
            (from == null || !s.businessDate.isBefore(dateOnly(from))) &&
            (to == null || !s.businessDate.isAfter(dateOnly(to))) &&
            (q.isEmpty ||
                s.saleNo.toLowerCase().contains(q) ||
                s.lines.any((l) => l.productName.toLowerCase().contains(q))))
          s,
    ];
  }

  Future<List<Refund>> refundsFor(String saleId) => _sales.refundsFor(saleId);

  /// What refunding [quantities] (sale line number → quantity) of [sale]
  /// would pay back, without changing anything. The POS shows this before
  /// the refund is confirmed; [refundSale] pays exactly this amount.
  RefundQuote quoteRefund(Sale sale, Map<int, int> quantities) {
    if (sale.status == SaleStatus.voided || sale.status == SaleStatus.refunded) {
      throw SaleException(SaleErrorCode.refundExceedsSale,
          'This sale is ${sale.status.label.toLowerCase()} and cannot be refunded.');
    }
    final requested = {
      for (final e in quantities.entries)
        if (e.value != 0) e.key: e.value,
    };
    if (requested.isEmpty) {
      throw const SaleException(SaleErrorCode.invalid, 'Choose at least one item to refund.');
    }

    final byNo = {for (final l in sale.lines) l.lineNo: l};
    final refundLines = <RefundLine>[];
    for (final e in requested.entries) {
      final line = byNo[e.key];
      if (line == null) {
        throw const SaleException(SaleErrorCode.invalid, 'That item is not on this sale.');
      }
      if (e.value < 0 || e.value > line.remainingQuantity) {
        throw SaleException(SaleErrorCode.refundExceedsSale,
            'Only ${line.remainingQuantity} × ${line.productName} can still be refunded.');
      }
      // The last units of a line take whatever is left, so rounding never
      // leaves a sen behind.
      final isLast = e.value == line.remainingQuantity;
      final total = isLast
          ? line.total - line.refundedTotal
          : _share(line.total, e.value, line.quantity);
      final tax = isLast
          ? line.tax - line.refundedTax
          : _share(line.tax, e.value, line.quantity);
      refundLines.add(RefundLine(
          saleLineNo: line.lineNo, quantity: e.value, total: total, tax: tax));
    }

    final before = refundLines.fold(Money.zero, (s, l) => s + l.total);
    final fullyRefunded = sale.lines.every((l) =>
        l.remainingQuantity == (requested[l.lineNo] ?? 0));
    final alreadyPaid = sale.amountRefunded ?? Money.zero;
    return RefundQuote(
      quantities: requested,
      lines: refundLines,
      amountBeforeRounding: before,
      tax: refundLines.fold(Money.zero, (s, l) => s + l.tax),
      amountPaid: fullyRefunded
          ? sale.total - alreadyPaid
          : sale.paymentMethod == PaymentMethod.cash
              ? before.cashRounded()
              : before,
    );
  }

  // -------------------------------------------------------------------------
  // Helpers
  // -------------------------------------------------------------------------

  Future<Sale> _require(String saleId) async {
    final sale = await _sales.byId(saleId);
    if (sale == null) {
      throw const SaleException(SaleErrorCode.notFound, 'Sale not found.');
    }
    return sale;
  }

  /// Runs [body] under the inventory lock when stock is tracked.
  Future<T> _withStock<T>(Future<T> Function() body) =>
      _inventory == null ? body() : _inventory.exclusive(body);

  String _authorise(AppSession actor, Permission permission, String? pin) {
    try {
      return _approvals.authorise(actor: actor, permission: permission, approverPin: pin);
    } on NotAuthorisedException catch (e) {
      throw SaleException(SaleErrorCode.notAuthorised, e.message);
    }
  }

  _Posting _salePosting(Sale sale) {
    final p = _Posting()
      ..debit(sale.paymentMethod.accountCode, sale.total)
      ..debit(_discountAccount, sale.discount)
      ..credit(_taxAccount, sale.tax);
    for (final l in sale.lines) {
      p.credit(l.revenueAccountCode, l.revenue);
    }
    p.rounding(_roundingAccount, sale.roundingAdjustment);
    return p;
  }

  Future<JournalEntry> _post(
    _Posting posting, {
    required DateTime date,
    required String description,
    required JournalSource source,
    required String sourceId,
    required String idempotencyKey,
    required String actorId,
  }) async {
    final lines = <JournalLineInput>[];
    for (final l in posting.lines) {
      final account = await _ledger.accountByCode(l.code);
      lines.add(JournalLineInput(accountId: account.id, debit: l.debit, credit: l.credit));
    }
    try {
      return await _ledger.post(
        JournalDraft(
          date: date,
          description: description,
          source: source,
          sourceId: sourceId,
          lines: lines,
        ),
        idempotencyKey: idempotencyKey,
        actorId: actorId,
      );
    } on LedgerException catch (e) {
      throw SaleException(SaleErrorCode.invalid, e.message);
    }
  }

  static Money _share(Money amount, int part, int whole) => Money(
          ((amount.value * Decimal.fromInt(part)) / Decimal.fromInt(whole))
              .toDecimal(scaleOnInfinitePrecision: 10))
      .rounded();
}

class _PostingLine {
  _PostingLine(this.code, this.debit, this.credit);

  final String code;
  final Money debit;
  final Money credit;
}

/// Builds journal lines by account code, merging repeats and skipping zeros.
class _Posting {
  final _debits = <String, Money>{};
  final _credits = <String, Money>{};

  void debit(String code, Money amount) {
    if (amount.isZero) return;
    _debits[code] = (_debits[code] ?? Money.zero) + amount;
  }

  void credit(String code, Money amount) {
    if (amount.isZero) return;
    _credits[code] = (_credits[code] ?? Money.zero) + amount;
  }

  /// Positive [amount]: the customer paid more than the line amounts
  /// (a gain, credited). Negative: paid less (a cost, debited).
  void rounding(String code, Money amount) {
    if (amount.isNegative) {
      debit(code, -amount);
    } else {
      credit(code, amount);
    }
  }

  /// Adds the cost of goods sold for stock a plan moves: stock out debits
  /// COGS and credits inventory; stock back in does the opposite.
  void cogs(StockPlan plan) {
    plan.valueOutByAccount.forEach((account, out) {
      if (out.isNegative) {
        debit(account.code, -out);
        credit(account.cogsCode, -out);
      } else {
        debit(account.cogsCode, out);
        credit(account.code, out);
      }
    });
  }

  _Posting mirrored() {
    final m = _Posting();
    _debits.forEach(m.credit);
    _credits.forEach(m.debit);
    return m;
  }

  List<_PostingLine> get lines => [
        for (final e in _debits.entries) _PostingLine(e.key, e.value, Money.zero),
        for (final e in _credits.entries) _PostingLine(e.key, Money.zero, e.value),
      ];
}
