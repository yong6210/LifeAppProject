import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/timer/timer_controller.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<Session> records;
  late List<ProviderContainer> containers;
  Completer<void>? saveGate;

  setUp(() {
    records = [];
    containers = [];
    saveGate = null;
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
      TimerNotificationBridge? notifications}) async {
    final container = ProviderContainer(overrides: [
      timerControllerProvider.overrideWith(
          () => TimerController(now: now ?? tester.binding.clock.now)),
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

  Future<void> start(TimerController controller, {int segments = 1}) async {
    await controller.startCustomRoutine(
        routine: Routine()
          ..name = 'Recording test'
          ..steps = List.generate(
              segments,
              (_) => RoutineStep()
                ..mode = 'focus'
                ..durationMinutes = 1),
        autoStart: true);
  }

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
