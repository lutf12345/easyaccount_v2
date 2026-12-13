import 'package:eazy_accounting/core/money/money.dart';
import 'package:eazy_accounting/features/products/data/in_memory_product_repository.dart';
import 'package:eazy_accounting/features/products/domain/product.dart';
import 'package:flutter_test/flutter_test.dart';

Money rm(String v) => Money.parse(v);

void main() {
  late InMemoryProductRepository repo;
  late Set<String> sold;
  late ProductCategory beef;

  setUp(() async {
    sold = {};
    repo = InMemoryProductRepository(hasSales: sold.contains);
    beef = await repo.saveCategory(name: 'Beef Burgers', revenueAccountCode: '4000');
  });

  ProductInput input({
    String name = 'Classic Beef Burger',
    String sku = 'BB-001',
    String price = '12.90',
    String? cost = '5.10',
    String? categoryId,
  }) =>
      ProductInput(
        categoryId: categoryId ?? beef.id,
        name: name,
        sku: sku,
        description: '',
        sellingPrice: rm(price),
        costPrice: cost == null ? null : rm(cost),
        isAvailable: true,
        trackInventory: true,
      );

  Matcher fieldError(String field) => throwsA(isA<ProductValidationException>()
      .having((e) => e.errors.keys, 'fields', contains(field)));

  test('creates and updates a product; SKU is normalised', () async {
    final p = await repo.saveProduct(input(sku: ' bb-001 '));
    expect(p.sku, 'BB-001');
    final updated = await repo.saveProduct(input(price: '13.90'), id: p.id);
    expect(updated.sellingPrice, rm('13.90'));
    expect(await repo.products(), hasLength(1));
  });

  test('validates name, price, cost and category', () async {
    expect(() => repo.saveProduct(input(name: '  ')), fieldError('name'));
    expect(() => repo.saveProduct(input(price: '-1')), fieldError('sellingPrice'));
    expect(() => repo.saveProduct(input(price: '1.005')), fieldError('sellingPrice'));
    expect(() => repo.saveProduct(input(cost: '-0.10')), fieldError('costPrice'));
    expect(() => repo.saveProduct(input(categoryId: 'nope')), fieldError('categoryId'));
    expect(() => repo.saveProduct(input(sku: '')), fieldError('sku'));
  });

  test('SKU must be unique, ignoring case', () async {
    await repo.saveProduct(input(sku: 'BB-001'));
    expect(() => repo.saveProduct(input(name: 'Other', sku: 'bb-001')), fieldError('sku'));
  });

  test('a product without sales is deleted outright', () async {
    final p = await repo.saveProduct(input());
    expect(await repo.deleteProduct(p.id), DeleteOutcome.deleted);
    expect(await repo.productById(p.id), isNull);
  });

  test('a product with sales is archived, keeping history', () async {
    final p = await repo.saveProduct(input());
    sold.add(p.id);
    expect(await repo.deleteProduct(p.id), DeleteOutcome.archived);
    expect(await repo.products(), isEmpty);
    final kept = await repo.productById(p.id);
    expect(kept!.isArchived, isTrue);
    expect(kept.isAvailable, isFalse);
    // An archived SKU still cannot be reused (history keeps referring to it).
    expect(() => repo.saveProduct(input(name: 'New')), fieldError('sku'));
  });

  test('category revenue account must be a revenue account', () async {
    expect(() => repo.saveCategory(name: 'Odd', revenueAccountCode: '1000'),
        throwsA(isA<ProductValidationException>()));
    expect(() => repo.saveCategory(name: ' ', revenueAccountCode: '4000'),
        throwsA(isA<ProductValidationException>()));
  });
}
