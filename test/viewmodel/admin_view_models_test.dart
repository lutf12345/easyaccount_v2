import 'package:flutter_test/flutter_test.dart';
import 'package:upsi_accounting/app/model/admin/admin_models.dart';
import 'package:upsi_accounting/app/model/company/company_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/repository/admin_repository.dart';
import 'package:upsi_accounting/app/viewmodel/admin/account_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/admin/users_view_model.dart';

/// In-memory admin backend: the signed-in account plus a list of users.
class FakeAdminRepository extends AdminRepository {
  MyResponse<AccountModel, dynamic> account = MyResponse.complete(const AccountModel(status: AccountStatus.active));
  int accountLoads = 0;

  List<AppUserModel> users = [
    AppUserModel(
      userId: 'u1',
      status: AccountStatus.active,
      email: 'admin@sys.my',
      isAdmin: true,
      signedUpAt: DateTime(2026, 11, 28),
    ),
    AppUserModel(
      userId: 'u2',
      status: AccountStatus.pending,
      email: 'siti@shop.my',
      fullName: 'Siti Aminah',
      signedUpAt: DateTime(2026, 12, 7),
    ),
    AppUserModel(
      userId: 'u3',
      status: AccountStatus.active,
      email: 'ali@shop.my',
      companyName: 'Burger Abang',
      role: MemberRole.owner,
      signedUpAt: DateTime(2026, 12, 1),
    ),
  ];
  (String, AccountStatus, String?)? lastStatus;
  (String, bool)? lastAdmin;
  MyResponse<void, dynamic>? failNext;

  @override
  Future<MyResponse<AccountModel, dynamic>> getMyAccount() async {
    accountLoads++;
    return account;
  }

  @override
  Future<MyResponse<List<AppUserModel>, dynamic>> getUsers() async => MyResponse.complete(users);

  @override
  Future<MyResponse<void, dynamic>> setStatus({required String userId, required AccountStatus status, String? reason}) async {
    final fail = failNext;
    failNext = null;
    if (fail != null) return fail;
    final trimmed = reason?.trim();
    lastStatus = (userId, status, trimmed == null || trimmed.isEmpty ? null : trimmed);
    users = [
      for (final u in users)
        if (u.userId == userId) _copy(u, status: status, reason: lastStatus!.$3) else u,
    ];
    return MyResponse.complete(null);
  }

  @override
  Future<MyResponse<void, dynamic>> setAdmin({required String userId, required bool value}) async {
    lastAdmin = (userId, value);
    users = [
      for (final u in users)
        if (u.userId == userId) _copy(u, isAdmin: value) else u,
    ];
    return MyResponse.complete(null);
  }

  AppUserModel _copy(AppUserModel u, {AccountStatus? status, bool? isAdmin, String? reason}) => AppUserModel(
        userId: u.userId,
        status: status ?? u.status,
        email: u.email,
        fullName: u.fullName,
        isAdmin: isAdmin ?? u.isAdmin,
        reason: status == null ? u.reason : reason,
        signedUpAt: u.signedUpAt,
        companyName: u.companyName,
        role: u.role,
      );
}

void main() {
  group('models', () {
    test('account status: unknown values count as pending', () {
      expect(AccountStatus.fromJson('active'), AccountStatus.active);
      expect(AccountStatus.fromJson('disabled'), AccountStatus.disabled);
      expect(AccountStatus.fromJson('banana'), AccountStatus.pending);
      expect(AccountStatus.fromJson(null), AccountStatus.pending);
    });

    test('my_account() payload', () {
      final a = AccountModel.fromJson({'status': 'disabled', 'is_admin': false, 'reason': ' Left '})!;
      expect(a.status, AccountStatus.disabled);
      expect(a.isAdmin, isFalse);
      expect(a.reason, 'Left');
      expect(AccountModel.fromJson({'status': 'active', 'is_admin': true, 'reason': null})!.isAdmin, isTrue);
      expect(AccountModel.fromJson('nope'), isNull);
    });

    test('admin_list_users() row', () {
      final u = AppUserModel.fromJson({
        'user_id': 'u9',
        'email': 'a@b.my',
        'full_name': '',
        'status': 'active',
        'is_admin': false,
        'status_reason': null,
        'created_at': '2026-12-07T08:00:00+00:00',
        'company_name': 'Burger Abang',
        'role': 'cashier',
      })!;
      expect(u.fullName, isNull);
      expect(u.role, MemberRole.cashier);
      expect(u.signedUpAt, isNotNull);
      expect(u.matches('burger'), isTrue);
      expect(u.matches('A@B'), isTrue);
      expect(u.matches('zzz'), isFalse);
      expect(AppUserModel.fromJson({'email': 'x'}), isNull);
    });
  });

  group('AccountViewModel', () {
    test('loads the status and admin flag; reset clears them', () async {
      final repo = FakeAdminRepository()..account = MyResponse.complete(const AccountModel(status: AccountStatus.active, isAdmin: true));
      final vm = AccountViewModel(repository: repo);
      expect(vm.status, isNull);
      await vm.load();
      expect(vm.status, AccountStatus.active);
      expect(vm.isAdmin, isTrue);
      vm.reset();
      expect(vm.status, isNull);
      expect(vm.isAdmin, isFalse);
    });

    test('a failed check is reported and can be retried', () async {
      final repo = FakeAdminRepository()..account = MyResponse.error('offline');
      final vm = AccountViewModel(repository: repo);
      await vm.load();
      expect(vm.loadFailed, isTrue);
      expect(vm.response.isError, isTrue);
      repo.account = MyResponse.complete(const AccountModel(status: AccountStatus.pending));
      await vm.load();
      expect(vm.loadFailed, isFalse);
      expect(vm.status, AccountStatus.pending);
      expect(repo.accountLoads, 2);
    });
  });

  group('AccountViewModel admin menu', () {
    test('admin starts on the menu with the pending count; dashboard and back', () async {
      final repo = FakeAdminRepository()
        ..account = MyResponse.complete(const AccountModel(status: AccountStatus.active, isAdmin: true));
      final vm = AccountViewModel(repository: repo);
      await vm.load();
      expect(vm.inDashboard, isFalse);
      expect(vm.pendingCount, 1);
      vm.enterDashboard();
      expect(vm.inDashboard, isTrue);
      vm.backToAdminMenu();
      expect(vm.inDashboard, isFalse);
      vm.enterDashboard();
      vm.reset();
      expect(vm.inDashboard, isFalse);
      expect(vm.pendingCount, isNull);
    });

    test('non-admins get no pending count', () async {
      final vm = AccountViewModel(repository: FakeAdminRepository());
      await vm.load();
      expect(vm.isAdmin, isFalse);
      expect(vm.pendingCount, isNull);
    });
  });

  group('UsersViewModel', () {
    test('opens on pending, filters by tab and search, counts each tab', () async {
      final vm = UsersViewModel(myUserId: 'u1', repository: FakeAdminRepository());
      await vm.load();
      expect(vm.filter, AccountStatus.pending);
      expect(vm.visible.map((u) => u.userId), ['u2']);
      expect(vm.countOf(AccountStatus.active), 2);
      vm.setFilter(AccountStatus.active);
      expect(vm.visible.length, 2);
      vm.setQuery('abang');
      expect(vm.visible.map((u) => u.userId), ['u3']);
    });

    test('approve, disable with a reason, enable and admin flag reload the list', () async {
      final repo = FakeAdminRepository();
      final vm = UsersViewModel(myUserId: 'u1', repository: repo);
      await vm.load();

      await vm.approve(vm.visible.single);
      expect(repo.lastStatus, ('u2', AccountStatus.active, null));
      expect(vm.countOf(AccountStatus.pending), 0);

      final ali = vm.users.firstWhere((u) => u.userId == 'u3');
      await vm.disable(ali, reason: '  Left the shop ');
      expect(repo.lastStatus, ('u3', AccountStatus.disabled, 'Left the shop'));
      vm.setFilter(AccountStatus.disabled);
      expect(vm.visible.single.reason, 'Left the shop');

      await vm.enable(vm.visible.single);
      expect(vm.countOf(AccountStatus.disabled), 0);

      await vm.setAdmin(vm.users.firstWhere((u) => u.userId == 'u2'), true);
      expect(repo.lastAdmin, ('u2', true));
      expect(vm.users.firstWhere((u) => u.userId == 'u2').isAdmin, isTrue);
    });

    test('a refused action surfaces the error and keeps the list', () async {
      final repo = FakeAdminRepository();
      final vm = UsersViewModel(myUserId: 'u1', repository: repo);
      await vm.load();
      repo.failNext = MyResponse.error("You can't change your own account here. Ask another admin.");
      final res = await vm.approve(vm.visible.single);
      expect(res.isError, isTrue);
      expect(vm.response.isError, isTrue);
      expect(vm.countOf(AccountStatus.pending), 1);
      expect(vm.isSaving, isFalse);
    });
  });
}
