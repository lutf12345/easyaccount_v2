import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../l10n/l10n.dart';
import '../../../model/journal/journal_entry_model.dart';
import '../../../utils/app_sizer.dart';
import '../../../utils/constant.dart';
import '../../../utils/money.dart';
import 'entry_labels.dart';

enum EntryAction { edit, post, delete, reverse }

/// One entry in textbook general-journal layout: debit accounts first,
/// credit accounts indented, amounts in Debit / Credit columns.
class JournalEntryCard extends StatelessWidget {
  const JournalEntryCard({
    required this.entry,
    this.onAction,
    this.isBusy = false,
    super.key,
  });

  final JournalEntryModel entry;

  /// Null for view-only users.
  final ValueChanged<EntryAction>? onAction;
  final bool isBusy;

  List<EntryAction> get _actions => [
        if (entry.isDraft) ...[EntryAction.edit, EntryAction.post, EntryAction.delete],
        if (entry.canReverse) EntryAction.reverse,
      ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final onAction = this.onAction;
    final actions = onAction == null ? const <EntryAction>[] : _actions;
    final entryNo = entry.entryNo;
    final amountStyle = textTheme.labelMedium?.copyWith(
      fontFamily: FontFamily.robotoMono.family,
      color: CustomColors.textDefault,
    );
    final amountWidth = AppSizer.sp100;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: entry.isDraft && actions.contains(EntryAction.edit) && !isBusy
            ? () => onAction?.call(EntryAction.edit)
            : null,
        child: Padding(
          padding: EdgeInsets.fromLTRB(AppSizer.sp16, AppSizer.sp12, AppSizer.sp4, AppSizer.sp12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header: date · number · tags · menu
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: AppSizer.sp8,
                      runSpacing: AppSizer.sp4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          DateFormat.yMMMd(locale).format(entry.date),
                          style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (entryNo != null)
                          Text(
                            formatEntryNo(entryNo),
                            style: textTheme.labelMedium?.copyWith(
                              fontFamily: FontFamily.robotoMono.family,
                              color: CustomColors.textPrimary,
                            ),
                          )
                        else
                          _Tag(l10n.statusDraft, CustomColors.textWarning, CustomColors.surfaceWarningDefault),
                        if (entry.type != EntryType.general)
                          _Tag(entry.type.label(context), CustomColors.textBrand, CustomColors.surfacePrimarySubdued),
                        if (entry.reversedByNo case final no?)
                          _Tag(l10n.reversedByLabel(formatEntryNo(no)), CustomColors.textCritcal,
                              CustomColors.surfaceCriticalSubdued),
                        if (entry.reversalOfNo case final no?)
                          _Tag(l10n.reversesLabel(formatEntryNo(no)), CustomColors.textSecondary,
                              CustomColors.surfaceHovered),
                      ],
                    ),
                  ),
                  if (isBusy)
                    Padding(
                      padding: EdgeInsets.all(AppSizer.sp12),
                      child: SizedBox.square(
                        dimension: AppSizer.sp20,
                        child: const CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else if (actions.isNotEmpty && onAction != null)
                    PopupMenuButton<EntryAction>(
                      icon: const Icon(Icons.more_vert, color: CustomColors.iconDefault),
                      onSelected: onAction,
                      itemBuilder: (_) => [
                        for (final a in actions)
                          PopupMenuItem(
                            value: a,
                            child: Text(
                              switch (a) {
                                EntryAction.edit => l10n.actionEdit,
                                EntryAction.post => l10n.actionPost,
                                EntryAction.delete => l10n.actionDelete,
                                EntryAction.reverse => l10n.actionReverse,
                              },
                              style: a == EntryAction.delete
                                  ? const TextStyle(color: CustomColors.textCritcal)
                                  : null,
                            ),
                          ),
                      ],
                    )
                  else
                    SizedBox(height: AppSizer.sp40),
                ],
              ),
              Padding(
                padding: EdgeInsets.only(right: AppSizer.sp12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: AppSizer.sp8),
                    // Column headings
                    Row(
                      children: [
                        const Spacer(),
                        for (final label in [l10n.balanceDebit, l10n.balanceCredit])
                          SizedBox(
                            width: amountWidth,
                            child: Text(
                              label,
                              textAlign: TextAlign.right,
                              style: textTheme.labelSmall?.copyWith(color: CustomColors.textSecondary),
                            ),
                          ),
                      ],
                    ),
                    const Divider(height: 8),
                    for (final line in entry.linesDebitFirst)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSizer.sp2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Textbook layout: credit accounts are indented.
                            SizedBox(width: line.isDebit ? 0 : AppSizer.sp24),
                            Expanded(
                              child: Text.rich(
                                TextSpan(children: [
                                  TextSpan(
                                    text: '${line.accountCode}  ',
                                    style: TextStyle(
                                      fontFamily: FontFamily.robotoMono.family,
                                      color: CustomColors.textSecondary,
                                    ),
                                  ),
                                  TextSpan(text: line.accountName),
                                ]),
                                style: textTheme.labelMedium,
                              ),
                            ),
                            _Amount(line.debit > 0 ? Money.format(line.debit, locale) : '', amountWidth, amountStyle),
                            _Amount(line.credit > 0 ? Money.format(line.credit, locale) : '', amountWidth, amountStyle),
                          ],
                        ),
                      ),
                    const Divider(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            [entry.description, if (entry.reference != null) '(${entry.reference})'].join(' '),
                            style: textTheme.labelMedium?.copyWith(
                              fontStyle: FontStyle.italic,
                              color: CustomColors.textSecondary,
                            ),
                          ),
                        ),
                        for (final total in [entry.totalDebit, entry.totalCredit])
                          _Amount(Money.format(total, locale), amountWidth,
                              amountStyle?.copyWith(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Right-aligned amount in a fixed-width column; large figures shrink
/// instead of wrapping.
class _Amount extends StatelessWidget {
  const _Amount(this.text, this.width, this.style);

  final String text;
  final double width;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(text, maxLines: 1, style: style),
        ),
      );
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, this.color, this.background);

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
