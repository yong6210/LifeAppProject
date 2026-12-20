import 'package:sqflite/sqflite.dart';

import 'package:life_app/models/daily_summary_local.dart';
import 'package:life_app/services/db/app_database.dart';
import 'package:life_app/services/db/row_codec.dart';

class DailySummaryRepository {
  DailySummaryRepository(this.db);

  final AppDatabase db;

  static const _table = DailySummaryLocal.table;

  Stream<List<DailySummaryLocal>> watchBetween(DateTime start, DateTime end) {
    return db.watchQuery({_table}, () => fetchBetween(start, end));
  }

  Future<List<DailySummaryLocal>> fetchBetween(
    DateTime start,
    DateTime end,
  ) async {
    final rows = await db.reader.query(
      _table,
      where: 'date BETWEEN ? AND ?',
      whereArgs: [RowCodec.dateToDb(start), RowCodec.dateToDb(end)],
      orderBy: 'id',
    );
    return rows.map(DailySummaryLocal.fromRow).toList();
  }

  Future<DailySummaryLocal?> get(DateTime date, String deviceId) =>
      getIn(db.reader, date, deviceId);

  static Future<DailySummaryLocal?> getIn(
    DatabaseExecutor executor,
    DateTime date,
    String deviceId,
  ) async {
    final rows = await executor.query(
      _table,
      where: 'date = ? AND device_id = ?',
      whereArgs: [RowCodec.dateToDb(date), deviceId],
      limit: 1,
    );
    return rows.isEmpty ? null : DailySummaryLocal.fromRow(rows.first);
  }

  Future<DailySummaryLocal?> getById(int id) async {
    final rows = await db.reader.query(
      _table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : DailySummaryLocal.fromRow(rows.first);
  }

  Future<void> upsert(DailySummaryLocal summary) async {
    summary.updatedAt = summary.updatedAt.toUtc();
    if (summary.updatedAt.isBefore(DateTime.utc(1970))) {
      summary.updatedAt = DateTime.now().toUtc();
    }
    await db.write({_table}, (txn) => putIn(txn, summary));
  }

  /// Inserts or replaces [summary] inside an open transaction. Like Isar's
  /// unique index with replace, a row for the same date and device is
  /// replaced even when [summary] has no id yet.
  static Future<void> putIn(
    DatabaseExecutor txn,
    DailySummaryLocal summary,
  ) async {
    if (summary.id == 0) {
      final existing = await getIn(txn, summary.date, summary.deviceId);
      if (existing != null) summary.id = existing.id;
    } else {
      // A different row may already hold this date and device.
      await txn.delete(
        _table,
        where: 'date = ? AND device_id = ? AND id != ?',
        whereArgs: [
          RowCodec.dateToDb(summary.date),
          summary.deviceId,
          summary.id,
        ],
      );
    }
    summary.id = await txn.insert(
      _table,
      summary.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
