import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_native_timezone/flutter_native_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/l10n/l10n_loader.dart';
import 'package:life_app/services/notification_taps.dart';
import 'package:life_app/services/schedule/routine_reminder_plan.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static bool _tzInitialized = false;

  static Future<void> init() async {
    if (_initialized) return;
    if (!Platform.isAndroid &&
        !Platform.isIOS &&
        !Platform.isMacOS &&
        !Platform.isWindows) {
      return;
    }

    const darwin = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');

    const windows = WindowsInitializationSettings(
      appName: 'Life App',
      appUserModelId: 'com.ymcompany.lifeapp',
      guid: '8e5a1c36-8e9d-4a7f-9b7d-eb9a3f9c8f2b',
    );

    const settings = InitializationSettings(
      android: android,
      iOS: darwin,
      macOS: darwin,
      windows: windows,
    );

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (response) =>
          NotificationTaps.add(response.payload),
    );
    _initialized = true;

    try {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        NotificationTaps.add(launch!.notificationResponse?.payload);
      }
    } catch (_) {
      // Not every platform reports what launched the app.
    }

    if (Platform.isAndroid) {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.requestNotificationsPermission();
    }
  }

  /// Exact alarms need the "Alarms & reminders" permission on Android 14+.
  /// The app no longer declares USE_EXACT_ALARM (Google Play keeps it for
  /// alarm-clock and calendar apps), so fall back to inexact delivery when
  /// the user has not allowed exact alarms instead of failing to schedule.
  static Future<AndroidScheduleMode> _androidScheduleMode() async {
    if (!Platform.isAndroid) return AndroidScheduleMode.exactAllowWhileIdle;
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    try {
      final canExact = await androidPlugin?.canScheduleExactNotifications();
      if (canExact ?? false) return AndroidScheduleMode.exactAllowWhileIdle;
    } catch (_) {
      // Older plugin or platform without the check: use inexact.
    }
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  static Future<void> _ensureTimeZoneInitialized() async {
    if (_tzInitialized) return;
    tz.initializeTimeZones();
    String timeZoneName;
    try {
      timeZoneName = await FlutterNativeTimezone.getLocalTimezone();
    } catch (_) {
      timeZoneName = 'UTC';
    }
    tz.setLocalLocation(tz.getLocation(timeZoneName));
    _tzInitialized = true;
  }

  static Future<void> showDone({required String mode}) async {
    await init();
    final l10n = await loadAppLocalizations();
    final modeLabel = _modeLabel(l10n, mode);
    final androidDetails = AndroidNotificationDetails(
      'timer_done_channel',
      l10n.tr('notification_timer_channel_name'),
      channelDescription: l10n.tr('notification_timer_channel_description'),
      importance: Importance.max,
      priority: Priority.high,
    );
    const darwinDetails = DarwinNotificationDetails();
    final details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );
    await _plugin.show(
      1001,
      l10n.tr('notification_timer_done_title'),
      l10n.tr('notification_timer_done_body', {'mode': modeLabel}),
      details,
    );
  }

  static Future<void> showBackupReminder({
    required String title,
    required String body,
  }) async {
    await init();
    final l10n = await loadAppLocalizations();
    final androidDetails = AndroidNotificationDetails(
      'backup_reminder_channel',
      l10n.tr('notification_backup_channel_name'),
      channelDescription: l10n.tr('notification_backup_channel_description'),
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    );
    const darwinDetails = DarwinNotificationDetails();
    final details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );

    await _plugin.show(1201, title, body, details);
  }

  static Future<void> scheduleTimerEnd({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) async {
    await init();
    await _ensureTimeZoneInitialized();
    final l10n = await loadAppLocalizations();

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'timer_schedule_channel',
        l10n.tr('notification_timer_schedule_channel_name'),
        channelDescription: l10n.tr(
          'notification_timer_schedule_channel_description',
        ),
        importance: Importance.max,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(),
      macOS: const DarwinNotificationDetails(),
    );

    final tzDateTime = tz.TZDateTime.from(scheduledAt, tz.local);

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tzDateTime,
      details,
      androidScheduleMode: await _androidScheduleMode(),
    );
  }

  static Future<void> scheduleSmartSleepAlarmWindow({
    required int baseId,
    required String label,
    required DateTime windowStart,
    required DateTime targetTime,
    required Duration interval,
    bool includeFallbackExact = true,
  }) async {
    await init();
    await _ensureTimeZoneInitialized();
    final l10n = await loadAppLocalizations();

    final now = DateTime.now();
    if (targetTime.isBefore(now)) {
      return;
    }

    final normalizedStart = windowStart.isBefore(now)
        ? now.add(const Duration(seconds: 5))
        : windowStart;

    final prompts = <DateTime>[];
    const maxGentlePrompts = 3;
    var pointer = normalizedStart;
    while (pointer.isBefore(targetTime) && prompts.length < maxGentlePrompts) {
      if (pointer.isAfter(now)) {
        prompts.add(pointer);
      }
      pointer = pointer.add(interval);
    }

    if (includeFallbackExact || prompts.isEmpty) {
      prompts.add(targetTime);
    } else {
      final last = prompts.last;
      if (!last.isAtSameMomentAs(targetTime)) {
        prompts.add(targetTime);
      }
    }

    final seen = <int>{};
    for (var i = 0; i < prompts.length; i++) {
      final scheduledAt = prompts[i];
      final tzDateTime = tz.TZDateTime.from(scheduledAt, tz.local);
      final isFinal = scheduledAt.isAtSameMomentAs(targetTime);
      final id = baseId + i;
      if (!seen.add(id)) continue;

      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          'sleep_smart_alarm_channel',
          l10n.tr('notification_sleep_channel_name'),
          channelDescription: l10n.tr('notification_sleep_channel_description'),
          importance: isFinal ? Importance.max : Importance.defaultImportance,
          priority: isFinal ? Priority.high : Priority.defaultPriority,
          fullScreenIntent: isFinal,
        ),
        iOS: DarwinNotificationDetails(presentSound: isFinal),
        macOS: const DarwinNotificationDetails(),
      );

      final title = isFinal
          ? l10n.tr('notification_sleep_final_title')
          : l10n.tr('notification_sleep_gentle_title');
      final body = isFinal
          ? l10n.tr('notification_sleep_final_body', {'routine': label})
          : l10n.tr('notification_sleep_gentle_body', {'routine': label});

      await _plugin.zonedSchedule(
        id,
        title,
        body,
        tzDateTime,
        details,
        androidScheduleMode: await _androidScheduleMode(),
      );
    }
  }

  static Future<void> cancelTimerNotifications() async {
    await init();
    await _plugin.cancel(1001);
  }

  static Future<void> cancelNotification(int id) async {
    await init();
    await _plugin.cancel(id);
  }

  static Future<void> cancelNotificationRange(int baseId, int count) async {
    await init();
    for (var i = 0; i < count; i++) {
      await _plugin.cancel(baseId + i);
    }
  }

  static const int _journalReminderId = 4301;

  static Future<void> scheduleJournalReminder({
    required TimeOfDay time,
    required String title,
    required String body,
    String? payload,
    DateTime? firstFireAt,
  }) async {
    await init();
    await _ensureTimeZoneInitialized();

    final now = DateTime.now();
    var scheduled = DateTime(
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    // A later first time (for example tomorrow, when today's line is
    // already written) still repeats daily at the same time after that.
    if (firstFireAt != null && firstFireAt.isAfter(scheduled)) {
      scheduled = firstFireAt;
    }

    final tzDateTime = tz.TZDateTime.from(scheduled, tz.local);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'journal_reminder_channel',
        'Close the day',
        channelDescription: 'Evening reminder to sum up the day in one line.',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        category: AndroidNotificationCategory.reminder,
      ),
      iOS: DarwinNotificationDetails(),
      macOS: DarwinNotificationDetails(),
    );

    await _plugin.zonedSchedule(
      _journalReminderId,
      title,
      body,
      tzDateTime,
      details,
      androidScheduleMode: await _androidScheduleMode(),
      matchDateTimeComponents: DateTimeComponents.time,
      payload: payload,
    );
  }

  static Future<void> cancelJournalReminder() async {
    await init();
    await _plugin.cancel(_journalReminderId);
  }

  /// Replaces every pending to-do and routine reminder with the ones that
  /// match [entries]. Safe to call after each change to the Tasks tab.
  static Future<void> syncRoutineReminders(List<ScheduleEntry> entries) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    await init();
    await _ensureTimeZoneInitialized();
    final l10n = await loadAppLocalizations();

    final pending = await _plugin.pendingNotificationRequests();
    for (final request in pending) {
      if (request.id >= RoutineReminderPlan.idRangeStart &&
          request.id <= RoutineReminderPlan.idRangeEnd) {
        await _plugin.cancel(request.id);
      }
    }

    final reminders = RoutineReminderPlan.build(entries, now: DateTime.now());
    if (reminders.isEmpty) return;

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'routine_reminder_channel',
        l10n.tr('notification_routine_channel_name'),
        channelDescription: l10n.tr(
          'notification_routine_channel_description',
        ),
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
      ),
      iOS: const DarwinNotificationDetails(),
    );
    final scheduleMode = await _androidScheduleMode();

    for (final reminder in reminders) {
      await _plugin.zonedSchedule(
        reminder.id,
        reminder.title,
        l10n.tr('notification_routine_body'),
        tz.TZDateTime.from(reminder.firstFireAt, tz.local),
        details,
        androidScheduleMode: scheduleMode,
        matchDateTimeComponents: switch (reminder.repeat) {
          RoutineReminderRepeat.once => null,
          RoutineReminderRepeat.daily => DateTimeComponents.time,
          RoutineReminderRepeat.weekly => DateTimeComponents.dayOfWeekAndTime,
        },
      );
    }
  }
}

String _modeLabel(AppLocalizations l10n, String mode) {
  switch (mode) {
    case 'focus':
      return l10n.tr('timer_mode_focus');
    case 'rest':
      return l10n.tr('timer_mode_rest');
    case 'workout':
      return l10n.tr('timer_mode_workout');
    case 'sleep':
      return l10n.tr('timer_mode_sleep');
    default:
      return mode;
  }
}
