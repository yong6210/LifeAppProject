import 'package:life_app/models/routine.dart';
import 'package:life_app/services/db/app_database.dart';
import 'package:sqflite/sqflite.dart';

class RoutineRepository {
  RoutineRepository(this.db);

  final AppDatabase db;

  static const _table = Routine.table;

  Stream<List<Routine>> watchAll() => db.watchQuery({_table}, getAll);

  Future<List<Routine>> getAll() async {
    final rows = await db.reader.query(
      _table,
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map(Routine.fromRow).toList();
  }

  Future<Routine?> getById(int id) async {
    final rows = await db.reader.query(
      _table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : Routine.fromRow(rows.first);
  }

  Future<int> upsert(Routine routine) async {
    routine.updatedAt = DateTime.now().toUtc();
    return db.write({_table}, (txn) async {
      routine.id = await txn.insert(
        _table,
        routine.toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return routine.id;
    });
  }

  Future<void> delete(int id) async {
    await db.write({_table}, (txn) async {
      await txn.delete(_table, where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<void> clear() async {
    await db.write({_table}, (txn) async {
      await txn.delete(_table);
    });
  }
}
