import 'package:flutter/material.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';

import '../../l10n/l10n.dart';
import '../assets/theme.dart';
import '../utils/responsive.dart';
import 'auth/auth_gate.dart';

class App extends StatelessWidget {
  const App({this.home = const AuthGate(), super.key});

  /// Root screen. Tests pass a page directly to skip sign-in.
  final Widget home;

  // ScreenUtilPlusInit must sit above MaterialApp: AppTheme reads AppSizer,
  // which is only correct once the screen size is known.
  @override
  Widget build(BuildContext context) => ScreenUtilPlusInit(
        designSize: Responsive.designSize,
        minTextAdapt: true,
        splitScreenMode: true,
        fontSizeResolver: Responsive.fontSizeResolver,
        builder: (context, _) => ValueListenableBuilder<Locale?>(
          valueListenable: localeController,
          builder: (context, locale, _) => MaterialApp(
            onGenerateTitle: (context) => context.l10n.appTitle,
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.defaultTheme,
            home: home,
          ),
        ),
      );
}
