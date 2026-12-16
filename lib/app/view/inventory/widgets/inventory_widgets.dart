import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../l10n/l10n.dart';
import '../../../model/inventory/inventory_models.dart';
import '../../../utils/app_sizer.dart';
import '../../../utils/constant.dart';
import '../../../utils/money.dart';
import '../../widgets/custom_text_form_field.dart';

extension StockUnitLabel on StockUnit {
  String label(BuildContext context) => context.l10n.stockUnitName(name);
}

extension MovementKindLabel on MovementKind {
  String label(BuildContext context) => context.l10n.movementKind(switch (this) {
        MovementKind.saleVoid => 'sale_void',
        _ => name,
      });
}

String rmOf(BuildContext context, int cents) =>
    'RM ${Money.format(cents, Localizations.localeOf(context).toLanguageTag())}';

/// "12 pcs" / "0.45 kg".
String qtyWithUnit(BuildContext context, int milli, StockUnit unit) => '${Qty.format(milli)} ${unit.label(context)}';

/// A quantity input (up to 3 decimals). Reports thousandths, or null when empty.
class QtyField extends StatefulWidget {
  const QtyField({
    required this.label,
    required this.onChanged,
    this.initial,
    this.unit,
    this.isRequired = false,
    this.hint,
    this.marginBottom = 16,
    super.key,
  });

  final String label;
  final ValueChanged<int?> onChanged;
  final int? initial;
  final StockUnit? unit;
  final bool isRequired;
  final String? hint;
  final double marginBottom;

  @override
  State<QtyField> createState() => _QtyFieldState();
}

class _QtyFieldState extends State<QtyField> {
  late final TextEditingController _c =
      TextEditingController(text: widget.initial == null ? '' : Qty.format(widget.initial!));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final unit = widget.unit;
    return CustomTextFormField(
      widget.label,
      isRequired: widget.isRequired,
      controller: _c,
      hintText: widget.hint ?? '0',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatter: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      textAlign: TextAlign.right,
      contentStyle: TextStyle(fontFamily: FontFamily.robotoMono.family),
      suffixIcon: unit == null
          ? null
          : SizedBox(width: 48, child: Center(child: Text(unit.label(context), style: Theme.of(context).textTheme.labelMedium))),
      autoValidateMode: AutovalidateMode.onUserInteraction,
      validator: (v) {
        final t = v?.trim() ?? '';
        if (t.isEmpty) return widget.isRequired ? l10n.validationRequired : null;
        final q = Qty.parse(t);
        if (q == null || (widget.isRequired && q == 0)) return l10n.validationAmount;
        return null;
      },
      marginBottom: widget.marginBottom,
      onChanged: (v) => widget.onChanged(v.trim().isEmpty ? null : Qty.parse(v)),
    );
  }
}

/// An item with its level against the warning level, and its value.
class StockItemTile extends StatelessWidget {
  const StockItemTile({required this.item, this.onTap, super.key});

  final InventoryItemModel item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final low = item.isLow;
    final muted = !item.isActive;
    // The bar fills at twice the warning level.
    final full = item.minLevel <= 0 ? 1 : item.minLevel * 2;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSizer.sp16, vertical: AppSizer.sp10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: Text(item.name,
                    style: textTheme.labelLarge?.copyWith(color: muted ? CustomColors.textDisabled : null)),
              ),
              if (low)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: AppSizer.sp6, vertical: AppSizer.sp2),
                  decoration: BoxDecoration(
                    color: CustomColors.surfaceCriticalSubdued,
                    borderRadius: BorderRadius.circular(AppSizer.sp4),
                  ),
                  child: Text(l10n.stockLowTag, style: textTheme.labelSmall?.copyWith(color: CustomColors.textCritcal)),
                ),
              SizedBox(width: AppSizer.sp8),
              Text(qtyWithUnit(context, item.qtyOnHand, item.unit),
                  style: textTheme.labelLarge?.copyWith(
                    fontFamily: FontFamily.robotoMono.family,
                    color: item.qtyOnHand < 0 ? CustomColors.textCritcal : null,
                  )),
            ]),
            SizedBox(height: AppSizer.sp6),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSizer.sp4),
              child: LinearProgressIndicator(
                value: (item.qtyOnHand / full).clamp(0, 1).toDouble(),
                minHeight: AppSizer.sp6,
                color: low ? CustomColors.textCritcal : CustomColors.textSuccess,
                backgroundColor: CustomColors.surfaceHovered,
              ),
            ),
            SizedBox(height: AppSizer.sp4),
            Text(
              '${rmOf(context, item.value)} · ${l10n.avgCostEach(rmOf(context, item.unitCostSen), item.unit.label(context))}',
              style: textTheme.labelSmall?.copyWith(color: CustomColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
