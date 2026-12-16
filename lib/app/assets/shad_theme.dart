import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../utils/app_sizer.dart';
import '../utils/constant.dart';

/// Theme for the shadcn_ui widgets (selects, menus, switches, checkboxes,
/// radios), mapped onto the app's own colours and font so they sit beside
/// the Material widgets without looking foreign.
///
/// Read [theme] only inside `ScreenUtilPlusInit`'s builder, like `AppTheme`.
class AppShadTheme {
  AppShadTheme._();

  static ShadThemeData get theme => ShadThemeData(
        brightness: Brightness.light,
        colorScheme: const ShadSlateColorScheme.light(
          background: CustomColors.baseBackground,
          foreground: CustomColors.textDefault,
          card: CustomColors.surfaceDefault,
          cardForeground: CustomColors.textDefault,
          popover: CustomColors.surfaceDefault,
          popoverForeground: CustomColors.textDefault,
          primary: CustomColors.actionPrimaryDefault,
          primaryForeground: CustomColors.baseSurface,
          secondary: CustomColors.surfacePrimarySubdued,
          secondaryForeground: CustomColors.actionPrimaryDefault,
          muted: CustomColors.surfaceHovered,
          mutedForeground: CustomColors.textSecondary,
          accent: CustomColors.surfaceHovered,
          accentForeground: CustomColors.textDefault,
          destructive: CustomColors.textCritcal,
          destructiveForeground: CustomColors.baseSurface,
          border: CustomColors.grey30,
          input: CustomColors.grey30,
          ring: CustomColors.actionPrimaryDefault,
        ),
        textTheme: ShadTextTheme(family: FontFamily.roboto.family),
        radius: BorderRadius.circular(AppSizer.sp8),
      );
}
