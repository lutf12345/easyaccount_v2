import 'package:flutter/widgets.dart';

import '../../../l10n/l10n.dart';
import '../../model/company/company_model.dart';

extension MemberRoleLabel on MemberRole {
  String label(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      MemberRole.owner => l10n.roleOwner,
      MemberRole.manager => l10n.roleManager,
      MemberRole.accountant => l10n.roleAccountant,
      MemberRole.cashier => l10n.roleCashier,
      MemberRole.inventoryStaff => l10n.roleInventoryStaff,
      MemberRole.viewer || MemberRole.unknown => l10n.roleViewer,
    };
  }

  /// What the role can do, in plain words.
  String describe(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      MemberRole.owner => l10n.roleOwnerHint,
      MemberRole.manager => l10n.roleManagerHint,
      MemberRole.accountant => l10n.roleAccountantHint,
      MemberRole.cashier => l10n.roleCashierHint,
      MemberRole.inventoryStaff => l10n.roleInventoryStaffHint,
      MemberRole.viewer || MemberRole.unknown => l10n.roleViewerHint,
    };
  }
}
