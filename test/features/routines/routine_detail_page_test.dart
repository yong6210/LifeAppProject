import 'package:flutter_test/flutter_test.dart';

import 'package:life_app/features/routines/routine_detail_page.dart';
import 'package:life_app/features/routines/routines_page.dart';

import '../../helpers/life_test_app.dart';

void main() {
  testWidgets('shows streaks and fixes a forgotten day from the calendar', (
    tester,
  ) async {
    // Done the 16th to 18th and the 10th to 13th; missed the 14th and 15th.
    final store = InMemoryScheduleStore([
      testRoutine('dishes', '설거지', doneDaysBack: const [1, 2, 3, 6, 7, 8, 9]),
    ]);
    await pumpLife(
      tester,
      const RoutineDetailPage(routineId: 'dishes'),
      store: store,
    );

    expect(find.text('설거지'), findsOneWidget);
    expect(find.text('3일'), findsOneWidget); // current
    expect(find.text('4일'), findsOneWidget); // best
    expect(find.text('2026년 12월'), findsOneWidget);

    // The 15th was missed; tap it to mark it done.
    await tester.tap(find.bySemanticsLabel('12월 15일 놓친 날'));
    await tester.pumpAndSettle();

    final saved = store.entries.single;
    expect(saved.completedDates, contains('2026-12-15'));
    // 15th to 18th in a row now; the 14th is still missed.
    expect(find.text('4일'), findsNWidgets(2));
  });

  testWidgets('future days cannot be tapped', (tester) async {
    final store = InMemoryScheduleStore([testRoutine('a', '물 한 잔')]);
    await pumpLife(
      tester,
      const RoutineDetailPage(routineId: 'a'),
      store: store,
    );
    await tester.tap(find.bySemanticsLabel('12월 25일 아직 안 함'));
    await tester.pumpAndSettle();
    expect(store.saves, 0);
  });

  testWidgets('archiving keeps the history and moves it off the list', (
    tester,
  ) async {
    final store = InMemoryScheduleStore([
      testRoutine('a', '물 한 잔', doneDaysBack: const [1, 2]),
    ]);
    await pumpLife(tester, const RoutinesPage(), store: store);
    expect(find.text('1개 · 이번 주 40% 달성'), findsOneWidget);
    await tester.tap(find.text('물 한 잔'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('보관하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('보관하기'));
    await tester.pumpAndSettle();

    final saved = store.entries.single;
    expect(saved.archived, isTrue);
    expect(saved.completedDates, hasLength(2));
    expect(find.text('보관한 루틴'), findsOneWidget);
  });
}
