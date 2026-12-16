import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../viewmodel/accounts/chart_of_accounts_view_model.dart';
import '../viewmodel/admin/account_view_model.dart';
import '../viewmodel/auth/auth_view_model.dart';
import '../viewmodel/company/company_view_model.dart';
import '../viewmodel/dashboard/dashboard_view_model.dart';
import '../viewmodel/journal/journal_view_model.dart';

/// Every app-wide ViewModel, registered once above `MaterialApp`.
///
/// Register each VM type once only. When a VM needs another VM, inject a
/// callback that resolves it lazily with `context.read`.
///
/// Order matters: MultiProvider nests each provider inside the previous one,
/// so a `create` context can only read VMs listed **above** it.
List<SingleChildWidget> providerAssets() => [
      ChangeNotifierProvider(create: (_) => AccountViewModel()),
      ChangeNotifierProvider(create: (_) => CompanyViewModel()),
      ChangeNotifierProvider(
        create: (context) => DashboardViewModel(
          companyId: () => context.read<CompanyViewModel>().state.company?.id,
        ),
      ),
      ChangeNotifierProvider(
        create: (context) => ChartOfAccountsViewModel(
          companyId: () => context.read<CompanyViewModel>().state.company?.id,
        ),
      ),
      ChangeNotifierProvider(
        create: (context) => JournalViewModel(
          companyId: () => context.read<CompanyViewModel>().state.company?.id,
        ),
      ),
      // Last, so sign-out can reset every VM above.
      ChangeNotifierProvider(
        create: (context) => AuthViewModel(
          onSignedOut: () {
            context.read<AccountViewModel>().reset();
            context.read<CompanyViewModel>().reset();
            context.read<DashboardViewModel>().reset();
            context.read<ChartOfAccountsViewModel>().reset();
            context.read<JournalViewModel>().reset();
          },
        ),
      ),
    ];
