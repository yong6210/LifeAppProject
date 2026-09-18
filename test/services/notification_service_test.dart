import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/services/notification_service.dart';
import 'package:life_app/services/notification_schedule_status.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  late List<MethodCall> calls;
  late Map<int, Map<String, dynamic>> pending;
  bool notificationAllowed = true,
      exactAllowed = true,
      dropReservations = false;
  int? failingId;
  bool keepCancelled = false;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    NotificationService.resetForTesting();
    calls = [];
    pending = {};
    notificationAllowed = true;
    exactAllowed = true;
    dropReservations = false;
    failingId = null;
    keepCancelled = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      final args = call.arguments as Map?;
      switch (call.method) {
        case 'initialize':
          return true;
        case 'areNotificationsEnabled':
          return notificationAllowed;
        case 'canScheduleExactNotifications':
          return exactAllowed;
        case 'zonedSchedule':
          final id = args!['id'] as int;
          if (id == failingId) throw PlatformException(code: 'schedule_failed');
          if (!dropReservations) {
            pending[id] = {
              'id': id,
              'title': args['title'],
              'body': args['body'],
              'payload': null
            };
          }
          return null;
        case 'cancelAll':
          if (!keepCancelled) pending.clear();
          return null;
        case 'cancel':
          if (!keepCancelled) pending.remove(args!['id']);
          return null;
        case 'pendingNotificationRequests':
          return pending.values.toList();
        default:
          throw StateError('Unexpected platform call: ${call.method}');
      }
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  Future<void> schedule() => NotificationService.scheduleTimerEnd(
      id: 4200,
      title: 'Timer',
      body: 'Done',
      scheduledAt: DateTime.now().add(const Duration(hours: 1)));
  Future<void> smart(
      {Duration interval = const Duration(minutes: 5), bool fallback = true}) {
    final end = DateTime.now().add(const Duration(hours: 1));
    return NotificationService.scheduleSmartSleepAlarmWindow(
        baseId: 4210,
        label: 'Sleep',
        windowStart: end.subtract(const Duration(minutes: 20)),
        targetTime: end,
        interval: interval,
        includeFallbackExact: fallback);
  }

  test('initialization is shared and never requests permission', () async {
    await Future.wait([NotificationService.init(), NotificationService.init()]);
    expect(calls.where((c) => c.method == 'initialize'), hasLength(1));
    expect(calls.any((c) => c.method.startsWith('request')), isFalse);
  });
  test('notification and exact alarm denials never schedule or cancel',
      () async {
    notificationAllowed = false;
    await expectLater(
        schedule(),
        throwsA(isA<NotificationScheduleException>()
            .having((e) => e.permissionRequired, 'permission', true)));
    notificationAllowed = true;
    exactAllowed = false;
    await expectLater(smart(), throwsA(isA<NotificationScheduleException>()));
    expect(
        calls.any((c) => c.method == 'zonedSchedule' || c.method == 'cancel'),
        isFalse);
  });
  test('unconfirmed reservations fail instead of reporting success', () async {
    dropReservations = true;
    await expectLater(
        schedule(),
        throwsA(isA<NotificationScheduleException>()
            .having((e) => e.reason, 'reason', 'reservation_unconfirmed')));
  });
  test(
      'smart final uses fixed ID and separate audible channel, rerun leaves no extra IDs',
      () async {
    await smart();
    expect(pending.keys.toSet(), {4210, 4211, 4212, 4213});
    final first =
        calls.firstWhere((c) => c.method == 'zonedSchedule').arguments as Map;
    expect(first['id'], 4213);
    expect(
        (first['platformSpecifics'] as Map)['channelId'], 'sleep_timer_end_v2');
    expect((first['platformSpecifics'] as Map)['fullScreenIntent'], isFalse);
    final end = DateTime.now().add(const Duration(minutes: 1));
    await NotificationService.scheduleSmartSleepAlarmWindow(
        baseId: 4210,
        label: 'Sleep',
        windowStart: end,
        targetTime: end,
        interval: const Duration(minutes: 5));
    expect(pending.keys.toSet(), {4213});
  });
  test('partial smart schedule failure rolls back its notification group',
      () async {
    failingId = 4211;
    await expectLater(smart(), throwsA(isA<PlatformException>()));
    expect(pending, isEmpty);
  });
  test('invalid smart interval fails before touching reservations', () async {
    await expectLater(smart(interval: Duration.zero), throwsArgumentError);
    await expectLater(
        smart(interval: const Duration(minutes: -1)), throwsArgumentError);
    expect(calls, isEmpty);
  });
  test(
      'background repair preserves an existing notification and uses exact supplied ID',
      () async {
    await smart();
    final initial = calls.where((c) => c.method == 'zonedSchedule').length;
    await NotificationService.repairTimerNotification(
        id: 4213,
        title: 'Timer',
        body: 'Done',
        scheduledAt: DateTime.now().add(const Duration(hours: 1)));
    expect(calls.where((c) => c.method == 'zonedSchedule').length, initial);
    pending.remove(4213);
    await NotificationService.repairTimerNotification(
        id: 4213,
        title: 'Timer',
        body: 'Done',
        scheduledAt: DateTime.now().add(const Duration(hours: 1)));
    expect(pending.keys.toSet(), {4210, 4211, 4212, 4213});
    expect(pending.containsKey(4200), isFalse);
  });
  test('permission recheck detects revocation after successful registration',
      () async {
    await schedule();
    exactAllowed = false;
    await expectLater(NotificationService.verifyTimerNotification(4200),
        throwsA(isA<NotificationScheduleException>()));
    expect(calls.where((c) => c.method == 'zonedSchedule'), hasLength(1));
  });
  test('cancellation must be confirmed by the pending request list', () async {
    await schedule();
    keepCancelled = true;
    await expectLater(
        NotificationService.cancelNotificationRange(4200, 4),
        throwsA(isA<NotificationScheduleException>()
            .having((e) => e.reason, 'reason', 'cancellation_unconfirmed')));
  });
  test('deletion cancels every reservation and blocks subsequent scheduling',
      () async {
    await schedule();
    await smart();
    await NotificationService.cancelAllForDeletion();
    expect(pending, isEmpty);
    final before = calls.where((c) => c.method == 'zonedSchedule').length;
    await expectLater(
        schedule(),
        throwsA(isA<NotificationScheduleException>()
            .having((e) => e.reason, 'reason', 'local_deletion_pending')));
    expect(calls.where((c) => c.method == 'zonedSchedule').length, before);
  });

  test('failed bulk cancellation cannot report deletion readiness', () async {
    await schedule();
    keepCancelled = true;
    await expectLater(
        NotificationService.cancelAllForDeletion(),
        throwsA(isA<NotificationScheduleException>()
            .having((e) => e.reason, 'reason', 'cancellation_unconfirmed')));
    expect(pending, isNotEmpty);
  });
}
