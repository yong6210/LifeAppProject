import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/services/schedule/logical_day.dart';

/// Small settings of the redesigned screens, kept in SharedPreferences and
/// carried in the encrypted backup with the routines.
abstract final class LifePreferences {
  static const dayStartHourKey = 'life_day_start_hour_v1';
  static const routineRemindersKey = 'life_routine_reminders_enabled_v1';

  /// JSON with the values that are set. Null when nothing was changed from
  /// the defaults.
  static Future<String?> exportRaw() async {
    final prefs = await SharedPreferences.getInstance();
    final data = <String, Object>{
      if (prefs.getInt(dayStartHourKey) case final hour?) 'dayStartHour': hour,
      if (prefs.getBool(routineRemindersKey) case final on?)
        'routineReminders': on,
    };
    if (data.isEmpty) return null;
    return json.encode(data);
  }

  /// Restores values written by [exportRaw]. Unknown or invalid values are
  /// ignored so an odd backup cannot break the app.
  static Future<void> importRaw(String raw) async {
    final Object? decoded;
    try {
      decoded = json.decode(raw);
    } on FormatException {
      return;
    }
    if (decoded is! Map) return;
    final prefs = await SharedPreferences.getInstance();
    final hour = decoded['dayStartHour'];
    if (hour is int && kDayStartHourChoices.contains(hour)) {
      await prefs.setInt(dayStartHourKey, hour);
    }
    final reminders = decoded['routineReminders'];
    if (reminders is bool) {
      await prefs.setBool(routineRemindersKey, reminders);
    }
  }
}
