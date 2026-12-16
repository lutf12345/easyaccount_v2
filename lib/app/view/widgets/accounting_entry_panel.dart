import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';
import '../../utils/money.dart';

/// One debit or credit line to show.
typedef EntryLine = ({String account, int debit, int credit});

/// "Accounting entry: what this records in the books", collapsed by default.
/// Everyday screens never ask for debits and credits, but this keeps them
/// one tap away for learning and checking.
class AccountingEntryPanel extends StatelessWidget {
  const AccountingEntryPanel(
      {required this.lines, this.initiallyExpanded = false, super.key});

  final List<EntryLine> lines;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final mono = textTheme.labelMedium
        ?.copyWith(fontFamily: FontFamily.robotoMono.family);
    final width = AppSizer.sp90;
    Widget amount(String text, {TextStyle? style}) => SizedBox(
        width: width,
        child: Text(text, textAlign: TextAlign.right, style: style ?? mono));

    // Debits first, credits indented: the textbook journal layout.
    final ordered = [
      ...lines.where((l) => l.debit > 0),
      ...lines.where((l) => l.debit == 0)
    ];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        iconColor: CustomColors.iconsGrey,
        collapsedIconColor: CustomColors.iconsGrey,
        leading: const Icon(Icons.menu_book_outlined,
            color: CustomColors.iconPrimary),
        title: Text(l10n.accountingEntryTitle, style: textTheme.labelLarge),
        subtitle: Text(l10n.accountingEntryHint,
            style: textTheme.labelSmall
                ?.copyWith(color: CustomColors.textSecondary)),
        childrenPadding:
            EdgeInsets.fromLTRB(AppSizer.sp16, 0, AppSizer.sp16, AppSizer.sp12),
        children: [
          Row(children: [
            const Spacer(),
            amount(l10n.balanceDebit,
                style: textTheme.labelSmall
                    ?.copyWith(color: CustomColors.textSecondary)),
            amount(l10n.balanceCredit,
                style: textTheme.labelSmall
                    ?.copyWith(color: CustomColors.textSecondary)),
          ]),
          const Divider(height: 8),
          for (final l in ordered)
            Padding(
              padding: EdgeInsets.symmetric(vertical: AppSizer.sp2),
              child: Row(children: [
                SizedBox(width: l.debit > 0 ? 0 : AppSizer.sp24),
                Expanded(child: Text(l.account, style: textTheme.labelMedium)),
                amount(l.debit > 0 ? Money.format(l.debit, locale) : ''),
                amount(l.credit > 0 ? Money.format(l.credit, locale) : ''),
              ]),
            ),
        ],
      ),
    );
  }
}
