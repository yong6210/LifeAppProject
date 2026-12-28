import 'package:sqflite/sqflite.dart';

import 'package:life_app/features/life_buddy/life_buddy_models.dart';
import 'package:life_app/models/change_log.dart';
import 'package:life_app/models/life_buddy_state_local.dart';
import 'package:life_app/repositories/change_log_repository.dart';
import 'package:life_app/services/db/app_database.dart';

class LifeBuddyRepository {
  LifeBuddyRepository(this._db);

  final AppDatabase _db;

  static const _table = LifeBuddyStateLocal.table;

  static Future<LifeBuddyStateLocal?> _read(DatabaseExecutor executor) async {
    final rows = await executor.query(
      _table,
      where: 'id = ?',
      whereArgs: [0],
      limit: 1,
    );
    return rows.isEmpty ? null : LifeBuddyStateLocal.fromRow(rows.first);
  }

  static Future<void> _put(
    DatabaseExecutor executor,
    LifeBuddyStateLocal record,
  ) async {
    await executor.insert(
      _table,
      record.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<LifeBuddyState> ensure() async {
    final existing = await _read(_db.reader);
    if (existing != null) {
      return _toDomain(existing);
    }

    final created = LifeBuddyStateLocal()
      ..id = 0
      ..createdAt = DateTime.now().toUtc()
      ..updatedAt = DateTime.now().toUtc();

    await _db.write({_table}, (txn) async {
      await txn.insert(
        _table,
        created.toRow(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    });
    return _toDomain((await _read(_db.reader)) ?? created);
  }

  Future<void> save(LifeBuddyState state) async {
    await _db.write({_table, ChangeLog.table}, (txn) async {
      final existing = await _read(txn);
      final now = DateTime.now().toUtc();
      final record = LifeBuddyStateLocal()
        ..id = 0
        ..level = state.level
        ..experience = state.experience
        ..mood = state.mood.name
        ..equippedSlots = state.room.equipped.entries.map((entry) {
          return EquippedSlot()
            ..slot = entry.key.name
            ..itemId = entry.value;
        }).toList()
        ..createdAt = existing?.createdAt ?? now
        ..updatedAt = now;

      await _put(txn, record);
      await ChangeLogRepository.insertIn(
        txn,
        ChangeLog()
          ..entity = LifeBuddyStateLocal.entityName
          ..entityId = 0
          ..action = 'updated'
          ..occurredAt = now,
      );
    });
  }

  Stream<LifeBuddyState> watch() {
    return _db.watchQuery({_table}, () => _read(_db.reader)).map((local) {
      if (local == null) {
        return const LifeBuddyState(
          level: 1,
          experience: 0,
          mood: LifeBuddyMood.steady,
          room: RoomLoadout(equipped: {}),
        );
      }
      return _toDomain(local);
    });
  }

  Future<LifeBuddyState> current() async {
    final local = await _read(_db.reader);
    if (local == null) {
      return const LifeBuddyState(
        level: 1,
        experience: 0,
        mood: LifeBuddyMood.steady,
        room: RoomLoadout(equipped: {}),
      );
    }
    return _toDomain(local);
  }

  Future<void> replaceFromRemote(
    LifeBuddyState state, {
    DateTime? updatedAt,
  }) async {
    final remoteUpdatedAt = (updatedAt ?? DateTime.now()).toUtc();
    await _db.write({_table}, (txn) async {
      final existing = await _read(txn);
      if (existing != null && existing.updatedAt.isAfter(remoteUpdatedAt)) {
        return;
      }
      final record = LifeBuddyStateLocal()
        ..id = 0
        ..level = state.level
        ..experience = state.experience
        ..mood = state.mood.name
        ..equippedSlots = state.room.equipped.entries.map((entry) {
          return EquippedSlot()
            ..slot = entry.key.name
            ..itemId = entry.value;
        }).toList()
        ..createdAt = existing?.createdAt ?? remoteUpdatedAt
        ..updatedAt = remoteUpdatedAt;
      await _put(txn, record);
    });
  }

  Future<LifeBuddyState> saveAndReturn(LifeBuddyState state) async {
    await save(state);
    return state;
  }

  LifeBuddyState _toDomain(LifeBuddyStateLocal local) {
    return LifeBuddyState(
      level: local.level,
      experience: local.experience,
      mood: _decodeMood(local.mood),
      room: RoomLoadout(
        equipped: {
          for (final slot in local.equippedSlots)
            _decodeSlot(slot.slot): slot.itemId,
        },
      ),
    );
  }

  LifeBuddyMood _decodeMood(String name) {
    return LifeBuddyMood.values.firstWhere(
      (mood) => mood.name == name,
      orElse: () => LifeBuddyMood.steady,
    );
  }

  DecorSlot _decodeSlot(String name) {
    return DecorSlot.values.firstWhere(
      (slot) => slot.name == name,
      orElse: () => DecorSlot.accent,
    );
  }
}
