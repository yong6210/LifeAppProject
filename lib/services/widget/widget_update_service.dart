import 'dart:io';

import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';

import 'package:life_app/features/today/daily_progress.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

/// The text lines the home screen widget shows, in the app's language.
class TodayWidgetLines {
  const TodayWidgetLines({
    required this.routines,
    required this.next,
    required this.streak,
  });

  final String routines;

  /// Next routine, "all done", or empty.
  final String next;

  /// Day streak, or empty below 2 days.
  final String streak;
}

/// Turns a [TodayWidgetSnapshot] into the widget's lines. Pure, so tests
/// can check the wording.
TodayWidgetLines todayWidgetLines(
  AppLocalizations l10n,
  TodayWidgetSnapshot snapshot,
) {
  final routines = snapshot.total == 0
      ? l10n.tr('life_widget_no_routines')
      : l10n.tr('life_widget_routines', {
          'done': '${snapshot.done}',
          'total': '${snapshot.total}',
        });
  final String next;
  if (snapshot.total > 0 && snapshot.done == snapshot.total) {
    next = l10n.tr('life_widget_all_done');
  } else if (snapshot.nextRoutine case final title?) {
    next = l10n.tr('life_widget_next', {'title': title});
  } else {
    next = '';
  }
  final streak = snapshot.streak >= 2
      ? l10n.tr('life_widget_streak', {'days': '${snapshot.streak}'})
      : '';
  return TodayWidgetLines(routines: routines, next: next, streak: streak);
}

class WidgetUpdateService {
  static const _appGroupId =
      'group.com.example.lifeapp.widgets'; // TODO: Replace with your App Group ID
  static const _iOSWidgetName = 'LifeAppWidgets';
  static const _androidWidgetName = 'LifeAppWidgetProvider';

  static Future<void> init() async {
    if (!Platform.isIOS && !Platform.isAndroid) {
      return;
    }
    try {
      await HomeWidget.setAppGroupId(_appGroupId);
    } on MissingPluginException {
      // Widget APIs are unavailable on some platforms.
    }
  }

  /// Writes today's routines, next routine and streak for the widget.
  /// [today] is the logical day the numbers belong to; the widget shows a
  /// "new day" line once that day is over.
  static Future<void> updateToday({
    required TodayWidgetSnapshot snapshot,
    required AppLocalizations l10n,
    required DateTime today,
    required int dayStartHour,
  }) async {
    if (!Platform.isIOS && !Platform.isAndroid) {
      return;
    }
    final lines = todayWidgetLines(l10n, snapshot);
    try {
      await HomeWidget.saveWidgetData<String>('today_routines', lines.routines);
      await HomeWidget.saveWidgetData<String>('today_next', lines.next);
      await HomeWidget.saveWidgetData<String>('today_streak', lines.streak);
      await HomeWidget.saveWidgetData<String>(
        'today_day',
        scheduleDateKey(today),
      );
      await HomeWidget.saveWidgetData<String>(
        'day_start_hour',
        '$dayStartHour',
      );
      await HomeWidget.saveWidgetData<String>(
        'new_day_title',
        l10n.tr('life_widget_new_day_title'),
      );
      await HomeWidget.saveWidgetData<String>(
        'new_day_body',
        l10n.tr('life_widget_new_day_body'),
      );
      await HomeWidget.updateWidget(
        iOSName: _iOSWidgetName,
        androidName: _androidWidgetName,
      );
    } on MissingPluginException {
      // Widget APIs are unavailable on some platforms.
    } on PlatformException {
      // No widget placed yet, or the platform refused; nothing to update.
    }
  }
}
