import 'package:flutter/material.dart';

import '../../../../l10n/l10n.dart';
import '../../../utils/app_sizer.dart';
import '../../../utils/constant.dart';

class SummaryCard extends StatelessWidget {
  const SummaryCard({
    required this.label,
    required this.amount,
    required this.icon,
    this.accentColor = CustomColors.iconPrimary,
    this.accentSurface = CustomColors.surfacePrimarySubdued,
    this.highlighted = false,
    this.footnote,
    super.key,
  });

  final String label;

  /// In sen.
  final int amount;
  final IconData icon;
  final Color accentColor;
  final Color accentSurface;

  /// Primary-filled card for the headline figure (balance).
  final bool highlighted;

  /// Small line under the amount, e.g. yesterday's figure.
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final labelColor = highlighted
        ? CustomColors.surfacePrimaryDefault
        : CustomColors.textSecondary;
    final amountColor =
        highlighted ? CustomColors.baseSurface : CustomColors.textDefault;

    return Card(
      color: highlighted ? CustomColors.actionPrimaryDefault : null,
      shape: highlighted
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSizer.sp12))
          : null,
      child: Padding(
        padding: EdgeInsets.all(AppSizer.sp16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(AppSizer.sp6),
                  decoration: BoxDecoration(
                    color: highlighted
                        ? CustomColors.baseSurface.withValues(alpha: 0.15)
                        : accentSurface,
                    borderRadius: BorderRadius.circular(AppSizer.sp8),
                  ),
                  child: Icon(
                    icon,
                    size: AppSizer.sp18,
                    color: highlighted ? CustomColors.baseSurface : accentColor,
                  ),
                ),
                SizedBox(width: AppSizer.sp8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelLarge?.copyWith(
                      color: labelColor,
                      fontSize: AppSizer.sp14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: AppSizer.sp12),
            // Scale down rather than wrap when a large figure doesn't fit.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                context.l10n.amount(amount / 100),
                maxLines: 1,
                style: textTheme.titleMedium?.copyWith(
                  color: amountColor,
                  fontSize: highlighted ? AppSizer.sp28 : AppSizer.sp20,
                  fontFamily: FontFamily.robotoMono.family,
                ),
              ),
            ),
            if (footnote case final note?)
              Padding(
                padding: EdgeInsets.only(top: AppSizer.sp4),
                child: Text(note,
                    style: textTheme.labelMedium?.copyWith(color: labelColor)),
              ),
          ],
        ),
      ),
    );
  }
}
