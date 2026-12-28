import 'package:life_app/services/db/row_codec.dart';

/// A local change waiting to be pushed to Firestore.
class ChangeLog {
  static const String table = 'change_logs';

  /// `0` means "not saved yet"; the database assigns an id on insert.
  int id = 0;

  late String entity;

  late int entityId;

  /// 'created' | 'updated' | 'deleted'
  late String action;

  DateTime occurredAt = DateTime.now().toUtc();

  bool processed = false;

  Map<String, Object?> toRow() => {
    if (id != 0) 'id': id,
    'entity': entity,
    'entity_id': entityId,
    'action': action,
    'occurred_at': RowCodec.dateToDb(occurredAt),
    'processed': RowCodec.boolToDb(processed),
  };

  static ChangeLog fromRow(Map<String, Object?> row) => ChangeLog()
    ..id = RowCodec.intFromDb(row['id'])
    ..entity = row['entity'] as String
    ..entityId = RowCodec.intFromDb(row['entity_id'])
    ..action = row['action'] as String
    ..occurredAt = RowCodec.dateFromDb(row['occurred_at'])
    ..processed = RowCodec.boolFromDb(row['processed']);
}
