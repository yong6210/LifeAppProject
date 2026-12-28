import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';

import 'package:life_app/models/change_log.dart';
import 'package:life_app/models/daily_summary_local.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/repositories/change_log_repository.dart';
import 'package:life_app/repositories/daily_summary_repository.dart';
import 'package:life_app/services/db/app_database.dart';
import 'package:life_app/services/db/row_codec.dart';

DateTime _dayStart(DateTime value) =>
    DateTime(value.year, value.month, value.day);

ChangeLog _changeLogFor(Session session, String action) => ChangeLog()
  ..entity = Session.entityName
  ..entityId = session.id
  ..action = action
  ..occurredAt = DateTime.now().toUtc();

class SessionRepository {
  SessionRepository(this.db);

  final AppDatabase db;

  static const _table = Session.table;
  static const _touched = {
    Session.table,
    DailySummaryLocal.table,
    ChangeLog.table,
  };

  Future<void> add(Session session) async {
    final now = DateTime.now().toUtc();
    session.createdAt = now;
    session.updatedAt = now;
    session.localDate = _dayStart(session.startedAt);

    await db.write(_touched, (txn) async {
      session.id = await txn.insert(
        _table,
        session.toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await _upsertDailySummary(txn, session, increment: true);
      await ChangeLogRepository.insertIn(
        txn,
        _changeLogFor(session, 'created'),
      );
    });
  }

  Stream<List<Session>> watchAll() => db.watchQuery({_table}, getAll);

  Future<List<Session>> getAll() async {
    final rows = await db.reader.query(_table, orderBy: 'started_at DESC');
    return rows.map(Session.fromRow).toList();
  }

  Stream<List<Session>> watchInRange(DateTime start, DateTime end) {
    return db.watchQuery({_table}, () => getInRange(start, end));
  }

  Future<List<Session>> getInRange(DateTime start, DateTime end) async {
    final rows = await db.reader.query(
      _table,
      where: 'started_at BETWEEN ? AND ?',
      whereArgs: [RowCodec.dateToDb(start), RowCodec.dateToDb(end)],
      orderBy: 'id',
    );
    return rows.map(Session.fromRow).toList();
  }

  Stream<List<Session>> watchOnLocalDate(DateTime localDate) {
    return db.watchQuery({_table}, () => getOnLocalDate(localDate));
  }

  Future<List<Session>> getOnLocalDate(DateTime localDate) async {
    final rows = await db.reader.query(
      _table,
      where: 'local_date = ?',
      whereArgs: [RowCodec.dateToDb(localDate)],
      orderBy: 'id',
    );
    return rows.map(Session.fromRow).toList();
  }

  Future<int> count() async {
    final rows = await db.reader.rawQuery('SELECT COUNT(*) AS n FROM $_table');
    return RowCodec.intFromDb(rows.first['n']);
  }

  Future<void> deleteById(int id) async {
    await db.write(_touched, (txn) async {
      final rows = await txn.query(
        _table,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final session = Session.fromRow(rows.first);
      await txn.delete(_table, where: 'id = ?', whereArgs: [id]);
      await _upsertDailySummary(txn, session, increment: false);
      await ChangeLogRepository.insertIn(
        txn,
        _changeLogFor(session, 'deleted'),
      );
    });
  }

  Future<void> clearAll() async {
    await db.write(_touched, (txn) async {
      await txn.delete(_table);
      await txn.delete(DailySummaryLocal.table);
      await txn.delete(ChangeLog.table);
    });
  }

  Future<void> _upsertDailySummary(
    Transaction txn,
    Session session, {
    required bool increment,
  }) async {
    final summary = await DailySummaryRepository.getIn(
      txn,
      session.localDate,
      session.deviceId,
    );

    final duration = (session.endedAt ?? session.startedAt)
        .difference(session.startedAt)
        .inMinutes;
    final minutes = math.max(duration, 0);
    final delta = increment ? minutes : -minutes;

    final target =
        summary ??
        (DailySummaryLocal()
          ..date = session.localDate
          ..deviceId = session.deviceId);

    switch (session.type) {
      case 'focus':
        target.focusMinutes = _bounded(target.focusMinutes + delta);
        break;
      case 'rest':
        target.restMinutes = _bounded(target.restMinutes + delta);
        break;
      case 'workout':
        target.workoutMinutes = _bounded(target.workoutMinutes + delta);
        break;
      case 'sleep':
        target.sleepMinutes = _bounded(target.sleepMinutes + delta);
        break;
      default:
        break;
    }
    target.updatedAt = DateTime.now().toUtc();

    await DailySummaryRepository.putIn(txn, target);
    await ChangeLogRepository.insertIn(
      txn,
      ChangeLog()
        ..entity = DailySummaryLocal.entityName
        ..entityId = target.id
        ..action = 'updated'
        ..occurredAt = DateTime.now().toUtc(),
    );
  }

  int _bounded(int value) => math.max(value, 0);
}
