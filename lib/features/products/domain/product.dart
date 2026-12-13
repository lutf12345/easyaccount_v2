import '../../../core/money/money.dart';

/// Revenue accounts a menu category can post to.
const revenueAccountChoices = {
  '4000': 'Food Sales',
  '4100': 'Beverage Sales',
  '4200': 'Other Revenue',
};

class ProductCategory {
  const ProductCategory({
    required this.id,
    required this.name,
    required this.revenueAccountCode,
    required this.sortOrder,
    this.restockOnRefund = false,
  });

  final String id;
  final String name;
  final String revenueAccountCode;
  final int sortOrder;

  /// Refunded items go back into stock (sealed drinks). Made-to-order food
  /// does not: it was cooked and its cost stands.
  final bool restockOnRefund;
}

class Product {
  const Product({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.sku,
    required this.description,
    required this.sellingPrice,
    required this.costPrice,
    required this.isAvailable,
    required this.trackInventory,
    this.isArchived = false,
  });

  final String id;
  final String categoryId;
  final String name;
  final String sku;
  final String description;
  final Money sellingPrice;

  /// Manual cost estimate until recipes arrive in Phase 3.
  final Money? costPrice;
  final bool isAvailable;
  final bool trackInventory;

  /// Removed from the menu but kept because sales refer to it.
  final bool isArchived;
}

/// Fields a manager edits.
class ProductInput {
  const ProductInput({
    required this.categoryId,
    required this.name,
    required this.sku,
    required this.description,
    required this.sellingPrice,
    required this.costPrice,
    required this.isAvailable,
    required this.trackInventory,
  });

  final String categoryId;
  final String name;
  final String sku;
  final String description;
  final Money sellingPrice;
  final Money? costPrice;
  final bool isAvailable;
  final bool trackInventory;
}

class ProductValidationException implements Exception {
  const ProductValidationException(this.errors);

  /// Field name → message.
  final Map<String, String> errors;

  @override
  String toString() => errors.values.join(' ');
}

enum DeleteOutcome { deleted, archived }

abstract interface class ProductRepository {
  Future<List<ProductCategory>> categories();

  Future<ProductCategory> saveCategory(
      {String? id,
      required String name,
      required String revenueAccountCode,
      bool restockOnRefund = false});

  /// Menu products, excluding archived ones.
  Future<List<Product>> products();

  /// Any product, including archived ones (for sales history).
  Future<Product?> productById(String id);

  Future<Product> saveProduct(ProductInput input, {String? id});

  /// Deletes a product with no sales; archives one that has sales.
  Future<DeleteOutcome> deleteProduct(String id);
}
