import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:upsi_accounting/app/utils/app_sizer.dart';
import 'package:upsi_accounting/app/utils/constant.dart';

/// App-wide theme. Every font size goes through [AppSizer] so text scales
/// from phone to tablet (see `Responsive.fontSizeResolver`).
///
/// Read [defaultTheme] only inside `ScreenUtilPlusInit`'s builder: the
/// `AppSizer` values are computed on first access.
class AppTheme {
  static InputBorder? getDefaultInputBorder() {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSizer.sp8),
      borderSide: const BorderSide(
        color: CustomColors.grey30,
      ),
    );
  }

  static InputBorder? getErrorInputBorder() {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSizer.sp8),
      borderSide: const BorderSide(color: CustomColors.deepError),
    );
  }

  static ThemeData defaultTheme = ThemeData(
    useMaterial3: false,
    scaffoldBackgroundColor: CustomColors.baseBackground,
    // Every automatic AppBar back button uses the iOS chevron, on all platforms.
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (context) => const Icon(CupertinoIcons.back),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: CustomColors.primaryColor,
      elevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: FontFamily.roboto.family,
        fontSize: AppSizer.sp18,
        fontWeight: FontWeight.w700,
        color: CustomColors.baseSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: CustomColors.surfaceDefault,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizer.sp12),
        side: const BorderSide(color: CustomColors.borderDefaultSub),
      ),
    ),
    dividerColor: CustomColors.dividerColor,
    colorScheme: ColorScheme.fromSwatch(
      accentColor: CustomColors.primaryColor,
    ),
    fontFamily: FontFamily.roboto.family,
    primaryColor: CustomColors.primaryColor,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: CustomColors.primaryColor,
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      contentPadding: EdgeInsets.symmetric(
        vertical: AppSizer.sp16,
      ),
      fillColor: Colors.white,
      border: getDefaultInputBorder(),
      enabledBorder: getDefaultInputBorder(),
      focusedBorder: getDefaultInputBorder(),
      focusedErrorBorder: getErrorInputBorder(),
      errorBorder: getErrorInputBorder(),
      errorMaxLines: 10,
    ),
    // M2 popup items default to titleMedium, which is oversized here.
    popupMenuTheme: PopupMenuThemeData(
      textStyle: TextStyle(
        fontSize: AppSizer.sp16,
        fontWeight: FontWeight.w400,
        color: CustomColors.baseText,
      ),
    ),
    // Primary-filled buttons (e.g. Charge, Record expense) everywhere.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: CustomColors.primaryColor,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizer.sp8),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        textStyle: WidgetStateProperty.all<TextStyle>(
          TextStyle(
            fontSize: AppSizer.sp16,
          ),
        ),
      ),
    ),
    // `height` is a line-height multiplier, so it stays unscaled.
    textTheme: ThemeData.light().textTheme.copyWith(
          displayLarge: TextStyle(
            fontSize: AppSizer.sp48,
            fontWeight: FontWeight.w900,
            color: Colors.black,
            letterSpacing: 0,
          ),
          displayMedium: TextStyle(
            fontSize: AppSizer.sp24,
            fontWeight: FontWeight.w900,
            color: Colors.black,
            letterSpacing: 0,
          ),
          bodyLarge: TextStyle(
            fontSize: AppSizer.sp20,
            fontWeight: FontWeight.w900,
            color: Colors.black,
            letterSpacing: 0,
          ),
          bodyMedium: TextStyle(
            fontSize: AppSizer.sp16,
            fontWeight: FontWeight.bold,
            color: Colors.black,
            letterSpacing: 0,
          ),
          bodySmall: TextStyle(
            fontSize: AppSizer.sp14,
            color: Colors.black,
            letterSpacing: 0,
          ),
          labelSmall: TextStyle(
            fontSize: AppSizer.sp12,
            color: Colors.black,
            letterSpacing: 0,
          ),
          labelMedium: TextStyle(
            fontSize: AppSizer.sp14,
            color: Colors.black,
            fontWeight: FontWeight.w400,
            height: 1.3,
          ),
          labelLarge: TextStyle(
            fontSize: AppSizer.sp16,
            color: CustomColors.baseText,
            letterSpacing: 0,
            height: 1.3,
            fontWeight: FontWeight.w400,
          ),
          titleLarge: TextStyle(
            fontSize: AppSizer.sp32,
            color: CustomColors.baseText,
            letterSpacing: 0,
            fontWeight: FontWeight.bold,
          ),
          titleMedium: TextStyle(
            fontSize: AppSizer.sp24,
            color: CustomColors.baseText,
            letterSpacing: 0,
            fontWeight: FontWeight.w700,
          ),
          titleSmall: TextStyle(
            fontSize: AppSizer.sp20,
            color: CustomColors.baseText,
            letterSpacing: 0,
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
        ),
  );
}
