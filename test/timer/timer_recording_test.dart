import 'dart:async';
import 'dart:convert';
import 'package:life_app/features/workout/data/workout_routes.dart';
import 'package:life_app/features/workout/models/workout_navigator_models.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/features/timer/timer_dependencies.dart';
import 'package:life_app/l10n/l10n_loader.dart';
import 'package:life_app/services/background/workmanager_scheduler.dart';
import 'package:life_app/models/routine.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/utils/session_day_accounting.dart';
import 'package:life_app/services/notification_schedule_status.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/session_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'timer_controller_test.dart'
    show
        FakeTimerAudio,
        FakeNotificationBridge,
        FakeForegroundBridge,
        FakeBackgroundBridge;

class FailingNotifications extends FakeNotificationBridge {
  bool failSchedule = false;
  bool failCancel = false;
  bool failVerification = false;
  @override
  Future<void> scheduleTimerEnd(
      {required int id,
      required String title,
      required String body,
      required DateTime scheduledAt}) async {
    if (failSchedule) {
      throw const NotificationScheduleException('denied',
          permissionRequired: true);
    }
    await super.scheduleTimerEnd(
        id: id, title: title, body: body, scheduledAt: scheduledAt);
  }

  @override
  Future<void> verifyTimerNotification(int id) async {
    if (failVerification) {
      throw const NotificationScheduleException('revoked',
          permissionRequired: true);
    }
  }

  @override
  Future<void> cancelNotificationRange(int baseId, int count) async {
    if (failCancel) throw StateError('cancel failed');
    await super.cancelNotificationRange(baseId, count);
  }
}

class ScheduledCompletionNotifications extends FakeNotificationBridge {
  final pending = <int>{};
  final visible = <int>{};
  final posts = <int>[];
  bool failSchedule = false;

  void deliver(int id) {
    if (pending.remove(id)) {
      visible.add(id);
      posts.add(id);
    }
  }

  @override
  Future<void> scheduleTimerEnd(
      {required int id,
      required String title,
      required String body,
      required DateTime scheduledAt}) async {
    if (failSchedule) {
      throw const NotificationScheduleException('denied',
          permissionRequired: true);
    }
    pending.add(id);
    await super.scheduleTimerEnd(
        id: id, title: title, body: body, scheduledAt: scheduledAt);
  }

  @override
  Future<void> showDone({required String mode}) async {
    visible.add(1001);
    posts.add(1001);
  }

  @override
  Future<void> cancelNotificationRange(int baseId, int count) async {
    pending.removeWhere((id) => id >= baseId && id < baseId + count);
    visible.removeWhere((id) => id >= baseId && id < baseId + count);
    await super.cancelNotificationRange(baseId, count);
  }

  @override
  Future<void> cancelTimerNotifications() async {
    visible.remove(1001);
    await super.cancelTimerNotifications();
  }
}

class FailingTimerPreferences extends Fake implements SharedPreferences {
  FailingTimerPreferences(this.inner);
  final SharedPreferences inner;
  int writes = 0;
  int? failWrite;
  @override
  String? getString(String key) => inner.getString(key);
  @override
  Future<bool> setString(String key, String value) async {
    writes++;
    if (writes == failWrite) return false;
    return inner.setString(key, value);
  }

  @override
  Future<bool> remove(String key) => inner.remove(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<Session> records;
  late List<ProviderContainer> containers;
  Completer<void>? saveGate;
  var saveFailures = 0;

  setUp(() {
    records = [];
    containers = [];
    saveGate = null;
    saveFailures = 0;
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });
  tearDown(() {
    for (final container in containers) {
      container.dispose();
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  void timerTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      try {
        await body(tester);
      } finally {
        for (final container in containers) {
          container.dispose();
        }
        containers.clear();
        await tester.pump(Duration.zero);
      }
    });
  }

  Future<TimerController> create(WidgetTester tester,
      {DateTime Function()? now,
      TimerNotificationBridge? notifications,
      Future<SharedPreferences> Function()? preferences}) async {
    final container = ProviderContainer(overrides: [
      timerControllerProvider.overrideWith(() => TimerController(
          now: now ?? tester.binding.clock.now, preferences: preferences)),
      timerDependenciesProvider.overrideWithValue(TimerDependencies(
          audio: FakeTimerAudio(),
          notifications: notifications ?? FakeNotificationBridge(),
          foreground: FakeForegroundBridge(),
          background: FakeBackgroundBridge())),
      settingsFutureProvider.overrideWith((ref) async => Settings()
        ..deviceId = 'test-device'
        ..focusMinutes = 1
        ..restMinutes = 1),
      addSessionProvider.overrideWith((ref, session) async {
        records.add(session);
        if (saveFailures > 0) {
          saveFailures--;
          throw StateError('DB unavailable');
        }
        await saveGate?.future;
      }),
    ]);
    containers.add(container);
    await tester.runAsync(() async {
      await loadAppLocalizations();
    });
    container.read(timerControllerProvider);
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    return container.read(timerControllerProvider.notifier);
  }

  Future<void> start(TimerController controller,
      {int segments = 1, bool studyFlow = false}) async {
    await controller.startCustomRoutine(
        routine: Routine()
          ..name = 'Recording test'
          ..steps = List.generate(
              segments,
              (_) => RoutineStep()
                ..mode = 'focus'
                ..durationMinutes = 1),
        autoStart: true,
        studyFlow: studyFlow);
  }

  Future<bool> startNavigator(TimerController controller) =>
      controller.startNavigatorWorkout(
          route: workoutNavigatorRoutes.first,
          target: const WorkoutNavigatorTarget.duration(
              discipline: WorkoutDiscipline.running,
              intensity: WorkoutIntensity.moderate,
              minutes: 35),
          voiceGuidanceEnabled: false,
          checklistCheckedCount: 0);

  timerTest(
      'workout entries preserve a paused study and its persisted execution',
      (tester) async {
    var controller = await create(tester);
    await start(controller, studyFlow: true);
    await tester.pump(const Duration(seconds: 7));
    await controller.toggleStartStop();
    final prefs = await SharedPreferences.getInstance();
    final before = prefs.getString('timer_state_v2');
    final state = controller.state;
    expect(await startNavigator(controller), isFalse);
    expect(await controller.startWorkoutLightPreset('run_light'), isFalse);
    expect(await controller.preparePersonalWorkout(name: '걷기', minutes: 10),
        isFalse);
    expect(identical(controller.state, state), isTrue);
    expect(prefs.getString('timer_state_v2'), before);
    expect(controller.isStudyFlow, isTrue);
    expect(records, isEmpty);
    containers.last.dispose();
    containers.removeLast();
    controller = await create(tester);
    expect(await startNavigator(controller), isFalse);
    expect(controller.state.segmentRemainingSeconds,
        state.segmentRemainingSeconds);
    expect(controller.isStudyFlow, isTrue);
  });

  timerTest(
      'two concurrent navigator starts accept one; workout pauses and resumes',
      (tester) async {
    final controller = await create(tester);
    final results = await Future.wait(
        [startNavigator(controller), startNavigator(controller)]);
    expect(results.where((value) => value).length, 1);
    expect(controller.state.isRunning, isTrue);
    expect(controller.state.mode, 'workout');
    final before = controller.state.segmentRemainingSeconds;
    await tester.pump(const Duration(seconds: 3));
    await controller.toggleStartStop();
    expect(controller.state.segmentRemainingSeconds, before - 3);
    final remaining = controller.state.segmentRemainingSeconds;
    await tester.pump(const Duration(seconds: 10));
    expect(controller.state.segmentRemainingSeconds, remaining);
    expect(await controller.startWorkoutLightPreset('run_light'), isFalse);
    await controller.toggleStartStop();
    expect(controller.state.isRunning, isTrue);
    expect(records, isEmpty);
  });

  timerTest(
      'invalid workout preset preserves the idle plan and concurrent preset selection is serialized',
      (tester) async {
    final controller = await create(tester);
    final state = controller.state;
    expect(await controller.startWorkoutLightPreset('unknown'), isFalse);
    expect(identical(controller.state, state), isTrue);
    final results = await Future.wait([
      controller.startWorkoutLightPreset('run_light'),
      controller.startWorkoutLightPreset('ride_light')
    ]);
    expect(results.where((value) => value).length, 1);
    expect(controller.state.workoutPresetId, 'run_light');
    expect(controller.state.isRunning, isFalse);
  });

  timerTest(
      'personal workout validates, serializes preparation, restores and records only elapsed time',
      (tester) async {
    var controller = await create(tester);
    final before = controller.state;
    expect(
        await controller.preparePersonalWorkout(name: '', minutes: 1), isFalse);
    expect(await controller.preparePersonalWorkout(name: '걷기', minutes: 181),
        isFalse);
    expect(identical(controller.state, before), isTrue);
    final prepared = await Future.wait([
      controller.preparePersonalWorkout(name: '내 산책', minutes: 1),
      controller.preparePersonalWorkout(name: '다른 운동', minutes: 2),
    ]);
    expect(prepared, [true, false]);
    expect(controller.state.isRunning, isFalse);
    expect(controller.state.currentSegment.label, '내 산책');
    expect(records, isEmpty);
    await controller.toggleStartStop();
    await tester.pump(const Duration(seconds: 3));
    await controller.toggleStartStop();
    expect(controller.state.remainingSeconds, 57);
    containers.last.dispose();
    containers.removeLast();
    controller = await create(tester);
    expect(controller.state.currentSegment.id, 'personal_workout');
    expect(controller.state.currentSegment.label, '내 산책');
    expect(controller.state.remainingSeconds, 57);
    expect(controller.state.isRunning, isFalse);
    await tester.pump(const Duration(seconds: 10));
    expect(controller.state.remainingSeconds, 57);
    await controller.toggleStartStop();
    await tester.pump(const Duration(seconds: 57));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(records, hasLength(1));
    expect(records.single.type, 'workout');
    expect(records.single.activeSeconds, 60);
    expect(
        (await SharedPreferences.getInstance()).getString('workout_reports_v1'),
        isNull);
    expect(controller.state.isRunning, isFalse);
  });

  for (final hasRest in [false, true]) {
    timerTest('study finishes only after final segment (rest: $hasRest)',
        (tester) async {
      final controller = await create(tester);
      final container = containers.last;
      await controller.startCustomRoutine(
          routine: Routine()
            ..steps = [
              RoutineStep()
                ..mode = 'focus'
                ..durationMinutes = 1,
              if (hasRest)
                RoutineStep()
                  ..mode = 'rest'
                  ..durationMinutes = 1,
            ],
          autoStart: true,
          autoAdvance: false,
          studyFlow: true);
      saveFailures = 1;
      await tester.pump(const Duration(minutes: 1));
      for (var i = 0; i < 20; i++) {
        await tester.pump(Duration.zero);
      }
      expect(container.read(studyExecutionFinishedProvider), isFalse);
      expect(container.read(focusCompletionSaveProvider),
          FocusCompletionSavePhase.failed);
      await controller.retryFocusCompletion();
      if (hasRest) {
        expect(container.read(studyExecutionFinishedProvider), isFalse);
        expect(controller.state.currentSegment.type, 'rest');
        await controller.toggleStartStop();
        await tester.pump(const Duration(minutes: 1));
        for (var i = 0; i < 20; i++) {
          await tester.pump(Duration.zero);
        }
      }
      expect(container.read(studyExecutionFinishedProvider), isTrue);
      expect(await controller.hasUnfinishedExecution(), isFalse);
      // The failed DB attempt and retry use one logical focus execution.
      expect(records.map((r) => r.executionId).toSet(), hasLength(1));
      await controller.reset();
      expect(container.read(studyExecutionFinishedProvider), isFalse);
    });
  }

  for (final workout in [false, true]) {
    for (final deliveredFirst in [false, true]) {
      timerTest(
          'one scheduled completion: workout=$workout OS first=$deliveredFirst',
          (tester) async {
        final notifications = ScheduledCompletionNotifications();
        final controller = await create(tester, notifications: notifications);
        if (workout) {
          await controller.preparePersonalWorkout(
              name: 'Test workout', minutes: 1);
          await controller.toggleStartStop();
        } else {
          await start(controller, studyFlow: true);
        }
        if (deliveredFirst) notifications.deliver(4200);
        await tester.pump(const Duration(minutes: 1));
        for (var i = 0; i < 20; i++) {
          await tester.pump(Duration.zero);
        }
        if (!deliveredFirst) notifications.deliver(4200);
        expect(records, hasLength(1));
        expect(records.single.durationSeconds, 60);
        expect(await controller.hasUnfinishedExecution(), isFalse);
        expect(controller.state.isRunning, isFalse);
        expect(notifications.visible, {4200});
        expect(notifications.posts, [4200]);
        await controller.reset();
        expect(notifications.visible, isEmpty);
        expect(notifications.pending, isEmpty);
        expect(notifications.posts, [4200]);
      });
    }
  }

  timerTest('failed reservation finishes without a second delivery path',
      (tester) async {
    final notifications = ScheduledCompletionNotifications()
      ..failSchedule = true;
    final controller = await create(tester, notifications: notifications);
    await start(controller, studyFlow: true);
    expect(controller.state.notificationStatus,
        TimerNotificationStatus.permissionRequired);
    await tester.pump(const Duration(minutes: 1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(notifications.posts, isEmpty);
    expect(notifications.pending, isEmpty);
    expect(records, hasLength(1));
    expect(await controller.hasUnfinishedExecution(), isFalse);
    expect(containers.last.read(studyExecutionFinishedProvider), isTrue);
  });

  for (final dismissed in [false, true]) {
    timerTest(
        'expired restore does not repost a delivered alert (dismissed=$dismissed)',
        (tester) async {
      var clock = DateTime.utc(2026, 9, 19, 10);
      final notifications = ScheduledCompletionNotifications();
      final first =
          await create(tester, now: () => clock, notifications: notifications);
      await start(first, studyFlow: true);
      containers.removeLast().dispose();
      clock = clock.add(const Duration(minutes: 2));
      notifications.deliver(4200);
      if (dismissed) notifications.visible.clear();
      final restored =
          await create(tester, now: () => clock, notifications: notifications);
      for (var i = 0; i < 20; i++) {
        await tester.pump(Duration.zero);
      }
      expect(await restored.hasUnfinishedExecution(), isFalse);
      expect(records, hasLength(1));
      expect(notifications.posts, [4200]);
      expect(notifications.visible, dismissed ? <int>{} : {4200});
    });
  }

  timerTest(
      'last segment keeps its own ID while stale neighboring IDs are cleared',
      (tester) async {
    final notifications = ScheduledCompletionNotifications();
    final controller = await create(tester, notifications: notifications);
    await start(controller, segments: 2);
    await tester.pump(const Duration(minutes: 1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(controller.state.currentSegmentIndex, 1);
    if (!controller.state.isRunning) await controller.toggleStartStop();
    notifications.pending.addAll({4200, 4211});
    await tester.pump(const Duration(minutes: 1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(notifications.pending, {4210});
    notifications.deliver(4210);
    expect(notifications.posts, [4210]);
    expect(records, hasLength(2));
  });

  timerTest('pause cancels delivery and resume keeps only the new deadline',
      (tester) async {
    final notifications = ScheduledCompletionNotifications();
    final controller = await create(tester, notifications: notifications);
    await start(controller);
    await tester.pump(const Duration(seconds: 5));
    await controller.toggleStartStop();
    notifications.deliver(4200);
    expect(notifications.posts, isEmpty);
    await controller.toggleStartStop();
    await tester.pump(const Duration(minutes: 1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    notifications.deliver(4200);
    expect(notifications.posts, [4200]);
    expect(records.single.durationSeconds, 60);
  });

  timerTest('manual reset cancels the pending completion before its deadline',
      (tester) async {
    final notifications = ScheduledCompletionNotifications();
    final controller = await create(tester, notifications: notifications);
    await start(controller);
    await tester.pump(const Duration(seconds: 5));
    await controller.reset();
    notifications.deliver(4200);
    expect(notifications.posts, isEmpty);
    expect(notifications.pending, isEmpty);
    expect(records, isEmpty);
  });

  timerTest('study manual finish waits for DB retry and durable idle snapshot',
      (tester) async {
    final controller = await create(tester);
    final container = containers.last;
    await controller.startCustomRoutine(
        routine: Routine()
          ..steps = [
            RoutineStep()
              ..mode = 'focus'
              ..durationMinutes = 1,
          ],
        autoStart: true,
        studyFlow: true);
    await tester.pump(const Duration(seconds: 15));
    saveFailures = 1;
    await expectLater(controller.finishFocusSession(), throwsStateError);
    expect(container.read(studyExecutionFinishedProvider), isFalse);
    saveGate = Completer<void>();
    final saving = controller.finishFocusSession();
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(container.read(studyExecutionFinishedProvider), isFalse);
    saveGate!.complete();
    await saving;
    expect(container.read(studyExecutionFinishedProvider), isTrue);
    expect(
        container.read(focusFinishStateProvider).phase, FocusFinishPhase.saved);
    await start(controller);
    expect(container.read(studyExecutionFinishedProvider), isFalse);
  });

  for (final hasRest in [false, true]) {
    timerTest(
        'pause at deadline commits focus before the next tick (rest: $hasRest)',
        (tester) async {
      var clock = DateTime.utc(2026, 9, 19, 10);
      final controller = await create(tester, now: () => clock);
      await controller.startCustomRoutine(
        routine: Routine()
          ..steps = [
            RoutineStep()
              ..mode = 'focus'
              ..durationMinutes = 1,
            if (hasRest)
              RoutineStep()
                ..mode = 'rest'
                ..durationMinutes = 1,
          ],
        autoStart: true,
        autoAdvance: false,
        studyFlow: true,
      );
      // Advance the wall clock without allowing the periodic callback to run.
      clock = clock.add(const Duration(minutes: 1));
      await controller.toggleStartStop();
      expect(records, hasLength(1));
      expect(records.single.durationSeconds, 60);
      expect(records.single.endedAt, clock);
      expect(controller.state.isRunning, isFalse);
      if (hasRest) {
        expect(controller.state.currentSegment.type, 'rest');
        expect(controller.state.segmentStartedAt, isNull);
      }
      await tester.pump(const Duration(seconds: 2));
      expect(records, hasLength(1));
    });
  }

  for (final reopen in [false, true]) {
    timerTest(
        'cancelled finish at zero preserves the real end on resume (reopen: $reopen)',
        (tester) async {
      var clock = DateTime.utc(2026, 9, 19, 10);
      var controller = await create(tester, now: () => clock);
      await start(controller);
      clock = clock.add(const Duration(minutes: 1));
      final deadline = clock;
      // Opening the finish sheet pauses; dismissing it saves no outcome.
      await controller.pauseForFocusFinish();
      expect(records, isEmpty);
      expect(controller.state.segmentRemainingSeconds, 0);
      clock = clock.add(const Duration(minutes: 5));
      if (reopen) {
        containers.removeLast().dispose();
        controller = await create(tester, now: () => clock);
      }
      await controller.toggleStartStop();
      expect(records, hasLength(1));
      expect(records.single.durationSeconds, 60);
      expect(records.single.endedAt, deadline);
      expect(controller.state.isRunning, isFalse);
      expect(records.single.tags, contains('timer_end:elapsed'));
    });
  }

  timerTest('deadline pause with failed record keeps a same-ID retry',
      (tester) async {
    var clock = DateTime.utc(2026, 9, 19, 10);
    final controller = await create(tester, now: () => clock);
    await start(controller);
    saveFailures = 1;
    clock = clock.add(const Duration(minutes: 1));
    await controller.toggleStartStop();
    expect(containers.last.read(focusCompletionSaveProvider),
        FocusCompletionSavePhase.failed);
    expect(controller.state.isRunning, isFalse);
    final failedId = records.single.executionId;
    await controller.retryFocusCompletion();
    expect(records, hasLength(2)); // attempted writes, not two stored rows
    expect(records.last.executionId, failedId);
    expect(records.last.durationSeconds, 60);
    expect(containers.last.read(focusCompletionSaveProvider),
        FocusCompletionSavePhase.idle);
  });

  timerTest(
      'existing execution check waits for saved timer restoration without replacing it',
      (tester) async {
    final first = await create(tester);
    expect(await first.hasUnfinishedExecution(), isFalse);
    await start(first);
    await tester.pump(const Duration(seconds: 5));
    await first.toggleStartStop();
    final remaining = first.state.segmentRemainingSeconds;
    containers.removeLast().dispose();
    final prefs = await SharedPreferences.getInstance();
    final gate = Completer<SharedPreferences>();
    final restored = await create(tester, preferences: () => gate.future);
    var completed = false;
    final checking = restored.hasUnfinishedExecution().then((value) {
      completed = true;
      return value;
    });
    await tester.pump();
    expect(completed, isFalse);
    gate.complete(prefs);
    for (var i = 0; i < 20; i++) {
      await tester.pump();
    }
    expect(await checking, isTrue);
    expect(restored.state.isRunning, isFalse);
    expect(restored.state.segmentRemainingSeconds, remaining);
    expect(records, isEmpty);
    await restored.reset();
    expect(await restored.hasUnfinishedExecution(), isFalse);
  });

  test('background guard uses the same deadline after ticks and pauses', () {
    final deadline = DateTime.utc(2026, 9, 18, 10, 6);
    final snapshot = <String, dynamic>{
      'isRunning': true,
      'segmentStartedAt': DateTime.utc(2026, 9, 18, 10).toIso8601String(),
      'segmentRemaining': 20,
      'segmentEndAt': deadline.toIso8601String(),
    };
    expect(timerGuardDeadline(snapshot), deadline);
    snapshot['isRunning'] = false;
    expect(timerGuardDeadline(snapshot), isNull);
    snapshot['isRunning'] = true;
    snapshot.remove('segmentEndAt');
    expect(timerGuardDeadline(snapshot), isNull);
  });

  timerTest('sleep timer does not access the microphone without opt-in',
      (tester) async {
    var microphoneCalls = 0;
    const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      microphoneCalls++;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final controller = await create(tester);
    await controller.startCustomRoutine(
        routine: Routine()
          ..name = 'Sleep without recording'
          ..steps = [
            RoutineStep()
              ..mode = 'sleep'
              ..durationMinutes = 1
          ],
        autoStart: true);
    await tester.pump(const Duration(seconds: 2));
    expect(containers.last.read(timerControllerProvider).isRunning, isTrue);
    expect(microphoneCalls, 0);
  });

  timerTest('new study preparation cannot replace running or paused execution',
      (tester) async {
    final controller = await create(tester);
    await start(controller);
    await tester.pump(const Duration(seconds: 12));
    final original = containers.last.read(timerControllerProvider);
    final replacement = Routine()
      ..name = 'Replacement'
      ..steps = [
        RoutineStep()
          ..mode = 'focus'
          ..durationMinutes = 8
      ];
    expect(
        await controller.startCustomRoutine(
            routine: replacement, onlyIfIdle: true),
        isFalse);
    expect(containers.last.read(timerControllerProvider).totalSeconds,
        original.totalSeconds);
    await controller.toggleStartStop();
    final paused = containers.last.read(timerControllerProvider);
    expect(
        await controller.startCustomRoutine(
            routine: replacement, onlyIfIdle: true),
        isFalse);
    final preserved = containers.last.read(timerControllerProvider);
    expect(preserved.sessionStartedAt, paused.sessionStartedAt);
    expect(preserved.remainingSeconds, paused.remainingSeconds);
    expect(records, isEmpty);
  });

  timerTest('navigation prepares a mode only while idle', (tester) async {
    final controller = await create(tester);
    expect(await controller.selectModeIfIdle('sleep'), isTrue);
    expect(controller.state.mode, 'sleep');
    expect(controller.state.isRunning, isFalse);
    await start(controller);
    await tester.pump(const Duration(seconds: 12));
    final running = controller.state;
    expect(await controller.selectModeIfIdle('sleep'), isFalse);
    expect(controller.state.mode, running.mode);
    expect(controller.state.sessionStartedAt, running.sessionStartedAt);
    expect(controller.state.remainingSeconds, running.remainingSeconds);
    expect(controller.state.isRunning, isTrue);
    await controller.toggleStartStop();
    final paused = controller.state;
    expect(await controller.selectModeIfIdle('sleep'), isFalse);
    expect(controller.state.remainingSeconds, paused.remainingSeconds);
    expect(controller.state.isRunning, isFalse);
    expect(records, isEmpty);
  });

  timerTest('navigation waits for restoration before checking idle',
      (tester) async {
    final first = await create(tester);
    await start(first);
    await tester.pump(const Duration(seconds: 12));
    await first.toggleStartStop();
    final paused = first.state;
    containers.removeLast().dispose();
    final preferences = Completer<SharedPreferences>();
    final restored =
        await create(tester, preferences: () => preferences.future);
    bool? prepared;
    final selecting =
        restored.selectModeIfIdle('sleep').then((value) => prepared = value);
    await tester.pump();
    expect(prepared, isNull);
    preferences.complete(await SharedPreferences.getInstance());
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    await selecting;
    expect(prepared, isFalse);
    expect(restored.state.mode, paused.mode);
    expect(restored.state.sessionStartedAt, paused.sessionStartedAt);
    expect(restored.state.remainingSeconds, paused.remainingSeconds);
    expect(restored.state.isRunning, isFalse);
  });

  timerTest('prepared study routine waits for the user before starting a break',
      (tester) async {
    final controller = await create(tester);
    await controller.startCustomRoutine(
        routine: Routine()
          ..name = 'Study'
          ..steps = [
            RoutineStep()
              ..mode = 'focus'
              ..durationMinutes = 1,
            RoutineStep()
              ..mode = 'rest'
              ..durationMinutes = 1
          ],
        onlyIfIdle: true,
        autoAdvance: false);
    expect(containers.last.read(timerControllerProvider).isRunning, isFalse);
    await controller.toggleStartStop();
    await tester.pump(const Duration(minutes: 1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    final current = containers.last.read(timerControllerProvider);
    expect(current.currentSegment.type, 'rest');
    expect(current.isRunning, isFalse);
    expect(records.length, 1);
    expect(records.single.type, 'focus');
    expect(await controller.selectModeIfIdle('sleep'), isFalse);
    expect(controller.state.currentSegment.type, 'rest');
    expect(controller.state.isRunning, isFalse);
  });

  timerTest(
      'finish saves only active seconds and keeps progress self-report separate',
      (tester) async {
    final controller = await create(tester);
    await start(controller);
    await tester.pump(const Duration(seconds: 12));
    await controller.toggleStartStop();
    await tester.pump(const Duration(seconds: 30));
    await controller.toggleStartStop();
    await tester.pump(const Duration(seconds: 8));
    await controller.pauseForFocusFinish();
    final stoppedAt = tester.binding.clock.now();
    await tester.pump(const Duration(seconds: 50));
    final receipt = await controller.finishFocusSession(
        outcome: StudyOutcome.partial, task: 'Review');
    expect(receipt.seconds, 20);
    expect(receipt.endedAt, stoppedAt);
    expect(records.single.activeSeconds, 20);
    expect(records.single.tags, contains('study_outcome:partial'));
    expect(records.single.note, 'Review');
    expect(containers.last.read(timerControllerProvider).isRunning, isFalse);
    expect(
        containers.last.read(timerControllerProvider).sessionStartedAt, isNull);
    expect(containers.last.read(focusFinishStateProvider).phase,
        FocusFinishPhase.saved);
    await controller.finishFocusSession();
    expect(records, hasLength(1));
    await start(controller);
    expect(containers.last.read(focusFinishStateProvider).phase,
        FocusFinishPhase.idle);
    await tester.pump(const Duration(seconds: 5));
    final next = await controller.finishFocusSession();
    expect(next.executionId, isNot(receipt.executionId));
    expect(next.seconds, 5);
    expect(records, hasLength(2));
  });

  timerTest(
      'natural completion retains task across restart without inventing an outcome',
      (tester) async {
    var controller = await create(tester);
    await controller.startCustomRoutine(
        routine: Routine()
          ..steps = [
            RoutineStep()
              ..mode = 'focus'
              ..durationMinutes = 1,
            RoutineStep()
              ..mode = 'rest'
              ..durationMinutes = 1,
          ],
        focusTaskLabel: 'Review mistakes',
        autoStart: true,
        autoAdvance: false);
    await tester.pump(const Duration(seconds: 20));
    containers.removeLast().dispose();
    await tester.pump(const Duration(seconds: 50));
    controller = await create(tester);
    expect(records.single.note, 'Review mistakes');
    expect(records.single.tags, ['timer_end:elapsed']);
    expect(records.single.activeSeconds, 60);
    expect(controller.state.currentSegment.type, 'rest');
    expect(controller.state.isRunning, isFalse);
  });

  timerTest('natural DB failure holds the completed block for a same-ID retry',
      (tester) async {
    final controller = await create(tester);
    await start(controller, segments: 2);
    saveFailures = 1;
    await tester.pump(const Duration(minutes: 1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(containers.last.read(focusCompletionSaveProvider),
        FocusCompletionSavePhase.failed);
    expect(controller.state.currentSegmentIndex, 0);
    expect(controller.state.isRunning, isFalse);
    await expectLater(controller.reset(), throwsStateError);
    await expectLater(controller.finishFocusSession(), throwsStateError);
    await expectLater(controller.toggleStartStop(), throwsStateError);
    final key = records.single.executionId;
    await controller.retryFocusCompletion();
    expect(records, hasLength(2));
    expect(records.last.executionId, key);
    expect(records.last.activeSeconds, 60);
    expect(controller.state.currentSegmentIndex, 1);
    expect(controller.state.isRunning, isFalse);
    expect(containers.last.read(focusCompletionSaveProvider),
        FocusCompletionSavePhase.idle);
  });

  timerTest(
      'failed natural save replays on restart and does not start the next block',
      (tester) async {
    var controller = await create(tester);
    await start(controller, segments: 2);
    saveFailures = 1;
    await tester.pump(const Duration(minutes: 1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    final first = records.single;
    containers.removeLast().dispose();
    await tester.pump(const Duration(minutes: 2));
    controller = await create(tester);
    expect(records, hasLength(2));
    expect(records.last.executionId, first.executionId);
    expect(records.last.endedAt, first.endedAt);
    expect(controller.state.currentSegmentIndex, 1);
    expect(controller.state.isRunning, isFalse);
  });

  timerTest(
      'study flow marker survives pause and restart; only final rest can be ended',
      (tester) async {
    var controller = await create(tester);
    await controller.startCustomRoutine(
        routine: Routine()
          ..steps = [
            RoutineStep()
              ..mode = 'focus'
              ..durationMinutes = 1,
            RoutineStep()
              ..mode = 'rest'
              ..durationMinutes = 1,
          ],
        studyFlow: true,
        focusTaskLabel: 'Review',
        autoAdvance: false,
        autoStart: true);
    await expectLater(controller.endStudyRest(), throwsStateError);
    await tester.pump(const Duration(seconds: 20));
    await controller.toggleStartStop();
    containers.removeLast().dispose();
    await tester.pump(Duration.zero);
    controller = await create(tester);
    expect(controller.isStudyFlow, isTrue);
    expect(controller.focusTaskLabel, 'Review');
    expect(controller.state.segmentRemainingSeconds, 40);
    await controller.toggleStartStop();
    await tester.pump(const Duration(seconds: 40));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(controller.state.currentSegment.type, 'rest');
    expect(records, hasLength(1));
    expect(containers.last.read(studyExecutionFinishedProvider), isFalse);
    await controller.endStudyRest();
    expect(containers.last.read(studyExecutionFinishedProvider), isTrue);
    expect(records.single.activeSeconds, 60);
    expect(controller.state.sessionStartedAt, isNull);
    expect(
        await controller.startCustomRoutine(
            routine: Routine()
              ..steps = [
                RoutineStep()
                  ..mode = 'focus'
                  ..durationMinutes = 2,
              ],
            onlyIfIdle: true,
            studyFlow: true),
        isTrue);
    expect(containers.last.read(studyExecutionFinishedProvider), isFalse);
  });

  timerTest('study rest exit rejects foreign timers and pending natural writes',
      (tester) async {
    final controller = await create(tester);
    await controller.selectMode('rest');
    expect(controller.isStudyFlow, isFalse);
    await expectLater(controller.endStudyRest(), throwsStateError);
    await controller.startCustomRoutine(
        routine: Routine()
          ..steps = [
            RoutineStep()
              ..mode = 'focus'
              ..durationMinutes = 1,
            RoutineStep()
              ..mode = 'rest'
              ..durationMinutes = 1,
          ],
        studyFlow: true,
        autoStart: true,
        autoAdvance: false);
    saveFailures = 1;
    await tester.pump(const Duration(minutes: 1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    await expectLater(controller.endStudyRest(), throwsStateError);
    await controller.retryFocusCompletion();
    await controller.endStudyRest();
    await controller.selectMode('sleep');
    expect(controller.isStudyFlow, isFalse);
  });

  timerTest('partial finish retains civil-day seconds across midnight',
      (tester) async {
    final base = tester.binding.clock.now();
    final startTime = DateTime(2026, 9, 18, 23, 59, 40);
    final controller = await create(tester,
        now: () => startTime.add(tester.binding.clock.now().difference(base)));
    await start(controller);
    await tester.pump(const Duration(seconds: 30));
    await controller.finishFocusSession(outcome: StudyOutcome.complete);
    expect(records.single.activeSeconds, 30);
    expect(jsonDecode(records.single.activeDaySecondsJson!),
        {'2026-09-18': 20, '2026-09-19': 10});
    expect(records.single.tags, contains('study_outcome:complete'));
  });

  timerTest('DB failure freezes the same payload across retry and app restart',
      (tester) async {
    var controller = await create(tester);
    await start(controller);
    await tester.pump(const Duration(seconds: 15));
    saveFailures = 1;
    await expectLater(
        controller.finishFocusSession(outcome: StudyOutcome.partial),
        throwsStateError);
    final first = records.single;
    await expectLater(controller.toggleStartStop(), throwsStateError);
    await expectLater(controller.reset(), throwsStateError);
    await expectLater(controller.selectMode('sleep'), throwsStateError);
    await expectLater(controller.selectModeIfIdle('sleep'), throwsStateError);
    containers.last.dispose();
    await tester.pump(Duration.zero);
    await tester.pump(const Duration(minutes: 3));
    controller = await create(tester);
    expect(containers.last.read(timerControllerProvider).isRunning, isFalse);
    expect(containers.last.read(focusFinishStateProvider).phase,
        FocusFinishPhase.failed);
    final result =
        await controller.finishFocusSession(outcome: StudyOutcome.complete);
    expect(result.executionId, first.executionId);
    expect(result.seconds, 15);
    expect(result.outcome, StudyOutcome.partial);
    expect(records.last.endedAt, first.endedAt);
    // Two write attempts share a key; the repository test checks physical rows.
    expect(records.last.executionId, first.executionId);
    containers.last.dispose();
    await tester.pump(Duration.zero);
    await create(tester);
    expect(containers.last.read(focusFinishStateProvider).receipt!.seconds, 15);
    expect(containers.last.read(focusFinishStateProvider).phase,
        FocusFinishPhase.saved);
  });

  timerTest('failed recovery write prevents DB commit and can retry',
      (tester) async {
    final prefs =
        FailingTimerPreferences(await SharedPreferences.getInstance());
    final controller = await create(tester, preferences: () async => prefs);
    await start(controller);
    await tester.pump(const Duration(seconds: 10));
    await controller.pauseForFocusFinish();
    prefs.failWrite = prefs.writes + 1;
    await expectLater(
        controller.finishFocusSession(outcome: StudyOutcome.partial),
        throwsStateError);
    expect(records, isEmpty);
    await tester.pump(const Duration(minutes: 1));
    final result = await controller.finishFocusSession();
    expect(result.seconds, 10);
    expect(result.outcome, StudyOutcome.partial);
  });

  timerTest('pending finish survives a changed plan and blocks workout presets',
      (tester) async {
    var controller = await create(tester);
    await start(controller);
    await tester.pump(const Duration(seconds: 11));
    saveFailures = 1;
    await expectLater(
        controller.finishFocusSession(task: 'Keep my task'), throwsStateError);
    await expectLater(
        controller.startWorkoutLightPreset('unknown'), throwsStateError);
    final key = records.single.executionId;
    containers.last.dispose();
    await tester.pump(Duration.zero);
    final prefs = await SharedPreferences.getInstance();
    final snapshot =
        jsonDecode(prefs.getString('timer_state_v2')!) as Map<String, dynamic>;
    // Simulate a configuration change that invalidates the old timer segments.
    snapshot['mode'] = 'focus';
    await prefs.setString('timer_state_v2', jsonEncode(snapshot));
    controller = await create(tester);
    expect(containers.last.read(focusFinishStateProvider).phase,
        FocusFinishPhase.failed);
    await expectLater(controller.reset(), throwsStateError);
    final receipt = await controller.finishFocusSession();
    expect(receipt.executionId, key);
    expect(receipt.seconds, 11);
    expect(receipt.note, 'Keep my task');
  });

  timerTest(
      'crash after DB commit but before final receipt replays the same key',
      (tester) async {
    final prefs =
        FailingTimerPreferences(await SharedPreferences.getInstance());
    var controller = await create(tester, preferences: () async => prefs);
    await start(controller, studyFlow: true);
    await tester.pump(const Duration(seconds: 14));
    await controller.pauseForFocusFinish();
    // Pending journal, idle+journal, then finalized receipt.
    prefs.failWrite = prefs.writes + 3;
    await expectLater(controller.finishFocusSession(), throwsStateError);
    expect(containers.last.read(studyExecutionFinishedProvider), isFalse);
    final key = records.single.executionId;
    containers.last.dispose();
    await tester.pump(Duration.zero);
    controller = await create(tester, preferences: () async => prefs);
    expect(containers.last.read(studyExecutionFinishedProvider), isFalse);
    await controller.finishFocusSession();
    expect(containers.last.read(studyExecutionFinishedProvider), isTrue);
    expect(records, hasLength(2));
    expect(records.last.executionId, key);
    expect(records.last.activeSeconds, 14);
  });

  timerTest('concurrent finish and reset cannot replace a pending DB write',
      (tester) async {
    final controller = await create(tester);
    await start(controller);
    await tester.pump(const Duration(seconds: 10));
    saveGate = Completer<void>();
    final saving = controller.finishFocusSession();
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    await expectLater(controller.finishFocusSession(), throwsStateError);
    await expectLater(controller.reset(), throwsStateError);
    saveGate!.complete();
    await saving;
    expect(records, hasLength(1));
  });

  timerTest('zero elapsed finish creates no execution record', (tester) async {
    final controller = await create(tester);
    await start(controller);
    await expectLater(controller.finishFocusSession(), throwsStateError);
    expect(records, isEmpty);
  });

  timerTest('pause time is excluded while real start/end timestamps survive',
      (tester) async {
    final controller = await create(tester);
    await start(controller);
    final began = controller.state.segmentStartedAt;
    await tester.pump(const Duration(seconds: 20));
    await controller.toggleStartStop();
    expect(controller.state.segmentRemainingSeconds, 40);
    await tester.pump(const Duration(minutes: 5));
    await controller.toggleStartStop();
    expect(controller.state.segmentStartedAt, began);
    await tester.pump(const Duration(seconds: 40));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(records, hasLength(1));
    expect(records.single.activeSeconds, 60);
    expect(records.single.startedAt, began);
    expect(
        records.single.endedAt!.difference(began!), const Duration(minutes: 6));
  });

  timerTest(
      'running snapshot restores from deadline without counting elapsed twice',
      (tester) async {
    final first = await create(tester);
    await start(first);
    await tester.pump(const Duration(seconds: 20));
    await tester.pump(Duration.zero);
    containers.removeLast().dispose();
    await tester.pump(const Duration(seconds: 10));
    final restored = await create(tester);
    expect(restored.state.isRunning, isTrue);
    expect(restored.state.segmentRemainingSeconds, 30);
    await tester.pump(const Duration(seconds: 30));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(records, hasLength(1));
    expect(records.single.durationSeconds, 60);
  });

  timerTest('paused snapshot survives restart without counting time away',
      (tester) async {
    final first = await create(tester);
    await start(first);
    final began = first.state.segmentStartedAt;
    await tester.pump(const Duration(seconds: 20));
    await first.toggleStartStop();
    containers.removeLast().dispose();
    await tester.pump(const Duration(minutes: 5));
    final restored = await create(tester);
    expect(restored.state.isRunning, isFalse);
    expect(restored.state.segmentRemainingSeconds, 40);
    expect(restored.state.segmentStartedAt, began);
    await restored.toggleStartStop();
    await tester.pump(const Duration(seconds: 40));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(records.single.durationSeconds, 60);
  });

  timerTest('next segment retains its deadline and completes', (tester) async {
    final controller = await create(tester);
    await start(controller, segments: 2);
    await tester.pump(const Duration(minutes: 1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(records, hasLength(1));
    expect(controller.state.currentSegmentIndex, 1);
    await tester.pump(const Duration(minutes: 1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(records, hasLength(2));
    expect(records.map((s) => s.durationSeconds), [60, 60]);
  });

  timerTest('late restore records only the elapsed segment and pauses the next',
      (tester) async {
    final first = await create(tester);
    await start(first, segments: 2);
    final deadline =
        first.state.segmentStartedAt!.add(const Duration(minutes: 1));
    containers.removeLast().dispose();
    await tester.pump(const Duration(minutes: 5));
    final restored = await create(tester);
    expect(records, hasLength(1));
    expect(records.single.endedAt, deadline);
    expect(restored.state.currentSegmentIndex, 1);
    expect(restored.state.isRunning, isFalse);
    expect(restored.state.segmentStartedAt, isNull);
    containers.removeLast().dispose();
    await create(tester);
    expect(records, hasLength(1));
  });

  timerTest('slow persistence cannot complete the same segment twice',
      (tester) async {
    final controller = await create(tester);
    await start(controller);
    saveGate = Completer<void>();
    await tester.pump(const Duration(minutes: 1));
    await tester.pump(Duration.zero);
    await tester.pump(const Duration(seconds: 5));
    expect(records, hasLength(1));
    saveGate!.complete();
    await tester.pump(Duration.zero);
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(records, hasLength(1));
  });

  timerTest('legacy running snapshot preserves remaining time paused',
      (tester) async {
    final first = await create(tester);
    await start(first);
    await tester.pump(const Duration(seconds: 20));
    await tester.pump(Duration.zero);
    containers.removeLast().dispose();
    final prefs = await SharedPreferences.getInstance();
    final data =
        jsonDecode(prefs.getString('timer_state_v2')!) as Map<String, dynamic>;
    data.remove('segmentEndAt');
    await prefs.setString('timer_state_v2', jsonEncode(data));
    await tester.pump(const Duration(minutes: 2));
    final restored = await create(tester);
    expect(restored.state.isRunning, isFalse);
    expect(restored.state.segmentRemainingSeconds, 40);
    expect(records, isEmpty);
  });
  timerTest('stale completion snapshot replays the same durable execution key',
      (tester) async {
    final first = await create(tester);
    await start(first, segments: 2);
    final prefs = await SharedPreferences.getInstance();
    final snapshot = prefs.getString('timer_state_v2')!;
    final savedKey = (jsonDecode(snapshot) as Map)['executionId'];
    expect(savedKey, isNotEmpty);
    await tester.pump(const Duration(minutes: 1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(records.single.executionId, savedKey);
    containers.removeLast().dispose();
    // Simulate DB having committed while the next preferences write was lost.
    await prefs.setString('timer_state_v2', snapshot);
    await create(tester);
    expect(records, hasLength(2)); // These are save attempts, not DB rows.
    expect(records[1].executionId, records[0].executionId);
    expect(records[1].activeDaySecondsJson, records[0].activeDaySecondsJson);
  });

  timerTest('repeating the same routine creates a different execution key',
      (tester) async {
    final controller = await create(tester);
    for (var i = 0; i < 2; i++) {
      await start(controller);
      await tester.pump(const Duration(minutes: 1));
      for (var j = 0; j < 20; j++) {
        await tester.pump(Duration.zero);
      }
    }
    expect(records, hasLength(2));
    expect(records[0].executionId, isNot(records[1].executionId));
  });

  timerTest('midnight pause and restart retain only each days active seconds',
      (tester) async {
    final origin = tester.binding.clock.now();
    final began = DateTime(2026, 9, 18, 23, 59, 30);
    DateTime now() => began.add(tester.binding.clock.now().difference(origin));
    final first = await create(tester, now: now);
    await start(first);
    await tester.pump(const Duration(seconds: 20));
    await first.toggleStartStop();
    containers.removeLast().dispose();
    await tester.pump(const Duration(minutes: 5));
    final restored = await create(tester, now: now);
    await restored.toggleStartStop();
    await tester.pump(const Duration(seconds: 40));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(records, hasLength(1));
    expect(jsonDecode(records.single.activeDaySecondsJson!), {
      '2026-09-18': 20,
      '2026-09-19': 40,
    });
    expect(sessionMinutesByDay(records.single), {
      DateTime(2026, 9, 18): 0,
      DateTime(2026, 9, 19): 1,
    });
  });

  timerTest(
      'late restore splits active time at midnight using the old deadline',
      (tester) async {
    final origin = tester.binding.clock.now();
    final began = DateTime(2026, 9, 18, 23, 59, 30);
    DateTime now() => began.add(tester.binding.clock.now().difference(origin));
    final first = await create(tester, now: now);
    await start(first);
    containers.removeLast().dispose();
    await tester.pump(const Duration(hours: 3));
    await create(tester, now: now);
    expect(jsonDecode(records.single.activeDaySecondsJson!), {
      '2026-09-18': 30,
      '2026-09-19': 30,
    });
    expect(records.single.endedAt, DateTime(2026, 9, 19, 0, 0, 30));
  });
  timerTest(
      'interrupted late completion replays closed allocation without adding it twice',
      (tester) async {
    final first = await create(tester);
    await start(first, segments: 2);
    containers.removeLast().dispose();
    await tester.pump(const Duration(minutes: 2));
    saveGate = Completer<void>();
    await create(tester);
    final prefs = await SharedPreferences.getInstance();
    final pending = prefs.getString('timer_state_v2')!;
    expect((jsonDecode(pending) as Map)['completionPending'], isTrue);
    expect((jsonDecode(pending) as Map)['isRunning'], isFalse);
    saveGate!.complete();
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    containers.removeLast().dispose();
    saveGate = null;
    saveFailures = 0;
    await prefs.setString('timer_state_v2', pending);
    final restored = await create(tester);
    expect(records, hasLength(2));
    expect(records[0].executionId, records[1].executionId);
    expect(records[0].activeDaySecondsJson, records[1].activeDaySecondsJson);
    expect(restored.state.currentSegmentIndex, 1);
    expect(restored.state.isRunning, isFalse);
  });
  timerTest('notification denial does not abort timer execution or saving',
      (tester) async {
    final notifications = FailingNotifications()..failSchedule = true;
    final controller = await create(tester, notifications: notifications);
    await start(controller);
    expect(controller.state.isRunning, isTrue);
    expect(controller.state.notificationStatus,
        TimerNotificationStatus.permissionRequired);
    await tester.pump(const Duration(minutes: 1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(Duration.zero);
    }
    expect(records, hasLength(1));
    expect(controller.state.isRunning, isFalse);
  });

  timerTest(
      'cancel failure still persists pause and reports unknown notification state',
      (tester) async {
    final notifications = FailingNotifications();
    final controller = await create(tester, notifications: notifications);
    await start(controller);
    notifications.failCancel = true;
    await controller.toggleStartStop();
    expect(controller.state.isRunning, isFalse);
    expect(controller.state.notificationStatus, TimerNotificationStatus.failed);
    final prefs = await SharedPreferences.getInstance();
    expect((jsonDecode(prefs.getString('timer_state_v2')!) as Map)['isRunning'],
        isFalse);
  });

  timerTest(
      'foreground recheck reports revoked permission without rescheduling',
      (tester) async {
    final notifications = FailingNotifications();
    final controller = await create(tester, notifications: notifications);
    await start(controller);
    expect(
        controller.state.notificationStatus, TimerNotificationStatus.scheduled);
    notifications.failVerification = true;
    await controller.refreshNotificationStatus();
    expect(controller.state.notificationStatus,
        TimerNotificationStatus.permissionRequired);
    expect(notifications.timerEndCalls, hasLength(1));
  });

  test(
      'background repair uses the current segment identity and rejects legacy/invalid IDs',
      () {
    final snapshot = <String, dynamic>{
      'currentIndex': 1,
      'segments': [<String, dynamic>{}, <String, dynamic>{}],
      'notificationRepairId': 4213
    };
    expect(timerGuardNotificationId(snapshot), 4213);
    snapshot['notificationRepairId'] = 4200;
    expect(timerGuardNotificationId(snapshot), isNull);
    snapshot.remove('notificationRepairId');
    expect(timerGuardNotificationId(snapshot), isNull);
  });
  timerTest(
      'paused restore retries previously failed notification cancellation',
      (tester) async {
    final notifications = FailingNotifications();
    final first = await create(tester, notifications: notifications);
    await start(first);
    notifications.failCancel = true;
    await first.toggleStartStop();
    containers.removeLast().dispose();
    notifications.failCancel = false;
    final before = notifications.cancelRangeCount;
    final restored = await create(tester, notifications: notifications);
    expect(notifications.cancelRangeCount, greaterThan(before));
    expect(restored.state.isRunning, isFalse);
    expect(restored.state.notificationStatus,
        TimerNotificationStatus.notScheduled);
  });
}
