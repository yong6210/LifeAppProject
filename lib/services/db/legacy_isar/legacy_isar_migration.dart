import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import 'package:life_app/models/daily_summary_local.dart';
import 'package:life_app/models/life_buddy_state_local.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/services/db/app_database.dart';
import 'package:life_app/services/db/legacy_isar/legacy_isar_reader.dart';

typedef LegacySnapshotReader =
    Future<LegacyIsarSnapshot?> Function(String directory, String name);

Future<LegacyIsarSnapshot?> _defaultReader(String directory, String name) =>
    LegacyIsarReader.read(directory, name: name);

/// Outcome of [LegacyIsarMigration.run].
enum LegacyMigrationResult {
  /// Already done on an earlier launch.
  alreadyDone,

  /// No Isar file was found, so there was nothing to move.
  nothingToMigrate,

  /// Data was copied into SQLite and the Isar file was set aside.
  migrated,

  /// Reading or copying failed. Nothing was marked done, so the next launch
  /// tries again; the Isar file is left untouched.
  failed,
}

/// Moves data from the Isar database the app used before into SQLite, once.
abstract final class LegacyIsarMigration {
  static const String metaKey = 'legacy_isar_migration';

  /// Suffix given to the Isar file after a successful move. The file is kept
  /// (not deleted) so nothing is lost if a problem turns up later.
  static const String migratedSuffix = '.migrated';

  static Future<LegacyMigrationResult> run(
    AppDatabase db, {
    required String directory,
    String name = LegacyIsarReader.databaseName,
    LegacySnapshotReader reader = _defaultReader,
    void Function(Object error, StackTrace stack)? onError,
  }) async {
    if (await db.readMeta(metaKey) != null) {
      return LegacyMigrationResult.alreadyDone;
    }
    final isarFile = File(LegacyIsarReader.fileFor(directory, name: name));
    try {
      if (!isarFile.existsSync()) {
        await db.writeMeta(metaKey, _status('none', 0));
        return LegacyMigrationResult.nothingToMigrate;
      }
      final snapshot = await reader(directory, name);
      if (snapshot == null) {
        await db.writeMeta(metaKey, _status('none', 0));
        return LegacyMigrationResult.nothingToMigrate;
      }
      await importSnapshot(db, snapshot, markDone: true);
      await _setAside(isarFile);
      return LegacyMigrationResult.migrated;
    } catch (error, stack) {
      onError?.call(error, stack);
      return LegacyMigrationResult.failed;
    }
  }

  /// Copies [snapshot] into [db] in one transaction, keeping ids.
  ///
  /// Normally SQLite is empty here. After a failed attempt the app may have
  /// saved rows of its own, so nothing old is dropped on a clash:
  /// - an old row whose id is taken gets a new id;
  /// - an old day summary for a day and device that already has one is
  ///   added into it (each counted different sessions);
  /// - the single settings and Life Buddy rows are replaced by the old ones,
  ///   which hold the user's real settings and device id.
  static Future<void> importSnapshot(
    AppDatabase db,
    LegacyIsarSnapshot snapshot, {
    bool markDone = false,
  }) async {
    final tables = snapshot.toTables();
    await db.write(AppDatabase.dataTables.toSet(), (txn) async {
      for (final entry in tables.entries) {
        final table = entry.key;
        for (final row in entry.value) {
          if (table == Settings.table || table == LifeBuddyStateLocal.table) {
            await txn.insert(
              table,
              row,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          } else if (table == DailySummaryLocal.table) {
            await _mergeSummary(txn, row);
          } else {
            await _insertKeepingOrRenumbering(txn, table, row);
          }
        }
      }
      if (markDone) {
        await txn.insert(AppDatabase.metaTable, {
          'key': metaKey,
          'value': _status('migrated', snapshot.recordCount),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  static Future<bool> _idTaken(
    Transaction txn,
    String table,
    Object? id,
  ) async {
    if (id == null) return false;
    final rows = await txn.query(
      table,
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  static Future<void> _insertKeepingOrRenumbering(
    Transaction txn,
    String table,
    Map<String, Object?> row,
  ) async {
    if (await _idTaken(txn, table, row['id'])) {
      await txn.insert(table, Map.of(row)..remove('id'));
    } else {
      await txn.insert(table, row);
    }
  }

  static Future<void> _mergeSummary(
    Transaction txn,
    Map<String, Object?> row,
  ) async {
    final existing = await txn.query(
      DailySummaryLocal.table,
      where: 'date = ? AND device_id = ?',
      whereArgs: [row['date'], row['device_id']],
      limit: 1,
    );
    if (existing.isEmpty) {
      await _insertKeepingOrRenumbering(txn, DailySummaryLocal.table, row);
      return;
    }
    final current = existing.first;
    int add(String column) =>
        ((current[column] as num?) ?? 0).toInt() +
        ((row[column] as num?) ?? 0).toInt();
    final updatedAt = [
      (current['updated_at'] as num).toInt(),
      (row['updated_at'] as num).toInt(),
    ].reduce((a, b) => a > b ? a : b);
    await txn.update(
      DailySummaryLocal.table,
      {
        'focus_minutes': add('focus_minutes'),
        'rest_minutes': add('rest_minutes'),
        'workout_minutes': add('workout_minutes'),
        'sleep_minutes': add('sleep_minutes'),
        'updated_at': updatedAt,
      },
      where: 'id = ?',
      whereArgs: [current['id']],
    );
  }

  /// Reads an Isar file held in memory, as found in backups made before the
  /// switch, without touching the app's own files.
  static Future<LegacyIsarSnapshot> readBytes(
    Uint8List bytes, {
    required Directory scratchDirectory,
    LegacySnapshotReader reader = _defaultReader,
  }) async {
    final dir = await scratchDirectory.createTemp('legacy_isar_restore_');
    try {
      const name = 'restore';
      await File(
        LegacyIsarReader.fileFor(dir.path, name: name),
      ).writeAsBytes(bytes, flush: true);
      final snapshot = await reader(dir.path, name);
      if (snapshot == null) {
        throw const FormatException('Backup holds no readable database.');
      }
      return snapshot;
    } finally {
      try {
        await dir.delete(recursive: true);
      } catch (_) {
        // A leftover scratch folder is harmless.
      }
    }
  }

  static Future<void> _setAside(File isarFile) async {
    try {
      await isarFile.rename('${isarFile.path}$migratedSuffix');
      final lock = File('${isarFile.path}.lock');
      if (lock.existsSync()) await lock.delete();
    } catch (_) {
      // The data is already in SQLite and marked done, so a file that could
      // not be renamed is never read again.
    }
  }

  static String _status(String state, int records) => jsonEncode({
    'state': state,
    'records': records,
    'at': DateTime.now().toUtc().toIso8601String(),
  });
}
