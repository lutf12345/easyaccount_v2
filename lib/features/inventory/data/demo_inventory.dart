import 'package:decimal/decimal.dart';

import '../../../core/auth/session.dart';
import '../../../core/money/money.dart';
import '../../products/domain/product.dart';
import '../application/inventory_service.dart';
import '../domain/inventory.dart';

typedef _Item = ({
  String name,
  BaseUnit unit,
  InventoryAccount account,
  String opening,
  String unitCost,
  String min,
  String reorder,
  (String, String)? purchase,
  int? expiresInDays,
});

_Item _i(String name, BaseUnit unit, InventoryAccount account, String opening, String unitCost,
        String min, String reorder,
        {(String, String)? purchase, int? expires}) =>
    (
      name: name,
      unit: unit,
      account: account,
      opening: opening,
      unitCost: unitCost,
      min: min,
      reorder: reorder,
      purchase: purchase,
      expiresInDays: expires,
    );

const _f = InventoryAccount.food;
const _b = InventoryAccount.beverages;
const _p = InventoryAccount.packaging;
const _g = BaseUnit.g;
const _ml = BaseUnit.ml;
const _pcs = BaseUnit.pcs;

/// Demo stock for eazyAccounting, Shah Alam: what a small smash-burger shop
/// keeps on hand, at typical Klang Valley supplier prices in 2026.
/// Unit costs are per base unit (per piece, gram or millilitre).
final _items = <_Item>[
  _i('Beef patty 100g', _pcs, _f, '400', '2.20', '60', '200', purchase: ('box (40)', '40'), expires: 30),
  _i('Chicken fillet', _pcs, _f, '250', '1.90', '40', '120', purchase: ('box (20)', '20'), expires: 30),
  _i('Brioche bun', _pcs, _f, '480', '0.65', '80', '240', purchase: ('pack (12)', '12'), expires: 2),
  _i('Cheddar slice', _pcs, _f, '600', '0.45', '80', '336', purchase: ('pack (84)', '84')),
  _i('Lettuce', _g, _f, '4000', '0.007', '1000', '3000', purchase: ('kg', '1000'), expires: 1),
  _i('Tomato', _g, _f, '3000', '0.006', '800', '3000', purchase: ('kg', '1000')),
  _i('House burger sauce', _g, _f, '5000', '0.012', '1000', '5000', purchase: ('kg', '1000')),
  _i('BBQ sauce', _g, _f, '2000', '0.014', '500', '2000', purchase: ('kg', '1000')),
  _i('Sambal', _g, _f, '2000', '0.016', '500', '2000', purchase: ('kg', '1000')),
  _i('Frozen fries', _g, _f, '25000', '0.0095', '5000', '25000', purchase: ('bag (2.5 kg)', '2500')),
  _i('Frozen onion rings', _g, _f, '6000', '0.015', '1500', '6000', purchase: ('kg', '1000')),
  _i('Cheese sauce', _g, _f, '1400', '0.018', '800', '3000', purchase: ('kg', '1000')),
  _i('Soft-serve mix', _ml, _f, '10000', '0.009', '2000', '10000', purchase: ('litre', '1000'), expires: 20),
  _i('Chocolate syrup', _ml, _f, '2000', '0.02', '500', '2000', purchase: ('litre', '1000')),
  _i('Lemon tea powder', _g, _b, '3000', '0.025', '500', '2000', purchase: ('kg', '1000')),
  _i('Soft drink can 320ml', _pcs, _b, '144', '1.45', '48', '96', purchase: ('carton (24)', '24')),
  _i('Mineral water 500ml', _pcs, _b, '40', '0.55', '24', '48', purchase: ('carton (24)', '24')),
  _i('Burger box', _pcs, _p, '1000', '0.22', '200', '500', purchase: ('carton (500)', '500')),
  _i('Fries bag', _pcs, _p, '800', '0.08', '200', '1000', purchase: ('pack (100)', '100')),
  _i('Paper cup 16oz with lid', _pcs, _p, '1000', '0.25', '200', '500', purchase: ('carton (500)', '500')),
  _i('Dessert cup', _pcs, _p, '300', '0.18', '60', '300', purchase: ('pack (50)', '50')),
];

/// Recipe per menu SKU: ingredient name → quantity in its base unit
/// (and an optional waste allowance in percent).
const _burgerBase = {'Brioche bun': '1', 'Burger box': '1'};
final _recipes = <String, Map<String, String>>{
  // The plan's "done when" check: 1 patty, 1 bun, 1 cheese, 20 g lettuce, 15 g sauce.
  'BEEF-01': {'Beef patty 100g': '1', 'Cheddar slice': '1', 'Lettuce': '20', 'House burger sauce': '15', ..._burgerBase},
  'BEEF-02': {'Beef patty 100g': '2', 'Cheddar slice': '2', 'Lettuce': '20', 'House burger sauce': '20', ..._burgerBase},
  'BEEF-03': {'Beef patty 100g': '1', 'Cheddar slice': '1', 'Frozen onion rings': '40', 'BBQ sauce': '25', ..._burgerBase},
  'BEEF-04': {'Beef patty 100g': '1', 'Lettuce': '20', 'Tomato': '30', 'Sambal': '25', ..._burgerBase},
  'CHKN-01': {'Chicken fillet': '1', 'Lettuce': '20', 'House burger sauce': '15', ..._burgerBase},
  'CHKN-02': {'Chicken fillet': '1', 'Cheddar slice': '1', 'Lettuce': '20', 'Sambal': '20', ..._burgerBase},
  'CHKN-03': {'Chicken fillet': '1', 'Lettuce': '30', 'Tomato': '30', ..._burgerBase},
  'SIDE-01': {'Frozen fries': '150', 'Fries bag': '1'},
  'SIDE-02': {'Frozen fries': '150', 'Cheese sauce': '50', 'Fries bag': '1'},
  'SIDE-03': {'Frozen onion rings': '120', 'Fries bag': '1'},
  'CMBO-01': {
    'Beef patty 100g': '1', 'Cheddar slice': '1', 'Lettuce': '20', 'House burger sauce': '15', ..._burgerBase,
    'Frozen fries': '150', 'Fries bag': '1', 'Soft drink can 320ml': '1',
  },
  'CMBO-02': {
    'Chicken fillet': '1', 'Lettuce': '20', 'House burger sauce': '15', ..._burgerBase,
    'Frozen fries': '150', 'Fries bag': '1', 'Soft drink can 320ml': '1',
  },
  'BEV-01': {'Lemon tea powder': '30', 'Paper cup 16oz with lid': '1'},
  'BEV-02': {'Soft drink can 320ml': '1'},
  'BEV-03': {'Mineral water 500ml': '1'},
  'DSRT-01': {'Soft-serve mix': '250', 'Chocolate syrup': '30', 'Paper cup 16oz with lid': '1'},
  'DSRT-02': {'Soft-serve mix': '150', 'Chocolate syrup': '20', 'Dessert cup': '1'},
};

/// Waste allowance on fries (breakage, over-portioning).
final _waste = {('SIDE-01', 'Frozen fries'): '5', ('SIDE-02', 'Frozen fries'): '5'};

/// Adds the demo ingredients (opening stock dated [openingDate]) and a
/// recipe for every menu item. Does nothing if ingredients exist.
Future<void> seedDemoInventory({
  required InventoryService inventory,
  required List<Product> menu,
  required AppSession owner,
  required DateTime openingDate,
  required DateTime today,
}) async {
  if ((await inventory.ingredients()).isNotEmpty) return;
  final ids = <String, String>{};
  for (final item in _items) {
    final ingredient = await inventory.saveIngredient(
      actor: owner,
      input: IngredientInput(
        name: item.name,
        baseUnit: item.unit,
        purchaseUnit: item.purchase == null
            ? null
            : PurchaseUnit(name: item.purchase!.$1, factor: Decimal.parse(item.purchase!.$2)),
        account: item.account,
        minStock: Decimal.parse(item.min),
        reorderQuantity: Decimal.parse(item.reorder),
        tracksExpiry: item.expiresInDays != null,
      ),
    );
    ids[item.name] = ingredient.id;
    final qty = Decimal.parse(item.opening);
    await inventory.openingStock(
      actor: owner,
      ingredientId: ingredient.id,
      quantity: qty,
      value: Money(qty * Decimal.parse(item.unitCost)).rounded(),
      date: openingDate,
      expiryDate: item.expiresInDays == null ? null : today.add(Duration(days: item.expiresInDays!)),
      idempotencyKey: 'demo-opening-${item.name}',
    );
  }
  for (final product in menu) {
    final recipe = _recipes[product.sku];
    if (recipe == null) continue;
    await inventory.saveRecipe(actor: owner, productId: product.id, lines: [
      for (final e in recipe.entries)
        RecipeLine(
          ingredientId: ids[e.key]!,
          quantity: Decimal.parse(e.value),
          wastePercent: _waste[(product.sku, e.key)] == null ? null : Decimal.parse(_waste[(product.sku, e.key)]!),
        ),
    ]);
  }
}
