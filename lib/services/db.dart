import 'dart:io';
import 'dart:typed_data';

import 'package:isar/isar.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

// 사용 중인 스키마들
import 'package:life_app/models/change_log.dart';
import 'package:life_app/models/daily_summary_local.dart';
import 'package:life_app/models/routine.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/models/life_buddy_state_local.dart';
import 'package:life_app/models/settings.dart';

class DB {
  DB._();
  static Isar? _isar;
  static const schemas = [
    SessionSchema,
    SettingsSchema,
    RoutineSchema,
    DailySummaryLocalSchema,
    ChangeLogSchema,
    LifeBuddyStateLocalSchema,
  ];

  /// 앱 전역에서 Isar를 딱 한 번만 오픈
  static Future<Isar> instance() async {
    if (_isar != null && _isar!.isOpen) return _isar!;
    final dir = await getApplicationDocumentsDirectory();
    _isar = await Isar.open(
      schemas,
      name: 'life_app',
      directory: dir.path,
      inspector: false,
    );
    return _isar!;
  }

  /// Only at cold startup, before repositories/watchers are created.
  static Future<void> deleteAtStartup() async {
    final db = _isar;
    if (db != null && db.isOpen && !await db.close(deleteFromDisk: true)) {
      throw StateError('Database deletion was not confirmed');
    }
    _isar = null;
    final dir = await getApplicationDocumentsDirectory();
    // Do not open/migrate a closed database just to delete it. Even a damaged
    // or newer-schema file must be removable through an authorized request.
    final file = File(p.join(dir.path, 'life_app.isar'));
    if (await file.exists()) await file.delete();
    if (await file.exists()) {
      throw StateError('Database file remains');
    }
  }

  /// Validate an isolated snapshot, then replace records in one transaction.
  /// The live Isar handle and its watchers remain open. A failed import rolls back.
  static Future<void> replaceWithBytes(Uint8List bytes) async {
    if (bytes.isEmpty) throw const FormatException('Empty database snapshot.');
    final directory = await getApplicationDocumentsDirectory();
    final staging = await Directory(directory.path).createTemp('restore_');
    Isar? candidate;
    try {
      await File(p.join(staging.path, 'restore_snapshot.isar'))
          .writeAsBytes(bytes, flush: true);
      candidate = await Isar.open(schemas,
          name: 'restore_snapshot', directory: staging.path, inspector: false);
      final settings = await candidate.settings.where().findAll();
      if (settings.length != 1 ||
          settings.single.id != 0 ||
          settings.single.schemaVersion > Settings().schemaVersion) {
        throw const FormatException('Unsupported database snapshot settings.');
      }
      final sessions = await candidate.sessions.where().findAll();
      final routines = await candidate.routines.where().findAll();
      final summaries = await candidate.dailySummaryLocals.where().findAll();
      final buddies = await candidate.lifeBuddyStateLocals.where().findAll();
      final live = await instance();
      await live.writeTxn(() async {
        final current = await live.settings.get(0) ?? Settings();
        final restored = settings.single;
        // A backup is not evidence of device identity, consent or entitlement.
        restored.deviceId = current.deviceId;
        restored.lastKnownPremium = current.lastKnownPremium;
        restored.routinePersonalizationSyncEnabled =
            current.routinePersonalizationSyncEnabled;
        restored.notificationPrefs = current.notificationPrefs;
        restored.backupHistory = [
          BackupLogEntry()
            ..timestamp = DateTime.now().toUtc()
            ..action = 'restore'
            ..status = 'success'
            ..provider = restored.backupPreferredProvider
            ..bytes = bytes.length,
          ...restored.backupHistory,
        ].take(20).toList();
        await live.sessions.clear();
        await live.routines.clear();
        await live.dailySummaryLocals.clear();
        await live.lifeBuddyStateLocals.clear();
        await live.settings.clear();
        // Old upload jobs must never be replayed as a side effect of restore.
        await live.changeLogs.clear();
        await live.sessions.putAll(sessions);
        await live.routines.putAll(routines);
        await live.dailySummaryLocals.putAll(summaries);
        await live.lifeBuddyStateLocals.putAll(buddies);
        await live.settings.put(restored);
      });
    } finally {
      await candidate?.close();
      try {
        if (await staging.exists()) await staging.delete(recursive: true);
      } on FileSystemException {
        // Cleanup must not turn a committed restore into a reported failure.
      }
    }
  }
}
