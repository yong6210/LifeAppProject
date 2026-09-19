import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:isar/isar.dart';
import 'package:life_app/features/next_action/study_action_page.dart';
import 'package:life_app/features/next_action/study_execution_page.dart';
import 'package:life_app/features/onboarding/onboarding_page.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/features/sleep/bedtime_plan_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/main.dart' as app;
import 'package:life_app/models/session.dart';
import 'package:life_app/providers/online_services_policy.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/repositories/session_repository.dart';
import 'package:life_app/repositories/settings_repository.dart';
import 'package:life_app/services/backup/backup_service.dart';
import 'package:life_app/services/backup/encryption_key_manager.dart';
import 'package:life_app/services/db.dart';
import 'package:path_provider/path_provider.dart';

/// Run only on a disposable dev simulator/emulator with fresh app data.
/// Uses main(), real providers/plugins/storage, and the real wall clock.
/// Does not grant permissions, sign in, or erase pre-existing app records.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('fresh app onboarding to a real one-minute study result',
      (tester) async {
    const verifyOffline = bool.fromEnvironment('LIFEAPP_VERIFY_OFFLINE');
    const verifyBackup =
        verifyOffline || bool.fromEnvironment('LIFEAPP_VERIFY_LOCAL_BACKUP');
    if (verifyOffline) {
      // Host tooling stays online; only the disposable test device is isolated.
      // This reachability probe complements the recorded OS network state.
      var reachable = false;
      try {
        final socket = await Socket.connect('1.1.1.1', 443,
            timeout: const Duration(seconds: 3));
        socket.destroy();
        reachable = true;
      } on SocketException {
        // Expected when the device has no internet route.
      } on TimeoutException {
        // Also fail closed on an isolated device.
      }
      expect(reachable, isFalse,
          reason: 'Disable networking on the QA device first.');
      expect(const OnlineServicesPolicy.fromEnvironment().requiresFirebase,
          isFalse);
      debugPrint('OFFLINE_QA: public TCP probe unreachable');
    }
    // Analytics installs an error reporter at boot; retain the test reporter so
    // later framework errors fail this test instead of disappearing into logs.
    final testErrorHandler = FlutterError.onError;
    await app.main().timeout(const Duration(seconds: 30));
    FlutterError.onError = testErrorHandler;
    if (verifyOffline) {
      expect(Firebase.apps, isEmpty,
          reason: 'Dart must not initialize Firebase in local mode.');
    }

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
    await tester.pumpAndSettle();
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
    await waitFor(() => find.byType(BedtimePlanPage).evaluate().isNotEmpty);
    // Wait only for navigation: this page also has repeating visual animations.
    await waitFor(() =>
        ModalRoute.of(tester.element(find.byType(BedtimePlanPage)))
            ?.animation
            ?.status ==
        AnimationStatus.completed);
    expect(controller.isStudyFlow, isTrue);
    expect(container.read(timerControllerProvider).isRunning, isFalse);
    expect(container.read(timerControllerProvider).segmentRemainingSeconds,
        remaining);
    // The bedtime plan is independent of the paused study timer.
    expect(find.byKey(const Key('bedtime-wake-value')), findsOneWidget);
    // WidgetTester.pageBack searches the English tooltip "Back", which does
    // not find a Korean Material back button. Tap the actual route control.
    await tap(find.descendant(
        of: find.byType(BedtimePlanPage), matching: find.byType(BackButton)));
    await tester.pump(const Duration(milliseconds: 500));
    await tap(find.byKey(const Key('home-next-study-action')), scroll: -200);
    await waitFor(() => find.byType(StudyActionPage).evaluate().isNotEmpty);
    await waitFor(() =>
        find.byKey(const Key('study-open-existing')).evaluate().isNotEmpty);
    await capture('full_app_study_resume');
    await tap(find.byKey(const Key('study-open-existing')));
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
    await waitFor(() => find
        .byKey(const Key('study-execution-finished'))
        .evaluate()
        .isNotEmpty);
    expect(find.byKey(const Key('study-execution-toggle')), findsNothing);
    expect(find.byKey(const Key('study-execution-countdown')), findsNothing);
    expect(container.read(timerControllerProvider).sessionStartedAt, isNull);
    expect(await db.sessions.count(), 1);
    await capture('full_app_study_finished');
    if (verifyBackup) {
      final backupService = BackupService(
        keyManager: EncryptionKeyManager(),
        settingsDataSource:
            IsarBackupSettingsDataSource(SettingsRepository(db)),
      );
      final file = await backupService.createEncryptedBackup();
      expect(await file.exists(), isTrue);
      expect(await file.length(), greaterThan(0));
      expect(await file.readAsString(), isNot(contains('QA example task')));
      final metadata = await backupService.readMetadata(file);
      expect(metadata.schemaVersion, greaterThan(0));
      expect(await db.sessions.count(), 1);
      expect(Firebase.apps, isEmpty);
      final prepared = await backupService.prepareRestore(file);
      final originalId = rows.single.id;
      final repo = SessionRepository(db);
      await repo.add(Session()
        ..type = 'focus'
        ..deviceId = settings.deviceId
        ..startedAt = DateTime.now()
        ..endedAt = DateTime.now().add(const Duration(seconds: 1))
        ..note = 'QA restore-only marker');
      expect(await db.sessions.count(), 2);
      await backupService.restorePrepared(prepared);
      expect(await DB.instance(), same(db));
      expect(db.isOpen, isTrue);
      expect(await db.sessions.count(), 1);
      expect((await db.sessions.get(originalId))?.note, 'QA example task');
      final restoredSettings = await SettingsRepository(db).ensure();
      expect(restoredSettings.backupHistory.first.action, 'restore');
      await SettingsRepository(db).update((s) => s.focusMinutes = 17);
      expect((await SettingsRepository(db).ensure()).focusMinutes, 17);
      await tester.pump(const Duration(milliseconds: 500));
      debugPrint(
          'LOCAL_BACKUP_QA: encrypted backup restored; live handle and original record preserved; cached repository writable');
    }

    // Reusing a configuration must prepare a new execution, not replay the
    // previous completed focus or start the timer merely by opening it.
    await tap(find.byKey(const Key('study-return-configuration')));
    await waitFor(() => find.byType(StudyActionPage).evaluate().isNotEmpty);
    await waitFor(
        () => container.read(existingStudyTimerProvider).valueOrNull == false);
    expect(find.byKey(const Key('study-open-existing')), findsNothing);
    await tap(find.text(tr('next_action_reuse_exact')));
    await waitFor(() => find.byType(StudyExecutionPage).evaluate().isNotEmpty);
    expect(container.read(timerControllerProvider).isRunning, isFalse);
    expect(container.read(timerControllerProvider).segmentRemainingSeconds, 60);
    expect(container.read(timerControllerProvider).sessionStartedAt, isNull);
    expect(find.byKey(const Key('study-execution-finished')), findsNothing);
    expect(await db.sessions.count(), 1);
    await tap(find.byKey(const Key('study-execution-toggle')));
    await waitFor(() =>
        container.read(timerControllerProvider).segmentRemainingSeconds <= 55);
    await tap(find.text(tr('focus_finish_action')));
    // The previous natural result behind the modal has the same outcome text.
    // Select the current finish question, never the obscured older record.
    await tap(find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text(tr('focus_finish_outcome_unconfirmed'))));
    await waitFor(() => find
        .byKey(const Key('study-execution-finished'))
        .evaluate()
        .isNotEmpty);
    final receipt = container.read(focusFinishStateProvider).receipt!;
    final finalRows = await db.sessions.where().findAll();
    expect(finalRows, hasLength(2));
    final firstRecord = finalRows.singleWhere((r) => r.id == rows.single.id);
    final secondRecord = finalRows.singleWhere((r) => r.id != rows.single.id);
    expect(firstRecord.activeSeconds, 60);
    expect(secondRecord.executionId, isNot(firstRecord.executionId));
    expect(secondRecord.activeSeconds, inInclusiveRange(5, 59));
    expect(secondRecord.activeSeconds, receipt.seconds);
    expect(secondRecord.note, 'QA example task');
    expect(secondRecord.tags, contains('study_outcome:unconfirmed'));
    expect(container.read(timerControllerProvider).isRunning, isFalse);
    expect(await controller.hasUnfinishedExecution(), isFalse);
    await capture('full_app_study_second_result');
    debugPrint('STUDY_JOURNEY_QA: first=60s; second=${receipt.seconds}s; '
        'records=2; distinct execution IDs; no unfinished execution');
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
