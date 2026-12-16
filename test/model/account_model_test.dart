import 'package:flutter_test/flutter_test.dart';
import 'package:upsi_accounting/app/model/account/account_model.dart';
import 'package:upsi_accounting/app/model/company/company_model.dart';

void main() {
  group('AccountModel.fromJson', () {
    test('parses a row', () {
      final a = AccountModel.fromJson({
        'id': 'a1',
        'code': '1510',
        'name': 'Accumulated Depreciation - Equipment',
        'type': 'asset',
        'normal_balance': 'credit',
        'description': null,
        'is_active': true,
      });
      expect(a, isNotNull);
      expect(a!.type, AccountType.asset);
      expect(a.normalBalance, BalanceSide.credit);
      expect(a.isContra, isTrue);
      expect(a.description, isNull);
    });

    test('rejects an unknown type', () {
      expect(AccountModel.fromJson({'id': 'x', 'type': 'weird'}), isNull);
    });

    test('defaults missing normal balance to the type side', () {
      final a = AccountModel.fromJson({'id': 'x', 'code': 4000, 'type': 'revenue'});
      expect(a!.code, '4000');
      expect(a.normalBalance, BalanceSide.credit);
      expect(a.isContra, isFalse);
      expect(a.isActive, isTrue);
    });
  });

  test('normal balance per type follows the accounting equation', () {
    expect(AccountType.asset.normalBalance, BalanceSide.debit);
    expect(AccountType.expense.normalBalance, BalanceSide.debit);
    expect(AccountType.liability.normalBalance, BalanceSide.credit);
    expect(AccountType.equity.normalBalance, BalanceSide.credit);
    expect(AccountType.revenue.normalBalance, BalanceSide.credit);
  });

  test('AccountDraft flips the side for contra accounts and trims input', () {
    const drawings = AccountDraft(
      code: ' 3100 ',
      name: ' Drawings ',
      subtype: AccountSubtype.drawings,
      isContra: true,
      description: '   ',
      isCash: true, // ignored: only current assets can be cash
    );
    expect(drawings.toJson(), {
      'code': '3100',
      'name': 'Drawings',
      'type': 'equity',
      'subtype': 'drawings',
      'normal_balance': 'debit',
      'description': null,
      'is_active': true,
      'is_cash': false,
      'cash_flow_activity': null,
    });
  });

  group('MembershipModel.fromJson', () {
    test('parses role and embedded company', () {
      final m = MembershipModel.fromJson({
        'role': 'accountant',
        'companies': {
          'id': 'c1',
          'name': 'Kedai Runcit Ali',
          'registration_no': '',
          'currency': 'MYR',
          'fiscal_year_start_month': 7,
        },
      });
      expect(m!.role, MemberRole.accountant);
      expect(m.role.canEditBooks, isTrue);
      expect(m.company.name, 'Kedai Runcit Ali');
      expect(m.company.registrationNo, isNull);
      expect(m.company.fiscalYearStartMonth, 7);
    });

    test('null without a company; viewers cannot edit', () {
      expect(MembershipModel.fromJson({'role': 'owner'}), isNull);
      expect(MemberRole.fromJson('viewer').canEditBooks, isFalse);
      expect(MemberRole.fromJson('admin'), MemberRole.unknown);
    });
  });
}
