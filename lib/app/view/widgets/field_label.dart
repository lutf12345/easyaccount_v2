import 'package:flutter/material.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:upsi_accounting/app/utils/app_sizer.dart';
import 'package:upsi_accounting/app/utils/constant.dart';
import 'package:upsi_accounting/l10n/l10n.dart';

class FieldLabel extends StatelessWidget {
  const FieldLabel(
    this.title, {
    super.key,
    this.isRequired,
    this.showOptional,
    this.titleStyle,
    this.fieldInfo,
  });

  final String title;
  final bool? isRequired;
  final bool? showOptional;
  final TextStyle? titleStyle;
  final VoidCallback? fieldInfo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isRequired ?? false)
          Padding(
            padding: EdgeInsets.only(top: AppSizer.sp2),
            child: Text(
              '* ',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: CustomColors.actionCriticalHovered,
              ),
            ),
          ),
        Flexible(
          child: RichText(
            text: TextSpan(
              text: title,
              style: titleStyle ?? theme.textTheme.labelLarge,
              children: [
                if (showOptional ?? false)
                  TextSpan(
                    text: ' (${context.l10n.optional})',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: CustomColors.grey50,
                    ),
                  ),
                if (fieldInfo != null)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: GestureDetector(
                      onTap: fieldInfo,
                      child: Icon(
                        Icons.chevron_right,
                        size: AppSizer.sp24,
                        color: CustomColors.iconsGrey,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class FieldLabelNew extends StatelessWidget {
  const FieldLabelNew(
    this.title, {
    super.key,
    this.isRequired,
    this.showOptional,
    this.titleStyle,
    this.starPadding,
  });

  final String title;
  final bool? isRequired;
  final bool? showOptional;
  final TextStyle? titleStyle;
  final EdgeInsetsGeometry? starPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isRequired ?? false)
          Transform.translate(
            offset: Offset(0, -0.5.sp),
            child: Padding(
              padding: starPadding ?? EdgeInsets.only(right: 2.sp),
              child: Text(
                '*',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: CustomColors.actionCriticalHovered,
                  fontSize: (theme.textTheme.bodyLarge?.fontSize ?? 16),
                  height: 1.0,
                ),
              ),
            ),
          ),
        Flexible(
          child: RichText(
            text: TextSpan(
              text: title,
              style: titleStyle ?? theme.textTheme.labelLarge,
              children: <TextSpan>[
                if (showOptional ?? false)
                  TextSpan(
                    text: ' (${context.l10n.optional})',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: CustomColors.grey50,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
