import 'package:flutter/material.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../l10n/l10n.dart';
import '../assets/shad_theme.dart';
import '../assets/theme.dart';
import '../utils/constant.dart';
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
          // ShadApp.custom provides the shadcn_ui theme for its widgets
          // (selects, menus, switches) while the app stays a MaterialApp.
          builder: (context, locale, _) => ShadApp.custom(
            theme: AppShadTheme.theme,
            appBuilder: (context) => MaterialApp(
              onGenerateTitle: (context) => context.l10n.appTitle,
              locale: locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: AppTheme.defaultTheme,
              home: home,
              builder: (context, child) => ShadAppBuilder(
                backgroundColor: CustomColors.baseBackground,
                child: child,
              ),
            ),
          ),
        ),
      );
}
