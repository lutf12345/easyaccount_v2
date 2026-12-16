import 'package:flutter/material.dart';

import '../../../../l10n/l10n.dart';
import '../../../model/account/account_model.dart';
import '../../../utils/app_sizer.dart';
import '../../../utils/constant.dart';
import 'account_labels.dart';

enum AccountAction { edit, toggleActive, delete }

/// One chart-of-accounts row: code, name, tags and normal balance.
class AccountTile extends StatelessWidget {
  const AccountTile({
    required this.account,
    this.onAction,
    super.key,
  });

  final AccountModel account;

  /// Null for view-only users: no menu, no tap-to-edit.
  final ValueChanged<AccountAction>? onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final muted = !account.isActive;
    final onAction = this.onAction;

    return InkWell(
      onTap: onAction == null ? null : () => onAction(AccountAction.edit),
      child: Padding(
        padding: EdgeInsets.fromLTRB(AppSizer.sp16, AppSizer.sp10, AppSizer.sp4, AppSizer.sp10),
        child: Row(
          children: [
            SizedBox(
              width: AppSizer.sp56,
              child: Text(
                account.code,
                style: textTheme.labelLarge?.copyWith(
                  fontFamily: FontFamily.robotoMono.family,
                  fontWeight: FontWeight.w700,
                  color: muted ? CustomColors.textDisabled : CustomColors.textPrimary,
                ),
              ),
            ),
            SizedBox(width: AppSizer.sp8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    account.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelLarge?.copyWith(
                      color: muted ? CustomColors.textDisabled : CustomColors.textDefault,
                    ),
                  ),
                  if (account.description case final hint?)
                    Text(
                      hint,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(color: CustomColors.textSecondary),
                    ),
                  if (account.isContra || muted || account.isSystem || account.isCash)
                    Padding(
                      padding: EdgeInsets.only(top: AppSizer.sp4),
                      child: Wrap(
                        spacing: AppSizer.sp6,
                        children: [
                          if (account.isCash)
                            _Tag(
                              label: l10n.cashTag,
                              color: CustomColors.textSuccess,
                              background: CustomColors.surfaceSuccessSubdued,
                            ),
                          if (account.isSystem)
                            _Tag(
                              label: l10n.systemTag,
                              color: CustomColors.textPrimary,
                              background: CustomColors.surfaceHovered,
                            ),
                          if (account.isContra)
                            _Tag(
                              label: l10n.contraLabel,
                              color: CustomColors.textWarning,
                              background: CustomColors.surfaceWarningSubdued,
                            ),
                          if (muted)
                            _Tag(
                              label: l10n.inactiveLabel,
                              color: CustomColors.textSecondary,
                              background: CustomColors.surfaceHovered,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(width: AppSizer.sp8),
            Text(
              account.normalBalance.label(context),
              style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary),
            ),
            if (onAction != null)
              PopupMenuButton<AccountAction>(
                icon: const Icon(Icons.more_vert, color: CustomColors.iconDefault),
                onSelected: onAction,
                itemBuilder: (_) => [
                  PopupMenuItem(value: AccountAction.edit, child: Text(l10n.actionEdit)),
                  if (!account.isSystem) ...[
                    PopupMenuItem(
                      value: AccountAction.toggleActive,
                      child: Text(account.isActive ? l10n.actionDeactivate : l10n.actionActivate),
                    ),
                    PopupMenuItem(
                      value: AccountAction.delete,
                      child: Text(l10n.actionDelete, style: const TextStyle(color: CustomColors.textCritcal)),
                    ),
                  ],
                ],
              )
            else
              SizedBox(width: AppSizer.sp12),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color, required this.background});

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: AppSizer.sp6, vertical: AppSizer.sp2),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(AppSizer.sp4)),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w500),
        ),
      );
}
