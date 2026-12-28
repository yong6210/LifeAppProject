import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/providers/journal_providers.dart';

import 'package:life_app/services/notification_service.dart';

import 'package:life_app/services/schedule/life_preferences.dart';
import 'package:life_app/services/schedule/logical_day.dart';

/// Current time. Tests override it to pin the date.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

const _dayStartKey = LifePreferences.dayStartHourKey;
const _routineRemindersKey = LifePreferences.routineRemindersKey;

/// Hour at which a new day starts (0, 4 or 6). Defaults to 4 AM.
final dayStartHourProvider = NotifierProvider<DayStartHourController, int>(
  DayStartHourController.new,
);

class DayStartHourController extends Notifier<int> {
  @override
  int build() {
    Future<void>.microtask(_load);
    return kDefaultDayStartHour;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getInt(_dayStartKey);
    if (saved != null && kDayStartHourChoices.contains(saved)) {
      state = saved;
    }
  }

  Future<void> set(int hour) async {
    if (!kDayStartHourChoices.contains(hour)) return;
    state = hour;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_dayStartKey, hour);
    // A new day start can move a journal line onto today (or off it), so
    // the close-the-day reminder is worked out again with the new hour.
    unawaited(
      ref.read(closeDayReminderSyncProvider)().catchError((Object _) {}),
    );
  }
}

/// Whether routine and to-do reminders are on. Turning it off cancels the
/// scheduled notifications without touching each routine's own setting.
final routineRemindersEnabledProvider =
    NotifierProvider<RoutineRemindersEnabledController, bool>(
      RoutineRemindersEnabledController.new,
    );

class RoutineRemindersEnabledController extends Notifier<bool> {
  @override
  bool build() {
    Future<void>.microtask(_load);
    return true;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool(_routineRemindersKey);
    if (saved != null) state = saved;
  }

  Future<void> set(bool enabled) async {
    state = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_routineRemindersKey, enabled);
  }
}

/// The app's current day, taking the day start hour into account. Screens
/// that stay open across the change of day refresh it on their own.
final logicalTodayProvider = Provider<DateTime>((ref) {
  final now = ref.watch(clockProvider)();
  final startHour = ref.watch(dayStartHourProvider);
  return logicalDay(now, startHour);
});

/// Bottom tab currently shown: 0 Today, 1 Routines, 2 Record, 3 Me.
final appShellTabProvider = NotifierProvider<AppShellTabController, int>(
  AppShellTabController.new,
);

class AppShellTabController extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) => state = index;
}

/// Schedules and cancels the "timer finished" notification for a routine
/// timer, so the user hears about it even when the app is in the
/// background. Tests replace it.
class RoutineTimerAlerts {
  const RoutineTimerAlerts({required this.schedule, required this.cancel});

  final Future<void> Function(DateTime at, String title, String body) schedule;
  final Future<void> Function() cancel;
}

/// Notification id for the routine timer, outside the ranges used by the
/// focus timer, journal and routine reminders.
const int kRoutineTimerNotificationId = 4401;

final routineTimerAlertsProvider = Provider<RoutineTimerAlerts>((ref) {
  return RoutineTimerAlerts(
    schedule: (at, title, body) => NotificationService.scheduleTimerEnd(
      id: kRoutineTimerNotificationId,
      title: title,
      body: body,
      scheduledAt: at,
    ),
    cancel: () =>
        NotificationService.cancelNotification(kRoutineTimerNotificationId),
  );
});
