import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/day/day_schedule.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

void main() {
  ScheduleEntry entry(DateTime start, DateTime end,
          {ScheduleRepeatRule repeat = ScheduleRepeatRule.none}) =>
      ScheduleEntry(
          id: 'one',
          startTime: start,
          endTime: end,
          title: 'Call',
          routineId: 'focus',
          repeatRule: repeat);
  test(
      'ongoing and future schedules appear, completed and touching boundaries do not',
      () {
    final now = DateTime(2026, 9, 18, 20);
    final until = DateTime(2026, 9, 18, 23);
    final entries = [
      entry(now.subtract(const Duration(hours: 1)), now),
      entry(now.subtract(const Duration(minutes: 10)),
          now.add(const Duration(minutes: 10))),
      entry(until, until.add(const Duration(hours: 1))),
    ];
    expect(scheduleInWindow(entries, now, until).map((e) => e.entry),
        [entries[1]]);
  });
  test('a recurring overnight schedule includes yesterday occurrence', () {
    final result = scheduleInWindow([
      entry(DateTime(2026, 9, 1, 23), DateTime(2026, 9, 2, 1),
          repeat: ScheduleRepeatRule.daily),
    ], DateTime(2026, 9, 19, 0, 30), DateTime(2026, 9, 19, 7));
    expect(result.single.start, DateTime(2026, 9, 18, 23));
    expect(result.single.end, DateTime(2026, 9, 19, 1));
  });
  test('weekdays exclude Saturday and repeats never predate the original', () {
    final entries = [
      entry(DateTime(2026, 9, 18, 21), DateTime(2026, 9, 18, 22),
          repeat: ScheduleRepeatRule.weekdays)
    ];
    expect(
        scheduleInWindow(entries, DateTime(2026, 9, 19), DateTime(2026, 9, 20)),
        isEmpty);
    expect(
        scheduleInWindow(entries, DateTime(2026, 9, 17), DateTime(2026, 9, 18)),
        isEmpty);
    expect(
        scheduleInWindow(entries, DateTime(2026, 9, 21), DateTime(2026, 9, 22))
            .single
            .start,
        DateTime(2026, 9, 21, 21));
  });
}
