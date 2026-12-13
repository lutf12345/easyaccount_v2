import 'package:flutter/material.dart';

/// eazyAccounting design tokens (PRD section 5).
abstract final class BBColors {
  static const charcoal = Color(0xFF171717); // primary
  static const orange = Color(0xFFF97316); // secondary / accent
  static const background = Color(0xFFF8FAFC);
  static const card = Color(0xFFFFFFFF);
  static const success = Color(0xFF16A34A);
  static const warning = Color(0xFFD97706);
  static const error = Color(0xFFDC2626);
  static const border = Color(0xFFE2E8F0);
  static const muted = Color(0xFF64748B);
}

/// Layout breakpoints shared by the shell and responsive screens.
abstract final class Breakpoints {
  /// Below this width: phone layout with bottom navigation.
  static const compact = 600.0;

  /// At or above this width: full sidebar.
  static const expanded = 1024.0;
}

ThemeData buildEazyAccountingTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: BBColors.orange,
    primary: BBColors.charcoal,
    onPrimary: Colors.white,
    secondary: BBColors.orange,
    onSecondary: Colors.white,
    surface: BBColors.card,
    error: BBColors.error,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: BBColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: BBColors.card,
      foregroundColor: BBColors.charcoal,
      elevation: 0,
      scrolledUnderElevation: 1,
    ),
    cardTheme: CardThemeData(
      color: BBColors.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: BBColors.border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: BBColors.orange,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 48), // touch-friendly
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      filled: true,
      fillColor: BBColors.card,
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: BBColors.charcoal,
      selectedIconTheme: IconThemeData(color: BBColors.orange),
      unselectedIconTheme: IconThemeData(color: Colors.white70),
      selectedLabelTextStyle: TextStyle(color: Colors.white),
      unselectedLabelTextStyle: TextStyle(color: Colors.white70),
      indicatorColor: Color(0x33F97316),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: BBColors.card,
      indicatorColor: Color(0x33F97316),
    ),
  );
}
