import '../../../core/money/money.dart';
import '../domain/product.dart';

/// Demo menu for eazyAccounting, Shah Alam. Prices are typical for a
/// Klang Valley smash-burger shop in 2026. Demo mode only.
const _menu = <(String category, String revenueCode, List<(String, String, String, String?)>)>[
  ('Beef Burgers', '4000', [
    ('Classic Smash', 'BEEF-01', '13.90', '5.20'),
    ('Double Cheese Smash', 'BEEF-02', '18.90', '7.60'),
    ('Smoky BBQ Beef', 'BEEF-03', '16.90', '6.40'),
    ('Sambal Beef Burger', 'BEEF-04', '15.90', '6.10'),
  ]),
  ('Chicken Burgers', '4000', [
    ('Crispy Chicken', 'CHKN-01', '12.90', '4.30'),
    ('Spicy Chicken Deluxe', 'CHKN-02', '14.90', '5.00'),
    ('Grilled Chicken Lite', 'CHKN-03', '13.50', '4.70'),
  ]),
  ('Sides', '4000', [
    ('Fries (Regular)', 'SIDE-01', '5.50', '1.40'),
    ('Cheesy Fries', 'SIDE-02', '8.90', '2.60'),
    ('Onion Rings', 'SIDE-03', '6.90', '1.90'),
  ]),
  ('Combos', '4000', [
    ('Classic Smash Combo', 'CMBO-01', '21.90', '7.80'),
    ('Crispy Chicken Combo', 'CMBO-02', '20.90', '6.90'),
  ]),
  ('Beverages', '4100', [
    ('Iced Lemon Tea', 'BEV-01', '4.50', '0.80'),
    ('Soft Drink (Can)', 'BEV-02', '3.90', '1.60'),
    ('Mineral Water', 'BEV-03', '2.50', '0.70'),
  ]),
  ('Desserts', '4000', [
    ('Chocolate Milkshake', 'DSRT-01', '9.90', '2.90'),
    ('Sundae Cup', 'DSRT-02', '5.90', '1.50'),
  ]),
];

/// Adds the demo menu unless the repository already has categories.
Future<void> seedDemoMenu(ProductRepository repo) async {
  if ((await repo.categories()).isNotEmpty) return;
  for (final (name, code, items) in _menu) {
    final category = await repo.saveCategory(
        name: name, revenueAccountCode: code, restockOnRefund: name == 'Beverages');
    for (final (product, sku, price, cost) in items) {
      await repo.saveProduct(ProductInput(
        categoryId: category.id,
        name: product,
        sku: sku,
        description: '',
        sellingPrice: Money.parse(price),
        costPrice: cost == null ? null : Money.parse(cost),
        isAvailable: true,
        trackInventory: false,
      ));
    }
  }
}
