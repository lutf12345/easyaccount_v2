import 'package:decimal/decimal.dart';
import 'package:uuid/uuid.dart';

import '../../../core/audit/audit_log.dart';
import '../../../core/auth/permissions.dart';
import '../../../core/auth/session.dart';
import '../../../core/clock.dart';
import '../../../core/money/money.dart';
import '../../accounting/domain/journal.dart';
import '../../accounting/domain/ledger_repository.dart';
import '../../expenses/domain/expense.dart';
import '../../products/domain/product.dart';
import '../data/in_memory_inventory_repository.dart';
import '../domain/inventory.dart';
import '../domain/stock.dart';

/// One stock change worked out before anything is written.
class PlannedMovement {
  PlannedMovement({
    required this.ingredient,
    required this.quantity,
    required this.cost,
    this.saleLineNo,
    Money? variance,
  }) : variance = variance ?? Money.zero;

  final Ingredient ingredient;

  /// Signed, base units.
  final Decimal quantity;

  /// Signed change in stock value, whole sen.
  final Money cost;
  final int? saleLineNo;

  /// For stock coming back while below zero: the part of the returned cost
  /// that settles the shortfall instead of adding to stock value (see
  /// [StockLevel.receive]). It is posted to cost of goods sold, like the
  /// rest of a return. [cost] + [variance] is the cost returned.
  final Money variance;

  PlannedMovement settled(StockLevel level) {
    final (after, v) = level.receive(quantity, cost + variance);
    return PlannedMovement(
        ingredient: ingredient, quantity: quantity, cost: after.value - level.value,
        saleLineNo: saleLineNo, variance: v);
  }
}

/// The stock a sale, void or refund will move, and what it is worth.
class StockPlan {
  const StockPlan({required this.moves, this.recipeVersions = const {}});

  static const empty = StockPlan(moves: []);

  final List<PlannedMovement> moves;

  /// Sale line number → recipe version used.
  final Map<int, int> recipeVersions;

  bool get isEmpty => moves.isEmpty;

  /// Value taken out (positive) or put back (negative) per inventory account.
  Map<InventoryAccount, Money> get valueOutByAccount {
    final out = <InventoryAccount, Money>{};
    for (final m in moves) {
      out[m.ingredient.account] = (out[m.ingredient.account] ?? Money.zero) - m.cost;
    }
    return out;
  }

  /// Cost of the ingredients each sale line used.
  Map<int, Money> get costByLine {
    final out = <int, Money>{};
    for (final m in moves) {
      if (m.saleLineNo case final line?) out[line] = (out[line] ?? Money.zero) - m.cost;
    }
    return out;
  }

  /// Ingredients this plan takes below zero.
  List<String> shortagesAgainst(Map<String, StockLevel> levels) {
    final names = <String>[];
    final left = {for (final e in levels.entries) e.key: e.value.quantity};
    for (final m in moves) {
      final q = (left[m.ingredient.id] ?? Decimal.zero) + m.quantity;
      left[m.ingredient.id] = q;
      if (q < Decimal.zero && !names.contains(m.ingredient.name)) names.add(m.ingredient.name);
    }
    return names;
  }
}

/// Ingredients, stock movements, recipes and their postings.
///
/// Demo-mode counterpart of the Phase 3 database functions. Each change
/// validates first, posts one balanced journal entry, then records the
/// movement, so a failure leaves nothing behind. Every change is
/// idempotent on its key and runs one at a time.
class InventoryService {
  InventoryService({
    required LedgerRepository ledger,
    required InMemoryInventoryRepository repo,
    required ProductRepository products,
    required AuditLog audit,
    required Clock clock,
    required PermissionPolicy Function() policy,
    void Function()? onChanged,
  })  : _ledger = ledger,
        _repo = repo,
        _products = products,
        _audit = audit,
        _clock = clock,
        _policy = policy,
        _onChanged = onChanged ?? _noop;

  static void _noop() {}
  static const _uuid = Uuid();

  /// Counts and waste above this value are flagged in the audit log.
  static final unusualValue = Money.parse('200.00');

  /// Batches expiring within this many days raise an alert.
  static const expiryWarningDays = 3;

  final LedgerRepository _ledger;
  final InMemoryInventoryRepository _repo;
  final ProductRepository _products;
  final AuditLog _audit;
  final Clock _clock;
  final PermissionPolicy Function() _policy;
  final void Function() _onChanged;

  Future<void> _queue = Future.value();

  /// Runs [body] while no other stock change can run. Sales use it to plan,
  /// post and apply their consumption as one step.
  Future<T> exclusive<T>(Future<T> Function() body) {
    final result = _queue.then((_) => body());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  // -------------------------------------------------------------------------
  // Reading
  // -------------------------------------------------------------------------

  Future<List<Ingredient>> ingredients() async =>
      _repo.ingredients.toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  Future<Ingredient?> ingredient(String id) async => _repo.ingredient(id);

  /// Newest first.
  Future<List<StockMovement>> movements({String? ingredientId, String? sourceId}) async =>
      _repo.movements
          .where((m) =>
              (ingredientId == null || m.ingredientId == ingredientId) &&
              (sourceId == null || m.sourceId == sourceId))
          .toList()
          .reversed
          .toList();

  Future<List<StockBatch>> batches(String ingredientId) async =>
      _repo.batchesFor(ingredientId)..sort((a, b) => a.expiryDate.compareTo(b.expiryDate));

  /// Stock value per inventory account. Equals the ledger balances.
  Future<Map<InventoryAccount, Money>> valuation() async {
    final out = <InventoryAccount, Money>{};
    for (final i in _repo.ingredients) {
      out[i.account] = (out[i.account] ?? Money.zero) + i.stock.value;
    }
    return out;
  }

  /// Most urgent first: out of stock, low stock, expired, expiring.
  Future<List<StockAlert>> alerts({required DateTime today}) async {
    final day = dateOnly(today);
    final soon = day.add(const Duration(days: expiryWarningDays));
    final alerts = <StockAlert>[];
    for (final i in await ingredients()) {
      final unit = i.baseUnit.symbol;
      switch (i.status) {
        case StockStatus.out:
          alerts.add(StockAlert(
              type: AlertType.outOfStock, ingredient: i, message: '${i.name} is out of stock.'));
        case StockStatus.low:
          alerts.add(StockAlert(
              type: AlertType.lowStock,
              ingredient: i,
              message: '${i.name}: ${formatQuantity(i.stock.quantity)} $unit left '
                  '(minimum ${formatQuantity(i.minStock)} $unit).'));
        case StockStatus.ok:
          break;
      }
      if (!i.tracksExpiry || i.stock.quantity <= Decimal.zero) continue;
      final live = _repo.batchesFor(i.id).where((b) => b.remaining > Decimal.zero).toList()
        ..sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
      if (live.isEmpty) continue;
      final first = live.first;
      if (first.expiryDate.isBefore(day)) {
        alerts.add(StockAlert(
            type: AlertType.expired,
            ingredient: i,
            message: '${formatQuantity(first.remaining)} $unit of ${i.name} expired on '
                '${formatDay(first.expiryDate)}.'));
      } else if (!first.expiryDate.isAfter(soon)) {
        alerts.add(StockAlert(
            type: AlertType.expiring,
            ingredient: i,
            message: '${formatQuantity(first.remaining)} $unit of ${i.name} expires on '
                '${formatDay(first.expiryDate)}.'));
      }
    }
    const order = [AlertType.outOfStock, AlertType.lowStock, AlertType.expired, AlertType.expiring];
    alerts.sort((a, b) => order.indexOf(a.type).compareTo(order.indexOf(b.type)));
    return alerts;
  }

  // -------------------------------------------------------------------------
  // Ingredients
  // -------------------------------------------------------------------------

  /// Creates or edits an ingredient. Stock, unit and inventory account are
  /// fixed once created, so the books stay consistent.
  Future<Ingredient> saveIngredient({
    required AppSession actor,
    required IngredientInput input,
    String? id,
  }) =>
      exclusive(() async {
        _require(actor, Permission.inventoryManage);
        final existing = id == null ? null : _repo.ingredient(id);
        if (id != null && existing == null) {
          throw const InventoryException(InventoryErrorCode.notFound, 'Ingredient not found.');
        }
        final errors = <String, String>{};
        final name = input.name.trim();
        if (name.isEmpty) {
          errors['name'] = 'Enter a name.';
        } else if (name.length > 80) {
          errors['name'] = 'Keep the name under 80 characters.';
        } else if (_repo.ingredients
            .any((i) => i.id != id && i.name.toLowerCase() == name.toLowerCase())) {
          errors['name'] = 'There is already an ingredient called $name.';
        }
        final pu = input.purchaseUnit;
        if (pu != null &&
            (pu.name.trim().isEmpty || pu.factor <= Decimal.zero || !isValidQuantity(pu.factor))) {
          errors['purchaseUnit'] = 'Give the purchase unit a name and how many '
              '${input.baseUnit.symbol} are in one.';
        }
        if (input.minStock < Decimal.zero || !isValidQuantity(input.minStock)) {
          errors['minStock'] = 'Enter a minimum of zero or more.';
        }
        if (input.reorderQuantity < Decimal.zero || !isValidQuantity(input.reorderQuantity)) {
          errors['reorderQuantity'] = 'Enter a reorder quantity of zero or more.';
        }
        if (errors.isNotEmpty) {
          throw InventoryException(InventoryErrorCode.invalid, errors.values.first, errors: errors);
        }
        final ingredient = Ingredient(
          id: existing?.id ?? _uuid.v4(),
          name: name,
          baseUnit: existing?.baseUnit ?? input.baseUnit,
          purchaseUnit: pu == null ? null : PurchaseUnit(name: pu.name.trim(), factor: pu.factor),
          account: existing?.account ?? input.account,
          minStock: input.minStock,
          reorderQuantity: input.reorderQuantity,
          tracksExpiry: input.tracksExpiry,
          stock: existing?.stock ?? StockLevel.empty,
        );
        _repo.putIngredient(ingredient);
        _audit.record(existing == null ? 'ingredient.created' : 'ingredient.updated',
            actorId: actor.user.id, recordId: ingredient.id, details: {'name': name});
        _onChanged();
        return ingredient;
      });

  // -------------------------------------------------------------------------
  // Stock movements
  // -------------------------------------------------------------------------

  /// Stock that was already on hand when the business started using the app.
  Future<StockMovement> openingStock({
    required AppSession actor,
    required String ingredientId,
    required Decimal quantity,
    required Money value,
    DateTime? date,
    DateTime? expiryDate,
    required String idempotencyKey,
  }) =>
      _once(idempotencyKey, () async {
        _require(actor, Permission.inventoryManage);
        final i = _ingredient(ingredientId);
        _checkQuantity(quantity);
        _checkCost(value);
        if (date != null && dateOnly(date).isAfter(dateOnly(_clock()))) {
          throw const InventoryException(InventoryErrorCode.invalid, 'The date cannot be in the future.');
        }
        _checkExpiry(i, expiryDate);
        return _record(
          actor: actor,
          ingredient: i,
          type: MovementType.opening,
          quantity: quantity,
          cost: value,
          other: StockAccounts.openingEquity,
          description: 'Opening stock: ${i.name}',
          source: JournalSource.opening,
          key: 'stock:opening:$idempotencyKey',
          expiryDate: expiryDate,
          date: date,
        );
      });

  /// Stock bought and received. [cost] is the total paid for [quantity].
  /// With [inPurchaseUnits], [quantity] is in the ingredient's purchase unit.
  Future<StockMovement> stockIn({
    required AppSession actor,
    required String ingredientId,
    required Decimal quantity,
    bool inPurchaseUnits = false,
    required Money cost,
    required ExpensePaidFrom paidFrom,
    String supplier = '',
    DateTime? expiryDate,
    required String idempotencyKey,
  }) =>
      _once(idempotencyKey, () async {
        _require(actor, Permission.inventoryManage);
        final i = _ingredient(ingredientId);
        _checkQuantity(quantity);
        var base = quantity;
        if (inPurchaseUnits) {
          final pu = i.purchaseUnit;
          if (pu == null) {
            throw InventoryException(
                InventoryErrorCode.invalid, '${i.name} has no purchase unit; enter ${i.baseUnit.symbol}.');
          }
          base = quantity * pu.factor;
          _checkQuantity(base);
        }
        _checkCost(cost);
        _checkExpiry(i, expiryDate);
        final from = supplier.trim().isEmpty ? '' : ' from ${supplier.trim()}';
        return _record(
          actor: actor,
          ingredient: i,
          type: MovementType.stockIn,
          quantity: base,
          cost: cost,
          other: paidFrom.accountCode,
          description: 'Stock in: ${i.name}$from',
          source: JournalSource.stockIn,
          key: 'stock:in:$idempotencyKey',
          expiryDate: expiryDate,
          reason: supplier.trim(),
        );
      });

  /// Sets stock to what was counted. Returns null when the count matches.
  Future<StockMovement?> count({
    required AppSession actor,
    required String ingredientId,
    required Decimal counted,
    required String reason,
    required String idempotencyKey,
  }) async {
    final done = _repo.movementsForKey(idempotencyKey);
    if (done != null) return done.isEmpty ? null : done.single;
    return exclusive(() async {
      final again = _repo.movementsForKey(idempotencyKey);
      if (again != null) return again.isEmpty ? null : again.single;
      _require(actor, Permission.inventoryManage);
      final i = _ingredient(ingredientId);
      if (counted < Decimal.zero || !isValidQuantity(counted)) {
        throw const InventoryException(
            InventoryErrorCode.invalid, 'Enter the counted quantity (zero or more, up to 3 decimals).');
      }
      _checkReason(reason);
      final diff = counted - i.stock.quantity;
      if (diff == Decimal.zero) {
        _repo.addMovements(const [], idempotencyKey);
        return null;
      }
      final m = await _record(
        actor: actor,
        ingredient: i,
        type: MovementType.count,
        quantity: diff,
        cost: diff > Decimal.zero ? Money(diff * i.stock.averageCost).rounded() : null,
        other: StockAccounts.shrinkage,
        description: 'Stock count: ${i.name} (${reason.trim()})',
        source: JournalSource.adjustment,
        key: 'stock:count:$idempotencyKey',
        reason: reason.trim(),
        idempotencyKey: idempotencyKey,
      );
      return m;
    });
  }

  /// Stock thrown away (spoilt, dropped, expired).
  Future<StockMovement> waste({
    required AppSession actor,
    required String ingredientId,
    required Decimal quantity,
    required String reason,
    required String idempotencyKey,
  }) =>
      _once(idempotencyKey, () async {
        _require(actor, Permission.inventoryManage);
        final i = _ingredient(ingredientId);
        _checkQuantity(quantity);
        _checkReason(reason);
        if (quantity > i.stock.quantity) {
          throw InventoryException(InventoryErrorCode.invalid,
              'Only ${formatQuantity(i.stock.quantity)} ${i.baseUnit.symbol} of ${i.name} is on hand. Count it first if that is wrong.');
        }
        return _record(
          actor: actor,
          ingredient: i,
          type: MovementType.waste,
          quantity: -quantity,
          other: StockAccounts.waste,
          description: 'Waste: ${i.name} (${reason.trim()})',
          source: JournalSource.waste,
          key: 'stock:waste:$idempotencyKey',
          reason: reason.trim(),
        );
      });

  // -------------------------------------------------------------------------
  // Recipes
  // -------------------------------------------------------------------------

  Future<Recipe?> activeRecipe(String productId) async {
    final all = _repo.recipesFor(productId);
    return all.isEmpty ? null : all.last;
  }

  Future<List<Recipe>> recipeVersions(String productId) async => _repo.recipesFor(productId);

  /// Saves [lines] as the product's new active recipe version.
  Future<Recipe> saveRecipe({
    required AppSession actor,
    required String productId,
    required List<RecipeLine> lines,
  }) =>
      exclusive(() async {
        _require(actor, Permission.productsManage,
            message: 'You are not allowed to change recipes.');
        final product = await _products.productById(productId);
        if (product == null) {
          throw const InventoryException(InventoryErrorCode.notFound, 'Product not found.');
        }
        if (lines.isEmpty) {
          throw const InventoryException(InventoryErrorCode.invalid, 'Add at least one ingredient.');
        }
        final seen = <String>{};
        for (final l in lines) {
          final i = _repo.ingredient(l.ingredientId);
          if (i == null) {
            throw const InventoryException(InventoryErrorCode.invalid, 'Choose an ingredient for every line.');
          }
          if (!seen.add(i.id)) {
            throw InventoryException(InventoryErrorCode.invalid, '${i.name} is in the recipe twice.');
          }
          if (l.quantity <= Decimal.zero || !isValidQuantity(l.quantity)) {
            throw InventoryException(InventoryErrorCode.invalid,
                'Enter how much ${i.name} goes in (more than 0 ${i.baseUnit.symbol}).');
          }
          final w = l.wastePercent;
          if (w != null && (w < Decimal.zero || w > Decimal.fromInt(100) || w.scale > 2)) {
            throw InventoryException(
                InventoryErrorCode.invalid, 'Waste for ${i.name} must be 0-100%, up to 2 decimals.');
          }
        }
        final versions = _repo.recipesFor(productId);
        final recipe = Recipe(
          id: _uuid.v4(),
          productId: productId,
          version: versions.isEmpty ? 1 : versions.last.version + 1,
          lines: List.unmodifiable(lines),
          createdAt: _clock(),
          createdBy: actor.user.id,
        );
        _repo.addRecipe(recipe);
        if (!product.trackInventory) {
          await _products.saveProduct(
            ProductInput(
              categoryId: product.categoryId,
              name: product.name,
              sku: product.sku,
              description: product.description,
              sellingPrice: product.sellingPrice,
              costPrice: product.costPrice,
              isAvailable: product.isAvailable,
              trackInventory: true,
            ),
            id: product.id,
          );
        }
        _audit.record('recipe.saved', actorId: actor.user.id, recordId: productId, details: {
          'version': recipe.version,
          'lines': recipe.lines.length,
        });
        _onChanged();
        return recipe;
      });

  /// Cost of one [productId] from its active recipe at today's averages.
  Future<RecipeCost?> recipeCost(String productId) async {
    final recipe = await activeRecipe(productId);
    final product = await _products.productById(productId);
    if (recipe == null || product == null) return null;
    final lines = <({Ingredient ingredient, Decimal quantity, Money cost})>[];
    var exact = Decimal.zero;
    for (final l in recipe.lines) {
      final i = _repo.ingredient(l.ingredientId)!;
      final c = l.quantityUsed * i.stock.averageCost;
      exact += c;
      lines.add((ingredient: i, quantity: l.quantityUsed, cost: Money(c).rounded()));
    }
    return RecipeCost(lines: lines, total: Money(exact).rounded(), sellingPrice: product.sellingPrice);
  }

  // -------------------------------------------------------------------------
  // Sales (called by SalesService inside [exclusive])
  // -------------------------------------------------------------------------

  /// What selling [lines] (line number, product, quantity) takes out of
  /// stock, at today's average costs. Products without a recipe take
  /// nothing. Writes nothing.
  Future<StockPlan> planSale(List<({int lineNo, String productId, int quantity})> lines) async {
    final levels = {for (final i in _repo.ingredients) i.id: i.stock};
    final moves = <PlannedMovement>[];
    final versions = <int, int>{};
    for (final line in lines) {
      final recipe = await activeRecipe(line.productId);
      if (recipe == null) continue;
      versions[line.lineNo] = recipe.version;
      for (final r in recipe.lines) {
        final i = _repo.ingredient(r.ingredientId)!;
        final qty = r.quantityUsed * Decimal.fromInt(line.quantity);
        final (after, cost) = levels[i.id]!.takeOut(qty);
        levels[i.id] = after;
        moves.add(PlannedMovement(ingredient: i, quantity: -qty, cost: -cost, saleLineNo: line.lineNo));
      }
    }
    return StockPlan(moves: moves, recipeVersions: versions);
  }

  /// Puts back everything [saleId] took out, at the cost it left at.
  Future<StockPlan> planVoidReturn(String saleId) async {
    final already = _returned(saleId);
    return _settle(StockPlan(moves: [
      for (final m in _repo.movements)
        if (m.sourceId == saleId && m.type == MovementType.sale)
          if (_left(m, already) case (final q, final c) when q > Decimal.zero)
            PlannedMovement(ingredient: _repo.ingredient(m.ingredientId)!, quantity: q, cost: c, saleLineNo: m.saleLineNo),
    ]));
  }

  /// Puts back the share of each line's ingredients for [returning] units
  /// (sale line number → (units returned now, units sold, units already
  /// refunded)). The last units return whatever is left, so the sale's
  /// cost comes back to the sen.
  Future<StockPlan> planRefundReturn(
      String saleId, Map<int, ({int now, int sold, int before})> returning) async {
    final already = _returned(saleId);
    final moves = <PlannedMovement>[];
    for (final m in _repo.movements) {
      if (m.sourceId != saleId || m.type != MovementType.sale) continue;
      final r = returning[m.saleLineNo];
      if (r == null || r.now <= 0) continue;
      final Decimal q;
      final Money c;
      if (r.before + r.now >= r.sold) {
        (q, c) = _left(m, already);
      } else {
        q = ((-m.quantity * Decimal.fromInt(r.now)) / Decimal.fromInt(r.sold))
            .toDecimal(scaleOnInfinitePrecision: 6)
            .round(scale: 3);
        c = Money(((-m.cost.value * Decimal.fromInt(r.now)) / Decimal.fromInt(r.sold))
                .toDecimal(scaleOnInfinitePrecision: 10))
            .rounded();
      }
      if (q > Decimal.zero) {
        moves.add(PlannedMovement(
            ingredient: _repo.ingredient(m.ingredientId)!, quantity: q, cost: c, saleLineNo: m.saleLineNo));
      }
    }
    return _settle(StockPlan(moves: moves));
  }

  /// Writes a plan after its journal entry posted. Returns the ingredients
  /// that went below zero.
  List<String> applyPlan(
    StockPlan plan, {
    required MovementType type,
    required String sourceId,
    required String journalEntryId,
    required String actorId,
    required String idempotencyKey,
    String reason = '',
    DateTime? at,
  }) {
    if (_repo.movementsForKey(idempotencyKey) != null) return const [];
    final shortages = plan.shortagesAgainst({for (final i in _repo.ingredients) i.id: i.stock});
    final now = at ?? _clock();
    final written = <StockMovement>[];
    for (final p in plan.moves) {
      final i = _repo.ingredient(p.ingredient.id)!;
      final StockLevel next;
      if (p.quantity > Decimal.zero) {
        final (after, variance) = i.stock.receive(p.quantity, p.cost + p.variance);
        if (variance != p.variance) throw StateError('Stock changed between planning and applying.');
        next = after;
      } else {
        final (after, cost) = i.stock.takeOut(-p.quantity);
        if (cost != -p.cost) throw StateError('Stock changed between planning and applying.');
        next = after;
        _deplete(i.id, -p.quantity);
      }
      _repo.putIngredient(i.withStock(next));
      written.add(StockMovement(
        id: _uuid.v4(),
        ingredientId: i.id,
        type: type,
        quantity: p.quantity,
        cost: p.cost,
        date: dateOnly(now),
        createdAt: now,
        createdBy: actorId,
        journalEntryId: journalEntryId,
        sourceId: sourceId,
        saleLineNo: p.saleLineNo,
        reason: reason,
        variance: p.variance,
      ));
    }
    _repo.addMovements(written, idempotencyKey);
    if (written.isNotEmpty) _onChanged();
    return shortages;
  }

  // -------------------------------------------------------------------------
  // Helpers
  // -------------------------------------------------------------------------

  /// Works out, in order, how much of each return settles a shortfall.
  StockPlan _settle(StockPlan plan) {
    final levels = {for (final i in _repo.ingredients) i.id: i.stock};
    final moves = <PlannedMovement>[];
    for (final p in plan.moves) {
      final level = levels[p.ingredient.id]!;
      final s = p.settled(level);
      levels[p.ingredient.id] = level.putIn(p.quantity, p.cost + p.variance);
      moves.add(s);
    }
    return StockPlan(moves: moves, recipeVersions: plan.recipeVersions);
  }

  Map<String, ({Decimal q, Money c})> _returned(String saleId) {
    final out = <String, ({Decimal q, Money c})>{};
    for (final m in _repo.movements) {
      if (m.sourceId != saleId ||
          (m.type != MovementType.voidReturn && m.type != MovementType.refundReturn)) {
        continue;
      }
      final k = '${m.saleLineNo}|${m.ingredientId}';
      final prev = out[k] ?? (q: Decimal.zero, c: Money.zero);
      out[k] = (q: prev.q + m.quantity, c: prev.c + m.cost + m.variance);
    }
    return out;
  }

  (Decimal, Money) _left(StockMovement sale, Map<String, ({Decimal q, Money c})> returned) {
    final back = returned['${sale.saleLineNo}|${sale.ingredientId}'] ?? (q: Decimal.zero, c: Money.zero);
    return (-sale.quantity - back.q, -sale.cost - back.c);
  }

  Future<T> _once<T>(String key, Future<T> Function() body) async {
    final done = _repo.movementsForKey(key);
    if (done != null) return done.single as T;
    return exclusive(() async {
      final again = _repo.movementsForKey(key);
      if (again != null) return again.single as T;
      return body();
    });
  }

  /// Posts and records one movement. [cost] is the value moved in; for
  /// stock out it is worked out from the average.
  Future<StockMovement> _record({
    required AppSession actor,
    required Ingredient ingredient,
    required MovementType type,
    required Decimal quantity,
    Money? cost,
    required String other,
    required String description,
    required JournalSource source,
    required String key,
    DateTime? expiryDate,
    String reason = '',
    String? idempotencyKey,
    DateTime? date,
  }) async {
    final when = date ?? _clock();
    final StockLevel next;
    // Signed amounts by account code: debit positive, credit negative.
    final rows = <String, Money>{};
    void add(String code, Money amount) => rows[code] = (rows[code] ?? Money.zero) + amount;
    final Money signed;
    var variance = Money.zero;
    if (quantity > Decimal.zero) {
      final (after, v) = ingredient.stock.receive(quantity, cost!);
      next = after;
      variance = v;
      signed = after.value - ingredient.stock.value;
      add(ingredient.account.code, signed);
      add(ingredient.account.cogsCode, variance);
      add(other, -cost);
    } else {
      final (after, out) = ingredient.stock.takeOut(-quantity);
      next = after;
      signed = -out;
      add(ingredient.account.code, signed);
      add(other, out);
    }
    final id = _uuid.v4();
    String? entryId;
    final lines = <JournalLineInput>[
      for (final e in rows.entries)
        if (!e.value.isZero)
          JournalLineInput(
            accountId: (await _ledger.accountByCode(e.key)).id,
            debit: e.value.isNegative ? Money.zero : e.value,
            credit: e.value.isNegative ? -e.value : Money.zero,
          ),
    ];
    if (lines.isNotEmpty) {
      try {
        final entry = await _ledger.post(
          JournalDraft(date: when, description: description, source: source, sourceId: id, lines: lines),
          idempotencyKey: key,
          actorId: actor.user.id,
        );
        entryId = entry.id;
      } on LedgerException catch (e) {
        throw InventoryException(InventoryErrorCode.invalid, e.message);
      }
    }

    final now = _clock();
    if (quantity > Decimal.zero && expiryDate != null) {
      _repo.putBatch(StockBatch(
        id: _uuid.v4(),
        ingredientId: ingredient.id,
        received: quantity,
        remaining: quantity,
        expiryDate: dateOnly(expiryDate),
        receivedOn: dateOnly(when),
      ));
    } else if (quantity < Decimal.zero) {
      _deplete(ingredient.id, -quantity);
    }
    _repo.putIngredient(ingredient.withStock(next));
    final movement = StockMovement(
      id: id,
      ingredientId: ingredient.id,
      type: type,
      quantity: quantity,
      cost: signed,
      date: dateOnly(when),
      createdAt: now,
      createdBy: actor.user.id,
      journalEntryId: entryId,
      reason: reason,
      variance: variance,
    );
    _repo.addMovements([movement], idempotencyKey ?? key.split(':').skip(2).join(':'));
    final unusual = (signed.isNegative ? -signed : signed) > unusualValue &&
        (type == MovementType.count || type == MovementType.waste);
    _audit.record('stock.${type.name}', actorId: actor.user.id, recordId: ingredient.id, details: {
      'quantity': quantity.toString(),
      'value': signed.toApi(),
      if (reason.isNotEmpty) 'reason': reason,
      if (unusual) 'unusual': true,
    });
    _onChanged();
    return movement;
  }

  /// Takes [qty] from batches, soonest expiry first.
  void _deplete(String ingredientId, Decimal qty) {
    var left = qty;
    final batches = _repo.batchesFor(ingredientId).where((b) => b.remaining > Decimal.zero).toList()
      ..sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
    for (final b in batches) {
      if (left <= Decimal.zero) break;
      final take = b.remaining < left ? b.remaining : left;
      _repo.putBatch(b.withRemaining(b.remaining - take));
      left -= take;
    }
  }

  Ingredient _ingredient(String id) {
    final i = _repo.ingredient(id);
    if (i == null) {
      throw const InventoryException(InventoryErrorCode.notFound, 'Ingredient not found.');
    }
    return i;
  }

  void _require(AppSession actor, Permission p, {String? message}) {
    if (!_policy().allows(actor.role, p)) {
      throw InventoryException(
          InventoryErrorCode.notAuthorised, message ?? 'You are not allowed to manage stock.');
    }
  }

  static void _checkQuantity(Decimal q) {
    if (q <= Decimal.zero || !isValidQuantity(q)) {
      throw const InventoryException(
          InventoryErrorCode.invalid, 'Enter a quantity above zero, with up to 3 decimals.');
    }
  }

  static void _checkCost(Money cost) {
    if (cost.isNegative || cost.rounded() != cost) {
      throw const InventoryException(
          InventoryErrorCode.invalid, 'Enter the cost in RM, zero or more, in whole sen.');
    }
  }

  static void _checkReason(String reason) {
    if (reason.trim().isEmpty) {
      throw const InventoryException(InventoryErrorCode.invalid, 'Give a reason.');
    }
  }

  static void _checkExpiry(Ingredient i, DateTime? expiry) {
    if (i.tracksExpiry && expiry == null) {
      throw InventoryException(InventoryErrorCode.invalid, 'Enter the expiry date for ${i.name}.');
    }
  }
}

/// 1500 → "1,500", 2.5 → "2.5".
String formatQuantity(Decimal q) {
  final s = q.toString();
  final neg = s.startsWith('-');
  final body = neg ? s.substring(1) : s;
  final parts = body.split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return '${neg ? '-' : ''}$whole${parts.length > 1 ? '.${parts[1]}' : ''}';
}

String formatDay(DateTime d) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}
