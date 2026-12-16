import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:upsi_accounting/app/model/account/account_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/repository/account_repository.dart';
import 'package:upsi_accounting/app/viewmodel/accounts/chart_of_accounts_view_model.dart';

const cash = AccountModel(
  id: '1',
  code: '1000',
  name: 'Cash in Hand',
  type: AccountType.asset,
  normalBalance: BalanceSide.debit,
);
const payable = AccountModel(
  id: '2',
  code: '2000',
  name: 'Accounts Payable',
  type: AccountType.liability,
  normalBalance: BalanceSide.credit,
);
const oldRent = AccountModel(
  id: '3',
  code: '6100',
  name: 'Rent Expense',
  type: AccountType.expense,
  normalBalance: BalanceSide.debit,
  isActive: false,
);

class FakeAccountRepository extends AccountRepository {
  MyResponse<List<AccountModel>, dynamic> list = MyResponse.complete([cash, payable, oldRent]);
  MyResponse<AccountModel, dynamic>? saveResult;
  MyResponse<void, dynamic> deleteResult = MyResponse.complete(null);
  String? lastCompanyId;

  @override
  Future<MyResponse<List<AccountModel>, dynamic>> getAccounts({required String companyId}) async {
    lastCompanyId = companyId;
    return list;
  }

  @override
  Future<MyResponse<AccountModel, dynamic>> createAccount({
    required String companyId,
    required AccountDraft draft,
  }) async =>
      saveResult ??
      MyResponse.complete(AccountModel(
        id: 'new',
        code: draft.code,
        name: draft.name,
        type: draft.type,
        normalBalance: draft.normalBalance,
      ));

  @override
  Future<MyResponse<AccountModel, dynamic>> setActive({
    required AccountModel account,
    required bool isActive,
  }) async =>
      saveResult ?? MyResponse.complete(account.copyWith(isActive: isActive));

  @override
  Future<MyResponse<void, dynamic>> deleteAccount({required String id}) async => deleteResult;
}

void main() {
  late FakeAccountRepository repo;
  late ChartOfAccountsViewModel vm;

  setUp(() {
    repo = FakeAccountRepository();
    vm = ChartOfAccountsViewModel(companyId: () => 'company-1', repository: repo);
  });

  test('load fetches the company accounts and groups active ones by sub-type', () async {
    await vm.load();

    expect(repo.lastCompanyId, 'company-1');
    expect(vm.state.hasLoaded, isTrue);
    expect(vm.state.groups.keys, [AccountSubtype.currentAsset, AccountSubtype.currentLiability]);
  });

  test('show inactive and search filter the groups', () async {
    await vm.load();

    vm.setShowInactive(true);
    expect(vm.state.groups.keys, contains(AccountSubtype.operatingExpense));

    vm.setQuery('payable');
    expect(vm.state.groups.keys, [AccountSubtype.currentLiability]);

    vm.setQuery('10');
    expect(vm.state.groups.values.expand((a) => a).map((a) => a.code), ['1000', '6100']);
  });

  test('load without a company reports an error and does not call the repository', () async {
    final noCompany = ChartOfAccountsViewModel(companyId: () => null, repository: repo);
    await noCompany.load();

    expect(noCompany.response.status, ResponseStatus.ERROR);
    expect(repo.lastCompanyId, isNull);
  });

  test('save inserts the new account in code order', () async {
    await vm.load();

    final res = await vm.save(const AccountDraft(
      code: '1010',
      name: 'Cash at Bank',
      subtype: AccountSubtype.currentAsset,
      isContra: false,
    ));

    expect(res.isComplete, isTrue);
    expect(vm.state.accounts.map((a) => a.code), ['1000', '1010', '2000', '6100']);
    expect(vm.state.isSaving, isFalse);
  });

  test('a failed save is returned to the form, not published to the page', () async {
    await vm.load();
    repo.saveResult = MyResponse.error('code taken');

    final res = await vm.save(const AccountDraft(
      code: '1000',
      name: 'Duplicate',
      subtype: AccountSubtype.currentAsset,
      isContra: false,
    ));

    expect(res.isError, isTrue);
    expect(vm.response.status, ResponseStatus.INITIAL);
    expect(vm.state.accounts, hasLength(3));
  });

  test('an expired session during save is published as urgent', () async {
    await vm.load();
    repo.saveResult = MyResponse.error(const PostgrestException(message: 'JWT expired', code: 'PGRST303'));

    await vm.save(const AccountDraft(code: '1', name: 'x', subtype: AccountSubtype.currentAsset, isContra: false));

    expect(vm.urgentError.isUrgent, isTrue);
  });

  test('setActive replaces the row', () async {
    await vm.load();

    await vm.setActive(cash, false);

    expect(vm.state.accounts.firstWhere((a) => a.id == '1').isActive, isFalse);
    expect(vm.state.groups[AccountSubtype.currentAsset], isNull);
  });

  test('delete removes the row; failure keeps it and reports', () async {
    await vm.load();

    expect(await vm.delete(payable), isTrue);
    expect(vm.state.accounts.map((a) => a.id), isNot(contains('2')));

    repo.deleteResult = MyResponse.error('in use');
    expect(await vm.delete(cash), isFalse);
    expect(vm.state.accounts.map((a) => a.id), contains('1'));
    expect(vm.response.status, ResponseStatus.ERROR);
  });
}
