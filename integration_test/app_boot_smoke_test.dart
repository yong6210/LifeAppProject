import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';

import 'package:life_app/main.dart' as app;
import 'package:life_app/features/onboarding/onboarding_page.dart';
import 'package:life_app/features/next_action/study_execution_page.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/timer_page.dart';
import 'package:life_app/features/next_action/study_action_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/services/db.dart';

/// Run only on a disposable dev simulator/emulator with fresh app data.
/// Uses main(), real providers/plugins/storage, and the real wall clock.
/// Does not grant permissions, sign in, or erase pre-existing app records.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('fresh app onboarding to a real one-minute study result',
      (tester) async {
    // Analytics installs an error reporter at boot; retain the test reporter so
    // later framework errors fail this test instead of disappearing into logs.
    final testErrorHandler = FlutterError.onError;
    await app.main().timeout(const Duration(seconds: 30));
    FlutterError.onError = testErrorHandler;

    Future<void> waitFor(bool Function() ready,
        {Duration timeout = const Duration(seconds: 30)}) async {
      final watch = Stopwatch()..start();
      while (!ready() && watch.elapsed < timeout) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(ready(), isTrue, reason: 'Timed out after $timeout');
    }

    await waitFor(() => find.byType(OnboardingPage).evaluate().isNotEmpty);
    final container = ProviderScope.containerOf(
        tester.element(find.byType(app.MyApp)),
        listen: false);
    final settings = await container.read(settingsFutureProvider.future);
    expect(settings.hasCompletedOnboarding, isFalse,
        reason:
            'Use a fresh disposable dev install; this test never clears data.');
    final db = await DB.instance();
    expect(await db.sessions.count(), 0,
        reason: 'Do not run the full-app test against existing user records.');
    final l10n =
        AppLocalizations.of(tester.element(find.byType(OnboardingPage)));
    String tr(String key) => l10n.tr(key);

    Future<void> tap(Finder target, {double scroll = 200}) async {
      if (target.evaluate().isEmpty) {
        await tester.scrollUntilVisible(target, scroll,
            scrollable: find
                .byWidgetPredicate((widget) =>
                    widget is Scrollable &&
                    widget.axisDirection == AxisDirection.down)
                .last);
      }
      // Let newly built carousel cards finish sliding before aligning them.
      for (var frame = 0; frame < 6; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await Scrollable.ensureVisible(tester.element(target.first),
          alignment: 0.5);
      await tester.pump(const Duration(milliseconds: 100));
      expect(target.first.hitTestable(), findsOneWidget);
      await tester.tap(target.first);
      await tester.pump(const Duration(milliseconds: 500));
    }

    var converted = false;
    Future<void> capture(String name) async {
      if (Platform.isAndroid && !converted) {
        await binding.convertFlutterSurfaceToImage();
        converted = true;
      }
      for (var frame = 0; frame < 6; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final bytes = await binding.takeScreenshot(name);
      final directory = Directory(
          '${(await getApplicationSupportDirectory()).path}/full_app_qa_artifacts');
      await directory.create(recursive: true);
      final file = File('${directory.path}/$name.png');
      await file.writeAsBytes(bytes);
      debugPrint('N3B_SCREENSHOT: ${file.path}');
    }

    await capture('full_app_onboarding');
    for (var page = 0; page < 5; page++) {
      if (find.byType(OnboardingPage).evaluate().isEmpty) break;
      final next = find.text(tr('onboarding_next_button'));
      if (next.evaluate().isNotEmpty) {
        await tap(next);
      } else {
        await tap(
            find.widgetWithText(FilledButton, tr('onboarding_start_button')));
        await waitFor(() => find.byType(OnboardingPage).evaluate().isEmpty);
        break;
      }
    }
    await waitFor(() => find.byType(OnboardingPage).evaluate().isEmpty);
    expect(
        (await container.read(settingsFutureProvider.future))
            .hasCompletedOnboarding,
        isTrue);
    await capture('full_app_home');
    await tester.ensureVisible(find.byKey(const Key('home_section_progress')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(tr('home_lb_reco_success')), findsNothing);
    await capture('full_app_records');
    await tap(find.byKey(const Key('home-next-study-action')), scroll: -200);
    await waitFor(
        () => find.byKey(const Key('study-task')).evaluate().isNotEmpty);
    await tester.enterText(
        find.byKey(const Key('study-task')), 'QA example task');
    await tester.enterText(find.byKey(const Key('study-minutes')), '2');
    await tap(find.text(tr('next_action_show')));
    await tap(find.descendant(
        of: find.byKey(const ValueKey('study-choice-1:1')),
        matching: find.byType(OutlinedButton)));
    await waitFor(() => find.byType(StudyExecutionPage).evaluate().isNotEmpty);
    final controller = container.read(timerControllerProvider.notifier);
    expect(controller.isStudyFlow, isTrue);
    expect(container.read(timerControllerProvider).isRunning, isFalse);
    await tap(find.byKey(const Key('study-execution-toggle')));
    await waitFor(() => container.read(timerControllerProvider).isRunning);
    debugPrint(
        'N3B_NOTIFICATION: ${container.read(timerControllerProvider).notificationStatus}');
    await waitFor(() =>
        container.read(timerControllerProvider).segmentRemainingSeconds <= 57);
    await tap(find.byKey(const Key('study-return-configuration')));
    expect(container.read(timerControllerProvider).isRunning, isFalse);
    final remaining =
        container.read(timerControllerProvider).segmentRemainingSeconds;
    await tester.pump(const Duration(seconds: 2));
    expect(container.read(timerControllerProvider).segmentRemainingSeconds,
        remaining);
    // Leave preparation and use the actual bedtime entry on Home. Merely
    // opening that entry must preserve the paused study execution.
    Navigator.of(tester.element(find.byType(StudyActionPage))).pop();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.scrollUntilVisible(
        find.byKey(const Key('home_section_routines')), 200,
        scrollable: find
            .byWidgetPredicate((widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down)
            .first);
    await tester.pumpAndSettle();
    final bedtimeEntry = find.text(tr('home_sleep_open'));
    final routineList = find.byWidgetPredicate((widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.right);
    // Horizontal gestures keep the outer list at the routine section. Generic
    // ensureVisible on a moving nested child can scroll the outer list away.
    for (var swipe = 0;
        swipe < 4 && bedtimeEntry.hitTestable().evaluate().isEmpty;
        swipe++) {
      await tester.drag(routineList, const Offset(-260, 0));
      await tester.pumpAndSettle();
    }
    expect(bedtimeEntry.hitTestable(), findsOneWidget);
    await tester.tap(bedtimeEntry);
    await tester.pump(const Duration(milliseconds: 500));
    await waitFor(() => find.byType(TimerPage).evaluate().isNotEmpty);
    expect(controller.isStudyFlow, isTrue);
    expect(container.read(timerControllerProvider).isRunning, isFalse);
    expect(container.read(timerControllerProvider).segmentRemainingSeconds,
        remaining);
    expect(find.text(tr('timer_existing_execution_opened')), findsOneWidget);
    await tester.pageBack();
    await tester.pump(const Duration(milliseconds: 500));
    await tap(find.byKey(const Key('home-next-study-action')), scroll: -200);
    await waitFor(() => find.byType(StudyActionPage).evaluate().isNotEmpty);
    await tap(find.text(tr('next_action_reuse_exact')));
    await waitFor(
        () => find.text(tr('next_action_resume')).evaluate().isNotEmpty);
    await tap(find.text(tr('next_action_resume')));
    await waitFor(() => find.byType(StudyExecutionPage).evaluate().isNotEmpty);
    expect(container.read(timerControllerProvider).segmentRemainingSeconds,
        remaining);
    await tap(find.byKey(const Key('study-execution-toggle')));
    await waitFor(
        () =>
            container.read(timerControllerProvider).currentSegment.type ==
            'rest',
        timeout: const Duration(seconds: 80));
    expect(container.read(timerControllerProvider).isRunning, isFalse);
    final rows = await db.sessions.where().findAll();
    expect(rows, hasLength(1));
    expect(rows.single.activeSeconds, 60);
    expect(rows.single.note, 'QA example task');
    expect(rows.single.tags, contains('timer_end:elapsed'));
    debugPrint(
        'N3B_NATIVE_RESULT: activeSeconds=${rows.single.activeSeconds}; records=${rows.length}; notification=${container.read(timerControllerProvider).notificationStatus}');
    await waitFor(
        () => find.text(tr('focus_result_recent')).evaluate().isNotEmpty);
    await tester.ensureVisible(find.text(tr('focus_result_recent')));
    await tester.pump(const Duration(milliseconds: 400));
    await capture('full_app_study_result');
    await tester.scrollUntilVisible(
        find.byKey(const Key('study-end-rest')), -200,
        scrollable: find.byType(Scrollable).last);
    await tap(find.byKey(const Key('study-end-rest')));
    expect(container.read(timerControllerProvider).sessionStartedAt, isNull);
    expect(await db.sessions.count(), 1);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 4)));
}
