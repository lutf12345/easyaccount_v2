import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/company/company_model.dart';
import '../../viewmodel/admin/account_view_model.dart';
import '../../viewmodel/company/company_view_model.dart';
import '../base_stateful_page.dart';
import '../profile/profile_page.dart';
import '../expense/expense_categories_page.dart';
import '../sales/menu_page.dart';
import '../team/audit_log_page.dart';
import '../team/members_page.dart';
import '../reports/reports_page.dart';
import 'books_page.dart';
import '../shop/payment_methods_page.dart';
import 'hub_list.dart';

/// Shop settings and the user's profile.
class MorePage extends BaseStatefulPage {
  const MorePage({super.key});

  @override
  State<MorePage> createState() => _MorePageState();
}

class _MorePageState extends BaseStatefulState<MorePage> {
  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.moreTitle));

  @override
  Widget body() {
    final l10n = context.l10n;
    final role = context.select<CompanyViewModel, MemberRole>((vm) => vm.state.role);
    final seesShop = role != MemberRole.cashier && role != MemberRole.inventoryStaff;
    final isAdmin = context.select<AccountViewModel, bool>((vm) => vm.isAdmin);
    return HubList(sections: [
      (
        null,
        [
          if (seesShop)
            (
              icon: Icons.assessment_outlined,
              title: l10n.reportsTitle,
              subtitle: l10n.reportPlSubtitle,
              onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const ReportsPage())),
            ),
          (
            icon: Icons.restaurant_menu,
            title: l10n.menuTitle,
            subtitle: l10n.menuSubtitle,
            onTap: () => MenuPage.open(context),
          ),
          if (role.can(Permission.menu))
            (
              icon: Icons.payments_outlined,
              title: l10n.paymentMethodsTitle,
              subtitle: l10n.paymentMethodsSubtitle,
              onTap: () => PaymentMethodsPage.open(context),
            ),
          if (role.can(Permission.menu))
            (
              icon: Icons.category_outlined,
              title: l10n.expenseCategoriesTitle,
              subtitle: l10n.expenseCategoriesSubtitle,
              onTap: () => ExpenseCategoriesPage.open(context),
            ),
          if (seesShop)
            (
              icon: Icons.menu_book_outlined,
              title: l10n.booksTitle,
              subtitle: l10n.journalHubSubtitle,
              onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const BooksPage())),
            ),
          if (role.can(Permission.members))
            (
              icon: Icons.people_outline,
              title: l10n.membersTitle,
              subtitle: l10n.membersSubtitle,
              onTap: () => MembersPage.open(context),
            ),
          if (role.can(Permission.audit))
            (
              icon: Icons.history,
              title: l10n.auditTitle,
              subtitle: l10n.auditSubtitle,
              onTap: () => AuditLogPage.open(context),
            ),
          if (isAdmin)
            (
              icon: Icons.admin_panel_settings_outlined,
              title: l10n.adminMenuTitle,
              subtitle: l10n.adminMenuSubtitle,
              onTap: () => context.read<AccountViewModel>().backToAdminMenu(),
            ),
          (
            icon: Icons.person_outline,
            title: l10n.profileTitle,
            subtitle: l10n.profileSubtitle,
            onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const ProfilePage())),
          ),
        ]
      ),
    ]);
  }
}
