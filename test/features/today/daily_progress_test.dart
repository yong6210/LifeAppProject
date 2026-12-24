import 'package:flutter_test/flutter_test.dart';

import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/features/today/daily_progress.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

import '../../helpers/life_test_app.dart';

JournalEntry _journal(String id, DateTime date) =>
    JournalEntry(id: id, date: date, mood: 'great', sleepHours: 7);

void main() {
  // Saturday 19 December 2026.
  final today = DateTime(2026, 12, 19);
  DateTime back(int days) =>
      DateTime(today.year, today.month, today.day - days);

  group('activeDays', () {
    test('counts routine checks, finished to-dos and journal lines', () {
      // Finished at 1 AM on the 17th: still the 16th with a 4 AM day start.
      final todo = ScheduleEntry(
        id: 't',
        title: '택배',
        startTime: DateTime(2026, 12, 15, 9),
        endTime: DateTime(2026, 12, 15, 9, 30),
        routineId: 'custom_manual',
        isCompleted: true,
        completedAt: DateTime(2026, 12, 17, 1).toUtc(),
      );
      final days = activeDays(
        entries: [
          testRoutine('r', '물 마시기', doneDaysBack: const [0, 5]),
          todo,
        ],
        journal: [_journal('j', DateTime(2026, 12, 12, 22))],
        dayStartHour: 4,
      );
      expect(days, {today, back(5), back(3), back(7)});
    });

    test('ignores archived routines but keeps their past checks', () {
      final archived = testRoutine(
        'r',
        '물 마시기',
        doneDaysBack: const [2],
      ).copyWith(archived: true);
      final days = activeDays(
        entries: [archived],
        journal: const [],
        dayStartHour: 4,
      );
      expect(days, {back(2)});
    });
  });

  group('dayStreak', () {
    test('an open today does not break the run', () {
      expect(dayStreak({back(1), back(2), back(3)}, today), 3);
    });

    test('today counts once something is done', () {
      expect(dayStreak({today, back(1), back(2)}, today), 3);
    });

    test('a gap ends the run', () {
      expect(dayStreak({today, back(2), back(3)}, today), 1);
      expect(dayStreak({back(2), back(3)}, today), 0);
    });
  });

  group('dailyMomentum', () {
    test('first day, done today, keep going, fresh and welcome back', () {
      expect(dailyMomentum({}, today), DailyMomentum.firstDay);
      expect(dailyMomentum({today}, today), DailyMomentum.doneToday);
      expect(dailyMomentum({back(1)}, today), DailyMomentum.keepGoing);
      expect(dailyMomentum({back(2)}, today), DailyMomentum.fresh);
      expect(dailyMomentum({back(3)}, today), DailyMomentum.welcomeBack);
      expect(dailyMomentum({back(10)}, today), DailyMomentum.welcomeBack);
    });

    test('daysSinceLastActive ignores today', () {
      expect(daysSinceLastActive({today, back(4)}, today), 4);
      expect(daysSinceLastActive({today}, today), isNull);
    });
  });

  test('weekMarks runs Monday to Sunday and marks today and the future', () {
    final marks = weekMarks({back(5), today}, today);
    expect(marks, hasLength(7));
    expect(marks.first.day, DateTime(2026, 12, 14));
    expect(marks.first.active, isTrue); // Monday the 14th = 5 days back.
    expect(marks[5].isToday, isTrue);
    expect(marks[5].active, isTrue);
    expect(marks[6].isFuture, isTrue);
    expect(marks.where((m) => m.active), hasLength(2));
  });

  test('allRoutinesDone needs every routine of today checked', () {
    final wake = testRoutine('a', '기상', doneDaysBack: const [0]);
    final water = testRoutine('b', '물', doneDaysBack: const [1]);
    final lunch = testRoutine(
      'c',
      '점심',
      weekdays: const [1, 2, 3, 4, 5],
    ); // not on Saturday
    expect(allRoutinesDone([wake, lunch], today), isTrue);
    expect(allRoutinesDone([wake, water], today), isFalse);
    expect(allRoutinesDone([lunch], today), isFalse);
    expect(allRoutinesDone(const [], today), isFalse);
  });

  test('journalWrittenOn follows the day start hour', () {
    final lateNight = _journal('j', DateTime(2026, 12, 20, 1, 30));
    expect(journalWrittenOn([lateNight], today, 4), isTrue);
    expect(journalWrittenOn([lateNight], today, 0), isFalse);
  });

  group('lastWeekLookBack', () {
    test('is null when nothing was done last week', () {
      final look = lastWeekLookBack(
        entries: [
          testRoutine('a', '기상', doneDaysBack: const [0, 1]),
        ],
        journal: const [],
        today: today,
        dayStartHour: 4,
      );
      expect(look, isNull);
    });

    test('sums up last week against the week before', () {
      // Last week = 7–13 December (6 to 12 days back from the 19th).
      final wake = testRoutine(
        'a',
        '기상',
        doneDaysBack: const [6, 7, 8, 9, 10, 11, 13, 14],
      );
      final recycle = testRoutine(
        'b',
        '분리수거',
        weekdays: const [3, 6], // Wed 9th, Sat 12th last week
        doneDaysBack: const [7],
      );
      final look = lastWeekLookBack(
        entries: [wake, recycle],
        journal: [
          _journal('j1', DateTime(2026, 12, 8, 22)),
          _journal('j2', DateTime(2026, 12, 9, 22)),
          _journal('j3', DateTime(2026, 12, 15, 22)), // this week
        ],
        today: today,
        dayStartHour: 4,
      )!;
      expect(look.weekStart, DateTime(2026, 12, 7));
      expect(look.key, '2026-12-07');
      // Last week: wake 6 of 7, recycle 1 of 2 -> 7 of 9.
      expect(look.routinePercent, 78);
      expect(look.routinesDone, 7);
      // The week before (30 Nov – 6 Dec): wake on the 5th and 6th only.
      expect(look.previousPercent, isNotNull);
      expect(look.journalDays, 2);
      expect(look.activeDays, 6);
      expect(look.steadiestRoutine, '기상');
    });
  });

  test('todayWidgetSnapshot gives done, total, next and streak', () {
    final snapshot = todayWidgetSnapshot(
      entries: [
        testRoutine('a', '기상', doneDaysBack: const [0, 1, 2]),
        testRoutine('b', '설거지', slot: ScheduleTimeSlot.evening),
        testRoutine('c', '물 마시기', hour: 9),
      ],
      journal: const [],
      today: today,
      dayStartHour: 4,
    );
    expect(snapshot.done, 1);
    expect(snapshot.total, 3);
    expect(snapshot.nextRoutine, '물 마시기');
    expect(snapshot.streak, 3);
  });
}
