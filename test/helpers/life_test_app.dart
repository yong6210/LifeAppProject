import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/design/life_theme.dart';
import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/backup_providers.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/journal_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/services/journal/journal_reminder_service.dart';
import 'package:life_app/services/schedule/schedule_models.dart';
import 'package:life_app/services/schedule/schedule_store.dart';

/// Saturday 19 December 2026, 10:00 local time.
final DateTime kTestNow = DateTime(2026, 12, 19, 10);

/// Keeps entries in memory instead of the documents folder.
class InMemoryScheduleStore extends ScheduleStore {
  InMemoryScheduleStore([List<ScheduleEntry>? entries])
    : entries = [...?entries];

  List<ScheduleEntry> entries;
  int saves = 0;
  int _ids = 0;

  @override
  Future<List<ScheduleEntry>> loadEntries() async => [...entries];

  @override
  Future<void> saveEntries(List<ScheduleEntry> value) async {
    saves++;
    entries = [...value];
  }

  @override
  Future<List<CustomRoutine>> loadRoutines() async => const [];

  @override
  Future<void> saveRoutines(List<CustomRoutine> routines) async {}

  @override
  String generateId() => 'new-${_ids++}';
}

/// Backup controller that never touches Isar or the share sheet.
class FakeBackupController extends BackupController {
  int backups = 0;

  @override
  Future<void> build() async {}

  @override
  Future<void> performBackup({String? passphrase}) async => backups++;

  @override
  Future<void> performRestore({
    Future<String?> Function()? askPassphrase,
  }) async {}
}

Map<String, String> _readArb(String code) {
  final raw = File('lib/l10n/intl_$code.arb').readAsStringSync();
  final map = json.decode(raw) as Map<String, dynamic>;
  return {
    for (final e in map.entries)
      if (!e.key.startsWith('@') && e.value is String) e.key: e.value as String,
  };
}

/// Loads the real arb files from disk, so tests see the actual strings.
class FileL10nDelegate extends LocalizationsDelegate<AppLocalizations> {
  const FileL10nDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'ko' || locale.languageCode == 'en';

  @override
  Future<AppLocalizations> load(Locale locale) async {
    final en = _readArb('en');
    return AppLocalizations.testing(
      locale: locale,
      translations: locale.languageCode == 'ko' ? _readArb('ko') : en,
      fallback: en,
    );
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) =>
      false;
}

/// Overrides that keep a redesigned screen away from Isar, plugins and the
/// real clock.
/// Keeps close-the-day reminder settings in memory instead of scheduling
/// real notifications.
class FakeCloseDayReminderStore implements CloseDayReminderStore {
  FakeCloseDayReminderStore([JournalReminderSettings? initial])
    : current = initial ?? JournalReminderSettings.defaults();

  JournalReminderSettings current;
  Locale? lastLocale;

  @override
  Future<JournalReminderSettings> load() async => current;

  @override
  Future<JournalReminderSettings> setEnabled(
    bool enabled, {
    Locale? locale,
  }) async {
    lastLocale = locale;
    return current = current.copyWith(enabled: enabled);
  }

  @override
  Future<JournalReminderSettings> setTime(
    TimeOfDay time, {
    Locale? locale,
  }) async {
    lastLocale = locale;
    return current = current.copyWith(timeOfDay: time);
  }
}

List<Override> lifeTestOverrides({
  required InMemoryScheduleStore store,
  DateTime? now,
  JournalEntry? latestJournal,
  Settings? settings,
  FakeBackupController? backup,
  DateTime Function()? clock,
  RoutineTimerAlerts? timerAlerts,
  FakeCloseDayReminderStore? closeDay,
}) {
  return [
    closeDayReminderStoreProvider.overrideWithValue(
      closeDay ?? FakeCloseDayReminderStore(),
    ),
    closeDayReminderSyncProvider.overrideWithValue(() async {}),
    scheduleStoreProvider.overrideWithValue(store),
    routineReminderSyncProvider.overrideWithValue((_) async {}),
    clockProvider.overrideWithValue(clock ?? () => now ?? kTestNow),
    routineTimerAlertsProvider.overrideWithValue(
      timerAlerts ??
          RoutineTimerAlerts(
            schedule: (at, title, body) async {},
            cancel: () async {},
          ),
    ),
    latestJournalEntryProvider.overrideWith((ref) async => latestJournal),
    settingsFutureProvider.overrideWith((ref) async => settings ?? Settings()),
    backupControllerProvider.overrideWith(
      () => backup ?? FakeBackupController(),
    ),
  ];
}

/// Pumps [home] inside the app's theme and Korean strings.
Future<ProviderContainer> pumpLife(
  WidgetTester tester,
  Widget home, {
  required InMemoryScheduleStore store,
  DateTime? now,
  JournalEntry? latestJournal,
  Settings? settings,
  FakeBackupController? backup,
  Map<String, Object> prefs = const {},
  Locale locale = const Locale('ko'),
  ThemeMode themeMode = ThemeMode.light,
  Size size = const Size(390, 844),
  List<Override> extraOverrides = const [],
  DateTime Function()? clock,
  RoutineTimerAlerts? timerAlerts,
  FakeCloseDayReminderStore? closeDay,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(
    overrides: [
      ...lifeTestOverrides(
        store: store,
        now: now,
        latestJournal: latestJournal,
        settings: settings,
        backup: backup,
        clock: clock,
        timerAlerts: timerAlerts,
        closeDay: closeDay,
      ),
      ...extraOverrides,
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          FileL10nDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: LifeTheme.light(),
        darkTheme: LifeTheme.dark(),
        themeMode: themeMode,
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

/// A routine that started [daysAgo] days before [kTestNow] and was done on
/// the given days back (1 = yesterday, 0 = today).
ScheduleEntry testRoutine(
  String id,
  String title, {
  List<int> weekdays = const [1, 2, 3, 4, 5, 6, 7],
  ScheduleTimeSlot slot = ScheduleTimeSlot.morning,
  int daysAgo = 40,
  Iterable<int> doneDaysBack = const [],
  bool reminder = false,
  int hour = 8,
  int? timerMinutes,
}) {
  final today = DateTime(kTestNow.year, kTestNow.month, kTestNow.day);
  final start = DateTime(today.year, today.month, today.day - daysAgo, hour);
  final days = (weekdays.toSet().toList())..sort();
  return ScheduleEntry(
    id: id,
    title: title,
    startTime: start,
    endTime: start.add(const Duration(minutes: 30)),
    routineId: 'custom_manual',
    repeatRule:
        days.length == 7 ? ScheduleRepeatRule.daily : ScheduleRepeatRule.custom,
    weekdays: days.length == 7 ? const [] : days,
    timeSlot: slot,
    reminderEnabled: reminder,
    timerMinutes: timerMinutes,
    completedDates: {
      for (final back in doneDaysBack)
        scheduleDateKey(DateTime(today.year, today.month, today.day - back)),
    },
    createdAt: start.toUtc(),
    updatedAt: start.toUtc(),
  );
}

/// A one-off to-do due [dueInDays] days from [kTestNow].
ScheduleEntry testTodo(
  String id,
  String title, {
  int? dueInDays = 0,
  bool done = false,
}) {
  final today = DateTime(kTestNow.year, kTestNow.month, kTestNow.day);
  final due = DateTime(
    today.year,
    today.month,
    today.day + (dueInDays ?? 0),
    9,
  );
  return ScheduleEntry(
    id: id,
    title: title,
    startTime: due,
    endTime: due.add(const Duration(minutes: 30)),
    routineId: 'custom_manual',
    hasDueDate: dueInDays != null,
    reminderEnabled: false,
    isCompleted: done,
    completedAt: done ? kTestNow.toUtc() : null,
  );
}
