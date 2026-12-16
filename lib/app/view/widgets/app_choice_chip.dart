import 'package:flutter/material.dart';

import '../../utils/app_sizer.dart';
import '../../utils/constant.dart';

/// The app's one [ChoiceChip] style: primary fill with white bold text when
/// selected, primary text on the default background when not.
///
/// Use this instead of [ChoiceChip] directly. Don't style the label's
/// `Text`; the chip sets it.
class AppChoiceChip extends StatelessWidget {
  const AppChoiceChip({
    required this.label,
    required this.selected,
    this.onSelected,
    this.avatar,
    super.key,
  });

  final Widget label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final Widget? avatar;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : CustomColors.primaryColor;
    return ChoiceChip(
      label: label,
      avatar: avatar,
      selected: selected,
      onSelected: onSelected,
      selectedColor: CustomColors.primaryColor,
      checkmarkColor: Colors.white,
      iconTheme: IconThemeData(color: color, size: AppSizer.sp18),
      labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: AppSizer.sp18,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: color,
          ),
    );
  }
}
