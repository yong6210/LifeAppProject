import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/workout/personal_workout_page.dart';
import 'package:life_app/features/workout/workout_report_store.dart';
import '../../support/workout_report_journey.dart';
import 'workout_report_store_test.dart' show WorkoutPreferences;

void main() {
  for (final language in ['ko', 'en']) {
    testWidgets(
        'personal workout validates, prevents duplicate preparation and preserves blocked draft in $language',
        (tester) async {
      tester.view.physicalSize = const Size(320, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pending = Completer<bool>();
      var calls = 0;
      final store =
          WorkoutReportStore(preferences: () async => WorkoutPreferences());
      final strings = await pumpWorkoutReports(tester, store, language,
          prepare: ({required name, required minutes}) {
        calls++;
        expect(name, '내 산책');
        expect(minutes, 15);
        return pending.future;
      });
      await tapWorkout(tester, 'personal-workout-open');
      await tapWorkout(tester, 'personal-workout-prepare');
      expect(find.text(strings.tr('personal_workout_invalid')), findsOneWidget);
      expect(calls, 0);
      await tester.scrollUntilVisible(
          find.byKey(const Key('personal-workout-name')), -160,
          scrollable: find.byType(Scrollable).first);
      await tester.enterText(
          find.byKey(const Key('personal-workout-name')), '내 산책');
      await tester.enterText(
          find.byKey(const Key('personal-workout-minutes')), '181');
      FocusManager.instance.primaryFocus?.unfocus();
      await tapWorkout(tester, 'personal-workout-prepare');
      expect(calls, 0);
      await tester.scrollUntilVisible(
          find.byKey(const Key('personal-workout-minutes')), -160,
          scrollable: find.byType(Scrollable).first);
      await tester.enterText(
          find.byKey(const Key('personal-workout-minutes')), '15');
      FocusManager.instance.primaryFocus?.unfocus();
      await tapWorkout(tester, 'personal-workout-prepare');
      await tapWorkout(tester, 'personal-workout-prepare');
      await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
      expect(find.byType(PersonalWorkoutPage), findsOneWidget);
      expect(calls, 1);
      pending.complete(false);
      await tester.pumpAndSettle();
      expect(
          find.text(strings.tr('workout_existing_execution')), findsOneWidget);
      await tester.scrollUntilVisible(
          find.byKey(const Key('personal-workout-name')), -160,
          scrollable: find.byType(Scrollable).first);
      expect(
          tester
              .widget<TextField>(find.byKey(const Key('personal-workout-name')))
              .controller!
              .text,
          '내 산책');
      expect(await store.load(), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
