import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:life_app/features/today/today_page.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

import '../../helpers/life_test_app.dart';

void main() {
  testWidgets('adds a routine on chosen weekdays in a part of the day', (
    tester,
  ) async {
    final store = InMemoryScheduleStore();
    await pumpLife(tester, const TodayPage(), store: store);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('add-entry-title')),
      '분리수거',
    );
    // Start from weekends, then add Wednesday.
    await tester.tap(find.widgetWithText(ChoiceChip, '주말'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilterChip, '수'));
    await tester.pump();
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, '저녁'));
    await tester.tap(find.widgetWithText(ChoiceChip, '저녁'));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('add-entry-save')));
    await tester.tap(find.byKey(const ValueKey('add-entry-save')));
    await tester.pumpAndSettle();

    expect(store.entries, hasLength(1));
    final entry = store.entries.single;
    expect(entry.title, '분리수거');
    expect(entry.repeatRule, ScheduleRepeatRule.custom);
    expect(entry.weekdays, [3, 6, 7]);
    expect(entry.timeSlot, ScheduleTimeSlot.evening);
    expect(entry.reminderEnabled, isFalse);
    expect(entry.startTime, DateTime(2026, 12, 19, 19));
    // Saturday is one of the days, so it shows on Today right away.
    expect(find.text('분리수거'), findsOneWidget);
    expect(find.text('‘분리수거’ 루틴을 추가했어요'), findsOneWidget);
  });

  testWidgets('a suggestion fills the name, and a to-do can have no date', (
    tester,
  ) async {
    final store = InMemoryScheduleStore();
    await pumpLife(tester, const TodayPage(), store: store);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('할 일').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, '택배 반품'));
    await tester.pump();
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, '날짜 없음'));
    await tester.tap(find.widgetWithText(ChoiceChip, '날짜 없음'));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('add-entry-save')));
    await tester.tap(find.byKey(const ValueKey('add-entry-save')));
    await tester.pumpAndSettle();

    final todo = store.entries.single;
    expect(todo.title, '택배 반품');
    expect(todo.isRepeating, isFalse);
    expect(todo.hasDueDate, isFalse);
    expect(find.text('택배 반품'), findsOneWidget);
  });

  testWidgets('save stays off until a name is typed', (tester) async {
    await pumpLife(tester, const TodayPage(), store: InMemoryScheduleStore());
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    final save = tester.widget<FilledButton>(
      find.byKey(const ValueKey('add-entry-save')),
    );
    expect(save.onPressed, isNull);
  });
}
