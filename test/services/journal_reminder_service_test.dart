import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/services/journal/journal_reminder_service.dart';
import 'package:life_app/services/schedule/logical_day.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final defaultMessenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final recordedCalls = <MethodCall>[];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    recordedCalls.clear();
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();
    defaultMessenger.setMockMethodCallHandler(channel, (MethodCall call) async {
      recordedCalls.add(call);
      switch (call.method) {
        case 'initialize':
          return true;
        case 'zonedSchedule':
        case 'cancel':
        case 'requestNotificationsPermission':
        case 'resolvePlatformSpecificImplementation':
          return null;
        default:
          return true;
      }
    });
  });

  tearDown(() {
    defaultMessenger.setMockMethodCallHandler(channel, null);
  });

  test('load returns defaults: on at 21:00', () async {
    final settings = await JournalReminderService.load();
    expect(settings.enabled, isTrue);
    expect(settings.timeOfDay.hour, 21);
    expect(settings.timeOfDay.minute, 0);
  });

  test('setTime persists selection', () async {
    final updated = await JournalReminderService.setTime(
      const TimeOfDay(hour: 7, minute: 30),
    );
    expect(updated.timeOfDay.hour, 7);
    expect(updated.timeOfDay.minute, 30);

    final reloaded = await JournalReminderService.load();
    expect(reloaded.timeOfDay.hour, 7);
    expect(reloaded.timeOfDay.minute, 30);
  });

  test('setEnabled schedules and cancels reminders', () async {
    await JournalReminderService.setTime(const TimeOfDay(hour: 8, minute: 0));

    final enabledSettings = await JournalReminderService.setEnabled(true);
    expect(enabledSettings.enabled, isTrue);
    expect(recordedCalls.any((call) => call.method == 'zonedSchedule'), isTrue);

    final disabledSettings = await JournalReminderService.setEnabled(false);
    expect(disabledSettings.enabled, isFalse);
    expect(recordedCalls.any((call) => call.method == 'cancel'), isTrue);
  });

  test('a reminder the user turned off stays off', () async {
    SharedPreferences.setMockInitialValues({
      'journal_reminder_enabled_v1': false,
    });
    final settings = await JournalReminderService.load();
    expect(settings.enabled, isFalse);
  });

  test('ensureScheduled sets the reminder with the journal payload', () async {
    await JournalReminderService.ensureScheduled();

    final call = recordedCalls.lastWhere((c) => c.method == 'zonedSchedule');
    final args = Map<String, Object?>.from(call.arguments as Map);
    expect(args['payload'], JournalReminderService.tapPayload);
    expect(args['title'], isNotEmpty);
  });

  test('ensureScheduled cancels when the reminder is off', () async {
    SharedPreferences.setMockInitialValues({
      'journal_reminder_enabled_v1': false,
    });
    await JournalReminderService.ensureScheduled();

    expect(recordedCalls.any((c) => c.method == 'zonedSchedule'), isFalse);
    expect(recordedCalls.any((c) => c.method == 'cancel'), isTrue);
  });

  test('a day whose line is written gets no reminder until tomorrow', () async {
    final now = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'journal_entries_v1':
          '[{"id":"today","date":"${now.toIso8601String()}",'
          '"mood":"great","sleepHours":7}]',
    });
    await JournalReminderService.ensureScheduled();

    final call = recordedCalls.lastWhere((c) => c.method == 'zonedSchedule');
    final args = Map<String, Object?>.from(call.arguments as Map);
    final at = DateTime.parse(args['scheduledDateTime']! as String);
    expect(
      logicalDay(
        at,
        kDefaultDayStartHour,
      ).isAfter(logicalDay(now, kDefaultDayStartHour)),
      isTrue,
    );
  });
}
