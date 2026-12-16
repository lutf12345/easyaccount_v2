import 'package:flutter_test/flutter_test.dart';
import 'package:upsi_accounting/app/model/account/account_model.dart';
import 'package:upsi_accounting/app/model/company/company_model.dart';
import 'package:upsi_accounting/app/model/journal/journal_entry_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/model/team/team_models.dart';
import 'package:upsi_accounting/app/repository/team_repository.dart';
import 'package:upsi_accounting/app/viewmodel/company/company_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/journal/guided_entry_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/team/audit_log_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/team/members_view_model.dart';

import 'auth_and_company_view_model_test.dart' show FakeCompanyRepository;
import 'chart_of_accounts_view_model_test.dart' show FakeAccountRepository;
import 'journal_view_models_test.dart' show FakeJournalRepository;
import 'shop_view_models_test.dart' show acct, shopChart;

class FakeTeamRepository extends TeamRepository {
  List<MemberModel> members = const [
    MemberModel(userId: 'u1', role: MemberRole.owner, email: 'owner@shop.my'),
    MemberModel(userId: 'u2', role: MemberRole.cashier, email: 'ali@shop.my'),
  ];
  List<InviteModel> invites = const [];
  MemberRole? lastInviteRole;
  (String, MemberRole)? lastSetRole;
  String? lastRemoved;

  @override
  Future<MyResponse<List<MemberModel>, dynamic>> getMembers({required String companyId}) async => MyResponse.complete(members);

  @override
  Future<MyResponse<List<InviteModel>, dynamic>> getInvites({required String companyId}) async => MyResponse.complete(invites);

  @override
  Future<MyResponse<List<AuditLogModel>, dynamic>> getAuditLogs({required String companyId}) async => MyResponse.complete([
        AuditLogModel(
          action: 'price_changed',
          summary: 'Fries',
          at: DateTime(2026, 12, 3, 10),
          actorEmail: 'mgr@shop.my',
          details: const {'old_price': 4, 'new_price': 4.5},
        ),
      ]);

  @override
  Future<MyResponse<String, dynamic>> createInvite({required String companyId, required MemberRole role}) async {
    lastInviteRole = role;
    invites = [InviteModel(code: 'ABCD2345', role: role, expiresAt: DateTime(2026, 12, 10))];
    return MyResponse.complete('ABCD2345');
  }

  @override
  Future<MyResponse<void, dynamic>> setRole({required String companyId, required String userId, required MemberRole role}) async {
    lastSetRole = (userId, role);
    return MyResponse.complete(null);
  }

  @override
  Future<MyResponse<void, dynamic>> removeMember({required String companyId, required String userId}) async {
    lastRemoved = userId;
    members = [for (final m in members) if (m.userId != userId) m];
    return MyResponse.complete(null);
  }
}

class JoiningCompanyRepository extends FakeCompanyRepository {
  String? lastCode;
  MyResponse<String, dynamic> joinResult = MyResponse.complete('c9');

  @override
  Future<MyResponse<String, dynamic>> acceptInvite(String code) async {
    lastCode = code;
    if (joinResult.isComplete) {
      membership = MyResponse.complete(const MembershipModel(
        company: CompanyModel(id: 'c9', name: 'Burger Abang'),
        role: MemberRole.cashier,
      ));
    }
    return joinResult;
  }
}

final guidedChart = [
  ...shopChart,
  acct('dep', '1510', 'Accumulated Depreciation - Kitchen Equipment', AccountSubtype.nonCurrentAsset, side: BalanceSide.credit),
  acct('prent', '1400', 'Prepaid Rent', AccountSubtype.currentAsset),
  acct('rent', '6100', 'Rent Expense', AccountSubtype.operatingExpense),
  acct('depx', '6900', 'Depreciation Expense', AccountSubtype.operatingExpense),
  acct('int', '8000', 'Interest Expense', AccountSubtype.financeCost),
];

void main() {
  group('MemberRole', () {
    test('permissions match public.can()', () {
      expect(MemberRole.fromJson('inventory_staff'), MemberRole.inventoryStaff);
      expect(MemberRole.fromJson('nope'), MemberRole.unknown);
      expect(MemberRole.cashier.can(Permission.sell), isTrue);
      expect(MemberRole.cashier.can(Permission.undoSale), isFalse);
      expect(MemberRole.inventoryStaff.can(Permission.stock), isTrue);
      expect(MemberRole.inventoryStaff.can(Permission.pay), isFalse);
      expect(MemberRole.manager.can(Permission.undoSale), isTrue);
      expect(MemberRole.manager.can(Permission.books), isFalse);
      expect(MemberRole.accountant.canEditBooks, isTrue);
      expect(MemberRole.owner.can(Permission.members), isTrue);
      expect(MemberRole.manager.can(Permission.members), isFalse);
      expect(MemberRole.viewer.can(Permission.sell), isFalse);
      expect(MemberRole.assignable, isNot(contains(MemberRole.owner)));
    });
  });

  test('CompanyViewModel.join loads the joined shop', () async {
    final repo = JoiningCompanyRepository();
    final vm = CompanyViewModel(repository: repo);
    await vm.load();
    await vm.join('abcd2345');
    expect(repo.lastCode, 'abcd2345');
    expect(vm.state.company?.name, 'Burger Abang');
    expect(vm.state.role, MemberRole.cashier);

    final bad = JoiningCompanyRepository()..joinResult = MyResponse.error('That code is wrong');
    final vm2 = CompanyViewModel(repository: bad);
    await vm2.join('zzzzzzzz');
    expect(vm2.response.status, ResponseStatus.ERROR);
    expect(vm2.state.isSaving, isFalse);
  });

  group('MembersViewModel', () {
    test('invite returns a code and lists it; role change and removal', () async {
      final repo = FakeTeamRepository();
      final vm = MembersViewModel(companyId: 'c1', myUserId: 'u1', repository: repo);
      await vm.load();
      expect(vm.members, hasLength(2));
      final res = await vm.invite(MemberRole.inventoryStaff);
      expect(res.data, 'ABCD2345');
      expect(vm.invites.single.role, MemberRole.inventoryStaff);
      await vm.setRole(vm.members[1], MemberRole.manager);
      expect(repo.lastSetRole, ('u2', MemberRole.manager));
      await vm.remove(vm.members[1]);
      expect(vm.members.map((m) => m.userId), ['u1']);
    });
  });

  test('AuditLogViewModel loads entries', () async {
    final vm = AuditLogViewModel(companyId: 'c1', repository: FakeTeamRepository());
    await vm.load();
    expect(vm.entries.single.action, 'price_changed');
    expect(vm.entries.single.details['new_price'], 4.5);
  });

  group('GuidedEntryViewModel', () {
    Future<GuidedEntryViewModel> start(GuidedTemplate t, FakeJournalRepository journal) async {
      final vm = GuidedEntryViewModel(
        companyId: 'c1',
        template: t,
        today: DateTime(2026, 12, 31),
        accountRepository: FakeAccountRepository()..list = MyResponse.complete(guidedChart),
        journalRepository: journal,
      );
      await vm.start();
      return vm;
    }

    test('buy equipment: non-current assets on the debit, cash or bank on the credit (bank first)', () async {
      final vm = await start(GuidedTemplate.buyEquipment, FakeJournalRepository());
      expect(vm.debitChoices.map((a) => a.id), ['kit']);
      expect(vm.creditChoices.map((a) => a.id), ['drawer', 'bank']);
      expect(vm.creditId, 'bank');
      expect(vm.canSave, isFalse);
      vm.setAmount(300000);
      expect(vm.canSave, isTrue);
      expect(GuidedTemplate.buyEquipment.entryType, EntryType.general);
    });

    test('depreciation is an adjusting entry to the contra asset', () async {
      final journal = FakeJournalRepository();
      final vm = await start(GuidedTemplate.depreciation, journal);
      expect(vm.debitChoices.map((a) => a.id), ['depx']);
      expect(vm.creditChoices.map((a) => a.id), ['dep']);
      vm.setAmount(5000);
      await vm.save('December depreciation');
      final draft = journal.lastDraft!;
      expect(draft.type, EntryType.adjusting);
      expect(draft.lines.map((l) => (l.accountId, l.debit, l.credit)), [('depx', 5000, 0), ('dep', 0, 5000)]);
      expect(journal.lastPost, isTrue);
    });

    test('repay loan adds interest as a second debit; prepaid and use-up lists', () async {
      final vm = await start(GuidedTemplate.repayLoan, FakeJournalRepository());
      expect(vm.debitChoices.map((a) => a.id), ['loan']);
      vm
        ..setAmount(100000)
        ..setInterest(2500);
      expect(vm.preview.map((l) => (l.accountName, l.debit, l.credit)), [
        ('Bank Loan', 100000, 0),
        ('Interest Expense', 2500, 0),
        ('Bank Account', 0, 102500),
      ]);
      final prepay = await start(GuidedTemplate.prepay, FakeJournalRepository());
      expect(prepay.debitChoices.map((a) => a.id), ['prent']);
      final use = await start(GuidedTemplate.usePrepaid, FakeJournalRepository());
      expect(use.creditChoices.map((a) => a.id), ['prent']);
      expect(use.debitChoices.map((a) => a.id), containsAll(['rent', 'depx']));
    });
  });
}
