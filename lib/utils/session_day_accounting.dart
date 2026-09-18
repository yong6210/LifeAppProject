import 'dart:convert';

import 'package:life_app/models/session.dart';

String civilDayKey(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Split a continuous, active interval at local calendar midnights.
void addActiveSecondsByDay(Map<String, int> days, DateTime start, int seconds) {
  var cursor = start.toLocal();
  var remaining = seconds;
  while (remaining > 0) {
    final midnight = DateTime(cursor.year, cursor.month, cursor.day + 1);
    final untilMidnight =
        (midnight.difference(cursor).inMicroseconds / 1000000).ceil();
    final count = remaining < untilMidnight ? remaining : untilMidnight;
    final key = civilDayKey(cursor);
    days[key] = (days[key] ?? 0) + count;
    remaining -= count;
    cursor = midnight;
  }
}

/// Allocate the existing whole-minute session total without losing minutes at
/// midnight. Leftover minutes go to the largest seconds remainder, then the
/// earlier date on ties. Exact day seconds remain stored on the session.
Map<DateTime, int> sessionMinutesByDay(Session session) {
  final raw = session.activeDaySecondsJson;
  if (raw != null) {
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final seconds = <DateTime, int>{};
      for (final entry in decoded.entries) {
        final date = DateTime.parse(entry.key);
        if (civilDayKey(date) != entry.key ||
            entry.value is! int ||
            (entry.value as int) < 0) {
          throw const FormatException('Invalid day allocation');
        }
        seconds[date] = entry.value as int;
      }
      if (seconds.isNotEmpty &&
          seconds.values.fold(0, (a, b) => a + b) == session.durationSeconds) {
        final minutes = seconds.map((day, value) => MapEntry(day, value ~/ 60));
        var left = session.durationSeconds ~/ 60 -
            minutes.values.fold(0, (a, b) => a + b);
        final ranked = seconds.keys.toList()
          ..sort((a, b) {
            final remainder = (seconds[b]! % 60).compareTo(seconds[a]! % 60);
            return remainder != 0 ? remainder : a.compareTo(b);
          });
        for (final day in ranked) {
          if (left-- <= 0) break;
          minutes[day] = minutes[day]! + 1;
        }
        return minutes;
      }
    } on FormatException {
      // Never invent historical pause placement from start/end timestamps.
    } on TypeError {
      // Old or malformed allocation: retain the historical start-day rule.
    }
  }
  return {session.localDate: session.durationSeconds ~/ 60};
}
