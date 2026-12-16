import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../model/admin/admin_models.dart';
import '../../model/network/error_model.dart';
import '../../model/network/my_response.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../viewmodel/admin/account_view_model.dart';
import '../../viewmodel/auth/auth_view_model.dart';
import '../admin/admin_home_page.dart';
import '../company/company_gate.dart';

/// After sign-in: checks the account's status. Approved accounts go on to
/// the company flow (admins pick on [AdminHomePage] first); pending and
/// disabled ones only see a message.
///
/// The database refuses shop data to anyone who isn't active, so this page
/// is the friendly face of that rule, not the rule itself.
class AccountGate extends StatefulWidget {
  const AccountGate({super.key});

  @override
  State<AccountGate> createState() => _AccountGateState();
}

class _AccountGateState extends State<AccountGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Sign-out already reset this VM (see providerAssets), so the first
      // frame never shows the previous user's status.
      context.read<AccountViewModel>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = context.select<AccountViewModel, AccountStatus?>((vm) => vm.status);
    final adminMenu = context.select<AccountViewModel, bool>((vm) => vm.isAdmin && !vm.inDashboard);
    return switch (status) {
      // Admins choose first: approve users, or the normal app.
      AccountStatus.active when adminMenu => const AdminHomePage(),
      AccountStatus.active => const CompanyGate(),
      AccountStatus.pending => const _AccountMessagePage(status: AccountStatus.pending),
      AccountStatus.disabled => const _AccountMessagePage(status: AccountStatus.disabled),
      null => const _AccountLoadPage(),
    };
  }
}

/// Spinner while checking; the error with a retry button if that failed.
class _AccountLoadPage extends StatelessWidget {
  const _AccountLoadPage();

  @override
  Widget build(BuildContext context) {
    final failed = context.select<AccountViewModel, bool>((vm) => vm.loadFailed && !vm.isLoading);
    final response = context.select<AccountViewModel, MyResponse<dynamic, dynamic>>((vm) => vm.response);
    if (!failed) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final l10n = context.l10n;
    final error = response.isError ? errorMessageOf(response.error) : null;
    return _MessageScaffold(
      icon: Icons.cloud_off_outlined,
      title: l10n.accountLoadFailed,
      lines: [if (error != null && error != l10n.errorGeneric) error],
      primaryLabel: l10n.actionRetry,
    );
  }
}

/// "Waiting for approval" or "Account disabled".
class _AccountMessagePage extends StatelessWidget {
  const _AccountMessagePage({required this.status});

  final AccountStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final reason = context.select<AccountViewModel, String?>((vm) => vm.account?.reason);
    final pending = status == AccountStatus.pending;
    return _MessageScaffold(
      icon: pending ? Icons.hourglass_top : Icons.block,
      title: pending ? l10n.accountPendingTitle : l10n.accountDisabledTitle,
      lines: [
        pending ? l10n.accountPendingMessage : l10n.accountDisabledMessage,
        if (!pending && reason != null) l10n.accountDisabledReason(reason),
      ],
      primaryLabel: l10n.actionRefresh,
    );
  }
}

class _MessageScaffold extends StatelessWidget {
  const _MessageScaffold({
    required this.icon,
    required this.title,
    required this.lines,
    required this.primaryLabel,
  });

  final IconData icon;
  final String title;
  final List<String> lines;
  final String primaryLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isLoading = context.select<AccountViewModel, bool>((vm) => vm.isLoading);
    final auth = context.read<AuthViewModel>();
    final email = auth.email;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(AppSizer.sp24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: AppSizer.sp48, color: CustomColors.iconDefault),
              SizedBox(height: AppSizer.sp12),
              Text(title, style: Theme.of(context).textTheme.titleSmall, textAlign: TextAlign.center),
              for (final line in lines) ...[
                SizedBox(height: AppSizer.sp8),
                Text(line, textAlign: TextAlign.center),
              ],
              if (email != null && email.isNotEmpty) ...[
                SizedBox(height: AppSizer.sp12),
                Text(
                  email,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary),
                ),
              ],
              SizedBox(height: AppSizer.sp16),
              OutlinedButton(
                onPressed: isLoading ? null : () => context.read<AccountViewModel>().load(),
                child: isLoading
                    ? SizedBox.square(dimension: AppSizer.sp18, child: const CircularProgressIndicator(strokeWidth: 2))
                    : Text(primaryLabel),
              ),
              if (!auth.skipLogin)
                TextButton(onPressed: () => auth.logout(), child: Text(l10n.actionLogout)),
            ]),
          ),
        ),
      ),
    );
  }
}
