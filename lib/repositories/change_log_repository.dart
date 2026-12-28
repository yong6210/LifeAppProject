import 'package:sqflite/sqflite.dart';

import 'package:life_app/models/change_log.dart';
import 'package:life_app/services/db/app_database.dart';

class ChangeLogRepository {
  ChangeLogRepository(this.db);

  final AppDatabase db;

  static const _table = ChangeLog.table;

  Stream<List<ChangeLog>> watchUnprocessed({int limit = 100}) {
    return db.watchQuery({_table}, () => fetchUnprocessed(limit: limit));
  }

  Future<List<ChangeLog>> fetchUnprocessed({int limit = 100}) async {
    final rows = await db.reader.query(
      _table,
      where: 'processed = 0',
      orderBy: 'occurred_at ASC, id ASC',
      limit: limit,
    );
    return rows.map(ChangeLog.fromRow).toList();
  }

  Future<void> markProcessed(List<int> ids) async {
    if (ids.isEmpty) return;
    await db.write({_table}, (txn) async {
      final batch = txn.batch();
      for (final id in ids) {
        batch.update(
          _table,
          {'processed': 1},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> clearProcessed() async {
    await db.write({_table}, (txn) async {
      await txn.delete(_table, where: 'processed = 1');
    });
  }

  /// Adds [log] inside an open transaction and stores its new id on it.
  static Future<void> insertIn(DatabaseExecutor txn, ChangeLog log) async {
    log.id = await txn.insert(_table, log.toRow());
  }
}
