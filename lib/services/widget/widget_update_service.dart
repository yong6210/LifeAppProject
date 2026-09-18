import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import 'package:life_app/providers/session_providers.dart';

class WidgetUpdateService {
  static const _appGroupId = 'group.com.ymcompany.lifeapp';
  static const _iOSWidgetKinds = <String>[
    // Current widget kind in Swift.
    'LifeAppWidget',
    // Legacy name fallback to avoid breaking older local configs.
    'LifeAppWidgets',
  ];
  // Flavors change the application ID, but not the Kotlin provider package.
  static const _androidWidgetName =
      'com.ymcompany.lifeapp.LifeAppWidgetProvider';
  static bool _initialized = false;
  static bool _updatesEnabled = true;

  static Future<void> init() async {
    if ((!Platform.isIOS && !Platform.isAndroid) ||
        !_updatesEnabled ||
        _initialized) {
      return;
    }
    try {
      await HomeWidget.setAppGroupId(_appGroupId);
      _initialized = true;
    } on MissingPluginException {
      _disableUpdates('missing_plugin_on_init');
    } on PlatformException catch (error) {
      _disableUpdates('platform_exception_on_init', error);
    }
  }

  static Future<void> updateWidget(TodaySummary summary) async {
    if ((!Platform.isIOS && !Platform.isAndroid) || !_updatesEnabled) {
      return;
    }
    if (!_initialized) {
      await init();
      if (!_updatesEnabled) {
        return;
      }
    }

    try {
      await HomeWidget.saveWidgetData<String>(
        'today_focus',
        '${summary.focus}m',
      );
      await HomeWidget.saveWidgetData<String>(
        'today_workout',
        '${summary.workout}m',
      );
      await HomeWidget.saveWidgetData<String>(
        'today_sleep',
        '${summary.sleep}h',
      );

      final updated = await _dispatchUpdate();
      if (updated == false) {
        _disableUpdates('widget_update_returned_false');
      }
    } on MissingPluginException {
      _disableUpdates('missing_plugin_on_update');
    } on PlatformException catch (error) {
      _disableUpdates('platform_exception_on_update', error);
    }
  }

  /// Clearing uses the plugin directly: a failed refresh must not skip erasure.
  static Future<void> clearForDeletion() async {
    if (!Platform.isIOS && !Platform.isAndroid) return;
    await HomeWidget.setAppGroupId(_appGroupId);
    for (final key in ['today_focus', 'today_workout', 'today_sleep']) {
      if (await HomeWidget.saveWidgetData<String>(key, null) == false) {
        throw StateError('Widget data deletion failed');
      }
      if (await HomeWidget.getWidgetData<String>(key) != null) {
        throw StateError('Widget data remains');
      }
    }
    // Data verification is separate from whether a widget is installed.
    await _dispatchUpdate();
  }

  static Future<bool?> _dispatchUpdate() async {
    if (Platform.isIOS) {
      for (final kind in _iOSWidgetKinds) {
        final result = await HomeWidget.updateWidget(iOSName: kind);
        if (result != false) {
          return true;
        }
      }
      return false;
    }

    return HomeWidget.updateWidget(qualifiedAndroidName: _androidWidgetName);
  }

  static void _disableUpdates(String reason, [Object? error]) {
    if (!_updatesEnabled) {
      return;
    }
    _updatesEnabled = false;
    debugPrint(
        'WidgetUpdateService disabled ($reason)${error == null ? '' : ': $error'}');
  }
}
