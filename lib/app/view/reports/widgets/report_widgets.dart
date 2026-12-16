import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../l10n/l10n.dart';
import '../../../model/report/statement_models.dart';
import '../../../utils/app_sizer.dart';
import '../../../utils/constant.dart';
import '../../../utils/money.dart';
import '../../../utils/responsive.dart';
import '../../widgets/app_date_picker.dart';
import '../../widgets/form_fields.dart';

/// A debit-positive balance as `1,250.00 Dr` / `300.00 Cr`, or `0.00`.
String formatBalance(BuildContext context, int balance) {
  final locale = Localizations.localeOf(context).toLanguageTag();
  final amount = Money.format(balance.abs(), locale);
  if (balance == 0) return amount;
  return '$amount ${balance > 0 ? context.l10n.drShort : context.l10n.crShort}';
}

/// Tappable date shown like a text field, labelled above like the other
/// form fields.
class DateField extends StatelessWidget {
  const DateField({
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
    this.isRequired = false,
    super.key,
  });

  final String label;
  final bool isRequired;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    return LabeledField(
      label,
      isRequired: isRequired,
      marginBottom: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSizer.sp8),
        onTap: () async {
          final picked = await showAppDatePicker(
            context,
            initialDate: value,
            firstDate: firstDate,
            lastDate: lastDate,
          );
          if (picked != null) onChanged(picked);
        },
        child: InputDecorator(
          decoration: appInputDecoration(suffixIcon: const Icon(Icons.calendar_today_outlined)),
          child: Text(DateFormat.yMMMd(locale).format(value), style: Theme.of(context).textTheme.labelLarge),
        ),
      ),
    );
  }
}

/// Fixed-width, right-aligned figure that shrinks rather than wraps.
class AmountCell extends StatelessWidget {
  const AmountCell(this.text, {required this.width, this.bold = false, this.color, super.key});

  final String text;
  final double width;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            text,
            maxLines: 1,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontFamily: FontFamily.robotoMono.family,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                  color: color ?? CustomColors.textDefault,
                ),
          ),
        ),
      );
}

/// Small grey column heading, right-aligned for amount columns.
class ColumnHeading extends StatelessWidget {
  const ColumnHeading(this.text, {this.width, this.alignEnd = true, super.key});

  final String text;
  final double? width;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      text,
      textAlign: alignEnd ? TextAlign.right : TextAlign.left,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: CustomColors.textSecondary,
            fontWeight: FontWeight.w700,
          ),
    );
    return width == null ? label : SizedBox(width: width, child: label);
  }
}

/// Green "totals agree" / red "totals differ" line under a report.
class BalanceCheck extends StatelessWidget {
  const BalanceCheck({required this.ok, required this.okText, required this.failText, super.key});

  final bool ok;
  final String okText;
  final String failText;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(
            ok ? Icons.check_circle : Icons.error_outline,
            size: AppSizer.sp16,
            color: ok ? CustomColors.iconSuccess : CustomColors.iconCritical,
          ),
          SizedBox(width: AppSizer.sp6),
          Expanded(
            child: Text(
              ok ? okText : failText,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: ok ? CustomColors.textSuccessNew : CustomColors.textCritcal,
                  ),
            ),
          ),
        ],
      );
}

/// Statement figure: `1,250.00`, or `(100.00)` for a negative / contra item.
String formatStatementAmount(BuildContext context, int cents) {
  final locale = Localizations.localeOf(context).toLanguageTag();
  final amount = Money.format(cents.abs(), locale);
  return cents < 0 ? '($amount)' : amount;
}

/// One line of a financial statement: label, then up to two amount columns
/// (an inner column for items, an outer one for totals), as on paper.
class StatementRow extends StatelessWidget {
  const StatementRow({
    required this.label,
    this.inner,
    this.outer,
    this.bold = false,
    this.indent = 0,
    this.topRule = false,
    this.doubleRule = false,
    super.key,
  });

  final String label;
  final int? inner;
  final int? outer;
  final bool bold;
  final int indent;

  /// A line above the outer figure: a subtotal.
  final bool topRule;

  /// Double underline under the outer figure: a final total.
  final bool doubleRule;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(
          fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          color: CustomColors.textDefault,
        );
    final width = WindowSize.of(context).isCompact ? AppSizer.sp96 : AppSizer.sp130;
    Widget amount(int? v, {bool rules = false}) => Container(
          width: width,
          padding: EdgeInsets.symmetric(vertical: AppSizer.sp2),
          decoration: rules
              ? BoxDecoration(
                  border: Border(
                    top: topRule ? const BorderSide(color: CustomColors.textDefault) : BorderSide.none,
                    bottom: doubleRule
                        ? const BorderSide(color: CustomColors.textDefault, width: 3, style: BorderStyle.solid)
                        : BorderSide.none,
                  ),
                )
              : null,
          child: v == null
              ? null
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    formatStatementAmount(context, v),
                    style: style?.copyWith(fontFamily: FontFamily.robotoMono.family),
                  ),
                ),
        );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: AppSizer.sp2),
      child: Row(
        children: [
          SizedBox(width: AppSizer.sp16 * indent),
          Expanded(child: Text(label, style: style)),
          amount(inner),
          SizedBox(width: AppSizer.sp8),
          amount(outer, rules: true),
        ],
      ),
    );
  }
}

/// Financial year dropdown plus an "as at" date inside that year.
class FiscalPeriodSelector extends StatelessWidget {
  const FiscalPeriodSelector({
    required this.years,
    required this.year,
    required this.onYear,
    this.asOf,
    this.onAsOf,
    super.key,
  });

  final List<FiscalYearModel> years;
  final FiscalYearModel year;
  final ValueChanged<FiscalYearModel> onYear;

  /// Omit both to choose a year only.
  final DateTime? asOf;
  final ValueChanged<DateTime>? onAsOf;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final index = years.indexOf(year);
    final dropdown = LabeledField(
      l10n.fiscalYearLabel,
      marginBottom: 0,
      child: DropdownButtonFormField<int>(
        // initialValue is read once; the key rebuilds it when the year changes.
        key: ValueKey(year.start),
        initialValue: index < 0 ? null : index,
        isExpanded: true,
        style: appFieldTextStyle(context),
        decoration: appInputDecoration(),
        items: [
          for (final (i, y) in years.indexed)
            DropdownMenuItem(
              value: i,
              child: Text(
                [l10n.fiscalYearRange(y.start, y.end), if (y.isClosed) l10n.closedTag].join(' · '),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (i) {
          if (i != null && i != index) onYear(years[i]);
        },
      ),
    );
    final asOf = this.asOf;
    final onAsOf = this.onAsOf;
    if (asOf == null || onAsOf == null) return dropdown;
    final date = DateField(
      label: l10n.asOfDateLabel,
      value: asOf,
      firstDate: year.start,
      lastDate: year.end,
      onChanged: onAsOf,
    );
    final gap = SizedBox(width: AppSizer.sp12, height: AppSizer.sp12);
    return WindowSize.of(context).isCompact
        ? Column(children: [dropdown, gap, date])
        : Row(children: [Expanded(flex: 3, child: dropdown), gap, Expanded(flex: 2, child: date)]);
  }
}
