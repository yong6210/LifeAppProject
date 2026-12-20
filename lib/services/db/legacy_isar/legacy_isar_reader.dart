import 'dart:io';

import 'package:isar_community/isar.dart';
import 'package:path/path.dart' as p;

import 'package:life_app/models/change_log.dart';
import 'package:life_app/models/daily_summary_local.dart';
import 'package:life_app/models/life_buddy_state_local.dart';
import 'package:life_app/models/routine.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/services/db/legacy_isar/models/change_log.dart'
    as legacy;
import 'package:life_app/services/db/legacy_isar/models/daily_summary_local.dart'
    as legacy;
import 'package:life_app/services/db/legacy_isar/models/life_buddy_state_local.dart'
    as legacy;
import 'package:life_app/services/db/legacy_isar/models/routine.dart' as legacy;
import 'package:life_app/services/db/legacy_isar/models/session.dart' as legacy;
import 'package:life_app/services/db/legacy_isar/models/settings.dart'
    as legacy;

/// Everything that was stored in the old Isar database, converted to the
/// current models with ids kept.
class LegacyIsarSnapshot {
  LegacyIsarSnapshot({
    required this.sessions,
    required this.settings,
    required this.routines,
    required this.dailySummaries,
    required this.changeLogs,
    required this.lifeBuddy,
  });

  final List<Session> sessions;
  final Settings? settings;
  final List<Routine> routines;
  final List<DailySummaryLocal> dailySummaries;
  final List<ChangeLog> changeLogs;
  final LifeBuddyStateLocal? lifeBuddy;

  int get recordCount =>
      sessions.length +
      (settings == null ? 0 : 1) +
      routines.length +
      dailySummaries.length +
      changeLogs.length +
      (lifeBuddy == null ? 0 : 1);

  /// Rows for [AppDatabase.replaceAllTables].
  Map<String, List<Map<String, Object?>>> toTables() => {
    Settings.table: [if (settings != null) settings!.toRow()],
    Session.table: [for (final s in sessions) s.toRow()],
    DailySummaryLocal.table: [for (final d in dailySummaries) d.toRow()],
    Routine.table: [for (final r in routines) r.toRow()],
    ChangeLog.table: [for (final c in changeLogs) c.toRow()],
    LifeBuddyStateLocal.table: [if (lifeBuddy != null) lifeBuddy!.toRow()],
  };
}

/// Reads databases written by the Isar versions the app used before.
///
/// Only used to move old data into SQLite once, and to restore backups made
/// before the switch. It uses isar_community, the maintained fork of Isar 3,
/// which reads the same files and ships Android libraries built for 16 KB
/// pages.
abstract final class LegacyIsarReader {
  /// The name the app used for its Isar database.
  static const String databaseName = 'life_app';

  static String fileFor(String directory, {String name = databaseName}) =>
      p.join(directory, '$name.isar');

  static List<CollectionSchema<dynamic>> get _schemas => [
    legacy.SessionSchema,
    legacy.SettingsSchema,
    legacy.RoutineSchema,
    legacy.DailySummaryLocalSchema,
    legacy.ChangeLogSchema,
    legacy.LifeBuddyStateLocalSchema,
  ];

  /// Reads `<directory>/<name>.isar`. Returns null when there is no file.
  static Future<LegacyIsarSnapshot?> read(
    String directory, {
    String name = databaseName,
  }) async {
    if (!File(fileFor(directory, name: name)).existsSync()) return null;
    final isar = await Isar.open(
      _schemas,
      name: name,
      directory: directory,
      inspector: false,
    );
    try {
      return LegacyIsarSnapshot(
        sessions: [
          for (final s in await isar.sessions.where().findAll()) _session(s),
        ],
        settings: _settings(await isar.settings.get(0)),
        routines: [
          for (final r in await isar.routines.where().findAll()) _routine(r),
        ],
        dailySummaries: [
          for (final d in await isar.dailySummaryLocals.where().findAll())
            _summary(d),
        ],
        changeLogs: [
          for (final c in await isar.changeLogs.where().findAll())
            _changeLog(c),
        ],
        lifeBuddy: _lifeBuddy(await isar.lifeBuddyStateLocals.get(0)),
      );
    } finally {
      await isar.close();
    }
  }

  static Session _session(legacy.Session s) => Session()
    ..id = s.id
    ..type = s.type
    ..startedAt = s.startedAt
    ..endedAt = s.endedAt
    ..localDate = s.localDate
    ..deviceId = s.deviceId
    ..navigatorRouteId = s.navigatorRouteId
    ..navigatorTargetType = s.navigatorTargetType
    ..navigatorTargetValue = s.navigatorTargetValue
    ..navigatorVoiceEnabled = s.navigatorVoiceEnabled
    ..tags = List.of(s.tags)
    ..note = s.note
    ..createdAt = s.createdAt
    ..updatedAt = s.updatedAt;

  static Settings? _settings(legacy.Settings? s) {
    if (s == null) return null;
    return Settings()
      ..id = s.id
      ..theme = s.theme
      ..locale = s.locale
      ..deviceId = s.deviceId
      ..soundIds = List.of(s.soundIds)
      ..presets = [
        for (final preset in s.presets)
          Preset()
            ..id = preset.id
            ..name = preset.name
            ..mode = preset.mode
            ..durationMinutes = preset.durationMinutes
            ..autoPlaySound = preset.autoPlaySound
            ..soundId = preset.soundId,
      ]
      ..notificationPrefs = (NotificationPrefs()
        ..focusComplete = s.notificationPrefs.focusComplete
        ..restComplete = s.notificationPrefs.restComplete
        ..workoutComplete = s.notificationPrefs.workoutComplete
        ..sleepAlarm = s.notificationPrefs.sleepAlarm)
      ..lastBackupAt = s.lastBackupAt
      ..focusMinutes = s.focusMinutes
      ..restMinutes = s.restMinutes
      ..workoutMinutes = s.workoutMinutes
      ..sleepMinutes = s.sleepMinutes
      ..sleepSmartAlarmWindowMinutes = s.sleepSmartAlarmWindowMinutes
      ..sleepSmartAlarmIntervalMinutes = s.sleepSmartAlarmIntervalMinutes
      ..sleepSmartAlarmExactFallback = s.sleepSmartAlarmExactFallback
      ..sleepMixerWhiteLevel = s.sleepMixerWhiteLevel
      ..sleepMixerPinkLevel = s.sleepMixerPinkLevel
      ..sleepMixerBrownLevel = s.sleepMixerBrownLevel
      ..sleepMixerPresetId = s.sleepMixerPresetId
      ..backupPreferredProvider = s.backupPreferredProvider
      ..backupHistory = [
        for (final entry in s.backupHistory)
          BackupLogEntry()
            ..timestamp = entry.timestamp
            ..action = entry.action
            ..status = entry.status
            ..provider = entry.provider
            ..bytes = entry.bytes
            ..errorMessage = entry.errorMessage,
      ]
      ..hasCompletedOnboarding = s.hasCompletedOnboarding
      ..lastKnownPremium = s.lastKnownPremium
      ..lastMode = s.lastMode
      ..routinePersonalizationEnabled = s.routinePersonalizationEnabled
      ..routinePersonalizationSyncEnabled = s.routinePersonalizationSyncEnabled
      ..lifeBuddyTone = s.lifeBuddyTone
      ..schemaVersion = s.schemaVersion
      ..createdAt = s.createdAt
      ..updatedAt = s.updatedAt;
  }

  static Routine _routine(legacy.Routine r) => Routine()
    ..id = r.id
    ..name = r.name
    ..steps = [
      for (final step in r.steps)
        RoutineStep()
          ..mode = step.mode
          ..durationMinutes = step.durationMinutes
          ..playSound = step.playSound
          ..soundId = step.soundId,
    ]
    ..colorTheme = r.colorTheme
    ..createdAt = r.createdAt
    ..updatedAt = r.updatedAt;

  static DailySummaryLocal _summary(legacy.DailySummaryLocal d) =>
      DailySummaryLocal()
        ..id = d.id
        ..date = d.date
        ..deviceId = d.deviceId
        ..focusMinutes = d.focusMinutes
        ..restMinutes = d.restMinutes
        ..workoutMinutes = d.workoutMinutes
        ..sleepMinutes = d.sleepMinutes
        ..updatedAt = d.updatedAt;

  static ChangeLog _changeLog(legacy.ChangeLog c) => ChangeLog()
    ..id = c.id
    ..entity = c.entity
    ..entityId = c.entityId
    ..action = c.action
    ..occurredAt = c.occurredAt
    ..processed = c.processed;

  static LifeBuddyStateLocal? _lifeBuddy(legacy.LifeBuddyStateLocal? l) {
    if (l == null) return null;
    return LifeBuddyStateLocal()
      ..id = l.id
      ..level = l.level
      ..experience = l.experience
      ..mood = l.mood
      ..equippedSlots = [
        for (final slot in l.equippedSlots)
          EquippedSlot()
            ..slot = slot.slot
            ..itemId = slot.itemId,
      ]
      ..createdAt = l.createdAt
      ..updatedAt = l.updatedAt;
  }
}
