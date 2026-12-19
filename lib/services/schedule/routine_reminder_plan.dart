import 'package:life_app/services/schedule/schedule_models.dart';

/// One local notification to schedule for a to-do or routine.
class RoutineReminder {
  const RoutineReminder({
    required this.id,
    required this.entryId,
    required this.title,
    required this.firstFireAt,
    required this.repeat,
  });

  /// Notification id, inside [RoutineReminderPlan.idRangeStart] and
  /// [RoutineReminderPlan.idRangeEnd].
  final int id;
  final String entryId;
  final String title;

  /// Local time of the first notification.
  final DateTime firstFireAt;

  final RoutineReminderRepeat repeat;
}

enum RoutineReminderRepeat {
  /// Fires once.
  once,

  /// Fires every day at the same time.
  daily,

  /// Fires every week on the same weekday and time.
  weekly,
}

/// Turns the saved to-dos and routines into the local notifications that
/// should be pending. Kept free of plugin code so it can be unit tested.
class RoutineReminderPlan {
  RoutineReminderPlan._();

  static const int idRangeStart = 50000;
  static const int idRangeEnd = 59999;

  /// iOS keeps at most 64 pending notifications per app, shared with the
  /// timer, sleep and journal reminders, so routines get at most this many.
  static const int maxReminders = 40;

  static List<RoutineReminder> build(
    List<ScheduleEntry> entries, {
    required DateTime now,
  }) {
    final reminders = <RoutineReminder>[];
    final sorted = [...entries]
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    var nextId = idRangeStart;

    void add(ScheduleEntry entry, DateTime at, RoutineReminderRepeat repeat) {
      if (reminders.length >= maxReminders || nextId > idRangeEnd) return;
      reminders.add(
        RoutineReminder(
          id: nextId++,
          entryId: entry.id,
          title: entry.title,
          firstFireAt: at,
          repeat: repeat,
        ),
      );
    }

    for (final entry in sorted) {
      switch (entry.repeatRule) {
        case ScheduleRepeatRule.none:
          final start = entry.startTime.toLocal();
          if (!entry.isCompleted && start.isAfter(now)) {
            add(entry, start, RoutineReminderRepeat.once);
          }
        case ScheduleRepeatRule.daily:
          add(entry, _nextOccurrence(entry, now), RoutineReminderRepeat.daily);
        case ScheduleRepeatRule.weekdays:
        case ScheduleRepeatRule.weekend:
          // One weekly notification per scheduled weekday.
          final days = entry.repeatRule == ScheduleRepeatRule.weekdays
              ? const [1, 2, 3, 4, 5]
              : const [6, 7];
          for (final weekday in days) {
            add(
              entry,
              _nextOnWeekday(entry, weekday, now),
              RoutineReminderRepeat.weekly,
            );
          }
      }
    }
    return reminders;
  }

  /// Next time of day of [entry] that is after [now] and on or after the
  /// entry's first day.
  static DateTime _nextOccurrence(ScheduleEntry entry, DateTime now) {
    var day = DateTime(now.year, now.month, now.day);
    for (var i = 0; i < 8; i++) {
      final candidate = entry.occurrenceOn(day).start;
      if (entry.occursOn(day) && candidate.isAfter(now)) return candidate;
      day = DateTime(day.year, day.month, day.day + 1);
    }
    return entry.occurrenceOn(day).start;
  }

  static DateTime _nextOnWeekday(
    ScheduleEntry entry,
    int weekday,
    DateTime now,
  ) {
    var day = DateTime(now.year, now.month, now.day);
    final firstDay = DateTime(
      entry.startTime.toLocal().year,
      entry.startTime.toLocal().month,
      entry.startTime.toLocal().day,
    );
    if (day.isBefore(firstDay)) day = firstDay;
    for (var i = 0; i < 15; i++) {
      final candidate = entry.occurrenceOn(day).start;
      if (day.weekday == weekday && candidate.isAfter(now)) return candidate;
      day = DateTime(day.year, day.month, day.day + 1);
    }
    return entry.occurrenceOn(day).start;
  }
}
