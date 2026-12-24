import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/l10n/l10n_loader.dart';
import 'package:life_app/services/journal/journal_store.dart';
import 'package:life_app/services/notification_service.dart';
import 'package:life_app/services/schedule/life_preferences.dart';
import 'package:life_app/services/schedule/logical_day.dart';

/// The evening "close the day" reminder: a daily notification asking how
/// today was, which opens the 기록 tab. On by default at 21:00. It skips a
/// day whose line is already written, so it never asks twice.
class JournalReminderSettings {
  const JournalReminderSettings({
    required this.enabled,
    required this.timeOfDay,
  });

  static const int _defaultHour = 21;

  final bool enabled;
  final TimeOfDay timeOfDay;

  JournalReminderSettings copyWith({bool? enabled, TimeOfDay? timeOfDay}) {
    return JournalReminderSettings(
      enabled: enabled ?? this.enabled,
      timeOfDay: timeOfDay ?? this.timeOfDay,
    );
  }

  factory JournalReminderSettings.defaults() {
    return const JournalReminderSettings(
      enabled: true,
      timeOfDay: TimeOfDay(hour: _defaultHour, minute: 0),
    );
  }
}

class JournalReminderService {
  JournalReminderService._();

  static const String _keyEnabled = 'journal_reminder_enabled_v1';
  static const String _keyTime = 'journal_reminder_time_v1';

  /// Notification payload; tapping the reminder opens the 기록 tab.
  static const String tapPayload = 'close_day';

  static Future<JournalReminderSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_keyEnabled) ??
        JournalReminderSettings.defaults().enabled;
    final timeRaw = prefs.getString(_keyTime);
    final fallback = JournalReminderSettings.defaults();
    if (timeRaw == null) {
      return fallback.copyWith(enabled: enabled);
    }

    final parts = timeRaw.split(':');
    if (parts.length != 2) {
      return fallback.copyWith(enabled: enabled);
    }

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) {
      return fallback.copyWith(enabled: enabled);
    }

    return JournalReminderSettings(
      enabled: enabled,
      timeOfDay: TimeOfDay(hour: hour, minute: minute),
    );
  }

  /// [locale] is the language chosen in the app; null follows the phone.
  static Future<JournalReminderSettings> setEnabled(
    bool enabled, {
    Locale? locale,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyEnabled, enabled);

    final current = await load();
    if (enabled) {
      await scheduleReminder(current.timeOfDay, locale: locale);
    } else {
      await cancelReminder();
    }
    return current.copyWith(enabled: enabled);
  }

  static Future<JournalReminderSettings> setTime(
    TimeOfDay time, {
    Locale? locale,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final normalized = _formatTime(time);
    await prefs.setString(_keyTime, normalized);

    var settings = await load();
    settings = settings.copyWith(timeOfDay: time);

    if (settings.enabled) {
      await scheduleReminder(time, locale: locale);
    }
    return settings;
  }

  /// Schedules or cancels the reminder to match the saved settings. Called
  /// at launch so the reminder is set up without visiting settings, and so
  /// its text follows the current language.
  static Future<JournalReminderSettings> ensureScheduled({
    Locale? locale,
  }) async {
    final settings = await load();
    if (settings.enabled) {
      await scheduleReminder(settings.timeOfDay, locale: locale);
    } else {
      await cancelReminder();
    }
    return settings;
  }

  static Future<void> scheduleReminder(TimeOfDay time, {Locale? locale}) async {
    final l10n = await loadAppLocalizations(locale);
    final now = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    final dayStart =
        prefs.getInt(LifePreferences.dayStartHourKey) ?? kDefaultDayStartHour;
    final entries = await JournalStore.loadEntries();
    final closed = isDayClosed(entries, now: now, dayStartHour: dayStart);
    await NotificationService.scheduleJournalReminder(
      time: time,
      title: l10n.tr('life_close_day_title'),
      body: l10n.tr('life_close_day_body'),
      payload: tapPayload,
      firstFireAt: nextReminderAt(
        now: now,
        time: time,
        dayStartHour: dayStart,
        closedToday: closed,
      ),
    );
  }

  /// Whether the journal already has a line for the day [now] belongs to.
  static bool isDayClosed(
    List<JournalEntry> entries, {
    required DateTime now,
    required int dayStartHour,
  }) {
    final today = logicalDay(now, dayStartHour);
    return entries.any((e) => journalDay(e.date, dayStartHour) == today);
  }

  /// When the reminder should fire next. Normally the next [time] after
  /// [now]; when today's line is already written and that time would still
  /// fall on the same day, it moves to the day after.
  static DateTime nextReminderAt({
    required DateTime now,
    required TimeOfDay time,
    required int dayStartHour,
    required bool closedToday,
  }) {
    var next = DateTime(now.year, now.month, now.day, time.hour, time.minute);
    if (!next.isAfter(now)) {
      next = addDays(next, 1).copyWith(hour: time.hour, minute: time.minute);
    }
    if (closedToday &&
        logicalDay(next, dayStartHour) == logicalDay(now, dayStartHour)) {
      next = addDays(next, 1).copyWith(hour: time.hour, minute: time.minute);
    }
    return next;
  }

  static Future<void> cancelReminder() async {
    await NotificationService.cancelJournalReminder();
  }

  static String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
