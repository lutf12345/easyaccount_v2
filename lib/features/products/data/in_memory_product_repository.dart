import 'package:uuid/uuid.dart';

import '../../../core/money/money.dart';
import '../domain/product.dart';

/// Menu held in memory (demo mode). Applies the same rules as the
/// `products` table and its constraints.
class InMemoryProductRepository implements ProductRepository {
  InMemoryProductRepository({required bool Function(String productId) hasSales})
      : _hasSales = hasSales;

  static const _uuid = Uuid();

  final bool Function(String productId) _hasSales;
  final _categories = <String, ProductCategory>{};
  final _products = <String, Product>{};

  @override
  Future<List<ProductCategory>> categories() async =>
      _categories.values.toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  @override
  Future<ProductCategory> saveCategory(
      {String? id,
      required String name,
      required String revenueAccountCode,
      bool restockOnRefund = false}) async {
    final errors = <String, String>{};
    if (name.trim().isEmpty) errors['name'] = 'Enter a category name.';
    if (!revenueAccountChoices.containsKey(revenueAccountCode)) {
      errors['revenueAccountCode'] = 'Choose Food, Beverage or Other revenue.';
    }
    if (errors.isNotEmpty) throw ProductValidationException(errors);

    final existing = id == null ? null : _categories[id];
    final category = ProductCategory(
      id: existing?.id ?? _uuid.v4(),
      name: name.trim(),
      revenueAccountCode: revenueAccountCode,
      sortOrder: existing?.sortOrder ?? _categories.length,
      restockOnRefund: restockOnRefund,
    );
    _categories[category.id] = category;
    return category;
  }

  @override
  Future<List<Product>> products() async =>
      _products.values.where((p) => !p.isArchived).toList()
        ..sort((a, b) => a.name.compareTo(b.name));

  @override
  Future<Product?> productById(String id) async => _products[id];

  @override
  Future<Product> saveProduct(ProductInput input, {String? id}) async {
    final sku = input.sku.trim().toUpperCase();
    final errors = <String, String>{};
    if (input.name.trim().isEmpty) errors['name'] = 'Enter a product name.';
    if (input.name.trim().length > 80) errors['name'] = 'Keep the name under 80 characters.';
    if (sku.isEmpty) {
      errors['sku'] = 'Enter a SKU.';
    } else if (_products.values.any((p) => p.id != id && p.sku == sku)) {
      errors['sku'] = 'Another product already uses SKU $sku.';
    }
    if (!_validPrice(input.sellingPrice)) {
      errors['sellingPrice'] = 'Enter a price of RM 0.00 or more, in whole sen.';
    }
    if (input.costPrice != null && !_validPrice(input.costPrice!)) {
      errors['costPrice'] = 'Enter a cost of RM 0.00 or more, in whole sen.';
    }
    if (!_categories.containsKey(input.categoryId)) {
      errors['categoryId'] = 'Choose a category.';
    }
    if (id != null && !_products.containsKey(id)) {
      errors['id'] = 'This product no longer exists.';
    }
    if (errors.isNotEmpty) throw ProductValidationException(errors);

    final product = Product(
      id: id ?? _uuid.v4(),
      categoryId: input.categoryId,
      name: input.name.trim(),
      sku: sku,
      description: input.description.trim(),
      sellingPrice: input.sellingPrice,
      costPrice: input.costPrice,
      isAvailable: input.isAvailable,
      trackInventory: input.trackInventory,
    );
    _products[product.id] = product;
    return product;
  }

  @override
  Future<DeleteOutcome> deleteProduct(String id) async {
    final p = _products[id];
    if (p == null) throw const ProductValidationException({'id': 'Product not found.'});
    if (!_hasSales(id)) {
      _products.remove(id);
      return DeleteOutcome.deleted;
    }
    _products[id] = Product(
      id: p.id,
      categoryId: p.categoryId,
      name: p.name,
      sku: p.sku,
      description: p.description,
      sellingPrice: p.sellingPrice,
      costPrice: p.costPrice,
      isAvailable: false,
      trackInventory: p.trackInventory,
      isArchived: true,
    );
    return DeleteOutcome.archived;
  }

  static bool _validPrice(Money m) => !m.isNegative && m.rounded() == m;
}
