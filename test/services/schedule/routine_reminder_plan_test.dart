import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/services/schedule/routine_reminder_plan.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

ScheduleEntry _entry(
  String id,
  ScheduleRepeatRule rule, {
  required DateTime start,
  bool isCompleted = false,
}) {
  return ScheduleEntry(
    id: id,
    startTime: start,
    endTime: start.add(const Duration(minutes: 30)),
    title: id,
    routineId: 'builtIn',
    repeatRule: rule,
    isCompleted: isCompleted,
  );
}

void main() {
  // Saturday, December 19, 2026, 08:00 local time.
  final now = DateTime(2026, 12, 19, 8);

  test('a daily routine fires next at its time of day', () {
    final plan = RoutineReminderPlan.build([
      _entry('wake', ScheduleRepeatRule.daily, start: DateTime(2026, 12, 1, 7)),
      _entry(
        'tidy',
        ScheduleRepeatRule.daily,
        start: DateTime(2026, 12, 1, 21),
      ),
    ], now: now);

    expect(plan.map((r) => r.entryId), ['wake', 'tidy']);
    // 07:00 already passed today, so the first one is tomorrow.
    expect(plan[0].firstFireAt, DateTime(2026, 12, 20, 7));
    expect(plan[1].firstFireAt, DateTime(2026, 12, 19, 21));
    expect(plan.every((r) => r.repeat == RoutineReminderRepeat.daily), isTrue);
  });

  test('weekday routines get one weekly reminder per weekday', () {
    final plan = RoutineReminderPlan.build([
      _entry(
        'class',
        ScheduleRepeatRule.weekdays,
        start: DateTime(2026, 12, 1, 9),
      ),
    ], now: now);

    expect(plan, hasLength(5));
    expect(plan.map((r) => r.firstFireAt.weekday).toSet(), {1, 2, 3, 4, 5});
    expect(plan.every((r) => r.repeat == RoutineReminderRepeat.weekly), isTrue);
    expect(plan.first.firstFireAt, DateTime(2026, 12, 21, 9)); // Monday
  });

  test('one-off tasks remind once, only if upcoming and not done', () {
    final plan = RoutineReminderPlan.build([
      _entry('past', ScheduleRepeatRule.none, start: DateTime(2026, 12, 18)),
      _entry(
        'done',
        ScheduleRepeatRule.none,
        start: DateTime(2026, 12, 20, 10),
        isCompleted: true,
      ),
      _entry(
        'next',
        ScheduleRepeatRule.none,
        start: DateTime(2026, 12, 20, 11),
      ),
    ], now: now);

    expect(plan.single.entryId, 'next');
    expect(plan.single.repeat, RoutineReminderRepeat.once);
  });

  test('ids stay inside the reserved range and the count is capped', () {
    final entries = [
      for (var i = 0; i < 20; i++)
        _entry(
          'r$i',
          ScheduleRepeatRule.weekdays,
          start: DateTime(2026, 12, 1, 6 + (i % 12)),
        ),
    ];

    final plan = RoutineReminderPlan.build(entries, now: now);

    expect(plan, hasLength(RoutineReminderPlan.maxReminders));
    expect(plan.map((r) => r.id).toSet(), hasLength(plan.length));
    expect(
      plan.every(
        (r) =>
            r.id >= RoutineReminderPlan.idRangeStart &&
            r.id <= RoutineReminderPlan.idRangeEnd,
      ),
      isTrue,
    );
  });

  group('redesign fields', () {
    test('custom weekdays get one weekly reminder per chosen day', () {
      final entry = ScheduleEntry(
        id: 'recycling',
        title: 'recycling',
        startTime: DateTime(2026, 12, 1, 20),
        endTime: DateTime(2026, 12, 1, 20, 30),
        routineId: 'custom_manual',
        repeatRule: ScheduleRepeatRule.custom,
        weekdays: const [3, 6],
      );
      final plan = RoutineReminderPlan.build([entry], now: now);
      expect(plan, hasLength(2));
      expect(
        plan.map((r) => r.firstFireAt),
        containsAll([DateTime(2026, 12, 19, 20), DateTime(2026, 12, 23, 20)]),
      );
      expect(
        plan.every((r) => r.repeat == RoutineReminderRepeat.weekly),
        isTrue,
      );
    });

    test('no reminder for archived, reminder-off or undated entries', () {
      final base = _entry(
        'a',
        ScheduleRepeatRule.daily,
        start: DateTime(2026, 12, 1, 21),
      );
      final plan = RoutineReminderPlan.build([
        base.copyWith(id: 'archived', archived: true),
        base.copyWith(id: 'quiet', reminderEnabled: false),
        _entry(
          'undated',
          ScheduleRepeatRule.none,
          start: DateTime(2026, 12, 19, 21),
        ).copyWith(hasDueDate: false),
        base.copyWith(id: 'kept'),
      ], now: now);
      expect(plan.map((r) => r.entryId), ['kept']);
    });
  });
}
