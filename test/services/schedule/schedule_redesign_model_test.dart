import 'package:flutter_test/flutter_test.dart';

import 'package:life_app/services/schedule/logical_day.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

ScheduleEntry _routine({
  ScheduleRepeatRule rule = ScheduleRepeatRule.daily,
  List<int> weekdays = const [],
  Set<String> done = const {},
  DateTime? start,
}) {
  final s = start ?? DateTime(2026, 12, 1, 8);
  return ScheduleEntry(
    id: 'r',
    title: 'Dishes',
    startTime: s,
    endTime: s.add(const Duration(minutes: 30)),
    routineId: 'custom_manual',
    repeatRule: rule,
    weekdays: weekdays,
    completedDates: done,
  );
}

void main() {
  group('logicalDay', () {
    test('before the day start hour counts as the previous day', () {
      expect(
        logicalDay(DateTime(2026, 12, 20, 2, 30), 4),
        DateTime(2026, 12, 19),
      );
      expect(logicalDay(DateTime(2026, 12, 20, 4), 4), DateTime(2026, 12, 20));
      expect(
        logicalDay(DateTime(2026, 12, 20, 0, 10), 0),
        DateTime(2026, 12, 20),
      );
    });

    test('works across a month boundary', () {
      expect(logicalDay(DateTime(2027, 1, 1, 3), 4), DateTime(2026, 12, 31));
    });

    test('startOfWeek returns Monday', () {
      expect(startOfWeek(DateTime(2026, 12, 19)), DateTime(2026, 12, 14));
      expect(startOfWeek(DateTime(2026, 12, 14)), DateTime(2026, 12, 14));
      expect(startOfWeek(DateTime(2026, 12, 20)), DateTime(2026, 12, 14));
    });
  });

  group('custom weekdays', () {
    test('occurs only on the chosen days', () {
      final entry = _routine(
        rule: ScheduleRepeatRule.custom,
        weekdays: const [3, 6],
      );
      expect(entry.occursOn(DateTime(2026, 12, 16)), isTrue); // Wed
      expect(entry.occursOn(DateTime(2026, 12, 19)), isTrue); // Sat
      expect(entry.occursOn(DateTime(2026, 12, 18)), isFalse); // Fri
    });

    test('streak skips days that are not scheduled', () {
      final entry = _routine(
        rule: ScheduleRepeatRule.custom,
        weekdays: const [3, 6],
        done: {'2026-12-12', '2026-12-16'},
      );
      // Saturday the 19th is not done yet, so the streak counts back from
      // Wednesday the 16th.
      expect(entry.streakAsOf(DateTime(2026, 12, 19)), 2);
    });

    test('weekdays are cleaned and sorted', () {
      final entry = _routine(
        rule: ScheduleRepeatRule.custom,
        weekdays: const [6, 3, 3, 9, 0],
      );
      expect(entry.weekdays, [3, 6]);
    });
  });

  group('JSON', () {
    test('round-trips the new fields', () {
      final entry =
          _routine(
            rule: ScheduleRepeatRule.custom,
            weekdays: const [1, 4],
          ).copyWith(
            timeSlot: ScheduleTimeSlot.night,
            reminderEnabled: false,
            archived: true,
            timerMinutes: 25,
          );
      final restored = ScheduleEntry.fromJson(entry.toJson());
      expect(restored.repeatRule, ScheduleRepeatRule.custom);
      expect(restored.weekdays, [1, 4]);
      expect(restored.timeSlot, ScheduleTimeSlot.night);
      expect(restored.reminderEnabled, isFalse);
      expect(restored.archived, isTrue);
      expect(restored.timerMinutes, 25);
      expect(restored.hasDueDate, isTrue);
    });

    test('entries saved before the redesign get safe defaults', () {
      final restored = ScheduleEntry.fromJson({
        'id': 'old',
        'startTime': DateTime(2026, 3, 1, 19, 30).toIso8601String(),
        'endTime': DateTime(2026, 3, 1, 20).toIso8601String(),
        'title': 'Old one',
        'routineId': 'focus',
        'repeatRule': 'weekdays',
      });
      expect(restored.timeSlot, ScheduleTimeSlot.evening);
      expect(restored.reminderEnabled, isTrue);
      expect(restored.archived, isFalse);
      expect(restored.timerMinutes, isNull);
      expect(restored.weekdays, isEmpty);
      expect(restored.repeatWeekdays, [1, 2, 3, 4, 5]);
    });

    test('an unknown repeat rule falls back to a one-off', () {
      final restored = ScheduleEntry.fromJson({
        'id': 'x',
        'startTime': DateTime(2026, 3, 1, 9).toIso8601String(),
        'endTime': DateTime(2026, 3, 1, 10).toIso8601String(),
        'title': 'X',
        'routineId': 'custom_manual',
        'repeatRule': 'monthly',
      });
      expect(restored.repeatRule, ScheduleRepeatRule.none);
    });
  });

  group('time slot from hour', () {
    test('maps hours to parts of the day', () {
      expect(ScheduleTimeSlot.fromHour(7), ScheduleTimeSlot.morning);
      expect(ScheduleTimeSlot.fromHour(12), ScheduleTimeSlot.day);
      expect(ScheduleTimeSlot.fromHour(18), ScheduleTimeSlot.evening);
      expect(ScheduleTimeSlot.fromHour(23), ScheduleTimeSlot.night);
      expect(ScheduleTimeSlot.fromHour(2), ScheduleTimeSlot.night);
    });
  });

  group('history stats', () {
    test('best streak keeps the longest run', () {
      final entry = _routine(
        done: {
          '2026-12-01',
          '2026-12-02',
          '2026-12-03',
          '2026-12-05',
          '2026-12-06',
        },
      );
      expect(entry.bestStreakAsOf(DateTime(2026, 12, 10)), 3);
    });

    test('an unchecked today does not end the best run', () {
      final entry = _routine(
        start: DateTime(2026, 12, 17, 8),
        done: {'2026-12-17', '2026-12-18'},
      );
      expect(entry.bestStreakAsOf(DateTime(2026, 12, 19)), 2);
    });

    test('completion leaves out an unchecked today', () {
      final entry = _routine(
        start: DateTime(2026, 12, 15, 8),
        done: {'2026-12-15', '2026-12-17'},
      );
      final result = entry.completionBetween(
        DateTime(2026, 12, 15),
        DateTime(2026, 12, 19),
      );
      expect(result.done, 2);
      expect(result.scheduled, 4);
    });
  });

  group('one-off to-dos', () {
    test('checking stores when it was done, unchecking clears it', () {
      final todo = ScheduleEntry(
        id: 't',
        title: 'Pay rent',
        startTime: DateTime(2026, 12, 19, 9),
        endTime: DateTime(2026, 12, 19, 10),
        routineId: 'custom_manual',
        hasDueDate: false,
      );
      final now = DateTime.utc(2026, 12, 19, 3);
      final done = todo.withCompletionOn(
        DateTime(2026, 12, 19),
        true,
        now: now,
      );
      expect(done.isCompleted, isTrue);
      expect(done.completedAt, now);
      expect(done.hasDueDate, isFalse);
      final undone = done.withCompletionOn(DateTime(2026, 12, 19), false);
      expect(undone.isCompleted, isFalse);
      expect(undone.completedAt, isNull);
    });
  });
}
