part of 'products_view_model.dart';

class ProductsState {
  const ProductsState({this.categories = const [], this.products = const [], this.isLoading = false});

  final List<ProductCategoryModel> categories;
  final List<ProductModel> products;
  final bool isLoading;

  /// A category's products, by sort then name.
  List<ProductModel> productsIn(String categoryId) => [
        for (final p in products) if (p.categoryId == categoryId) p,
      ]..sort((a, b) => a.sort != b.sort ? a.sort.compareTo(b.sort) : a.name.compareTo(b.name));

  ProductsState copyWith({List<ProductCategoryModel>? categories, List<ProductModel>? products, bool? isLoading}) =>
      ProductsState(
        categories: categories ?? this.categories,
        products: products ?? this.products,
        isLoading: isLoading ?? this.isLoading,
      );
}
