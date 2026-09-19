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
import 'package:life_app/features/schedule/schedule_page.dart';
import 'package:life_app/features/sleep/bedtime_plan_page.dart';
import 'package:life_app/features/sleep/bedtime_plan_store.dart';
import 'package:life_app/features/sleep/bedtime_sound_controller.dart';
import 'package:life_app/features/sleep/bedtime_sound_page.dart';
import 'package:life_app/features/sleep/sleep_report_editor.dart';
import 'package:life_app/features/sleep/sleep_report_store.dart';
import 'package:life_app/features/sleep/sleep_reports_page.dart';
import 'package:life_app/features/timer/timer_controller.dart';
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
/// This walks an evening/morning sequence without claiming an overnight test.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('day, preserved study, bedtime sound and morning report',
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
          '${(await getApplicationSupportDirectory()).path}/day_sleep_qa');
      await directory.create(recursive: true);
      final file = File('${directory.path}/$name.png');
      await file.writeAsBytes(bytes);
      debugPrint('DAY_JOURNEY_SCREENSHOT: ${file.path}');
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

    // Create today's synthetic appointment through the actual schedule editor.
    await key('home-day-schedule');
    await tap(find.byType(FloatingActionButton));
    await waitFor(() => find.byType(TextField).evaluate().isNotEmpty);
    await tester.enterText(
        find.byWidgetPredicate((widget) =>
            widget is TextField &&
            widget.decoration?.labelText == tr('schedule_field_title')),
        'QA day appointment');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 400));
    await tap(find.descendant(
        of: find.byType(BottomSheet),
        matching: find.widgetWithText(FilledButton, tr('common_add'))));
    await waitFor(() => find.byType(BottomSheet).evaluate().isEmpty);
    final schedule = jsonEncode(
        (await container.read(scheduleStoreProvider).loadEntries())
            .map((entry) => entry.toJson())
            .toList());
    await back(SchedulePage);
    expect(find.textContaining('QA day appointment'), findsWidgets);

    // Start and pause real study time before visiting the bedtime plan.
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
    await key('home-bedtime-plan');
    await key('bedtime-save'); // explicit save of tomorrow's displayed plan
    await waitFor(() => find.byType(BedtimePlanPage).evaluate().isEmpty);
    final plan = prefs.getString(BedtimePlanStore.storageKey);
    expect(plan, isNotNull);
    await key('home-bedtime-plan');
    await capture('bedtime_plan');
    await key('bedtime-open-sound');
    await waitFor(() => !container.read(bedtimeSoundControllerProvider).busy);
    await key('bed-sound-play');
    await waitFor(
        () => container.read(bedtimeSoundControllerProvider).error != null);
    expect(container.read(bedtimeSoundControllerProvider).error,
        'bed_sound_timer_busy');
    expect(container.read(bedtimeSoundControllerProvider).hasDeadline, isFalse);
    expect(container.read(timerControllerProvider).segmentRemainingSeconds,
        remaining);
    expect(container.read(timerControllerProvider).isRunning, isFalse);
    expect(await db.sessions.count(), 0);
    await key('bed-sound-back');
    await back(BedtimePlanPage);
    debugPrint(
        'DAY_JOURNEY: schedule saved; plan kept paused study; sound blocked without replacing it');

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

    await key('home-bedtime-sound');
    await waitFor(() => !container.read(bedtimeSoundControllerProvider).busy);
    await key('bed-sound-15');
    await key('bed-sound-play');
    await waitFor(() =>
        container.read(bedtimeSoundControllerProvider).phase ==
        BedtimeSoundPhase.playing);
    final deadline = container.read(bedtimeSoundControllerProvider).endsAt;
    await capture('bedtime_sound');
    await key('bed-sound-play'); // pause
    await waitFor(() =>
        container.read(bedtimeSoundControllerProvider).phase ==
        BedtimeSoundPhase.paused);
    expect(container.read(bedtimeSoundControllerProvider).endsAt, deadline);
    await key('bed-sound-play'); // explicit resume
    await waitFor(() =>
        container.read(bedtimeSoundControllerProvider).phase ==
        BedtimeSoundPhase.playing);
    expect(container.read(bedtimeSoundControllerProvider).endsAt, deadline);
    await key('bed-sound-back');
    await waitFor(() => find.byType(BedtimeSoundPage).evaluate().isEmpty);
    expect((await container.read(bedtimeSoundStoreProvider).load()).endsAt,
        isNull);
    await key('home-bedtime-sound');
    await waitFor(() => !container.read(bedtimeSoundControllerProvider).busy);
    expect(container.read(bedtimeSoundControllerProvider).phase,
        BedtimeSoundPhase.idle);
    await key('bed-sound-back');
    expect(await container.read(sleepReportStoreProvider).load(), isEmpty);

    // A morning report is a separate explicit action; no overnight inference.
    await key('home-sleep-report');
    await key('sleep-report-today');
    expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('sleep-report-save')))
            .onPressed,
        isNull);
    await key('sleep-report-asleep-unknown');
    await key('sleep-report-awake-unknown');
    await key('sleep-report-save');
    await waitFor(() => find.byType(SleepReportEditor).evaluate().isEmpty);
    expect(
        (await container.read(sleepReportStoreProvider).load())
            .single
            .intervalMinutes,
        isNull);
    await key('sleep-report-today');
    await key('sleep-report-asleep-time');
    final material = MaterialLocalizations.of(
        tester.element(find.byType(SleepReportEditor)));
    await tap(find.text(material.okButtonLabel).last);
    await tap(find.text(material.okButtonLabel).last);
    await key('sleep-report-save');
    await waitFor(() => find.byType(SleepReportEditor).evaluate().isEmpty);
    await capture('morning_report');
    final report =
        (await container.read(sleepReportStoreProvider).load()).single;
    expect(report.fellAsleepAt, isNotNull);
    expect(report.wokeAt, isNull);
    expect(report.intervalMinutes, isNull);
    await back(SleepReportsPage);

    // Reload real stores and verify each domain kept its own data.
    await prefs.reload();
    expect(prefs.getString(BedtimePlanStore.storageKey), plan);
    expect(
        jsonEncode((await container.read(scheduleStoreProvider).loadEntries())
            .map((entry) => entry.toJson())
            .toList()),
        schedule);
    final after = (await db.sessions.where().findAll()).single;
    expect(after.id, study.id);
    expect(after.executionId, study.executionId);
    expect(after.activeSeconds, study.activeSeconds);
    expect(after.type, 'focus');
    expect(await timer.hasUnfinishedExecution(), isFalse);
    expect(tester.takeException(), isNull);
    debugPrint(
        'DAY_JOURNEY: ${l10n.locale.languageCode}; schedule=1 unchanged; plan unchanged; '
        'study=${study.activeSeconds}s unchanged; sound closed/no auto-play; report=1 explicit/partial unknown');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
