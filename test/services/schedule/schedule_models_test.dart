import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

ScheduleEntry _routine(
  ScheduleRepeatRule rule, {
  Set<String>? completedDates,
}) {
  // Monday, December 14, 2026, 07:00 local time.
  final start = DateTime(2026, 12, 14, 7);
  return ScheduleEntry(
    id: 'wake-up',
    startTime: start,
    endTime: start.add(const Duration(minutes: 30)),
    title: 'Wake up',
    routineId: 'builtIn',
    repeatRule: rule,
    completedDates: completedDates,
  );
}

void main() {
  group('ScheduleEntry per-day completion', () {
    test('a daily routine checked on Monday is not done on Tuesday', () {
      final monday = DateTime(2026, 12, 14, 9);
      final tuesday = DateTime(2026, 12, 15, 9);

      final checked = _routine(
        ScheduleRepeatRule.daily,
      ).withCompletionOn(monday, true);

      expect(checked.isCompletedOn(monday), isTrue);
      expect(checked.isCompletedOn(tuesday), isFalse);
    });

    test('unchecking one day keeps the other days', () {
      final entry = _routine(
        ScheduleRepeatRule.daily,
        completedDates: {'2026-12-14', '2026-12-15'},
      ).withCompletionOn(DateTime(2026, 12, 15), false);

      expect(entry.completedDates, {'2026-12-14'});
    });

    test('one-off tasks keep using isCompleted', () {
      final task = _routine(
        ScheduleRepeatRule.none,
      ).withCompletionOn(DateTime(2026, 12, 20), true);

      expect(task.isCompleted, isTrue);
      expect(task.completedDates, isEmpty);
      expect(task.isCompletedOn(DateTime(2026, 12, 14)), isTrue);
    });

    test('occursOn follows the repeat rule and the first day', () {
      final weekdays = _routine(ScheduleRepeatRule.weekdays);
      final weekend = _routine(ScheduleRepeatRule.weekend);
      final once = _routine(ScheduleRepeatRule.none);

      expect(weekdays.occursOn(DateTime(2026, 12, 18)), isTrue); // Friday
      expect(weekdays.occursOn(DateTime(2026, 12, 19)), isFalse); // Saturday
      expect(weekend.occursOn(DateTime(2026, 12, 19)), isTrue);
      expect(weekend.occursOn(DateTime(2026, 12, 21)), isFalse); // Monday
      expect(weekdays.occursOn(DateTime(2026, 12, 11)), isFalse); // before
      expect(once.occursOn(DateTime(2026, 12, 14, 23)), isTrue);
      expect(once.occursOn(DateTime(2026, 12, 15)), isFalse);
    });

    test('occurrenceOn keeps the time of day on the given date', () {
      final occurrence = _routine(
        ScheduleRepeatRule.daily,
      ).occurrenceOn(DateTime(2026, 12, 19, 22));

      expect(occurrence.start, DateTime(2026, 12, 19, 7));
      expect(occurrence.end, DateTime(2026, 12, 19, 7, 30));
    });
  });

  group('streakAsOf', () {
    test('counts consecutive completed days', () {
      final entry = _routine(
        ScheduleRepeatRule.daily,
        completedDates: {'2026-12-16', '2026-12-17', '2026-12-18'},
      );

      expect(entry.streakAsOf(DateTime(2026, 12, 18, 20)), 3);
    });

    test('an unchecked today does not break the streak yet', () {
      final entry = _routine(
        ScheduleRepeatRule.daily,
        completedDates: {'2026-12-17', '2026-12-18'},
      );

      expect(entry.streakAsOf(DateTime(2026, 12, 19, 8)), 2);
    });

    test('a missed day resets the streak', () {
      final entry = _routine(
        ScheduleRepeatRule.daily,
        completedDates: {'2026-12-15', '2026-12-17'},
      );

      expect(entry.streakAsOf(DateTime(2026, 12, 18, 8)), 1);
    });

    test('weekday routines skip the weekend', () {
      final entry = _routine(
        ScheduleRepeatRule.weekdays,
        completedDates: {'2026-12-17', '2026-12-18', '2026-12-21'},
      );

      // Thursday, Friday, then Monday after an unscheduled weekend.
      expect(entry.streakAsOf(DateTime(2026, 12, 21, 21)), 3);
    });
  });

  group('JSON', () {
    test('round-trips completed dates', () {
      final entry = _routine(
        ScheduleRepeatRule.daily,
        completedDates: {'2026-12-18', '2026-12-17'},
      );

      final restored = decodeScheduleEntries(
        encodeScheduleEntries([entry]),
      ).single;

      expect(restored.completedDates, {'2026-12-17', '2026-12-18'});
      expect(restored.repeatRule, ScheduleRepeatRule.daily);
    });

    test('moves a legacy repeating check to the day it was last edited', () {
      final restored = ScheduleEntry.fromJson({
        'id': 'legacy',
        'startTime': DateTime(2026, 12, 1, 7).toIso8601String(),
        'endTime': DateTime(2026, 12, 1, 8).toIso8601String(),
        'title': 'Legacy',
        'routineId': 'builtIn',
        'repeatRule': 'daily',
        'isCompleted': true,
        'updatedAt': DateTime(2026, 12, 10, 12).toIso8601String(),
      });

      expect(restored.isCompleted, isFalse);
      expect(restored.completedDates, {'2026-12-10'});
    });

    test('skips a malformed entry instead of failing the whole list', () {
      const raw =
          '[{"id":"broken"},'
          '{"id":"ok","startTime":"2026-12-14T07:00:00.000",'
          '"endTime":"2026-12-14T08:00:00.000","title":"Ok",'
          '"routineId":"builtIn","repeatRule":"someday"}]';

      final entries = decodeScheduleEntries(raw);

      expect(entries.single.id, 'ok');
      expect(entries.single.repeatRule, ScheduleRepeatRule.none);
    });
  });
}
