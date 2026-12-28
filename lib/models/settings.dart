import 'dart:convert';

import 'package:life_app/services/db/row_codec.dart';

/// App settings. There is only one row, with id 0, stored as a JSON document
/// so new fields need no table change: missing keys fall back to defaults.
class Settings {
  static const String entityName = 'Settings';
  static const String table = 'settings';
  static const int defaultWorkoutMinutes = 20;

  int id = 0;

  String theme = 'system';

  String locale = 'system';

  String deviceId = '';

  List<String> soundIds = [];

  List<Preset> presets = [];

  NotificationPrefs notificationPrefs = NotificationPrefs();

  DateTime? lastBackupAt;

  int focusMinutes = 25;

  int restMinutes = 5;

  int workoutMinutes = defaultWorkoutMinutes;

  int sleepMinutes = 30;

  /// Smart alarm window length in minutes (0 = disabled smart window).
  int sleepSmartAlarmWindowMinutes = 10;

  /// Interval between gentle wake prompts inside the smart window.
  int sleepSmartAlarmIntervalMinutes = 2;

  /// Whether to schedule a final exact alarm at the target wake time.
  bool sleepSmartAlarmExactFallback = true;

  /// Sleep mixer levels for custom white/pink/brown noise (0.0 - 1.0 range).
  double sleepMixerWhiteLevel = 0.4;

  double sleepMixerPinkLevel = 0.2;

  double sleepMixerBrownLevel = 0.0;

  /// Selected ambience preset for sleep mode soundscape.
  ///
  /// `custom_mix` preserves manual slider values above.
  String sleepMixerPresetId = 'custom_mix';

  String backupPreferredProvider = '자동';

  List<BackupLogEntry> backupHistory = [];

  bool hasCompletedOnboarding = false;

  bool lastKnownPremium = false;

  String lastMode = 'focus';

  bool routinePersonalizationEnabled = true;

  bool routinePersonalizationSyncEnabled = false;

  String lifeBuddyTone = 'friend';

  int schemaVersion = 2;

  DateTime createdAt = DateTime.now().toUtc();

  DateTime updatedAt = DateTime.now().toUtc();

  Map<String, Object?> toJson() => {
    'theme': theme,
    'locale': locale,
    'deviceId': deviceId,
    'soundIds': soundIds,
    'presets': [for (final preset in presets) preset.toJson()],
    'notificationPrefs': notificationPrefs.toJson(),
    'lastBackupAt': RowCodec.nullableDateToDb(lastBackupAt),
    'focusMinutes': focusMinutes,
    'restMinutes': restMinutes,
    'workoutMinutes': workoutMinutes,
    'sleepMinutes': sleepMinutes,
    'sleepSmartAlarmWindowMinutes': sleepSmartAlarmWindowMinutes,
    'sleepSmartAlarmIntervalMinutes': sleepSmartAlarmIntervalMinutes,
    'sleepSmartAlarmExactFallback': sleepSmartAlarmExactFallback,
    'sleepMixerWhiteLevel': sleepMixerWhiteLevel,
    'sleepMixerPinkLevel': sleepMixerPinkLevel,
    'sleepMixerBrownLevel': sleepMixerBrownLevel,
    'sleepMixerPresetId': sleepMixerPresetId,
    'backupPreferredProvider': backupPreferredProvider,
    'backupHistory': [for (final entry in backupHistory) entry.toJson()],
    'hasCompletedOnboarding': hasCompletedOnboarding,
    'lastKnownPremium': lastKnownPremium,
    'lastMode': lastMode,
    'routinePersonalizationEnabled': routinePersonalizationEnabled,
    'routinePersonalizationSyncEnabled': routinePersonalizationSyncEnabled,
    'lifeBuddyTone': lifeBuddyTone,
    'schemaVersion': schemaVersion,
    'createdAt': RowCodec.dateToDb(createdAt),
    'updatedAt': RowCodec.dateToDb(updatedAt),
  };

  static Settings fromJson(Map<String, Object?> json) {
    final defaults = Settings();
    T read<T>(String key, T fallback) {
      final value = json[key];
      if (value == null) return fallback;
      if (fallback is double) return (value as num).toDouble() as T;
      if (fallback is int) return (value as num).toInt() as T;
      return value as T;
    }

    List<Map<String, Object?>> readList(String key) => [
      for (final item in (json[key] as List?) ?? const [])
        Map<String, Object?>.from(item as Map),
    ];

    final prefs = json['notificationPrefs'];
    return Settings()
      ..theme = read('theme', defaults.theme)
      ..locale = read('locale', defaults.locale)
      ..deviceId = read('deviceId', defaults.deviceId)
      ..soundIds = [
        for (final id in (json['soundIds'] as List?) ?? const []) id.toString(),
      ]
      ..presets = [
        for (final item in readList('presets')) Preset.fromJson(item),
      ]
      ..notificationPrefs = prefs is Map
          ? NotificationPrefs.fromJson(Map<String, Object?>.from(prefs))
          : NotificationPrefs()
      ..lastBackupAt = RowCodec.nullableDateFromDb(json['lastBackupAt'])
      ..focusMinutes = read('focusMinutes', defaults.focusMinutes)
      ..restMinutes = read('restMinutes', defaults.restMinutes)
      ..workoutMinutes = read('workoutMinutes', defaults.workoutMinutes)
      ..sleepMinutes = read('sleepMinutes', defaults.sleepMinutes)
      ..sleepSmartAlarmWindowMinutes = read(
        'sleepSmartAlarmWindowMinutes',
        defaults.sleepSmartAlarmWindowMinutes,
      )
      ..sleepSmartAlarmIntervalMinutes = read(
        'sleepSmartAlarmIntervalMinutes',
        defaults.sleepSmartAlarmIntervalMinutes,
      )
      ..sleepSmartAlarmExactFallback = read(
        'sleepSmartAlarmExactFallback',
        defaults.sleepSmartAlarmExactFallback,
      )
      ..sleepMixerWhiteLevel = read(
        'sleepMixerWhiteLevel',
        defaults.sleepMixerWhiteLevel,
      )
      ..sleepMixerPinkLevel = read(
        'sleepMixerPinkLevel',
        defaults.sleepMixerPinkLevel,
      )
      ..sleepMixerBrownLevel = read(
        'sleepMixerBrownLevel',
        defaults.sleepMixerBrownLevel,
      )
      ..sleepMixerPresetId = read(
        'sleepMixerPresetId',
        defaults.sleepMixerPresetId,
      )
      ..backupPreferredProvider = read(
        'backupPreferredProvider',
        defaults.backupPreferredProvider,
      )
      ..backupHistory = [
        for (final item in readList('backupHistory'))
          BackupLogEntry.fromJson(item),
      ]
      ..hasCompletedOnboarding = read(
        'hasCompletedOnboarding',
        defaults.hasCompletedOnboarding,
      )
      ..lastKnownPremium = read('lastKnownPremium', defaults.lastKnownPremium)
      ..lastMode = read('lastMode', defaults.lastMode)
      ..routinePersonalizationEnabled = read(
        'routinePersonalizationEnabled',
        defaults.routinePersonalizationEnabled,
      )
      ..routinePersonalizationSyncEnabled = read(
        'routinePersonalizationSyncEnabled',
        defaults.routinePersonalizationSyncEnabled,
      )
      ..lifeBuddyTone = read('lifeBuddyTone', defaults.lifeBuddyTone)
      ..schemaVersion = read('schemaVersion', defaults.schemaVersion)
      ..createdAt = json['createdAt'] == null
          ? defaults.createdAt
          : RowCodec.dateFromDb(json['createdAt'])
      ..updatedAt = json['updatedAt'] == null
          ? defaults.updatedAt
          : RowCodec.dateFromDb(json['updatedAt']);
  }

  Map<String, Object?> toRow() => {
    'id': id,
    'data': jsonEncode(toJson()),
    'updated_at': RowCodec.dateToDb(updatedAt),
  };

  static Settings fromRow(Map<String, Object?> row) {
    final settings = fromJson(
      Map<String, Object?>.from(jsonDecode(row['data'] as String) as Map),
    );
    settings.id = RowCodec.intFromDb(row['id']);
    return settings;
  }
}

class Preset {
  late String id;
  late String name;

  /// 'focus' | 'rest' | 'workout' | 'sleep'
  String mode = 'focus';

  int durationMinutes = 25;

  bool autoPlaySound = false;

  String? soundId;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'mode': mode,
    'durationMinutes': durationMinutes,
    'autoPlaySound': autoPlaySound,
    'soundId': soundId,
  };

  static Preset fromJson(Map<String, Object?> json) => Preset()
    ..id = json['id'] as String? ?? ''
    ..name = json['name'] as String? ?? ''
    ..mode = json['mode'] as String? ?? 'focus'
    ..durationMinutes = (json['durationMinutes'] as num?)?.toInt() ?? 25
    ..autoPlaySound = json['autoPlaySound'] as bool? ?? false
    ..soundId = json['soundId'] as String?;
}

class NotificationPrefs {
  bool focusComplete = true;
  bool restComplete = true;
  bool workoutComplete = true;
  bool sleepAlarm = true;

  Map<String, Object?> toJson() => {
    'focusComplete': focusComplete,
    'restComplete': restComplete,
    'workoutComplete': workoutComplete,
    'sleepAlarm': sleepAlarm,
  };

  static NotificationPrefs fromJson(Map<String, Object?> json) =>
      NotificationPrefs()
        ..focusComplete = json['focusComplete'] as bool? ?? true
        ..restComplete = json['restComplete'] as bool? ?? true
        ..workoutComplete = json['workoutComplete'] as bool? ?? true
        ..sleepAlarm = json['sleepAlarm'] as bool? ?? true;
}

class BackupLogEntry {
  late DateTime timestamp;
  String action = 'backup';
  String status = 'success';
  String provider = '자동';
  int bytes = 0;
  String? errorMessage;

  Map<String, Object?> toJson() => {
    'timestamp': RowCodec.dateToDb(timestamp),
    'action': action,
    'status': status,
    'provider': provider,
    'bytes': bytes,
    'errorMessage': errorMessage,
  };

  static BackupLogEntry fromJson(Map<String, Object?> json) => BackupLogEntry()
    ..timestamp = RowCodec.dateFromDb(json['timestamp'])
    ..action = json['action'] as String? ?? 'backup'
    ..status = json['status'] as String? ?? 'success'
    ..provider = json['provider'] as String? ?? '자동'
    ..bytes = (json['bytes'] as num?)?.toInt() ?? 0
    ..errorMessage = json['errorMessage'] as String?;
}
