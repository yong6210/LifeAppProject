import 'dart:math';

import 'package:sqflite/sqflite.dart';

import 'package:life_app/models/change_log.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/repositories/change_log_repository.dart';
import 'package:life_app/services/db/app_database.dart';

String _generateDeviceId() {
  final rand = Random();
  final millis = DateTime.now().millisecondsSinceEpoch;
  final entropy = List<int>.generate(4, (_) => rand.nextInt(1 << 16));
  final encoded = entropy
      .map((e) => e.toRadixString(36).padLeft(3, '0'))
      .join();
  return 'dev-$millis-$encoded';
}

class SettingsRepository {
  SettingsRepository(this.db);

  final AppDatabase db;

  static const _table = Settings.table;
  static const _touched = {Settings.table, ChangeLog.table};

  static Future<Settings?> _read(DatabaseExecutor executor) async {
    final rows = await executor.query(
      _table,
      where: 'id = ?',
      whereArgs: [0],
      limit: 1,
    );
    return rows.isEmpty ? null : Settings.fromRow(rows.first);
  }

  static Future<void> _put(DatabaseExecutor executor, Settings settings) async {
    settings.id = 0;
    await executor.insert(
      _table,
      settings.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Settings> ensure() async {
    final existing = await _read(db.reader);
    if (existing != null) {
      var needsUpdate = false;
      if (existing.deviceId.isEmpty) {
        existing.deviceId = _generateDeviceId();
        needsUpdate = true;
      }
      if (existing.schemaVersion < 2) {
        existing.routinePersonalizationEnabled = true;
        existing.routinePersonalizationSyncEnabled = false;
        if (existing.lifeBuddyTone.isEmpty) {
          existing.lifeBuddyTone = 'friend';
        }
        existing.schemaVersion = 2;
        needsUpdate = true;
      } else if (existing.lifeBuddyTone.isEmpty) {
        existing.lifeBuddyTone = 'friend';
        needsUpdate = true;
      }
      if (needsUpdate) {
        await db.write(_touched, (txn) async {
          existing.updatedAt = DateTime.now().toUtc();
          await _put(txn, existing);
          await _insertChangeLog(txn);
        });
      }
      return existing;
    }

    final settings = Settings()
      ..id = 0
      ..deviceId = _generateDeviceId()
      ..createdAt = DateTime.now().toUtc()
      ..updatedAt = DateTime.now().toUtc();

    await db.write(_touched, (txn) async {
      // Another caller may have created the row in the meantime.
      final raced = await _read(txn);
      if (raced != null) {
        settings
          ..deviceId = raced.deviceId
          ..createdAt = raced.createdAt;
        return;
      }
      await _put(txn, settings);
      await _insertChangeLog(txn);
    });
    return (await _read(db.reader)) ?? settings;
  }

  Future<Settings> get() async => ensure();

  Stream<Settings?> watch() => db.watchQuery({_table}, () => _read(db.reader));

  Future<void> save(Settings settings) async {
    await db.write({_table}, (txn) async {
      settings.updatedAt = DateTime.now().toUtc();
      await _put(txn, settings);
    });
  }

  Future<void> update(void Function(Settings settings) mutate) async {
    await db.write(_touched, (txn) async {
      final settings = await _read(txn) ?? (Settings()..id = 0);
      mutate(settings);
      settings.updatedAt = DateTime.now().toUtc();
      await _put(txn, settings);
      await _insertChangeLog(txn);
    });
  }

  Future<void> _insertChangeLog(DatabaseExecutor txn) {
    return ChangeLogRepository.insertIn(
      txn,
      ChangeLog()
        ..entity = Settings.entityName
        ..entityId = 0
        ..action = 'updated'
        ..occurredAt = DateTime.now().toUtc(),
    );
  }

  // Convenience methods for updating timer durations
  Future<void> updateFocusMinutes(int minutes) async {
    await update((settings) => settings.focusMinutes = minutes);
  }

  Future<void> updateRestMinutes(int minutes) async {
    await update((settings) => settings.restMinutes = minutes);
  }

  Future<void> updateWorkoutMinutes(int minutes) async {
    await update((settings) => settings.workoutMinutes = minutes);
  }
}
