import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:life_app/features/today/routine_timer_page.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

import '../../helpers/life_test_app.dart';

void main() {
  testWidgets('starting schedules an alert, finishing checks the routine', (
    tester,
  ) async {
    final scheduled = <DateTime>[];
    var cancels = 0;
    var now = kTestNow;
    final store = InMemoryScheduleStore([
      testRoutine(
        's',
        '스트레칭 10분',
        slot: ScheduleTimeSlot.night,
        timerMinutes: 10,
      ),
    ]);
    await pumpLife(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => RoutineTimerPage(
                  routineId: 's',
                  day: DateTime(2026, 12, 19),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
      store: store,
      clock: () => now,
      timerAlerts: RoutineTimerAlerts(
        schedule: (at, title, body) async => scheduled.add(at),
        cancel: () async => cancels++,
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('10:00'), findsOneWidget);

    await tester.tap(find.text('시작'));
    await tester.pump();
    expect(scheduled, [kTestNow.add(const Duration(minutes: 10))]);

    // Ten minutes pass, for example while the app was in the background.
    now = kTestNow.add(const Duration(minutes: 10, seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(store.entries.single.completedDates, contains('2026-12-19'));
    expect(find.text('스트레칭 10분 완료! 타이머가 끝났어요'), findsOneWidget);
    expect(cancels, greaterThanOrEqualTo(1));
  });
}
