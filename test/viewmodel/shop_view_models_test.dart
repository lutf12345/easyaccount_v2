import 'package:flutter_test/flutter_test.dart';
import 'package:upsi_accounting/app/model/account/account_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/model/shop/payment_method_model.dart';
import 'package:upsi_accounting/app/repository/shop_repository.dart';
import 'package:upsi_accounting/app/viewmodel/shop/onboarding_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/shop/owner_money_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/shop/payment_methods_view_model.dart';

import 'chart_of_accounts_view_model_test.dart' show FakeAccountRepository;

AccountModel acct(String id, String code, String name, AccountSubtype subtype,
        {String? key, bool cash = false, BalanceSide? side}) =>
    AccountModel(
      id: id,
      code: code,
      name: name,
      type: subtype.type,
      subtype: subtype,
      normalBalance: side ?? subtype.type.normalBalance,
      systemKey: key,
      isCash: cash,
    );

/// A slice of the burger-shop starter chart.
final shopChart = [
  acct('drawer', '1000', 'Cash on Hand', AccountSubtype.currentAsset, key: 'cash_drawer', cash: true),
  acct('bank', '1100', 'Bank Account', AccountSubtype.currentAsset, key: 'bank', cash: true),
  acct('card', '1110', 'Card Settlement Receivable', AccountSubtype.currentAsset, key: 'card_clearing'),
  acct('inv', '1300', 'Inventory - Ingredients', AccountSubtype.currentAsset, key: 'inventory'),
  acct('kit', '1500', 'Kitchen Equipment', AccountSubtype.nonCurrentAsset),
  acct('pay', '2000', 'Trade Payables', AccountSubtype.currentLiability, key: 'payables'),
  acct('loan', '2500', 'Bank Loan', AccountSubtype.nonCurrentLiability),
  acct('cap', '3000', 'Capital', AccountSubtype.capital, key: 'capital'),
  acct('drw', '3100', 'Drawings', AccountSubtype.drawings, key: 'drawings', side: BalanceSide.debit),
];

class FakeShopRepository extends ShopRepository {
  List<PaymentMethodModel> methods = const [
    PaymentMethodModel(id: 'm1', name: 'Cash', kind: PaymentKind.cash, accountId: 'drawer'),
    PaymentMethodModel(id: 'm2', name: 'Card', kind: PaymentKind.card, accountId: 'card', isActive: false),
  ];
  MyResponse<void, dynamic> onboardingResult = MyResponse.complete(null);
  MyResponse<String, dynamic> ownerResult = MyResponse.complete('je1');
  (Set<PaymentKind>, Map<String, int>, DateTime)? lastOnboarding;
  (OwnerMoneyKind, int, String, String)? lastOwner;
  PaymentMethodModel? lastUpdate;

  @override
  Future<MyResponse<List<PaymentMethodModel>, dynamic>> getPaymentMethods({required String companyId}) async =>
      MyResponse.complete(methods);

  @override
  Future<MyResponse<PaymentMethodModel, dynamic>> updatePaymentMethod(PaymentMethodModel method) async {
    lastUpdate = method;
    return MyResponse.complete(method);
  }

  @override
  Future<MyResponse<void, dynamic>> completeOnboarding({
    required String companyId,
    required DateTime openingDate,
    required Set<PaymentKind> paymentKinds,
    required Map<String, int> balances,
  }) async {
    lastOnboarding = (paymentKinds, balances, openingDate);
    return onboardingResult;
  }

  @override
  Future<MyResponse<String, dynamic>> recordOwnerTransaction({
    required String companyId,
    required OwnerMoneyKind kind,
    required int amount,
    required String cashAccountId,
    required DateTime date,
    required String description,
  }) async {
    lastOwner = (kind, amount, cashAccountId, description);
    return ownerResult;
  }
}

void main() {
  group('OnboardingViewModel', () {
    late FakeShopRepository shop;
    late int finished;
    late OnboardingViewModel vm;
    setUp(() async {
      shop = FakeShopRepository();
      finished = 0;
      vm = OnboardingViewModel(
        companyId: 'c1',
        onFinished: () async => finished++,
        today: DateTime(2026, 12, 1, 15),
        accountRepository: FakeAccountRepository()..list = MyResponse.complete(shopChart),
        shopRepository: shop,
      );
      await vm.start();
    });

    test('questions only for accounts in the chart', () {
      expect(vm.state.fields(OpeningGroup.money), [OpeningField.cashDrawer, OpeningField.bank]);
      expect(vm.state.fields(OpeningGroup.owned), [OpeningField.kitchenEquipment]);
      expect(vm.state.fields(OpeningGroup.owed), [OpeningField.suppliers, OpeningField.bankLoan]);
    });

    test('cash stays on; others toggle', () {
      vm.togglePayment(PaymentKind.cash);
      vm.togglePayment(PaymentKind.card);
      vm.togglePayment(PaymentKind.duitnowQr);
      expect(vm.state.paymentKinds, {PaymentKind.cash, PaymentKind.card});
    });

    test('capital is what the shop has less what it owes; finish sends account ids', () async {
      vm
        ..setAmount(OpeningField.cashDrawer, 50000)
        ..setAmount(OpeningField.bank, 800000)
        ..setAmount(OpeningField.kitchenEquipment, 600000)
        ..setAmount(OpeningField.bankLoan, 500000)
        ..setAmount(OpeningField.suppliers, 0);
      expect(vm.state.money, 850000);
      expect(vm.state.owned, 600000);
      expect(vm.state.owed, 500000);
      expect(vm.state.capital, 950000);

      await vm.finish();

      final (kinds, balances, date) = shop.lastOnboarding!;
      expect(kinds, {PaymentKind.cash, PaymentKind.duitnowQr});
      expect(balances, {'drawer': 50000, 'bank': 800000, 'kit': 600000, 'loan': 500000});
      expect(date, DateTime(2026, 12, 1));
      expect(finished, 1);
    });

    test('a failure is published and the company is not reloaded', () async {
      shop.onboardingResult = MyResponse.error('already set up');
      await vm.finish();
      expect(vm.response.status, ResponseStatus.ERROR);
      expect(finished, 0);
      expect(vm.state.isSaving, isFalse);
    });

    test('steps stay in range', () {
      vm.back();
      expect(vm.state.step, 0);
      for (var i = 0; i < 10; i++) {
        vm.next();
      }
      expect(vm.state.step, OnboardingViewModel.stepCount - 1);
    });
  });

  group('OwnerMoneyViewModel', () {
    late FakeShopRepository shop;
    late OwnerMoneyViewModel vm;
    setUp(() async {
      shop = FakeShopRepository();
      vm = OwnerMoneyViewModel(
        companyId: 'c1',
        kind: OwnerMoneyKind.capitalIn,
        accountRepository: FakeAccountRepository()..list = MyResponse.complete(shopChart),
        shopRepository: shop,
      );
      await vm.start();
    });

    test('offers cash and bank, cash drawer first choice', () {
      expect(vm.state.cashAccounts.map((a) => a.id), ['drawer', 'bank']);
      expect(vm.state.cashAccountId, 'drawer');
      expect(vm.state.canSave, isFalse); // no amount yet
    });

    test('preview: put in is Dr cash / Cr Capital; taken out is Dr Drawings / Cr cash', () {
      vm
        ..setAmount(100000)
        ..setCashAccount('bank');
      expect(vm.state.preview.map((l) => (l.accountName, l.debit, l.credit)),
          [('Bank Account', 100000, 0), ('Capital', 0, 100000)]);
      vm.setKind(OwnerMoneyKind.drawing);
      expect(vm.state.preview.map((l) => (l.accountName, l.debit, l.credit)),
          [('Drawings', 100000, 0), ('Bank Account', 0, 100000)]);
    });

    test('save sends kind, amount, account and description', () async {
      vm
        ..setKind(OwnerMoneyKind.drawing)
        ..setAmount(15050);
      final res = await vm.save('Personal use');
      expect(res.isComplete, isTrue);
      expect(shop.lastOwner, (OwnerMoneyKind.drawing, 15050, 'drawer', 'Personal use'));
    });
  });

  group('PaymentMethodsViewModel', () {
    test('lists methods and current-asset accounts; saves changes in place', () async {
      final shop = FakeShopRepository();
      final vm = PaymentMethodsViewModel(
        companyId: 'c1',
        accountRepository: FakeAccountRepository()..list = MyResponse.complete(shopChart),
        shopRepository: shop,
      );
      await vm.load();
      expect(vm.state.accounts.map((a) => a.id), ['drawer', 'bank', 'card', 'inv']);

      await vm.setActive(vm.state.methods[1], true);
      expect(shop.lastUpdate?.isActive, isTrue);
      expect(vm.state.methods[1].isActive, isTrue);

      await vm.setAccount(vm.state.methods[1], 'bank');
      expect(vm.state.methods[1].accountId, 'bank');
      expect(vm.state.savingId, isEmpty);
    });
  });
}
