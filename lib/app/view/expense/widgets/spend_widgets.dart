import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../l10n/l10n.dart';
import '../../../model/expense/expense_models.dart';
import '../../../utils/app_sizer.dart';
import '../../../utils/constant.dart';
import '../../../utils/money.dart';
import '../../../viewmodel/expense/expenses_view_model.dart';
import 'expense_labels.dart';

String rmText(BuildContext context, int cents) =>
    'RM ${Money.format(cents, Localizations.localeOf(context).toLanguageTag())}';

/// ‹ December 2026 › — never past the current month.
class MonthSwitcher extends StatelessWidget {
  const MonthSwitcher({required this.month, required this.today, required this.onMove, super.key});

  final DateTime month;
  final DateTime today;
  final ValueChanged<int> onMove;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final isCurrent = month.year == today.year && month.month == today.month;
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          tooltip: MaterialLocalizations.of(context).previousPageTooltip,
          onPressed: () => onMove(-1),
        ),
        Expanded(
          child: Text(
            DateFormat.yMMMM(locale).format(month),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          tooltip: MaterialLocalizations.of(context).nextPageTooltip,
          onPressed: isCurrent ? null : () => onMove(1),
        ),
      ],
    );
  }
}

/// The month's total, then each category with a bar sized to its share.
class CategoryBreakdown extends StatelessWidget {
  const CategoryBreakdown({required this.state, super.key});

  final ExpensesState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final total = state.monthTotal;
    final rows = state.byCategory;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(AppSizer.sp16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.spendInMonth(DateFormat.yMMMM(locale).format(state.month)),
                style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary)),
            Text(
              rmText(context, total),
              style: textTheme.titleMedium?.copyWith(fontFamily: FontFamily.robotoMono.family),
            ),
            if (rows.isEmpty)
              Padding(
                padding: EdgeInsets.only(top: AppSizer.sp12),
                child: Text(l10n.spendEmpty, style: textTheme.labelMedium?.copyWith(color: CustomColors.textSecondary)),
              )
            else ...[
              SizedBox(height: AppSizer.sp12),
              Text(l10n.spendByCategory, style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
              for (final r in rows)
                Padding(
                  padding: EdgeInsets.only(top: AppSizer.sp10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Icon(r.category.iconData, size: AppSizer.sp18, color: CustomColors.iconPrimary),
                        SizedBox(width: AppSizer.sp8),
                        Expanded(child: Text(r.category.label(context), style: textTheme.labelMedium)),
                        Text(rmText(context, r.amount),
                            style: textTheme.labelMedium?.copyWith(fontFamily: FontFamily.robotoMono.family)),
                      ]),
                      SizedBox(height: AppSizer.sp4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppSizer.sp4),
                        child: LinearProgressIndicator(
                          value: total == 0 ? 0 : r.amount / total,
                          minHeight: AppSizer.sp6,
                          color: CustomColors.actionPrimaryDefault,
                          backgroundColor: CustomColors.surfaceHovered,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One expense: category icon and name, who was paid, date, status, amount.
class ExpenseTile extends StatelessWidget {
  const ExpenseTile({required this.expense, required this.category, this.onTap, this.trailing, super.key});

  final ExpenseModel expense;
  final ExpenseCategoryModel? category;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final voided = expense.isVoided;
    final strike = voided ? TextDecoration.lineThrough : null;
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: CustomColors.surfacePrimarySubdued,
        child: Icon(category?.iconData ?? Icons.receipt_long_outlined, color: CustomColors.iconPrimary),
      ),
      title: Text(
        category?.label(context) ?? '',
        style: textTheme.labelLarge?.copyWith(decoration: strike),
      ),
      subtitle: Text(
        [
          if (expense.payee != null) expense.payee!,
          DateFormat.MMMd(locale).format(expense.date),
          if (expense.status != ExpenseStatus.paid) expense.status.label(context),
        ].join(' · '),
        style: textTheme.labelMedium?.copyWith(
          color: expense.isUnpaid ? CustomColors.textWarning : CustomColors.textSecondary,
        ),
      ),
      trailing: trailing ??
          Text(
            rmText(context, expense.amount),
            style: textTheme.labelLarge?.copyWith(
              fontFamily: FontFamily.robotoMono.family,
              fontWeight: FontWeight.w700,
              decoration: strike,
              color: voided ? CustomColors.textDisabled : null,
            ),
          ),
    );
  }
}
