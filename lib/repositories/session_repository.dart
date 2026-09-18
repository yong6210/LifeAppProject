import 'dart:math' as math;

import 'package:isar/isar.dart';
import 'package:life_app/models/change_log.dart';
import 'package:life_app/models/daily_summary_local.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/utils/session_day_accounting.dart';

DateTime _dayStart(DateTime value) =>
    DateTime(value.year, value.month, value.day);

ChangeLog _changeLogFor(Session session, String action) => ChangeLog()
  ..entity = SessionSchema.name
  ..entityId = session.id
  ..action = action
  ..occurredAt = DateTime.now().toUtc();

class SessionRepository {
  SessionRepository(this.isar);

  final Isar isar;

  Future<void> add(Session session) async {
    final now = DateTime.now().toUtc();
    session.createdAt = now;
    session.updatedAt = now;
    session.localDate = _dayStart(session.startedAt);

    await isar.writeTxn(() async {
      // Isar serializes write transactions: concurrent/restarted retries cannot
      // both pass this check and increment summaries. Null keys retain legacy
      // compatibility without a unique-null constraint during migration.
      final key = session.executionId;
      if (key != null) {
        final existing =
            await isar.sessions.where().executionIdEqualTo(key).findFirst();
        if (existing != null) {
          session.id = existing.id;
          return;
        }
      }
      if (session.id != Isar.autoIncrement &&
          await isar.sessions.get(session.id) != null) {
        return;
      }
      session.id = await isar.sessions.put(session);
      await _upsertDailySummary(session, increment: true);
      await isar.changeLogs.put(_changeLogFor(session, 'created'));
    });
  }

  Stream<List<Session>> watchAll() {
    final query = isar.sessions.where().sortByStartedAtDesc();
    return query.watch(fireImmediately: true).asyncMap((_) => query.findAll());
  }

  Stream<Session?> watchLatestFocus() {
    final query = isar.sessions
        .filter()
        .typeEqualTo('focus')
        .sortByEndedAtDesc()
        .thenByCreatedAtDesc()
        .thenByExecutionIdDesc()
        .limit(1)
        .build();
    return query
        .watch(fireImmediately: true)
        .map((rows) => rows.isEmpty ? null : rows.first);
  }

  /// Changes only the user's report. Replay never adds elapsed time or revives
  /// a deleted record, and the transaction retains unrelated tags and fields.
  Future<bool> updateStudyOutcome(String executionId, String outcome) async {
    if (!const {'complete', 'partial', 'unconfirmed'}.contains(outcome)) {
      throw ArgumentError.value(outcome, 'outcome');
    }
    return isar.writeTxn(() async {
      final session = await isar.sessions
          .where()
          .executionIdEqualTo(executionId)
          .findFirst();
      if (session == null || session.type != 'focus') return false;
      final tag = 'study_outcome:$outcome';
      final previous =
          session.tags.where((t) => t.startsWith('study_outcome:'));
      if (previous.length == 1 && previous.single == tag) return true;
      session.tags = [
        ...session.tags.where((t) => !t.startsWith('study_outcome:')),
        tag,
      ];
      session.updatedAt = DateTime.now().toUtc();
      await isar.sessions.put(session);
      await isar.changeLogs.put(_changeLogFor(session, 'updated'));
      return true;
    });
  }

  Stream<List<Session>> watchInRange(DateTime start, DateTime end) {
    // History is grouped by start time; the end is exclusive to avoid showing
    // an exact-midnight start in both adjacent date ranges.
    final query = isar.sessions
        .where()
        .filter()
        .startedAtBetween(start, end, includeUpper: false);
    return query.watch(fireImmediately: true).asyncMap((_) => query.findAll());
  }

  Future<int> count() => isar.sessions.count();

  Future<void> deleteById(int id) async {
    await isar.writeTxn(() async {
      final session = await isar.sessions.get(id);
      if (session == null) return;
      await isar.sessions.delete(id);
      await _upsertDailySummary(session, increment: false);
      await isar.changeLogs.put(_changeLogFor(session, 'deleted'));
    });
  }

  Future<void> clearAll() async {
    await isar.writeTxn(() async {
      await isar.sessions.clear();
      await isar.dailySummaryLocals.clear();
      await isar.changeLogs.clear();
    });
  }

  Future<void> _upsertDailySummary(
    Session session, {
    required bool increment,
  }) async {
    for (final entry in sessionMinutesByDay(session).entries) {
      await _updateDay(session, entry.key, entry.value, increment: increment);
    }
  }

  Future<void> _updateDay(Session session, DateTime day, int minutes,
      {required bool increment}) async {
    final summary = await isar.dailySummaryLocals.getByDateDeviceId(
      day,
      session.deviceId,
    );

    final delta = increment ? minutes : -minutes;

    final target = summary ??
        (DailySummaryLocal()
          ..date = day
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

    target.id = await isar.dailySummaryLocals.put(target);
    await isar.changeLogs.put(
      ChangeLog()
        ..entity = DailySummaryLocalSchema.name
        ..entityId = target.id
        ..action = 'updated'
        ..occurredAt = DateTime.now().toUtc(),
    );
  }

  int _bounded(int value) => math.max(value, 0);
}
