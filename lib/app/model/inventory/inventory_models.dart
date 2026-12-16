import '../../utils/money.dart';

/// `stock_unit` in Postgres.
enum StockUnit {
  unit,
  piece,
  pack,
  kg,
  g,
  l,
  ml;

  static StockUnit fromJson(Object? value) => values.where((u) => u.name == value).firstOrNull ?? unit;
}

/// Quantities are held as thousandths (3 decimals in Postgres) so sums stay
/// exact, like money in sen.
abstract final class Qty {
  static int fromJson(Object? value) => switch (value) {
        int n => n * 1000,
        num n => (n * 1000).round(),
        String s => ((double.tryParse(s) ?? 0) * 1000).round(),
        _ => 0,
      };

  /// `1.5` for 1500.
  static String toJson(int milli) {
    final sign = milli < 0 ? '-' : '';
    final abs = milli.abs();
    final frac = (abs % 1000).toString().padLeft(3, '0').replaceFirst(RegExp(r'0+$'), '');
    return '$sign${abs ~/ 1000}${frac.isEmpty ? '' : '.$frac'}';
  }

  /// Parses `1.25` → 1250; null for anything else (no more than 3 decimals).
  static int? parse(String input) {
    final t = input.replaceAll(',', '').trim();
    if (!RegExp(r'^\d*(\.\d{0,3})?$').hasMatch(t) || t.isEmpty || t == '.') return null;
    final parts = t.split('.');
    return (int.tryParse(parts[0].isEmpty ? '0' : parts[0]) ?? 0) * 1000 +
        (parts.length > 1 ? int.parse(parts[1].padRight(3, '0')) : 0);
  }

  /// For display: `1.5`, `12`, `-1`.
  static String format(int milli) => toJson(milli);
}

/// A row of `inventory_items`: an ingredient or packaging the shop stocks.
class InventoryItemModel {
  const InventoryItemModel({
    required this.id,
    required this.name,
    required this.unit,
    required this.accountId,
    this.minLevel = 0,
    this.qtyOnHand = 0,
    this.avgUnitCost = 0,
    this.isActive = true,
  });

  final String id;
  final String name;
  final StockUnit unit;

  /// Inventory - Ingredients or Inventory - Packaging.
  final String accountId;

  /// Thousandths of [unit].
  final int minLevel;
  final int qtyOnHand;

  /// Sen per unit, 2 more decimals (hundredths of a sen) — `avg_unit_cost` has 4.
  final int avgUnitCost;
  final bool isActive;

  bool get isLow => isActive && qtyOnHand <= minLevel;

  /// What it is worth at average cost, in sen.
  int get value => qtyOnHand <= 0 ? 0 : (qtyOnHand * avgUnitCost / 100000).round();

  /// Average cost per unit in sen (rounded).
  int get unitCostSen => (avgUnitCost / 100).round();

  static InventoryItemModel? fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final account = json['inventory_account_id'];
    if (name is! String || account is! String) return null;
    final cost = json['avg_unit_cost'];
    return InventoryItemModel(
      id: json['id']?.toString() ?? '',
      name: name,
      unit: StockUnit.fromJson(json['unit']),
      accountId: account,
      minLevel: Qty.fromJson(json['min_level']),
      qtyOnHand: Qty.fromJson(json['qty_on_hand']),
      avgUnitCost: switch (cost) {
        num n => (n * 10000).round(),
        String s => ((double.tryParse(s) ?? 0) * 10000).round(),
        _ => 0,
      },
      isActive: json['is_active'] != false,
    );
  }
}

/// `stock_movement_kind` in Postgres.
enum MovementKind {
  opening,
  purchase,
  sale,
  saleVoid,
  waste,
  count;

  static MovementKind fromJson(Object? v) => switch (v) {
        'opening' => opening,
        'purchase' => purchase,
        'sale' => sale,
        'sale_void' => saleVoid,
        'waste' => waste,
        _ => count,
      };
}

/// A row of `stock_movements`: one change to an item's stock.
class StockMovementModel {
  const StockMovementModel({
    required this.kind,
    required this.date,
    required this.qty,
    required this.value,
    required this.qtyAfter,
    this.reason,
  });

  final MovementKind kind;
  final DateTime date;

  /// Thousandths; negative = out.
  final int qty;

  /// Sen; negative = out of Inventory.
  final int value;
  final int qtyAfter;
  final String? reason;

  static StockMovementModel? fromJson(Map<String, dynamic> json) {
    final d = json['movement_date'] is String ? DateTime.tryParse(json['movement_date'] as String) : null;
    if (d == null) return null;
    final reason = json['reason'];
    return StockMovementModel(
      kind: MovementKind.fromJson(json['kind']),
      date: d,
      qty: Qty.fromJson(json['qty']),
      value: Money.fromJson(json['value']),
      qtyAfter: Qty.fromJson(json['qty_after']),
      reason: reason is String && reason.isNotEmpty ? reason : null,
    );
  }
}

/// One ingredient line of a product's recipe.
class RecipeLine {
  const RecipeLine({required this.itemId, required this.qty});

  final String itemId;

  /// Thousandths of the item's unit per product.
  final int qty;
}

/// One line of a stock purchase being entered.
class PurchaseLine {
  const PurchaseLine({required this.item, this.qty = 0, this.totalCost = 0});

  final InventoryItemModel item;

  /// Thousandths.
  final int qty;

  /// Sen, for the whole line.
  final int totalCost;

  bool get isComplete => qty > 0 && totalCost >= 0;

  PurchaseLine copyWith({int? qty, int? totalCost}) =>
      PurchaseLine(item: item, qty: qty ?? this.qty, totalCost: totalCost ?? this.totalCost);
}
