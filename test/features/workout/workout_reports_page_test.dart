import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/workout/workout_report_editor.dart';
import 'package:life_app/features/workout/workout_report_store.dart';
import '../../support/workout_report_journey.dart';
import 'workout_report_store_test.dart' show WorkoutPreferences;

void main() {
  for (final language in ['ko', 'en']) {
    testWidgets(
        'record some/unknown/none, edit and delete at 320px in $language',
        (tester) async {
      tester.view.physicalSize = const Size(320, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final prefs = WorkoutPreferences();
      final store = WorkoutReportStore(preferences: () async => prefs);
      await pumpWorkoutReports(tester, store, language);
      await exerciseWorkoutJourney(tester, store);
    });
  }
  testWidgets(
      'failed save keeps draft; pending retry blocks double taps and navigation',
      (tester) async {
    final prefs = WorkoutPreferences()..failWrite = true;
    final store = WorkoutReportStore(preferences: () async => prefs);
    final strings = await pumpWorkoutReports(tester, store, 'ko');
    await tapWorkout(tester, 'workout-report-add');
    await tapWorkout(tester, 'workout-report-save');
    expect(find.text(strings.tr('workout_report_invalid_activity')),
        findsOneWidget);
    expect(prefs.writes, 0);
    await tester.enterText(
        find.byKey(const Key('workout-report-activity')), '샌드위치');
    await tapWorkout(tester, 'workout-report-save');
    expect(find.text(strings.tr('workout_report_save_error')), findsOneWidget);
    expect(await store.load(), isEmpty);
    expect(
        tester
            .widget<TextField>(find.byKey(const Key('workout-report-activity')))
            .controller!
            .text,
        '샌드위치');
    prefs.failWrite = false;
    prefs.pending = Completer<void>();
    await tester.tap(find.byKey(const Key('workout-report-save')));
    await tester.pump();
    expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('workout-report-save')))
            .onPressed,
        isNull);
    await tester.tap(find.byKey(const Key('workout-report-save')));
    await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await tester.pump();
    expect(find.byType(WorkoutReportEditor), findsOneWidget);
    expect(prefs.writes, 2);
    prefs.pending!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutReportEditor), findsNothing);
    expect(await store.load(), hasLength(1));
  });
  testWidgets('unreadable history shows retry and no write entry',
      (tester) async {
    final prefs = WorkoutPreferences();
    prefs.values[WorkoutReportStore.storageKey] = '{bad';
    final strings = await pumpWorkoutReports(
        tester, WorkoutReportStore(preferences: () async => prefs), 'en');
    expect(find.text(strings.tr('workout_report_load_error')), findsOneWidget);
    expect(find.byKey(const Key('workout-report-add')), findsNothing);
    expect(prefs.writes, 0);
  });
  testWidgets('canceling time picker keeps the original activity time',
      (tester) async {
    final store =
        WorkoutReportStore(preferences: () async => WorkoutPreferences());
    await pumpWorkoutReports(tester, store, 'en');
    await tapWorkout(tester, 'workout-report-add');
    final before = tester
        .widget<Text>(find.byKey(const Key('workout-report-time-value')))
        .data;
    await tapWorkout(tester, 'workout-report-pick-time');
    final material =
        MaterialLocalizations.of(tester.element(find.byType(DatePickerDialog)));
    await tester.tap(find.text(material.okButtonLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(material.cancelButtonLabel));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<Text>(find.byKey(const Key('workout-report-time-value')))
            .data,
        before);
  });
}
