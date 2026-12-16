import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../l10n/l10n.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../viewmodel/admin/account_view_model.dart';
import '../../viewmodel/auth/auth_view_model.dart';
import 'users_page.dart';

/// What an admin sees after signing in: two big choices, side by side.
/// Approve users opens the Users page; Enter dashboard opens the normal app.
/// The More tab's "Admin menu" brings the admin back here.
class AdminHomePage extends StatelessWidget {
  const AdminHomePage({super.key});

  Future<void> _openUsers(BuildContext context) async {
    final account = context.read<AccountViewModel>();
    await UsersPage.open(context, repository: account.repository);
    await account.loadPendingCount();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final auth = context.read<AuthViewModel>();
    final pending = context.select<AccountViewModel, int?>((vm) => vm.pendingCount);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: CustomColors.primaryColor,
      appBar: AppBar(
        title: Text(l10n.adminMenuTitle),
        actions: [
          if (!auth.skipLogin)
            TextButton(
              onPressed: () => auth.logout(),
              child: Text(l10n.actionLogout, style: const TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(AppSizer.sp24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.adminHomeTitle,
                    textAlign: TextAlign.center,
                    style: textTheme.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                  if (auth.email case final email? when email.isNotEmpty) ...[
                    SizedBox(height: AppSizer.sp4),
                    Text(email, style: textTheme.bodyMedium?.copyWith(color: Colors.white70)),
                  ],
                  SizedBox(height: AppSizer.sp24),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _ChoiceCard(
                            icon: Icons.how_to_reg_outlined,
                            title: l10n.adminApproveUsers,
                            hint: l10n.adminApproveUsersHint,
                            badge: pending != null && pending > 0 ? l10n.adminPendingCount('$pending') : null,
                            onTap: () => _openUsers(context),
                          ),
                        ),
                        SizedBox(width: AppSizer.sp16),
                        Expanded(
                          child: _ChoiceCard(
                            icon: Icons.dashboard_outlined,
                            title: l10n.adminEnterDashboard,
                            hint: l10n.adminEnterDashboardHint,
                            onTap: () => context.read<AccountViewModel>().enterDashboard(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A tall white card: icon tile on top, label underneath.
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.icon,
    required this.title,
    required this.hint,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String hint;
  final String? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: Colors.white,
      elevation: 2,
      borderRadius: BorderRadius.circular(AppSizer.sp16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSizer.sp12, vertical: AppSizer.sp24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: AppSizer.sp96,
                height: AppSizer.sp96,
                decoration: BoxDecoration(
                  color: CustomColors.primaryColor,
                  borderRadius: BorderRadius.circular(AppSizer.sp12),
                ),
                child: Icon(icon, color: Colors.white, size: AppSizer.sp48),
              ),
              SizedBox(height: AppSizer.sp16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: CustomColors.primaryColor),
              ),
              SizedBox(height: AppSizer.sp4),
              Text(
                hint,
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: CustomColors.textSecondary),
              ),
              if (badge != null) ...[
                SizedBox(height: AppSizer.sp8),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: AppSizer.sp8, vertical: AppSizer.sp4),
                  decoration: BoxDecoration(
                    color: CustomColors.textCritcal,
                    borderRadius: BorderRadius.circular(AppSizer.sp12),
                  ),
                  child: Text(
                    badge!,
                    style: textTheme.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
