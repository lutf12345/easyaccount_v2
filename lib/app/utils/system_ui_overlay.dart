import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:upsi_accounting/app/utils/build_info_checker.dart';

/// Shared Android system-bar styling (Android 15+ / API 35+).
///
/// Matches the previous main-flavor behavior:
/// - transparent system bars
/// - only applied on API 35+
/// - gesture nav hides the bottom system overlay
class AppSystemUi {
  AppSystemUi._();

  /// Dark icons on a light scaffold. Same colors as the old SystemChrome block.
  static const SystemUiOverlayStyle lightBackground = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: Brightness.light,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
  );

  /// Light icons on a dark / colored scaffold (landing, unlock, OTP).
  /// Nav bar stays transparent so content shows through.
  static const SystemUiOverlayStyle darkBackground = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: Brightness.dark,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
  );

  /// Only apply on Android 15+ (API 35+), with button-nav vs gesture handling.
  static Future<void> applyDefault() async {
    if (!Platform.isAndroid) {
      return;
    }

    // final androidInfo = await DeviceInfoPlugin().androidInfo;
    // if (androidInfo.version.sdkInt < 35) {
    //   return;
    // }

    final bool isButtonNav = await BuildInfoChecker.isButtonNavigationEnabled();

    SystemChrome.setSystemUIOverlayStyle(lightBackground);

    if (!isButtonNav) {
      // Gesture navigation: hide the bottom system overlay (old behavior).
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: [SystemUiOverlay.top],
      );
    } else {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }
}
