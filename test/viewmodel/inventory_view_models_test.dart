import 'package:flutter_test/flutter_test.dart';
import 'package:upsi_accounting/app/model/account/account_model.dart';
import 'package:upsi_accounting/app/model/inventory/inventory_models.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/model/report/report_models.dart';
import 'package:upsi_accounting/app/model/sales/sales_models.dart';
import 'package:upsi_accounting/app/repository/inventory_repository.dart';
import 'package:upsi_accounting/app/viewmodel/inventory/buy_stock_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/inventory/recipe_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/inventory/stock_count_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/inventory/stock_view_model.dart';

import 'chart_of_accounts_view_model_test.dart' show FakeAccountRepository;
import 'report_view_models_test.dart' show FakeReportRepository, tbRow;
import 'shop_view_models_test.dart' show acct, shopChart;

final stockChart = [
  ...shopChart,
  acct('pack', '1310', 'Inventory - Packaging', AccountSubtype.currentAsset, key: 'inventory_packaging'),
];

// avg_unit_cost is held in 1/10000 RM: 5000 = RM0.50.
const bun = InventoryItemModel(id: 'bun', name: 'Burger bun', unit: StockUnit.piece, accountId: 'inv',
    minLevel: 30000, qtyOnHand: 96000, avgUnitCost: 5000);
const patty = InventoryItemModel(id: 'patty', name: 'Beef patty', unit: StockUnit.piece, accountId: 'inv',
    minLevel: 20000, qtyOnHand: 12000, avgUnitCost: 22551);
const box = InventoryItemModel(id: 'box', name: 'Burger box', unit: StockUnit.piece, accountId: 'pack',
    minLevel: 50000, qtyOnHand: 48000, avgUnitCost: 2000);
const old = InventoryItemModel(id: 'old', name: 'Old', unit: StockUnit.kg, accountId: 'inv', isActive: false);

class FakeInventoryRepository extends InventoryRepository {
  List<InventoryItemModel> items = const [bun, patty, box, old];
  Recipes recipes = const {
    'beef': [RecipeLine(itemId: 'bun', qty: 1000), RecipeLine(itemId: 'patty', qty: 1000)],
  };
  List<PurchaseLine>? lastPurchase;
  String? lastPaidFrom;
  Map<String, int>? lastCount;
  (String, List<RecipeLine>)? lastRecipe;
  (String, int, String)? lastWaste;
  (String, int, int)? lastOpening;
  (int, String)? lastPay;

  @override
  Future<MyResponse<List<InventoryItemModel>, dynamic>> getItems({required String companyId}) async =>
      MyResponse.complete(items);

  @override
  Future<MyResponse<Recipes, dynamic>> getRecipes({required String companyId}) async => MyResponse.complete(recipes);

  @override
  Future<MyResponse<void, dynamic>> saveRecipe({required String productId, required List<RecipeLine> lines}) async {
    lastRecipe = (productId, lines);
    return MyResponse.complete(null);
  }

  @override
  Future<MyResponse<List<StockMovementModel>, dynamic>> getMovements({required String itemId}) async =>
      MyResponse.complete([
        StockMovementModel(kind: MovementKind.purchase, date: DateTime(2026, 12, 2), qty: 100000, value: 5000, qtyAfter: 100000),
      ]);

  @override
  Future<MyResponse<void, dynamic>> recordPurchase({
    required String companyId,
    required DateTime date,
    required List<PurchaseLine> lines,
    String? paidFromAccountId,
    String? supplier,
    String? note,
  }) async {
    lastPurchase = lines;
    lastPaidFrom = paidFromAccountId;
    return MyResponse.complete(null);
  }

  @override
  Future<MyResponse<void, dynamic>> recordCount({
    required String companyId,
    required DateTime date,
    required Map<String, int> counts,
  }) async {
    lastCount = counts;
    return MyResponse.complete(null);
  }

  @override
  Future<MyResponse<void, dynamic>> recordWaste({
    required String itemId,
    required DateTime date,
    required int qty,
    required String reason,
  }) async {
    lastWaste = (itemId, qty, reason);
    return MyResponse.complete(null);
  }

  @override
  Future<MyResponse<void, dynamic>> setOpeningStock({
    required String itemId,
    required DateTime date,
    required int qty,
    required int unitCost,
  }) async {
    lastOpening = (itemId, qty, unitCost);
    return MyResponse.complete(null);
  }

  @override
  Future<MyResponse<void, dynamic>> paySupplier({
    required String companyId,
    required DateTime date,
    required int amount,
    required String cashAccountId,
    String? supplier,
  }) async {
    lastPay = (amount, cashAccountId);
    return MyResponse.complete(null);
  }
}

FakeAccountRepository stockAccounts() => FakeAccountRepository()..list = MyResponse.complete(stockChart);

void main() {
  group('Qty', () {
    test('parses, formats and round-trips thousandths', () {
      expect(Qty.parse('1.25'), 1250);
      expect(Qty.parse('0.150'), 150);
      expect(Qty.parse('12'), 12000);
      expect(Qty.parse('1.2345'), isNull);
      expect(Qty.parse('x'), isNull);
      expect(Qty.format(1500), '1.5');
      expect(Qty.format(-1000), '-1');
      expect(Qty.toJson(150), '0.15');
      expect(Qty.fromJson('4.850'), 4850);
      expect(Qty.fromJson(5), 5000);
    });
  });

  group('InventoryItemModel', () {
    test('value at average cost, low flag, json', () {
      expect(bun.value, 4800); // 96 × 0.50
      expect(patty.value, 2706); // 12 × 2.2551 = 27.06
      expect(patty.isLow, isTrue);
      expect(bun.isLow, isFalse);
      expect(old.isLow, isFalse); // inactive never warns
      final parsed = InventoryItemModel.fromJson({
        'id': 'x',
        'name': 'Frozen fries',
        'unit': 'kg',
        'inventory_account_id': 'inv',
        'min_level': '2.000',
        'qty_on_hand': '4.850',
        'avg_unit_cost': '8.0000',
      })!;
      expect(parsed.unit, StockUnit.kg);
      expect(parsed.qtyOnHand, 4850);
      expect(parsed.unitCostSen, 800);
      expect(parsed.value, 3880);
    });
  });

  group('StockViewModel', () {
    late FakeInventoryRepository repo;
    late StockViewModel vm;
    setUp(() async {
      repo = FakeInventoryRepository();
      vm = StockViewModel(
        companyId: 'c1',
        today: DateTime(2026, 12, 15),
        inventoryRepository: repo,
        accountRepository: stockAccounts(),
        reportRepository: FakeReportRepository()
          ..rowsFor = (_, __, ___) => [tbRow('2000', AccountType.liability, -4000)].map((r) => TrialBalanceRow(
                accountId: 'pay',
                code: r.code,
                name: r.name,
                type: r.type,
                normalBalance: r.normalBalance,
                totalDebit: 0,
                totalCredit: 4000,
                balance: -4000,
              )).toList(),
      );
      await vm.load();
    });

    test('value, low items, owed to suppliers, account choices', () {
      expect(vm.state.totalValue, 4800 + 2706 + 960);
      expect(vm.state.low.map((i) => i.id), ['patty', 'box']);
      expect(vm.state.owedToSuppliers, 4000);
      expect(vm.state.inventoryAccounts.map((a) => a.id), ['card', 'inv', 'pack']);
      vm.setLowOnly(true);
      expect(vm.state.shown.map((i) => i.id), ['patty', 'box']);
    });

    test('waste, starting stock and supplier payments reach the repository', () async {
      await vm.recordWaste(bun, 2000, 'Dropped');
      expect(repo.lastWaste, ('bun', 2000, 'Dropped'));
      await vm.setOpeningStock(old, 3000, 40);
      expect(repo.lastOpening, ('old', 3000, 40));
      await vm.paySupplier(4000, 'bank', 'Kedai Roti');
      expect(repo.lastPay, (4000, 'bank'));
    });
  });

  group('BuyStockViewModel', () {
    test('lines, total, preview per inventory account, on credit', () async {
      final repo = FakeInventoryRepository();
      final vm = BuyStockViewModel(companyId: 'c1', inventoryRepository: repo, accountRepository: stockAccounts());
      await vm.start();
      expect(vm.state.items.map((i) => i.id), ['bun', 'patty', 'box']);
      vm
        ..addItem(bun)
        ..addItem(box)
        ..addItem(bun) // once only
        ..setQty(0, 100000)
        ..setCost(0, 5000)
        ..setQty(1, 50000)
        ..setCost(1, 1000);
      expect(vm.state.lines, hasLength(2));
      expect(vm.state.total, 6000);
      expect(vm.state.notAdded.map((i) => i.id), ['patty']);
      expect(vm.state.preview.map((l) => (l.accountName, l.debit, l.credit)), [
        ('Inventory - Ingredients', 5000, 0),
        ('Inventory - Packaging', 1000, 0),
        ('Cash on Hand', 0, 6000),
      ]);
      vm.setOnCredit();
      expect(vm.state.preview.last.accountName, 'Trade Payables');
      await vm.save(supplier: 'Kedai Roti');
      expect(repo.lastPurchase?.map((l) => (l.item.id, l.qty, l.totalCost)), [('bun', 100000, 5000), ('box', 50000, 1000)]);
      expect(repo.lastPaidFrom, isNull);
    });
  });

  test('StockCountViewModel: differences in units and RM', () async {
    final repo = FakeInventoryRepository();
    final vm = StockCountViewModel(companyId: 'c1', repository: repo);
    await vm.load();
    vm
      ..setCounted(bun, 90000)
      ..setCounted(patty, 14000);
    expect(vm.difference(bun), -6000);
    expect(vm.differenceValue(bun), -300);
    expect(vm.differenceValue(patty), 451);
    expect(vm.totalDifferenceValue, 151);
    vm.setCounted(patty, null);
    await vm.save();
    expect(repo.lastCount, {'bun': 90000});
  });

  test('RecipeViewModel: cost and margin at average cost; save', () async {
    final repo = FakeInventoryRepository();
    final vm = RecipeViewModel(
      companyId: 'c1',
      product: const ProductModel(id: 'beef', categoryId: 'b', name: 'Beef Burger', price: 600),
      repository: repo,
    );
    await vm.load();
    expect(vm.lines.map((l) => l.itemId), ['bun', 'patty']);
    expect(vm.cost, 50 + 226);
    vm.add(box);
    expect(vm.cost, 50 + 226 + 20);
    expect(vm.margin, 304);
    expect(vm.marginPercent, 51);
    vm
      ..setQty('patty', 2000)
      ..remove('box');
    await vm.save();
    expect(repo.lastRecipe?.$2.map((l) => (l.itemId, l.qty)), [('bun', 1000), ('patty', 2000)]);
  });
}
