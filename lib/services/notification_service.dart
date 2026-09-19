import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:life_app/services/notification_schedule_status.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_native_timezone/flutter_native_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/l10n/l10n_loader.dart';

class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static bool _deletionBlocked = false;

  static void blockForDeletion() => _deletionBlocked = true;

  static void _checkDeletionBarrier() {
    if (_deletionBlocked) {
      throw const NotificationScheduleException('local_deletion_pending');
    }
  }

  static Future<void> cancelAllForDeletion() async {
    blockForDeletion();
    await init();
    await _plugin.cancelAll();
    if ((await _plugin.pendingNotificationRequests()).isNotEmpty) {
      throw const NotificationScheduleException('cancellation_unconfirmed');
    }
  }

  static void resumeAfterDeletion() => _deletionBlocked = false;
  static Future<void>? _initializing;
  static bool _tzInitialized = false;

  static Future<void> init() async {
    if (_initialized) return;
    final pending = _initializing;
    if (pending != null) return pending;
    _initializing = _initialize();
    try {
      await _initializing;
    } finally {
      _initializing = null;
    }
  }

  static Future<void> _initialize() async {
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');

    const settings = InitializationSettings(
      android: android,
      iOS: darwin,
      macOS: darwin,
    );

    final initialized = await _plugin.initialize(settings);
    // Darwin returns the authorization result, including false when all
    // permission prompts are deliberately disabled. Handlers are still set up.
    // Scheduling checks authorization separately in _requireSchedulePermission.
    final isDarwin = defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    if (initialized != true && !(isDarwin && initialized == false)) {
      throw const NotificationScheduleException('initialization_failed');
    }
    _initialized = true;
  }

  @visibleForTesting
  static void resetForTesting() {
    _initialized = false;
    _deletionBlocked = false;
    _initializing = null;
    _tzInitialized = false;
  }

  /// Read-only: initialization/background work must never prompt for access.
  static Future<void> _requireSchedulePermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (await android?.areNotificationsEnabled() != true) {
        throw const NotificationScheduleException('notifications_disabled',
            permissionRequired: true);
      }
      if (await android?.canScheduleExactNotifications() != true) {
        throw const NotificationScheduleException('exact_alarm_denied',
            permissionRequired: true);
      }
    } else {
      final options = defaultTargetPlatform == TargetPlatform.iOS
          ? await _plugin
              .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin>()
              ?.checkPermissions()
          : defaultTargetPlatform == TargetPlatform.macOS
              ? await _plugin
                  .resolvePlatformSpecificImplementation<
                      MacOSFlutterLocalNotificationsPlugin>()
                  ?.checkPermissions()
              : null;
      if (options == null || !options.isEnabled || !options.isSoundEnabled) {
        throw const NotificationScheduleException(
            'audible_notifications_unavailable',
            permissionRequired: true);
      }
    }
  }

  static Future<void> _verifyScheduled(Iterable<int> ids) async {
    final pending =
        (await _plugin.pendingNotificationRequests()).map((n) => n.id).toSet();
    if (!ids.every(pending.contains)) {
      throw const NotificationScheduleException('reservation_unconfirmed');
    }
  }

  static Future<void> verifyTimerNotification(int id) async {
    await init();
    await _requireSchedulePermission();
    await _verifyScheduled([id]);
  }

  static Future<void> repairTimerNotification(
      {required int id,
      required String title,
      required String body,
      required DateTime scheduledAt}) async {
    await init();
    await _requireSchedulePermission();
    final pending = await _plugin.pendingNotificationRequests();
    if (pending.any((n) => n.id == id)) return;
    await scheduleTimerEnd(
        id: id, title: title, body: body, scheduledAt: scheduledAt);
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
    _checkDeletionBarrier();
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

    _checkDeletionBarrier();
    await _plugin.show(1201, title, body, details);
  }

  static Future<void> scheduleTimerEnd({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) async {
    await init();
    if (!scheduledAt.isAfter(DateTime.now())) {
      throw const NotificationScheduleException('deadline_passed');
    }
    await _requireSchedulePermission();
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

    final tzDateTime = tz.TZDateTime.from(scheduledAt, tz.UTC);

    _checkDeletionBarrier();
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tzDateTime,
      details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
    await _verifyScheduled([id]);
  }

  static Future<void> scheduleSmartSleepAlarmWindow({
    required int baseId,
    required String label,
    required DateTime windowStart,
    required DateTime targetTime,
    required Duration interval,
    bool includeFallbackExact = true,
  }) async {
    // Validate before altering any existing reservation.
    if (interval <= Duration.zero) {
      throw ArgumentError.value(interval, 'interval', 'Must be positive');
    }
    final now = DateTime.now();
    if (!targetTime.isAfter(now)) {
      throw const NotificationScheduleException('deadline_passed');
    }
    await init();
    await _requireSchedulePermission();
    final l10n = await loadAppLocalizations();
    final prompts = <DateTime>[];
    var pointer = windowStart.isAfter(now)
        ? windowStart
        : now.add(const Duration(seconds: 5));
    while (pointer.isBefore(targetTime) && prompts.length < 3) {
      prompts.add(pointer);
      pointer = pointer.add(interval);
    }
    // The final notification always owns slot 3, even after restoring midway
    // through the window. Gentle prompt count must not change its identity.
    final requests = <int, DateTime>{
      if (includeFallbackExact || prompts.isEmpty) baseId + 3: targetTime,
      for (var i = 0; i < prompts.length; i++) baseId + i: prompts[i],
    };
    try {
      await cancelNotificationRange(baseId, 4);
      for (final entry in requests.entries) {
        final isFinal = entry.key == baseId + 3;
        _checkDeletionBarrier();
        await _plugin.zonedSchedule(
          entry.key,
          l10n.tr(isFinal
              ? 'notification_sleep_final_title'
              : 'notification_sleep_gentle_title'),
          l10n.tr(
              isFinal
                  ? 'notification_sleep_final_body'
                  : 'notification_sleep_gentle_body',
              {'routine': label}),
          tz.TZDateTime.from(entry.value, tz.UTC),
          NotificationDetails(
            android: AndroidNotificationDetails(
              isFinal ? 'sleep_timer_end_v2' : 'sleep_timer_gentle_v2',
              l10n.tr('notification_sleep_channel_name'),
              channelDescription:
                  l10n.tr('notification_sleep_channel_description'),
              importance:
                  isFinal ? Importance.max : Importance.defaultImportance,
              priority: isFinal ? Priority.high : Priority.defaultPriority,
              playSound: isFinal,
              enableVibration: isFinal,
            ),
            iOS: DarwinNotificationDetails(presentSound: isFinal),
            macOS: DarwinNotificationDetails(presentSound: isFinal),
          ),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
      await _verifyScheduled(requests.keys);
    } catch (_) {
      // Best effort rollback; a failed cancellation remains an unknown state.
      for (var i = 0; i < 4; i++) {
        try {
          await _plugin.cancel(baseId + i);
        } catch (_) {/* Report original failure. */}
      }
      rethrow;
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
    final pending = await _plugin.pendingNotificationRequests();
    if (pending.any((n) => n.id >= baseId && n.id < baseId + count)) {
      throw const NotificationScheduleException('cancellation_unconfirmed');
    }
  }

  static const int _journalReminderId = 4301;

  static Future<void> scheduleJournalReminder({
    required TimeOfDay time,
    required String title,
    required String body,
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

    final tzDateTime = tz.TZDateTime.from(scheduled, tz.local);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'journal_reminder_channel',
        'Journal Reminder',
        channelDescription: 'Daily reminder to write your journal.',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        category: AndroidNotificationCategory.reminder,
      ),
      iOS: DarwinNotificationDetails(),
      macOS: DarwinNotificationDetails(),
    );

    _checkDeletionBarrier();
    await _plugin.zonedSchedule(
      _journalReminderId,
      title,
      body,
      tzDateTime,
      details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> cancelJournalReminder() async {
    await init();
    await _plugin.cancel(_journalReminderId);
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
    case 'custom_routine':
      return l10n.tr('schedule_routine_type_custom');
    default:
      return mode;
  }
}
