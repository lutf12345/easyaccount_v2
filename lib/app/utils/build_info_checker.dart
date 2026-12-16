import 'dart:io';

import 'package:flutter/services.dart';
import 'package:logging/logging.dart';

class BuildInfoChecker {
  static final Logger _logger = Logger('BuildInfoChecker');

  static Future<Map<String, dynamic>?> getBuildInfo() async {
    if (Platform.isAndroid) {
      const MethodChannel _channel = MethodChannel('mxexchange/buildInfo');
      try {
        final Map<dynamic, dynamic>? buildInfo = await _channel
            .invokeMethod('getBuildInfo') as Map<dynamic, dynamic>?;

        if (buildInfo != null) {
          return Map<String, dynamic>.from(buildInfo);
        }
        return null;
      } catch (e) {
        _logger.warning('Failed to get build info: $e');
        return null;
      }
    } else {
      _logger.info('Build info is only available on Android');
      return null;
    }
  }

  /// Print build info to console/logs
  static Future<void> printBuildInfo() async {
    final buildInfo = await getBuildInfo();
    if (buildInfo != null) {
      _logger.info('=== Android Build Info ===');
      _logger.info('Flavor: ${buildInfo['flavor']}');
      _logger.info('Build Type: ${buildInfo['buildType']}');
      _logger.info('Application ID: ${buildInfo['applicationId']}');
      _logger.info('Version Name: ${buildInfo['versionName']}');
      _logger.info('Version Code: ${buildInfo['versionCode']}');
      _logger.info('Styles XML Path: ${buildInfo['stylesXmlPath']}');
      _logger.info('========================');
    } else {
      _logger.warning('Could not retrieve build info');
    }
  }

  /// Get navigation mode and edge-to-edge info
  static Future<Map<String, dynamic>?> getNavigationInfo() async {
    if (Platform.isAndroid) {
      const MethodChannel _channel = MethodChannel('mxexchange/buildInfo');
      try {
        final Map<dynamic, dynamic>? navInfo = await _channel
            .invokeMethod('getNavigationInfo') as Map<dynamic, dynamic>?;

        if (navInfo != null) {
          return Map<String, dynamic>.from(navInfo);
        }
        return null;
      } catch (e) {
        _logger.warning('Failed to get navigation info: $e');
        return null;
      }
    } else {
      _logger.info('Navigation info is only available on Android');
      return null;
    }
  }

  /// Print navigation info to console/logs
  static Future<void> printNavigationInfo() async {
    final navInfo = await getNavigationInfo();
    if (navInfo != null) {
      _logger.info('=== Navigation & Edge-to-Edge Info ===');
      _logger.info('Navigation Mode: ${navInfo['navigationMode']}');
      _logger.info('Is Gesture Navigation: ${navInfo['isGestureNavigation']}');
      _logger.info('Android SDK Version: ${navInfo['androidSdkVersion']}');
      _logger.info('Edge-to-Edge Applied: ${navInfo['edgeToEdgeApplied']}');
      _logger
          .info('decorFitsSystemWindows: ${navInfo['decorFitsSystemWindows']}');
      _logger.info('XML Opt-Out: ${navInfo['xmlOptOut']}');
      _logger.info('=====================================');

      // Show override status
      if (navInfo['xmlOptOut'] == true &&
          navInfo['edgeToEdgeApplied'] == true) {
        _logger.info(
            '✓ OVERRIDE DETECTED: XML opt-out was overridden programmatically');
      } else if (navInfo['xmlOptOut'] == true &&
          navInfo['edgeToEdgeApplied'] == false) {
        _logger.info('✓ XML opt-out is active (no override)');
      }
    } else {
      _logger.warning('Could not retrieve navigation info');
    }
  }

  /// Check if button navigation is enabled (not gesture navigation)
  static Future<bool> isButtonNavigationEnabled() async {
    if (Platform.isAndroid) {
      const MethodChannel _channel = MethodChannel('mxexchange/buildInfo');
      try {
        final bool? isButtonNav = await _channel
            .invokeMethod<bool>('isButtonNavigationEnabled');

        return isButtonNav ?? false;
      } catch (e) {
        _logger.warning('Failed to check button navigation: $e');
        return false;
      }
    } else {
      return false;
    }
  }
}
