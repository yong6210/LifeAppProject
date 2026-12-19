import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:life_app/features/onboarding/starter_onboarding_page.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

import '../../helpers/life_test_app.dart';

void main() {
  test('starter entries skip names that already exist', () {
    var id = 0;
    final entries = buildStarterEntries(
      picked: [kStarterRoutines[0], kStarterRoutines[4]],
      nameOf: (key) => key == 'life_starter_wake' ? 'Wake' : 'Recycling',
      existing: [testRoutine('x', 'Wake')],
      today: DateTime(2026, 12, 19),
      newId: () => 'id${id++}',
    );
    expect(entries, hasLength(1));
    final recycling = entries.single;
    expect(recycling.title, 'Recycling');
    expect(recycling.repeatRule, ScheduleRepeatRule.custom);
    expect(recycling.weekdays, [3, 6]);
    expect(recycling.timeSlot, ScheduleTimeSlot.evening);
    expect(recycling.reminderEnabled, isFalse);
  });

  testWidgets('picked routines and the day start are saved', (tester) async {
    final store = InMemoryScheduleStore();
    var completed = 0;
    final container = await pumpLife(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<bool>(
                  builder: (_) => const StarterOnboardingPage(),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
      store: store,
      extraOverrides: [
        markOnboardingCompleteProvider.overrideWithValue(
          () async => completed++,
        ),
      ],
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Three are picked to start with: wake up, recycling, dishes.
    expect(find.text('다음 (3개)'), findsOneWidget);
    await tester.tap(find.text('물 한 잔 마시기'));
    await tester.pump();
    await tester.tap(find.text('다음 (4개)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('아침 6시').first);
    await tester.pump();
    await tester.tap(find.text('시작하기'));
    await tester.pumpAndSettle();

    expect(
      store.entries.map((e) => e.title),
      unorderedEquals(['기상하고 이불 정리', '물 한 잔 마시기', '설거지', '분리수거']),
    );
    expect(container.read(dayStartHourProvider), 6);
    expect(completed, 1);
    expect(find.text('루틴 4개를 오늘 화면에 넣었어요'), findsOneWidget);
  });
}
