import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:isar/isar.dart';
import 'package:life_app/features/next_action/study_action_page.dart';
import 'package:life_app/features/next_action/study_execution_page.dart';
import 'package:life_app/features/onboarding/onboarding_page.dart';
import 'package:life_app/features/sleep/bedtime_plan_store.dart';
import 'package:life_app/features/sleep/sleep_report_store.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/timer_page.dart';
import 'package:life_app/features/workout/workout_navigator_page.dart';
import 'package:life_app/features/workout/workout_reports_page.dart';
import 'package:life_app/features/workout/workout_report.dart';
import 'package:life_app/features/workout/workout_report_editor.dart';
import 'package:life_app/features/workout/workout_report_store.dart';
import 'package:life_app/features/workout/personal_workout_page.dart';
import 'package:life_app/features/workout/workout_navigator_controller.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/main.dart' as app;
import 'package:life_app/models/session.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/services/db.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Only run on a disposable dev emulator/simulator with no existing app data.
/// Real main, UI, providers, clock, files, Isar and audio; no provider overrides.
/// Verifies direct home return to paused study/workout and preserved records.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('home reopens study and workout without changing execution',
      (tester) async {
    Future<void> waitFor(bool Function() ready) async {
      final watch = Stopwatch()..start();
      while (!ready() && watch.elapsed < const Duration(seconds: 30)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(ready(), isTrue, reason: 'Journey step timed out');
    }

    Future<void> tap(Finder target, {double scroll = 200}) async {
      if (target.evaluate().isEmpty) {
        await tester.scrollUntilVisible(target, scroll,
            scrollable: find
                .byWidgetPredicate((widget) =>
                    widget is Scrollable &&
                    widget.axisDirection == AxisDirection.down)
                .last);
      }
      await tester.pump(const Duration(milliseconds: 600));
      await Scrollable.ensureVisible(tester.element(target.first),
          alignment: 0.5);
      await tester.pump(const Duration(milliseconds: 300));
      expect(target.first.hitTestable(), findsOneWidget);
      await tester.tap(target.first);
      for (var frame = 0; frame < 5; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> key(String value, {double scroll = 200}) =>
        tap(find.byKey(Key(value)), scroll: scroll);
    Future<void> back(Type page) => tap(find.descendant(
        of: find.byType(page), matching: find.byType(BackButton)));
    var converted = false;
    Future<void> capture(String name) async {
      if (Platform.isAndroid && !converted) {
        await binding.convertFlutterSurfaceToImage();
        converted = true;
      }
      await tester.pump(const Duration(milliseconds: 400));
      final bytes = await binding.takeScreenshot(name);
      final directory = Directory(
          '${(await getApplicationSupportDirectory()).path}/workout_qa');
      await directory.create(recursive: true);
      final file = File('${directory.path}/$name.png');
      await file.writeAsBytes(bytes);
      debugPrint('WORKOUT_SCREENSHOT: ${file.path}');
    }

    final testErrors = FlutterError.onError;
    await app.main().timeout(const Duration(seconds: 30));
    FlutterError.onError = testErrors;
    await waitFor(() => find.byType(OnboardingPage).evaluate().isNotEmpty);
    final container = ProviderScope.containerOf(
        tester.element(find.byType(app.MyApp)),
        listen: false);
    expect(
        (await container.read(settingsFutureProvider.future))
            .hasCompletedOnboarding,
        isFalse);
    final db = await DB.instance();
    final prefs = await SharedPreferences.getInstance();
    expect(await db.sessions.count(), 0, reason: 'Fresh QA install required');
    expect(prefs.getString(BedtimePlanStore.storageKey), isNull);
    expect(prefs.getString(SleepReportStore.storageKey), isNull);
    final l10n =
        AppLocalizations.of(tester.element(find.byType(OnboardingPage)));
    String tr(String value) => l10n.tr(value);
    for (var page = 0; page < 5; page++) {
      if (find.byType(OnboardingPage).evaluate().isEmpty) break;
      final next = find.text(tr('onboarding_next_button'));
      await tap(next.evaluate().isNotEmpty
          ? next
          : find.widgetWithText(FilledButton, tr('onboarding_start_button')));
    }
    await waitFor(() => find.byType(OnboardingPage).evaluate().isEmpty);
    await waitFor(() => !container.read(scheduleControllerProvider).isLoading);
    expect(container.read(scheduleControllerProvider).error, isNull);
    expect(container.read(scheduleControllerProvider).entries, isEmpty);

    // Start and pause real study time before visiting workout preparation.
    await key('home-next-study-action', scroll: -200);
    await tester.enterText(find.byKey(const Key('study-task')), 'QA day study');
    await tester.enterText(find.byKey(const Key('study-minutes')), '2');
    FocusManager.instance.primaryFocus?.unfocus();
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tap(find.text(tr('next_action_show')));
    await tap(find.descendant(
        of: find.byKey(const ValueKey('study-choice-1:1')),
        matching: find.byType(OutlinedButton)));
    await waitFor(() => find.byType(StudyExecutionPage).evaluate().isNotEmpty);
    final timer = container.read(timerControllerProvider.notifier);
    await key('study-execution-toggle');
    await waitFor(() =>
        container.read(timerControllerProvider).segmentRemainingSeconds <= 57);
    await key('study-return-configuration');
    final remaining =
        container.read(timerControllerProvider).segmentRemainingSeconds;
    expect(container.read(timerControllerProvider).isRunning, isFalse);
    await back(StudyActionPage);
    Future<void> openWorkout() async {
      final heading = find.byKey(const Key('home_section_routines'));
      await tester.scrollUntilVisible(heading, 200,
          scrollable: find
              .byWidgetPredicate((w) =>
                  w is Scrollable && w.axisDirection == AxisDirection.down)
              .first);
      await tester.pump(const Duration(milliseconds: 600));
      await Scrollable.ensureVisible(tester.element(heading), alignment: 0.05);
      await tester.pump(const Duration(milliseconds: 600));
      final entry = find.text(tr('home_workout_open'));
      final horizontal = find.byWidgetPredicate((widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.right);
      for (var i = 0; i < 4 && entry.hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(horizontal, const Offset(-250, 0));
        await tester.pump(const Duration(milliseconds: 600));
      }
      await tap(entry);
      await waitFor(
          () => find.byType(WorkoutNavigatorPage).evaluate().isNotEmpty);
      await waitFor(() => container.read(workoutNavigatorProvider).isHydrated);
    }

    // Home must open the paused study directly, without visiting preparation.
    final studySnapshot = prefs.getString('timer_state_v2');
    await key('home-open-execution', scroll: -200);
    await waitFor(() => find.byType(StudyExecutionPage).evaluate().isNotEmpty);
    expect(container.read(timerControllerProvider).isRunning, isFalse);
    expect(container.read(timerControllerProvider).segmentRemainingSeconds,
        remaining);
    expect(prefs.getString('timer_state_v2'), studySnapshot);
    await back(StudyExecutionPage);
    await capture('home_study_resume');
    await openWorkout();
    await key('workout-start');
    await waitFor(() =>
        find.byKey(const Key('workout-start-blocked')).evaluate().isNotEmpty);
    expect(container.read(timerControllerProvider).segmentRemainingSeconds,
        remaining);
    expect(timer.isStudyFlow, isTrue);
    expect(prefs.getString('timer_state_v2'), studySnapshot);
    expect(await db.sessions.count(), 0);
    await capture('workout_blocked');
    await back(WorkoutNavigatorPage);
    // Finish the paused execution explicitly, preserving its actual elapsed time.
    await key('home-next-study-action', scroll: -200);
    await key('study-open-existing');
    expect(container.read(timerControllerProvider).segmentRemainingSeconds,
        remaining);
    await tap(find.text(tr('focus_finish_action')));
    await tap(find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text(tr('focus_finish_outcome_unconfirmed'))));
    await waitFor(() => find
        .byKey(const Key('study-execution-finished'))
        .evaluate()
        .isNotEmpty);
    expect(await timer.hasUnfinishedExecution(), isFalse);
    final study = (await db.sessions.where().findAll()).single;
    expect(study.note, 'QA day study');
    expect(study.activeSeconds, inInclusiveRange(3, 59));
    await key('study-return-configuration');
    await back(StudyActionPage);

    await openWorkout();
    // This test verifies timer handoff, not the sample route's fitness guidance.
    await container
        .read(workoutNavigatorProvider.notifier)
        .setVoiceGuidance(false);
    await key('workout-start');
    await waitFor(() =>
        find.byType(TimerPage).evaluate().isNotEmpty &&
        find.byType(WorkoutNavigatorPage).evaluate().isEmpty &&
        container.read(timerControllerProvider).isRunning);
    expect(find.byType(WorkoutNavigatorPage), findsNothing);
    expect(find.byKey(const Key('timer-execution-status')).hitTestable(),
        findsOneWidget);
    expect(container.read(timerControllerProvider).mode, 'workout');
    expect(container.read(timerControllerProvider).isRunning, isTrue);
    await tap(find.text(tr('timer_button_pause')));
    expect(container.read(timerControllerProvider).isRunning, isFalse);
    final workoutRemaining =
        container.read(timerControllerProvider).remainingSeconds;
    await tester.pump(const Duration(seconds: 2));
    expect(container.read(timerControllerProvider).remainingSeconds,
        workoutRemaining);
    final persisted = prefs.getString('timer_state_v2');
    final snapshot = jsonDecode(persisted!) as Map<String, dynamic>;
    expect(snapshot['mode'], 'workout');
    expect(snapshot['isRunning'], isFalse);
    await capture('workout_timer');
    final records = await db.sessions.where().findAll();
    expect(records.length, 1);
    expect(records.single.id, study.id);
    expect(records.single.activeSeconds, study.activeSeconds);
    // The new configuration must also preserve the paused workout.
    await back(TimerPage);
    await key('home-workout-record', scroll: -200);
    await key('personal-workout-open');
    await tester.enterText(
        find.byKey(const Key('personal-workout-name')), 'QA walk');
    await tester.enterText(
        find.byKey(const Key('personal-workout-minutes')), '1');
    FocusManager.instance.primaryFocus?.unfocus();
    await key('personal-workout-prepare');
    expect(find.byKey(const Key('personal-workout-existing')), findsOneWidget);
    expect(prefs.getString('timer_state_v2'), persisted);
    await key('personal-workout-existing');
    await waitFor(() => find.byType(PersonalWorkoutPage).evaluate().isEmpty);
    await tap(find.text(tr('timer_button_reset')));
    expect(await timer.hasUnfinishedExecution(), isFalse);
    await back(TimerPage);
    await key('personal-workout-open');
    await tester.enterText(
        find.byKey(const Key('personal-workout-name')), 'QA walk');
    await tester.enterText(
        find.byKey(const Key('personal-workout-minutes')), '1');
    FocusManager.instance.primaryFocus?.unfocus();
    await key('personal-workout-prepare');
    await waitFor(() => find.byType(PersonalWorkoutPage).evaluate().isEmpty);
    expect(container.read(timerControllerProvider).currentSegment.label,
        'QA walk');
    expect(container.read(timerControllerProvider).remainingSeconds, 60);
    expect(container.read(timerControllerProvider).isRunning, isFalse);
    expect(find.byKey(const Key('timer-execution-status')).hitTestable(),
        findsOneWidget);
    await tap(find.text(tr('timer_button_start')));
    await waitFor(
        () => container.read(timerControllerProvider).remainingSeconds < 58);
    await tap(find.text(tr('timer_button_pause')));
    final personalRemaining =
        container.read(timerControllerProvider).remainingSeconds;
    await capture('personal_workout_timer');
    await key('timer-workout-report');
    expect(find.byType(WorkoutReportEditor), findsOneWidget);
    expect(
        tester
            .widget<TextField>(find.byKey(const Key('workout-report-activity')))
            .controller!
            .text,
        'QA walk');
    expect(
        tester
            .widget<ChoiceChip>(
                find.byKey(const Key('workout-report-outcome-unknown')))
            .selected,
        isTrue);
    await key('workout-report-outcome-some');
    await tester.enterText(
        find.byKey(const Key('workout-report-note')), 'Stopped partway');
    FocusManager.instance.primaryFocus?.unfocus();
    await key('workout-report-save');
    await waitFor(() => find.byType(WorkoutReportEditor).evaluate().isEmpty);
    final reportStore = WorkoutReportStore();
    final report = (await reportStore.load()).single;
    expect(report.activity, 'QA walk');
    expect(report.outcome, WorkoutOutcome.some);
    expect(container.read(timerControllerProvider).remainingSeconds,
        personalRemaining);
    expect(container.read(timerControllerProvider).isRunning, isFalse);
    expect(await db.sessions.count(), 1);
    await back(TimerPage);
    await waitFor(() => find.byType(WorkoutReportsPage).evaluate().isNotEmpty);
    await key('workout-report-edit-${report.id}');
    await key('workout-report-outcome-unknown');
    await key('workout-report-save');
    await waitFor(() => find.byType(WorkoutReportEditor).evaluate().isEmpty);
    expect((await WorkoutReportStore().load()).single.outcome,
        WorkoutOutcome.unknown);
    await capture('personal_workout_report');
    await key('workout-report-edit-${report.id}');
    await key('workout-report-delete');
    await key('workout-report-confirm-delete');
    await waitFor(() => find.byType(WorkoutReportEditor).evaluate().isEmpty);
    expect(await WorkoutReportStore().load(), isEmpty);
    expect(await db.sessions.count(), 1);
    expect(container.read(timerControllerProvider).remainingSeconds,
        personalRemaining);
    await back(WorkoutReportsPage);
    await key('home-open-execution', scroll: -200);
    await waitFor(() => find.byType(TimerPage).evaluate().isNotEmpty);
    expect(container.read(timerControllerProvider).isRunning, isFalse);
    expect(container.read(timerControllerProvider).remainingSeconds,
        personalRemaining);
    expect(container.read(timerControllerProvider).currentSegment.label,
        'QA walk');
    expect(await db.sessions.count(), 1);
    await back(TimerPage);
    await waitFor(() =>
        find.byKey(const Key('home-open-execution')).evaluate().isNotEmpty);
    await capture('home_workout_resume');
    debugPrint(
        'HOME_EXECUTION_NATIVE: direct home study/workout return kept paused state, remaining time and existing records; both destination screens verified');
    expect(tester.takeException(), isNull);
  });
}
