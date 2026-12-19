import 'package:flutter_test/flutter_test.dart';

import 'package:life_app/features/today/today_selectors.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

import '../../helpers/life_test_app.dart';

void main() {
  final today = DateTime(2026, 12, 19); // Saturday

  test('only routines scheduled today, ordered by part of the day', () {
    final entries = [
      testRoutine('n', 'Stretch', slot: ScheduleTimeSlot.night),
      testRoutine('m', 'Wake up'),
      testRoutine('w', 'Lunch', weekdays: const [1, 2, 3, 4, 5]),
      testRoutine(
        'a',
        'Old',
        slot: ScheduleTimeSlot.day,
      ).copyWith(archived: true),
    ];
    final list = routinesForDay(entries, today);
    expect(list.map((e) => e.id), ['m', 'n']);
  });

  test('to-dos: open first by date, undated last, done today at the end', () {
    final entries = [
      testTodo('later', 'Later', dueInDays: 5),
      testTodo('undated', 'Undated', dueInDays: null),
      testTodo('late', 'Late', dueInDays: -1),
      testTodo('done', 'Done', done: true),
      testTodo('old', 'Old done').copyWith(isCompleted: true),
    ];
    final list = todosForDay(entries, today, dayStartHour: 4);
    expect(list.map((e) => e.id), ['late', 'later', 'undated', 'done']);
  });

  test('a to-do checked at 2 AM still belongs to the previous day', () {
    final todo = testTodo(
      't',
      'T',
    ).withCompletionOn(today, true, now: DateTime(2026, 12, 20, 2));
    expect(todosForDay([todo], today, dayStartHour: 4), hasLength(1));
    expect(
      todosForDay([todo], DateTime(2026, 12, 20), dayStartHour: 4),
      isEmpty,
    );
  });

  test('top streak picks the longest current run', () {
    final entries = [
      testRoutine('a', 'A', doneDaysBack: const [1, 2]),
      testRoutine('b', 'B', doneDaysBack: const [0, 1, 2, 3]),
      testRoutine('c', 'C', doneDaysBack: const [1]),
    ];
    final top = topStreak(entries, today);
    expect(top?.entry.id, 'b');
    expect(top?.days, 4);
  });

  test('week completion counts Monday to today', () {
    // Monday the 14th to Friday the 18th done, Saturday open.
    final entries = [
      testRoutine('a', 'A', doneDaysBack: const [1, 2, 3, 4, 5]),
    ];
    expect(weekCompletionPercent(entries, today), 100);
    final half = [
      testRoutine('b', 'B', doneDaysBack: const [1, 3]),
    ];
    expect(weekCompletionPercent(half, today), 40);
  });
}
