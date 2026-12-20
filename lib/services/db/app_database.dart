import 'dart:async';

import 'package:sqflite/sqflite.dart';

import 'package:life_app/models/change_log.dart';
import 'package:life_app/models/daily_summary_local.dart';
import 'package:life_app/models/life_buddy_state_local.dart';
import 'package:life_app/models/routine.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/models/settings.dart';

/// The app's local SQLite database.
///
/// sqflite uses the SQLite that ships with Android and iOS, so the app
/// bundles no native database library of its own. That keeps Android
/// 16 KB page-size support out of our hands entirely.
///
/// sqflite has no live queries, so writes go through [write], which tells
/// [watch] listeners which tables changed.
class AppDatabase {
  AppDatabase._(this._db);

  static const int schemaVersion = 1;
  static const String fileName = 'life_app.sqlite';
  static const String metaTable = 'app_meta';

  /// Every data table, in the order they are exported and restored.
  static const List<String> dataTables = [
    Settings.table,
    Session.table,
    DailySummaryLocal.table,
    Routine.table,
    ChangeLog.table,
    LifeBuddyStateLocal.table,
  ];

  final Database _db;
  final StreamController<Set<String>> _changes =
      StreamController<Set<String>>.broadcast(sync: true);

  /// Read access. Use [write] for anything that changes data.
  DatabaseExecutor get reader => _db;

  bool get isOpen => _db.isOpen;

  static Future<AppDatabase> open({
    required DatabaseFactory factory,
    required String path,
  }) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) => _createSchema(db),
      ),
    );
    return AppDatabase._(db);
  }

  static Future<void> _createSchema(Database db) async {
    final batch = db.batch()
      ..execute('''
        CREATE TABLE $metaTable (
          key TEXT PRIMARY KEY,
          value TEXT
        )''')
      ..execute('''
        CREATE TABLE ${Settings.table} (
          id INTEGER PRIMARY KEY,
          data TEXT NOT NULL,
          updated_at INTEGER NOT NULL
        )''')
      ..execute('''
        CREATE TABLE ${Session.table} (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          type TEXT NOT NULL,
          started_at INTEGER NOT NULL,
          ended_at INTEGER,
          local_date INTEGER NOT NULL,
          device_id TEXT NOT NULL,
          navigator_route_id TEXT,
          navigator_target_type TEXT,
          navigator_target_value REAL,
          navigator_voice_enabled INTEGER,
          tags TEXT NOT NULL DEFAULT '[]',
          note TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )''')
      ..execute(
        'CREATE INDEX idx_sessions_local_date ON ${Session.table}(local_date)',
      )
      ..execute(
        'CREATE INDEX idx_sessions_started_at ON ${Session.table}(started_at)',
      )
      ..execute('''
        CREATE TABLE ${DailySummaryLocal.table} (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          date INTEGER NOT NULL,
          device_id TEXT NOT NULL,
          focus_minutes INTEGER NOT NULL DEFAULT 0,
          rest_minutes INTEGER NOT NULL DEFAULT 0,
          workout_minutes INTEGER NOT NULL DEFAULT 0,
          sleep_minutes INTEGER NOT NULL DEFAULT 0,
          updated_at INTEGER NOT NULL,
          UNIQUE(date, device_id)
        )''')
      ..execute('''
        CREATE TABLE ${Routine.table} (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          steps TEXT NOT NULL DEFAULT '[]',
          color_theme TEXT NOT NULL DEFAULT 'default',
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )''')
      ..execute('''
        CREATE TABLE ${ChangeLog.table} (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          entity TEXT NOT NULL,
          entity_id INTEGER NOT NULL,
          action TEXT NOT NULL,
          occurred_at INTEGER NOT NULL,
          processed INTEGER NOT NULL DEFAULT 0
        )''')
      ..execute(
        'CREATE INDEX idx_change_logs_pending '
        'ON ${ChangeLog.table}(processed, occurred_at)',
      )
      ..execute('''
        CREATE TABLE ${LifeBuddyStateLocal.table} (
          id INTEGER PRIMARY KEY,
          level INTEGER NOT NULL DEFAULT 1,
          experience REAL NOT NULL DEFAULT 0,
          mood TEXT NOT NULL DEFAULT 'steady',
          equipped_slots TEXT NOT NULL DEFAULT '[]',
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )''');
    await batch.commit(noResult: true);
  }

  /// Runs [action] in one transaction and then notifies [watch] listeners of
  /// [tables]. Listeners hear nothing if the transaction fails.
  Future<T> write<T>(
    Set<String> tables,
    Future<T> Function(Transaction txn) action,
  ) async {
    final result = await _db.transaction(action);
    notifyChanged(tables);
    return result;
  }

  void notifyChanged(Set<String> tables) {
    if (tables.isEmpty || _changes.isClosed) return;
    _changes.add(tables);
  }

  /// Emits whenever one of [tables] changes, and once at the start when
  /// [fireImmediately] is true.
  Stream<void> watch(Set<String> tables, {bool fireImmediately = true}) {
    late final StreamController<void> controller;
    StreamSubscription<Set<String>>? subscription;
    controller = StreamController<void>(
      onListen: () {
        if (fireImmediately) controller.add(null);
        subscription = _changes.stream
            .where((changed) => changed.any(tables.contains))
            .listen((_) => controller.add(null));
      },
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }

  /// Emits the result of [query] now and again after each change to [tables].
  Stream<T> watchQuery<T>(Set<String> tables, Future<T> Function() query) {
    return watch(tables).asyncMap((_) => query());
  }

  Future<String?> readMeta(String key) async {
    final rows = await _db.query(
      metaTable,
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> writeMeta(String key, String value) async {
    await _db.insert(metaTable, {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// All rows of every data table, for backups. Read in one transaction so
  /// a write that touches several tables (a session and its day summary) is
  /// either fully in the export or not at all.
  Future<Map<String, List<Map<String, Object?>>>> exportTables() {
    return _db.transaction((txn) async {
      final result = <String, List<Map<String, Object?>>>{};
      for (final table in dataTables) {
        final rows = await txn.query(table, orderBy: 'id');
        result[table] = [for (final row in rows) Map<String, Object?>.of(row)];
      }
      return result;
    });
  }

  /// Replaces every data table with [tables] in one transaction. Tables not
  /// named in [tables] end up empty.
  Future<void> replaceAllTables(
    Map<String, List<Map<String, Object?>>> tables,
  ) async {
    await write(dataTables.toSet(), (txn) async {
      for (final table in dataTables) {
        await txn.delete(table);
        for (final row in tables[table] ?? const <Map<String, Object?>>[]) {
          await txn.insert(table, row);
        }
      }
    });
  }

  /// Deletes every data row (used when the account is deleted).
  Future<void> clearAllTables() => replaceAllTables(const {});

  Future<void> close() async {
    await _changes.close();
    await _db.close();
  }
}
