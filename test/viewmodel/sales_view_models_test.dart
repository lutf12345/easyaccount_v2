import 'package:flutter_test/flutter_test.dart';
import 'package:upsi_accounting/app/model/account/account_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/model/sales/sales_models.dart';
import 'package:upsi_accounting/app/model/shop/payment_method_model.dart';
import 'package:upsi_accounting/app/repository/sales_repository.dart';
import 'package:upsi_accounting/app/viewmodel/sales/pos_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/sales/products_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/sales/sales_report_view_model.dart';

import 'chart_of_accounts_view_model_test.dart' show FakeAccountRepository;
import 'shop_view_models_test.dart' show FakeShopRepository, acct, shopChart;

const burgers = ProductCategoryModel(id: 'b', key: 'burgers', name: 'Burgers', sort: 10);
const sides = ProductCategoryModel(id: 's', key: 'sides', name: 'Sides', sort: 20);
const beef = ProductModel(id: 'beef', categoryId: 'b', name: 'Beef Burger', price: 600);
const cheese = ProductModel(id: 'cheese', categoryId: 'b', name: 'Cheese Burger', price: 700);
const fries = ProductModel(id: 'fries', categoryId: 's', name: 'Fries', price: 400);
const retired = ProductModel(id: 'old', categoryId: 's', name: 'Old', price: 100, isActive: false);

const cashM = PaymentMethodModel(id: 'mc', name: 'Cash', kind: PaymentKind.cash, accountId: 'drawer');
const qrM = PaymentMethodModel(id: 'mq', name: 'DuitNow QR', kind: PaymentKind.duitnowQr, accountId: 'bank');
const cardM = PaymentMethodModel(id: 'mk', name: 'Card', kind: PaymentKind.card, accountId: 'card', isActive: false);

final salesChart = [
  ...shopChart,
  acct('sales', '4000', 'Sales', AccountSubtype.sales, key: 'sales'),
  acct('disc', '4020', 'Sales Discounts', AccountSubtype.salesContra, key: 'sales_discount', side: BalanceSide.debit),
];

SaleModel sale(int no, int total, {SaleStatus status = SaleStatus.completed}) => SaleModel(
      id: 's$no',
      saleNo: no,
      date: DateTime(2026, 12, 15),
      soldAt: DateTime(2026, 12, 15, 12, no),
      subtotal: total,
      discount: 0,
      total: total,
      status: status,
      items: [SaleItemModel(productId: 'beef', name: 'Beef Burger', qty: total ~/ 600, unitPrice: 600)],
      payments: [SalePaymentModel(paymentMethodId: 'mc', accountId: 'drawer', amount: total)],
    );

class FakeSalesRepository extends SalesRepository {
  List<SaleModel> today = const [];
  (List<CartLine>, int, List<PaymentLine>)? lastSale;
  (String, String)? lastVoid;
  (String, String, String)? lastRefund;
  (int, int, String)? lastPayout;
  int salesQueries = 0;
  MyResponse<RecordedSale, dynamic> saleResult = MyResponse.complete((id: 'n1', saleNo: 7, total: 0));
  (DateTime, DateTime)? lastReport;

  @override
  Future<MyResponse<List<ProductCategoryModel>, dynamic>> getCategories({required String companyId}) async =>
      MyResponse.complete(const [burgers, sides]);

  @override
  Future<MyResponse<List<ProductModel>, dynamic>> getProducts({required String companyId}) async =>
      MyResponse.complete(const [beef, cheese, fries, retired]);

  @override
  Future<MyResponse<List<SaleModel>, dynamic>> getSales({
    required String companyId,
    required DateTime from,
    required DateTime to,
  }) async {
    salesQueries++;
    return MyResponse.complete(today);
  }

  @override
  Future<MyResponse<RecordedSale, dynamic>> recordSale({
    required String companyId,
    required DateTime date,
    required List<CartLine> cart,
    required int discount,
    required List<PaymentLine> payments,
    String? note,
  }) async {
    lastSale = (cart, discount, payments);
    return saleResult;
  }

  @override
  Future<MyResponse<void, dynamic>> voidSale({required String saleId, required DateTime date, required String reason}) async {
    lastVoid = (saleId, reason);
    return MyResponse.complete(null);
  }

  @override
  Future<MyResponse<void, dynamic>> refundSale({
    required String saleId,
    required DateTime date,
    required String reason,
    required String cashAccountId,
  }) async {
    lastRefund = (saleId, reason, cashAccountId);
    return MyResponse.complete(null);
  }

  @override
  Future<MyResponse<void, dynamic>> recordCardPayout({
    required String companyId,
    required DateTime date,
    required int received,
    required int fee,
    required String bankAccountId,
  }) async {
    lastPayout = (received, fee, bankAccountId);
    return MyResponse.complete(null);
  }

  @override
  Future<MyResponse<SalesReportModel, dynamic>> salesReport({
    required String companyId,
    required DateTime from,
    required DateTime to,
  }) async {
    lastReport = (from, to);
    return MyResponse.complete(SalesReportModel.fromJson({
      'count': 3,
      'gross': 30,
      'discounts': 1,
      'net': 29,
      'refunds': 6,
      'by_product': [
        {'product_id': 'beef', 'name': 'Beef Burger', 'qty': 4, 'amount': 24},
      ],
      'by_payment': [
        {'payment_method_id': 'mc', 'name': 'Cash', 'kind': 'cash', 'amount': 29},
      ],
      'by_day': [
        {'date': '2026-12-15', 'count': 3, 'net': 29},
      ],
      'by_hour': [
        {'hour': 12, 'count': 3, 'net': 29},
      ],
    }, from: from, to: to));
  }

  @override
  Future<MyResponse<ProductModel, dynamic>> saveProduct({
    required String companyId,
    String? id,
    required String categoryId,
    required String name,
    required int price,
    bool isActive = true,
  }) async =>
      MyResponse.complete(ProductModel(id: id ?? 'p-new', categoryId: categoryId, name: name, price: price, isActive: isActive));
}

PosViewModel posVm(FakeSalesRepository repo) => PosViewModel(
      companyId: 'c1',
      clock: () => DateTime(2026, 12, 15, 13),
      salesRepository: repo,
      shopRepository: FakeShopRepository()..methods = const [cashM, qrM, cardM],
      accountRepository: FakeAccountRepository()..list = MyResponse.complete(salesChart),
    );

void main() {
  group('PosViewModel', () {
    late FakeSalesRepository repo;
    late PosViewModel vm;
    setUp(() async {
      repo = FakeSalesRepository()..today = [sale(2, 1200), sale(1, 600, status: SaleStatus.refunded)];
      vm = posVm(repo);
      await vm.start();
    });

    test('active products and methods only; category filter', () {
      expect(vm.state.products.map((p) => p.id), ['beef', 'cheese', 'fries']);
      expect(vm.state.methods.map((m) => m.id), ['mc', 'mq']);
      vm.showCategory('s');
      expect(vm.state.menu.map((p) => p.id), ['fries']);
      vm.showCategory(null);
      expect(vm.state.menu, hasLength(3));
    });

    test("today's total counts completed sales only", () {
      expect(vm.state.todayTotal, 1200);
    });

    test('cart: add, remove, order kept; discount capped at subtotal', () {
      vm
        ..add(beef)
        ..add(fries)
        ..add(beef)
        ..remove(fries);
      expect(vm.state.cart.map((l) => (l.product.id, l.qty)), [('beef', 2)]);
      vm.setDiscount(5000);
      expect(vm.state.discount, 1200);
      vm.setQty(beef, 1);
      expect(vm.state.discount, 600); // follows the smaller subtotal
      expect(vm.state.total, 0);
    });

    test('split: the first line takes the rest; cash change', () {
      vm
        ..add(beef)
        ..add(cheese)
        ..add(fries) // 17.00
        ..startCheckout();
      expect(vm.state.payments.single.amount, 1700);
      vm
        ..addPayment(qrM)
        ..setPaymentAmount(1, 500);
      expect(vm.state.payments.map((p) => (p.method.id, p.amount)), [('mc', 1200), ('mq', 500)]);
      expect(vm.state.remaining, 0);
      vm.setTendered(2000);
      expect(vm.state.change, 800);
      expect(vm.state.canCharge, isTrue);
      vm.setTendered(1000); // less than the cash part
      expect(vm.state.canCharge, isFalse);
      vm.removePayment(1);
      expect(vm.state.payments.single.amount, 1700);
    });

    test('checkout records, empties the cart and reloads today', () async {
      vm
        ..add(beef)
        ..setDiscount(100)
        ..startCheckout();
      final before = repo.salesQueries;
      final res = await vm.checkout();
      expect(res.data?.saleNo, 7);
      final (cart, discount, payments) = repo.lastSale!;
      expect(cart.single.product.id, 'beef');
      expect(discount, 100);
      expect(payments.single.amount, 500);
      expect(vm.state.cart, isEmpty);
      expect(repo.salesQueries, before + 1);
    });

    test('void, refund and card payout reach the repository', () async {
      await vm.voidSale(vm.state.todaySales.first, 'Wrong order');
      expect(repo.lastVoid, ('s2', 'Wrong order'));
      await vm.refundSale(vm.state.todaySales.first, 'Cold', 'drawer');
      expect(repo.lastRefund, ('s2', 'Cold', 'drawer'));
      await vm.cardPayout(received: 1470, fee: 30, bankAccountId: 'bank');
      expect(repo.lastPayout, (1470, 30, 'bank'));
    });
  });

  test('SalesReportViewModel: month range, kept after refunds, average', () async {
    final repo = FakeSalesRepository();
    final vm = SalesReportViewModel(companyId: 'c1', today: DateTime(2026, 12, 15), repository: repo);
    await vm.load();
    expect(repo.lastReport, (DateTime(2026, 12), DateTime(2026, 12, 31)));
    expect(vm.report?.kept, 2300);
    expect(vm.report?.average, 967);
    expect(vm.report?.byPayment.single.kind, PaymentKind.cash);
    await vm.moveMonth(1);
    expect(vm.month, DateTime(2026, 12));
    await vm.moveMonth(-1);
    expect(repo.lastReport, (DateTime(2026, 11), DateTime(2026, 11, 30)));
  });

  test('ProductsViewModel lists inactive too and saves in place', () async {
    final vm = ProductsViewModel(companyId: 'c1', repository: FakeSalesRepository());
    await vm.load();
    expect(vm.state.productsIn('s').map((p) => p.id), ['fries', 'old']);
    await vm.saveProduct(existing: fries, categoryId: 's', name: 'Fries', price: 450);
    expect(vm.state.products.firstWhere((p) => p.id == 'fries').price, 450);
  });

  test('SaleModel parses items and payments in line order', () {
    final s = SaleModel.fromJson({
      'id': 'x',
      'sale_no': 3,
      'sale_date': '2026-12-15',
      'sold_at': '2026-12-15T04:30:00Z',
      'subtotal': 16,
      'discount': 1,
      'total': 15,
      'status': 'completed',
      'sale_items': [
        {'line_no': 2, 'product_id': 'f', 'name': 'Fries', 'qty': 1, 'unit_price': 4},
        {'line_no': 1, 'product_id': 'b', 'name': 'Beef Burger', 'qty': 2, 'unit_price': 6},
      ],
      'sale_payments': [
        {'line_no': 1, 'payment_method_id': 'mc', 'account_id': 'drawer', 'amount': 10},
        {'line_no': 2, 'payment_method_id': 'mq', 'account_id': 'bank', 'amount': 5},
      ],
    })!;
    expect(s.items.map((i) => i.name), ['Beef Burger', 'Fries']);
    expect(s.itemCount, 3);
    expect(s.items.first.lineTotal, 1200);
    expect(s.payments.map((p) => p.amount), [1000, 500]);
    expect(s.total, 1500);
  });
}
