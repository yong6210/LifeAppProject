import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/services/schedule/logical_day.dart';

/// Current time. Tests override it to pin the date.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

const _dayStartKey = 'life_day_start_hour_v1';
const _routineRemindersKey = 'life_routine_reminders_enabled_v1';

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
