import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/features/today/today_page.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

import '../../helpers/life_test_app.dart';

void main() {
  final today = DateTime(2026, 12, 19);

  InMemoryScheduleStore seeded() => InMemoryScheduleStore([
    testRoutine('wake', '기상하고 이불 정리', doneDaysBack: const [0, 1, 2, 3]),
    testRoutine(
      'study',
      '25분 집중 공부',
      slot: ScheduleTimeSlot.day,
      timerMinutes: 25,
    ),
    testRoutine(
      'recycle',
      '분리수거',
      weekdays: const [3, 6],
      slot: ScheduleTimeSlot.evening,
      reminder: true,
      hour: 20,
    ),
    testRoutine(
      'lunch',
      '점심 챙겨 먹기',
      weekdays: const [1, 2, 3, 4, 5],
      slot: ScheduleTimeSlot.day,
    ),
    testTodo('rent', '관리비 이체', dueInDays: -1),
    testTodo('parcel', '택배 반품 접수'),
  ]);

  testWidgets('groups today\'s routines by part of the day', (tester) async {
    await pumpLife(tester, const TodayPage(), store: seeded());

    expect(find.text('12월 19일 토요일'), findsOneWidget);
    // The slot header, plus the routine without a reminder shows its slot.
    expect(find.text('아침'), findsWidgets);
    expect(find.text('낮'), findsWidgets);
    expect(find.text('저녁'), findsOneWidget);
    // Weekday-only lunch is not shown on a Saturday.
    expect(find.text('점심 챙겨 먹기'), findsNothing);
    expect(find.text('분리수거'), findsOneWidget);
    expect(find.text('20:00'), findsOneWidget);
    expect(find.text('기상하고 이불 정리 4일째 이어가는 중'), findsOneWidget);
    expect(find.bySemanticsLabel('오늘 루틴 3개 중 1개 완료'), findsOneWidget);
    expect(find.text('25분'), findsOneWidget);
  });

  testWidgets('shows to-dos with overdue dates', (tester) async {
    await pumpLife(tester, const TodayPage(), store: seeded());
    await tester.scrollUntilVisible(find.text('택배 반품 접수'), 200);
    expect(find.text('관리비 이체'), findsOneWidget);
    expect(find.text('어제까지'), findsOneWidget);
  });

  testWidgets('checking a routine saves today and updates the ring', (
    tester,
  ) async {
    final store = seeded();
    final container = await pumpLife(tester, const TodayPage(), store: store);

    await tester.scrollUntilVisible(find.text('분리수거'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('분리수거 완료'));
    await tester.pumpAndSettle();

    final saved = store.entries.firstWhere((e) => e.id == 'recycle');
    expect(saved.isCompletedOn(today), isTrue);
    expect(saved.isCompletedOn(DateTime(2026, 12, 18)), isFalse);
    // The ring sits in the header, above the week strip.
    await tester.scrollUntilVisible(
      find.bySemanticsLabel('오늘 루틴 3개 중 2개 완료'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.bySemanticsLabel('오늘 루틴 3개 중 2개 완료'), findsOneWidget);
    expect(find.text('분리수거 완료'), findsOneWidget); // toast
    expect(
      container
          .read(scheduleControllerProvider)
          .entries
          .firstWhere((e) => e.id == 'recycle')
          .isCompletedOn(today),
      isTrue,
    );
  });

  testWidgets('at 2 AM a check still goes to the previous day', (tester) async {
    final store = seeded();
    await pumpLife(
      tester,
      const TodayPage(),
      store: store,
      now: DateTime(2026, 12, 20, 2),
    );
    expect(find.text('12월 19일 토요일'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('분리수거'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('분리수거 완료'));
    await tester.pumpAndSettle();
    final saved = store.entries.firstWhere((e) => e.id == 'recycle');
    expect(saved.completedDates, contains('2026-12-19'));
  });

  testWidgets('shows today\'s journal entry when there is one', (tester) async {
    await pumpLife(
      tester,
      const TodayPage(),
      store: seeded(),
      latestJournal: JournalEntry(
        id: 'j',
        date: DateTime(2026, 12, 19, 9),
        mood: '좋아요',
        sleepHours: 7,
        notes: '과제 하나 끝냄',
      ),
    );
    await tester.scrollUntilVisible(find.text('과제 하나 끝냄'), 200);
    expect(find.text('오늘 기록: 좋음'), findsOneWidget);
  });

  testWidgets('empty state offers to add a routine', (tester) async {
    await pumpLife(tester, const TodayPage(), store: InMemoryScheduleStore());
    expect(find.text('오늘 할 루틴이 없어요'), findsOneWidget);
    await tester.tap(find.text('루틴 추가하기'));
    await tester.pumpAndSettle();
    expect(find.text('추가하기'), findsOneWidget);
  });

  testWidgets('renders in dark mode and English without errors', (
    tester,
  ) async {
    await pumpLife(
      tester,
      const TodayPage(),
      store: seeded(),
      themeMode: ThemeMode.dark,
      locale: const Locale('en'),
    );
    expect(find.text('Today'), findsWidgets);
    expect(find.text('Saturday, 12/19'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the toast can undo a check', (tester) async {
    final store = seeded();
    await pumpLife(tester, const TodayPage(), store: store);
    await tester.scrollUntilVisible(find.text('분리수거'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('분리수거 완료'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('되돌리기'));
    await tester.pumpAndSettle();
    final saved = store.entries.firstWhere((e) => e.id == 'recycle');
    expect(saved.isCompletedOn(today), isFalse);
  });

  testWidgets('a journal entry written after midnight counts for the day', (
    tester,
  ) async {
    await pumpLife(
      tester,
      const TodayPage(),
      store: seeded(),
      now: DateTime(2026, 12, 20, 1),
      latestJournal: JournalEntry(
        id: 'j',
        date: DateTime(2026, 12, 20, 0, 50),
        mood: '피곤해요',
        sleepHours: 6,
      ),
    );
    await tester.scrollUntilVisible(find.text('오늘 기록: 별로'), 200);
    expect(find.text('오늘 기록: 별로'), findsOneWidget);
  });

  testWidgets('a mood saved in Korean shows in English on the English app', (
    tester,
  ) async {
    await pumpLife(
      tester,
      const TodayPage(),
      store: seeded(),
      locale: const Locale('en'),
      latestJournal: JournalEntry(
        id: 'j',
        date: DateTime(2026, 12, 19, 9),
        mood: '좋아요',
        sleepHours: 7,
      ),
    );
    await tester.scrollUntilVisible(find.text('Today: Good'), 200);
    expect(find.text('Today: Good'), findsOneWidget);
  });
}
