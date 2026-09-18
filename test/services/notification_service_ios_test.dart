import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/services/notification_service.dart';
import 'package:life_app/services/notification_schedule_status.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  late List<MethodCall> calls;
  bool sound = false;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    NotificationService.resetForTesting();
    calls = [];
    sound = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'initialize':
          // Native Darwin returns false when permission requests are disabled.
          return false;
        case 'checkPermissions':
          return {'isEnabled': true, 'isSoundEnabled': sound};
        case 'zonedSchedule':
          return null;
        case 'pendingNotificationRequests':
          return [
            {'id': 4200, 'title': 'Timer', 'body': 'Done', 'payload': null}
          ];
        default:
          throw StateError('Unexpected ${call.method}');
      }
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  test('Darwin initializes once without requesting notification authorization',
      () async {
    await NotificationService.init();
    await NotificationService.init();
    expect(calls.where((c) => c.method == 'initialize'), hasLength(1));
    expect(calls.any((c) => c.method == 'requestPermissions'), isFalse);
  });
  test(
      'iOS silent permission fails; audible permission registers without requesting access',
      () async {
    Future<void> schedule() => NotificationService.scheduleTimerEnd(
        id: 4200,
        title: 'Timer',
        body: 'Done',
        scheduledAt: DateTime.now().add(const Duration(hours: 1)));
    await expectLater(
        schedule(), throwsA(isA<NotificationScheduleException>()));
    expect(calls.any((c) => c.method == 'zonedSchedule'), isFalse);
    sound = true;
    await schedule();
    final initialization =
        calls.firstWhere((c) => c.method == 'initialize').arguments as Map;
    expect(initialization['requestAlertPermission'], isFalse);
    expect(initialization['requestSoundPermission'], isFalse);
    expect(calls.where((c) => c.method == 'zonedSchedule'), hasLength(1));
  });
}
