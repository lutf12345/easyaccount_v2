import 'package:decimal/decimal.dart';

import '../../../core/money/money.dart';
import 'stock.dart';

/// The unit an ingredient is counted in. Recipes and stock use it.
enum BaseUnit {
  g('g', 'grams'),
  ml('ml', 'millilitres'),
  pcs('pcs', 'pieces');

  const BaseUnit(this.symbol, this.label);

  final String symbol;
  final String label;
}

/// Inventory account an ingredient is valued in, and the cost of goods sold
/// account its sales consumption posts to.
enum InventoryAccount {
  food('Food ingredients', '1300', '5000'),
  beverages('Beverages', '1310', '5010'),
  packaging('Packaging', '1320', '5020');

  const InventoryAccount(this.label, this.code, this.cogsCode);

  final String label;
  final String code;
  final String cogsCode;
}

/// Accounts for the other side of stock movements.
abstract final class StockAccounts {
  static const openingEquity = '3900';
  static const waste = '5100';
  static const shrinkage = '5110';
}

/// A bigger unit stock is bought in, e.g. `kg` = 1000 g, `box (50)` = 50 pcs.
class PurchaseUnit {
  const PurchaseUnit({required this.name, required this.factor});

  final String name;

  /// Base units in one purchase unit.
  final Decimal factor;
}

class Ingredient {
  const Ingredient({
    required this.id,
    required this.name,
    required this.baseUnit,
    required this.purchaseUnit,
    required this.account,
    required this.minStock,
    required this.reorderQuantity,
    required this.tracksExpiry,
    required this.stock,
  });

  final String id;
  final String name;
  final BaseUnit baseUnit;
  final PurchaseUnit? purchaseUnit;
  final InventoryAccount account;

  /// At or below this (in base units) the ingredient is low on stock.
  final Decimal minStock;
  final Decimal reorderQuantity;
  final bool tracksExpiry;
  final StockLevel stock;

  StockStatus get status => stock.quantity <= Decimal.zero
      ? StockStatus.out
      : stock.quantity <= minStock
          ? StockStatus.low
          : StockStatus.ok;

  Ingredient withStock(StockLevel s) => Ingredient(
        id: id,
        name: name,
        baseUnit: baseUnit,
        purchaseUnit: purchaseUnit,
        account: account,
        minStock: minStock,
        reorderQuantity: reorderQuantity,
        tracksExpiry: tracksExpiry,
        stock: s,
      );
}

enum StockStatus {
  ok('In stock'),
  low('Low stock'),
  out('Out of stock');

  const StockStatus(this.label);

  final String label;
}

class IngredientInput {
  const IngredientInput({
    required this.name,
    required this.baseUnit,
    required this.purchaseUnit,
    required this.account,
    required this.minStock,
    required this.reorderQuantity,
    required this.tracksExpiry,
  });

  final String name;
  final BaseUnit baseUnit;
  final PurchaseUnit? purchaseUnit;
  final InventoryAccount account;
  final Decimal minStock;
  final Decimal reorderQuantity;
  final bool tracksExpiry;
}

enum MovementType {
  opening('Opening stock'),
  stockIn('Stock in'),
  sale('Sale'),
  voidReturn('Void return'),
  refundReturn('Refund return'),
  count('Stock count'),
  waste('Waste');

  const MovementType(this.label);

  final String label;
}

/// One change to an ingredient's stock. Never edited or deleted.
class StockMovement {
  StockMovement({
    required this.id,
    required this.ingredientId,
    required this.type,
    required this.quantity,
    required this.cost,
    required this.date,
    required this.createdAt,
    required this.createdBy,
    required this.journalEntryId,
    this.sourceId,
    this.saleLineNo,
    this.reason = '',
    Money? variance,
  }) : variance = variance ?? Money.zero;

  final String id;
  final String ingredientId;
  final MovementType type;

  /// Signed, in base units: positive in, negative out.
  final Decimal quantity;

  /// Signed value moved, whole sen: positive in, negative out.
  final Money cost;
  final DateTime date;
  final DateTime createdAt;
  final String createdBy;
  final String? journalEntryId;

  /// The sale, refund or stock event this belongs to.
  final String? sourceId;
  final int? saleLineNo;
  final String reason;

  /// Part of the cost of stock coming in that settled a shortfall (stock
  /// below zero) and went to cost of goods sold instead of stock value.
  /// [cost] + [variance] is what came in.
  final Money variance;
}

/// Stock received together with an expiry date. Used only to warn about
/// expiry; cost stays weighted average.
class StockBatch {
  const StockBatch({
    required this.id,
    required this.ingredientId,
    required this.received,
    required this.remaining,
    required this.expiryDate,
    required this.receivedOn,
  });

  final String id;
  final String ingredientId;
  final Decimal received;
  final Decimal remaining;
  final DateTime expiryDate;
  final DateTime receivedOn;

  StockBatch withRemaining(Decimal r) => StockBatch(
        id: id,
        ingredientId: ingredientId,
        received: received,
        remaining: r,
        expiryDate: expiryDate,
        receivedOn: receivedOn,
      );
}

enum AlertType {
  outOfStock('Out of stock'),
  lowStock('Low stock'),
  expiring('Expiring soon'),
  expired('Expired');

  const AlertType(this.label);

  final String label;
}

class StockAlert {
  const StockAlert({required this.type, required this.ingredient, required this.message});

  final AlertType type;
  final Ingredient ingredient;
  final String message;
}

/// A recipe line: [quantity] of an ingredient in its base unit, plus an
/// optional waste allowance (trim, spillage).
class RecipeLine {
  const RecipeLine({
    required this.ingredientId,
    required this.quantity,
    this.wastePercent,
  });

  final String ingredientId;
  final Decimal quantity;
  final Decimal? wastePercent;

  /// Quantity used per product sold, waste included.
  Decimal get quantityUsed => wastePercent == null
      ? quantity
      : (quantity * (Decimal.fromInt(100) + wastePercent!) / Decimal.fromInt(100))
          .toDecimal(scaleOnInfinitePrecision: 12)
          .truncate(scale: 3);
}

/// One version of a product's recipe. Saving a change creates a new version.
class Recipe {
  const Recipe({
    required this.id,
    required this.productId,
    required this.version,
    required this.lines,
    required this.createdAt,
    required this.createdBy,
  });

  final String id;
  final String productId;
  final int version;
  final List<RecipeLine> lines;
  final DateTime createdAt;
  final String createdBy;
}

/// Theoretical cost of one product from its recipe at current average costs.
class RecipeCost {
  const RecipeCost({required this.lines, required this.total, required this.sellingPrice});

  final List<({Ingredient ingredient, Decimal quantity, Money cost})> lines;
  final Money total;
  final Money sellingPrice;

  /// (price − cost) ÷ price × 100, or null for a free item.
  Decimal? get marginPercent => sellingPrice.isZero
      ? null
      : (((sellingPrice - total).value * Decimal.fromInt(100)) / sellingPrice.value)
          .toDecimal(scaleOnInfinitePrecision: 6)
          .round(scale: 1);

  /// cost ÷ price × 100, or null for a free item.
  Decimal? get foodCostPercent => sellingPrice.isZero
      ? null
      : ((total.value * Decimal.fromInt(100)) / sellingPrice.value)
          .toDecimal(scaleOnInfinitePrecision: 6)
          .round(scale: 1);
}

enum InventoryErrorCode { invalid, notAuthorised, notFound }

class InventoryException implements Exception {
  const InventoryException(this.code, this.message, {this.errors = const {}});

  final InventoryErrorCode code;
  final String message;

  /// Field name → message, for forms.
  final Map<String, String> errors;

  @override
  String toString() => message;
}

/// Quantities are held to 3 decimal places (e.g. 0.125 kg as 125 g).
bool isValidQuantity(Decimal q) => q.scale <= 3;
