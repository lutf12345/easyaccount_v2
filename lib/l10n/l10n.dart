import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';

import 'gen/app_localizations.dart';

export 'gen/app_localizations.dart';

/// Shorthand for `AppLocalizations.of(context)`:
///   Text(context.l10n.dashboardTitle)
extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// Holds the user's chosen locale. `null` follows the device language,
/// falling back to English when the device language isn't supported.
///
/// Switch at runtime with: `localeController.value = const Locale('ms');`
/// Not persisted yet: it resets to the device language on restart.
final ValueNotifier<Locale?> localeController = ValueNotifier<Locale?>(null);

/// Context-free strings for code without a `BuildContext` (ViewModels,
/// repositories): `S.current.errorGeneric`.
///
/// Inside widgets prefer `context.l10n`, which rebuilds on locale change.
class S {
  S._();

  static AppLocalizations get current => lookupAppLocalizations(_resolveLocale());

  static Locale _resolveLocale() {
    final chosen = localeController.value;
    final candidates = [
      if (chosen != null) chosen,
      PlatformDispatcher.instance.locale,
    ];
    for (final locale in candidates) {
      final supported = AppLocalizations.supportedLocales
          .any((l) => l.languageCode == locale.languageCode);
      if (supported) return Locale(locale.languageCode);
    }
    return const Locale('en');
  }
}
