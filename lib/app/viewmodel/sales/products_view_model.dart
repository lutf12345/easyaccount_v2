import '../../model/network/my_response.dart';
import '../../model/sales/sales_models.dart';
import '../../repository/sales_repository.dart';
import '../base_view_model.dart';

part 'products_state.dart';

/// The menu: product categories and products, inactive ones included.
/// Owned by the page.
class ProductsViewModel extends BaseViewModel {
  ProductsViewModel({required this.companyId, SalesRepository? repository})
      : _sales = repository ?? SalesRepository();

  final String companyId;
  final SalesRepository _sales;

  ProductsState _state = const ProductsState();
  ProductsState get state => _state;

  void _updateState(ProductsState newState) {
    _state = newState;
    notifyListeners();
  }

  Future<void> load() async {
    _updateState(_state.copyWith(isLoading: true));
    final (categories, products) = await (
      _sales.getCategories(companyId: companyId),
      _sales.getProducts(companyId: companyId),
    ).wait;
    if (categories.isComplete && products.isComplete) {
      _updateState(_state.copyWith(isLoading: false, categories: categories.data, products: products.data));
    } else {
      _state = _state.copyWith(isLoading: false);
      notify(categories.isComplete ? products : categories);
    }
  }

  Future<MyResponse<ProductModel, dynamic>> saveProduct({
    ProductModel? existing,
    required String categoryId,
    required String name,
    required int price,
    bool isActive = true,
  }) async {
    final res = await _sales.saveProduct(
      companyId: companyId,
      id: existing?.id,
      categoryId: categoryId,
      name: name,
      price: price,
      isActive: isActive,
    );
    final saved = res.data;
    if (res.isComplete && saved != null) {
      _updateState(_state.copyWith(products: [for (final p in _state.products) if (p.id != saved.id) p, saved]));
    } else if (isUrgent(res)) {
      notify(res);
    }
    return res;
  }

  Future<MyResponse<ProductCategoryModel, dynamic>> saveCategory({
    ProductCategoryModel? existing,
    required String name,
    bool isActive = true,
  }) async {
    final res = await _sales.saveCategory(companyId: companyId, id: existing?.id, name: name, isActive: isActive);
    final saved = res.data;
    if (res.isComplete && saved != null) {
      _updateState(_state.copyWith(categories: [for (final c in _state.categories) if (c.id != saved.id) c, saved]
        ..sort((a, b) => a.sort != b.sort ? a.sort.compareTo(b.sort) : a.name.compareTo(b.name))));
    } else if (isUrgent(res)) {
      notify(res);
    }
    return res;
  }
}
