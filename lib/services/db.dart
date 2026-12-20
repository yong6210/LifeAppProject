import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/services/db/app_database.dart';
import 'package:life_app/services/db/legacy_isar/legacy_isar_migration.dart';

/// Opens the app's database once and shares it.
///
/// On the first launch after the switch from Isar, data in the old Isar file
/// is copied into SQLite before anything else reads the database.
class DB {
  DB._();
  static AppDatabase? _db;
  static Future<AppDatabase>? _opening;

  static Future<AppDatabase> instance() {
    final db = _db;
    if (db != null && db.isOpen) return Future.value(db);
    return _opening ??= _open().whenComplete(() => _opening = null);
  }

  static Future<AppDatabase> _open() async {
    final dir = await getApplicationDocumentsDirectory();
    final db = await AppDatabase.open(
      factory: databaseFactory,
      path: p.join(dir.path, AppDatabase.fileName),
    );
    await LegacyIsarMigration.run(
      db,
      directory: dir.path,
      onError: (error, stack) {
        debugPrint('Isar to SQLite migration failed: $error');
        unawaited(
          AnalyticsService.recordError(
            error,
            stack,
            reason: 'legacy_isar_migration_failed',
          ),
        );
      },
    );
    return _db = db;
  }

  /// Uses [db] instead of the real database (tests).
  @visibleForTesting
  static void debugUse(AppDatabase? db) {
    _db = db;
    _opening = null;
  }
}
