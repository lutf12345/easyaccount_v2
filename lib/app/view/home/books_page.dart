import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../accounts/chart_of_accounts_page.dart';
import '../base_stateful_page.dart';
import '../journal/guided_entry_page.dart';
import '../journal/journal_page.dart';
import 'package:provider/provider.dart';
import '../../model/company/company_model.dart';
import '../../viewmodel/company/company_view_model.dart';
import 'hub_list.dart';

/// The accountant's tools: general journal and chart of accounts.
class BooksPage extends BaseStatefulPage {
  const BooksPage({super.key});

  @override
  State<BooksPage> createState() => _BooksPageState();
}

class _BooksPageState extends BaseStatefulState<BooksPage> {
  @override
  PreferredSizeWidget? appbar() => AppBar(title: Text(context.l10n.booksTitle));

  void _push(Widget page) => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));

  @override
  Widget body() {
    final l10n = context.l10n;
    return HubList(sections: [
      (
        null,
        [
          (
            icon: Icons.menu_book_outlined,
            title: l10n.journalTitle,
            subtitle: l10n.journalHubSubtitle,
            onTap: () => _push(const JournalPage()),
          ),
          if (context.select<CompanyViewModel, bool>((vm) => vm.state.can(Permission.books)))
            (
              icon: Icons.auto_fix_high_outlined,
              title: l10n.guidedTitle,
              subtitle: l10n.guidedSubtitle,
              onTap: () => _push(const GuidedEntriesPage()),
            ),
          (
            icon: Icons.account_tree_outlined,
            title: l10n.chartOfAccountsTitle,
            subtitle: l10n.chartHubSubtitle,
            onTap: () => _push(const ChartOfAccountsPage()),
          ),
        ]
      ),
    ]);
  }
}
