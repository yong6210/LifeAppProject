import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/features/today/routine_timer_page.dart';
import 'package:life_app/features/today/today_page.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/services/schedule/routine_timer_store.dart';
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

  group('kept when the app is closed', () {
    InMemoryScheduleStore stretchStore() => InMemoryScheduleStore([
      testRoutine(
        's',
        '스트레칭 10분',
        slot: ScheduleTimeSlot.night,
        timerMinutes: 10,
      ),
    ]);

    Map<String, Object> savedPrefs(SavedRoutineTimer timer) => {
      RoutineTimerStore.key: jsonEncode(timer.toJson()),
    };

    Future<void> openTimer(WidgetTester tester) async {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    Widget opener() => Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  RoutineTimerPage(routineId: 's', day: DateTime(2026, 12, 19)),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );

    Future<SavedRoutineTimer?> stored() async {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(RoutineTimerStore.key);
      if (raw == null) return null;
      return SavedRoutineTimer.fromJson(
        Map<String, Object?>.from(jsonDecode(raw) as Map),
      );
    }

    testWidgets('starting saves the end time, pausing saves the time left', (
      tester,
    ) async {
      var now = kTestNow;
      await pumpLife(tester, opener(), store: stretchStore(), clock: () => now);
      await openTimer(tester);

      await tester.tap(find.text('시작'));
      await tester.pump();
      var saved = await stored();
      expect(saved?.routineId, 's');
      expect(saved?.day, DateTime(2026, 12, 19));
      expect(saved?.endAt, kTestNow.add(const Duration(minutes: 10)));

      now = kTestNow.add(const Duration(minutes: 3));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('일시정지'));
      await tester.pump();
      saved = await stored();
      expect(saved?.isRunning, isFalse);
      expect(saved?.remaining, const Duration(minutes: 7));
    });

    testWidgets('a running timer goes on after the app restarts', (
      tester,
    ) async {
      await pumpLife(
        tester,
        opener(),
        store: stretchStore(),
        clock: () => kTestNow.add(const Duration(minutes: 4)),
        prefs: savedPrefs(
          SavedRoutineTimer.running(
            routineId: 's',
            day: DateTime(2026, 12, 19),
            endAt: kTestNow.add(const Duration(minutes: 10)),
          ),
        ),
      );
      await openTimer(tester);

      expect(find.text('06:00'), findsOneWidget);
      expect(find.text('일시정지'), findsOneWidget);
    });

    testWidgets('a paused timer comes back paused with its time left', (
      tester,
    ) async {
      await pumpLife(
        tester,
        opener(),
        store: stretchStore(),
        prefs: savedPrefs(
          SavedRoutineTimer.paused(
            routineId: 's',
            day: DateTime(2026, 12, 19),
            remaining: const Duration(minutes: 7, seconds: 30),
          ),
        ),
      );
      await openTimer(tester);

      expect(find.text('07:30'), findsOneWidget);
      expect(find.text('계속'), findsOneWidget);
    });

    testWidgets('a timer for another routine is left alone', (tester) async {
      await pumpLife(
        tester,
        opener(),
        store: stretchStore(),
        prefs: savedPrefs(
          SavedRoutineTimer.paused(
            routineId: 'other',
            day: DateTime(2026, 12, 19),
            remaining: const Duration(minutes: 2),
          ),
        ),
      );
      await openTimer(tester);

      expect(find.text('10:00'), findsOneWidget);
      expect(find.text('시작'), findsOneWidget);
    });

    testWidgets('a timer that ended while closed checks the routine', (
      tester,
    ) async {
      final store = stretchStore();
      await pumpLife(
        tester,
        opener(),
        store: store,
        clock: () => kTestNow.add(const Duration(minutes: 30)),
        prefs: savedPrefs(
          SavedRoutineTimer.running(
            routineId: 's',
            day: DateTime(2026, 12, 19),
            endAt: kTestNow.add(const Duration(minutes: 10)),
          ),
        ),
      );
      await openTimer(tester);

      expect(store.entries.single.completedDates, contains('2026-12-19'));
      expect(find.text('스트레칭 10분 완료! 타이머가 끝났어요'), findsOneWidget);
      expect(await stored(), isNull);
    });

    testWidgets('closing the screen stops the timer and forgets it', (
      tester,
    ) async {
      var cancels = 0;
      await pumpLife(
        tester,
        opener(),
        store: stretchStore(),
        timerAlerts: RoutineTimerAlerts(
          schedule: (at, title, body) async {},
          cancel: () async => cancels++,
        ),
      );
      await openTimer(tester);
      await tester.tap(find.text('시작'));
      await tester.pump();
      expect(await stored(), isNotNull);

      await tester.tap(find.text('닫기'));
      await tester.pumpAndSettle();
      expect(await stored(), isNull);
      expect(cancels, greaterThanOrEqualTo(1));
    });

    testWidgets('Today shows the timer left running and opens it on tap', (
      tester,
    ) async {
      await pumpLife(
        tester,
        const TodayPage(),
        store: stretchStore(),
        clock: () => kTestNow.add(const Duration(minutes: 4)),
        prefs: savedPrefs(
          SavedRoutineTimer.running(
            routineId: 's',
            day: DateTime(2026, 12, 19),
            endAt: kTestNow.add(const Duration(minutes: 10)),
          ),
        ),
      );

      expect(find.text('스트레칭 10분 타이머 진행 중 · 06:00 남음'), findsOneWidget);
      await tester.tap(find.byKey(const Key('active-routine-timer-banner')));
      await tester.pumpAndSettle();
      expect(find.byType(RoutineTimerPage), findsOneWidget);
      expect(find.text('06:00'), findsOneWidget);
    });

    testWidgets('Today checks a routine whose timer ended while closed', (
      tester,
    ) async {
      final store = stretchStore();
      await pumpLife(
        tester,
        const TodayPage(),
        store: store,
        clock: () => kTestNow.add(const Duration(hours: 1)),
        prefs: savedPrefs(
          SavedRoutineTimer.running(
            routineId: 's',
            day: DateTime(2026, 12, 19),
            endAt: kTestNow.add(const Duration(minutes: 10)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(store.entries.single.completedDates, contains('2026-12-19'));
      expect(find.text('스트레칭 10분 완료! 타이머가 끝났어요'), findsOneWidget);
      expect(
        find.byKey(const Key('active-routine-timer-banner')),
        findsNothing,
      );
      expect(await stored(), isNull);
    });

    testWidgets('Today keeps the timer when the routines fail to load', (
      tester,
    ) async {
      await pumpLife(
        tester,
        const TodayPage(),
        store: _FailingStore(),
        clock: () => kTestNow.add(const Duration(hours: 1)),
        prefs: savedPrefs(
          SavedRoutineTimer.running(
            routineId: 's',
            day: DateTime(2026, 12, 19),
            endAt: kTestNow.add(const Duration(minutes: 10)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(await stored(), isNotNull);
    });

    testWidgets('the timer screen keeps an ended timer it cannot finish', (
      tester,
    ) async {
      await pumpLife(
        tester,
        opener(),
        store: _FailingStore(),
        clock: () => kTestNow.add(const Duration(hours: 1)),
        prefs: savedPrefs(
          SavedRoutineTimer.running(
            routineId: 's',
            day: DateTime(2026, 12, 19),
            endAt: kTestNow.add(const Duration(minutes: 10)),
          ),
        ),
      );
      await openTimer(tester);
      // Leaving the screen still forgets it, as before; the point is that
      // opening it did not finish and clear the timer on its own.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(RoutineTimerStore.key), isNotNull);
    });

    testWidgets('Today forgets a timer whose routine was deleted', (
      tester,
    ) async {
      await pumpLife(
        tester,
        const TodayPage(),
        store: InMemoryScheduleStore(),
        prefs: savedPrefs(
          SavedRoutineTimer.paused(
            routineId: 'gone',
            day: DateTime(2026, 12, 19),
            remaining: const Duration(minutes: 2),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('active-routine-timer-banner')),
        findsNothing,
      );
      expect(await stored(), isNull);
    });
  });

  group('SavedRoutineTimer', () {
    test('round-trips through JSON', () {
      final running = SavedRoutineTimer.running(
        routineId: 'a',
        day: DateTime(2026, 12, 19),
        endAt: DateTime(2026, 12, 19, 22, 5),
      );
      final back = SavedRoutineTimer.fromJson(
        Map<String, Object?>.from(
          jsonDecode(jsonEncode(running.toJson())) as Map,
        ),
      )!;
      expect(back.routineId, 'a');
      expect(back.day, DateTime(2026, 12, 19));
      expect(back.endAt, DateTime(2026, 12, 19, 22, 5));
      expect(back.remaining, isNull);
    });

    test('reads nothing from incomplete data', () {
      expect(SavedRoutineTimer.fromJson({'routineId': 'a'}), isNull);
      expect(
        SavedRoutineTimer.fromJson({'routineId': 'a', 'day': '2026-12-19'}),
        isNull,
      );
    });

    test('time left never goes below zero', () {
      final timer = SavedRoutineTimer.running(
        routineId: 'a',
        day: DateTime(2026, 12, 19),
        endAt: kTestNow,
      );
      expect(
        timer.leftAt(kTestNow.add(const Duration(minutes: 1))),
        Duration.zero,
      );
      expect(timer.isFinishedAt(kTestNow), isTrue);
    });

    test('the store ignores broken saved data', () async {
      SharedPreferences.setMockInitialValues({RoutineTimerStore.key: '{oops'});
      expect(await const RoutineTimerStore().load(), isNull);
    });
  });
}

class _FailingStore extends InMemoryScheduleStore {
  @override
  Future<List<ScheduleEntry>> loadEntries() async =>
      throw StateError('storage unavailable');
}
