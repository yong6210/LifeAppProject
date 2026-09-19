import 'package:life_app/services/schedule/schedule_models.dart';

class DayScheduleItem {
  const DayScheduleItem(this.entry, this.start, this.end);
  final ScheduleEntry entry;
  final DateTime start;
  final DateTime end;
}

/// Projects local recurring schedules into a visible time window without
/// rewriting the source schedule or assuming that an elapsed plan was done.
List<DayScheduleItem> scheduleInWindow(
  List<ScheduleEntry> entries,
  DateTime from,
  DateTime until,
) {
  final result = <DayScheduleItem>[];
  for (final entry in entries) {
    final start = entry.startTime.toLocal();
    final end = entry.endTime.toLocal();
    final duration = end.difference(start);
    if (duration <= Duration.zero) continue;
    if (entry.repeatRule == ScheduleRepeatRule.none) {
      if (start.isBefore(until) && end.isAfter(from)) {
        result.add(DayScheduleItem(entry, start, end));
      }
      continue;
    }
    var date = DateTime(from.year, from.month, from.day - duration.inDays - 1);
    while (date.isBefore(until)) {
      final occurrence =
          DateTime(date.year, date.month, date.day, start.hour, start.minute);
      final weekday = date.weekday <= DateTime.friday;
      final matches = switch (entry.repeatRule) {
        ScheduleRepeatRule.daily => true,
        ScheduleRepeatRule.weekdays => weekday,
        ScheduleRepeatRule.weekend => !weekday,
        ScheduleRepeatRule.none => false,
      };
      final occurrenceEnd = occurrence.add(duration);
      if (matches &&
          !occurrence.isBefore(start) &&
          occurrence.isBefore(until) &&
          occurrenceEnd.isAfter(from)) {
        result.add(DayScheduleItem(entry, occurrence, occurrenceEnd));
      }
      date = DateTime(date.year, date.month, date.day + 1);
    }
  }
  result.sort((a, b) => a.start.compareTo(b.start));
  return result;
}
