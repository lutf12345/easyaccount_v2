import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';

/// A shadcn_ui [ShadSwitch] themed for the app. A null [onChanged] disables it.
class AppSwitch extends StatelessWidget {
  const AppSwitch({required this.value, required this.onChanged, super.key});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => ShadSwitch(
        value: value,
        enabled: onChanged != null,
        onChanged: onChanged,
      );
}

/// A row with [title] (and optional [subtitle]) and an [AppSwitch] at the
/// end, in place of Material's `SwitchListTile`. Tapping the row toggles it.
class AppSwitchTile extends StatelessWidget {
  const AppSwitchTile({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.titleStyle,
    super.key,
  });

  final String title;
  final String? subtitle;
  final TextStyle? titleStyle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final enabled = onChanged != null;
    return InkWell(
      onTap: enabled ? () => onChanged!(!value) : null,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: AppSizer.sp8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                title,
                style: (titleStyle ?? textTheme.bodyMedium?.copyWith(fontSize: AppSizer.sp16))
                    ?.copyWith(color: enabled ? null : CustomColors.textDisabled),
              ),
              if (subtitle != null)
                Padding(
                  padding: EdgeInsets.only(top: AppSizer.sp4),
                  child: Text(subtitle!,
                      style: textTheme.bodySmall?.copyWith(color: CustomColors.textSecondary)),
                ),
            ]),
          ),
          SizedBox(width: AppSizer.sp12),
          AppSwitch(value: value, onChanged: onChanged),
        ]),
      ),
    );
  }
}

/// A shadcn_ui [ShadCheckbox] followed by [title], in place of Material's
/// `CheckboxListTile`. An optional [leading] icon sits before the box.
/// A null [onChanged] disables it.
class AppCheckboxTile extends StatelessWidget {
  const AppCheckboxTile({
    required this.title,
    required this.value,
    required this.onChanged,
    this.leading,
    this.titleStyle,
    super.key,
  });

  final String title;
  final TextStyle? titleStyle;
  final Widget? leading;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final style = titleStyle ?? Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: AppSizer.sp16);
    return InkWell(
      onTap: enabled ? () => onChanged!(!value) : null,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: AppSizer.sp8),
        child: Row(children: [
          if (leading != null) ...[leading!, SizedBox(width: AppSizer.sp12)],
          ShadCheckbox(value: value, enabled: enabled, onChanged: onChanged),
          SizedBox(width: AppSizer.sp12),
          Expanded(
            child: Text(
              title,
              style: style?.copyWith(color: enabled ? CustomColors.textDefault : CustomColors.textDisabled),
            ),
          ),
        ]),
      ),
    );
  }
}
