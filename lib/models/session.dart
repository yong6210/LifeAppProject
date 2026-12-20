import 'package:life_app/services/db/row_codec.dart';

/// A finished or running focus, rest, workout or sleep session.
class Session {
  /// Name used for this entity in the change log and in sync.
  static const String entityName = 'Session';
  static const String table = 'sessions';

  /// `0` means "not saved yet"; the database assigns an id on insert.
  int id = 0;

  /// 'focus' | 'rest' | 'workout' | 'sleep'
  late String type;

  late DateTime startedAt;

  DateTime? endedAt;

  late DateTime localDate;

  late String deviceId;

  String? navigatorRouteId;

  String? navigatorTargetType;

  double? navigatorTargetValue;

  bool? navigatorVoiceEnabled;

  List<String> tags = [];

  String? note;

  DateTime createdAt = DateTime.now().toUtc();

  DateTime updatedAt = DateTime.now().toUtc();

  Map<String, Object?> toRow() => {
    if (id != 0) 'id': id,
    'type': type,
    'started_at': RowCodec.dateToDb(startedAt),
    'ended_at': RowCodec.nullableDateToDb(endedAt),
    'local_date': RowCodec.dateToDb(localDate),
    'device_id': deviceId,
    'navigator_route_id': navigatorRouteId,
    'navigator_target_type': navigatorTargetType,
    'navigator_target_value': navigatorTargetValue,
    'navigator_voice_enabled': RowCodec.nullableBoolToDb(navigatorVoiceEnabled),
    'tags': RowCodec.stringListToDb(tags),
    'note': note,
    'created_at': RowCodec.dateToDb(createdAt),
    'updated_at': RowCodec.dateToDb(updatedAt),
  };

  static Session fromRow(Map<String, Object?> row) => Session()
    ..id = RowCodec.intFromDb(row['id'])
    ..type = row['type'] as String
    ..startedAt = RowCodec.dateFromDb(row['started_at'])
    ..endedAt = RowCodec.nullableDateFromDb(row['ended_at'])
    ..localDate = RowCodec.dateFromDb(row['local_date'])
    ..deviceId = row['device_id'] as String
    ..navigatorRouteId = row['navigator_route_id'] as String?
    ..navigatorTargetType = row['navigator_target_type'] as String?
    ..navigatorTargetValue = RowCodec.nullableDoubleFromDb(
      row['navigator_target_value'],
    )
    ..navigatorVoiceEnabled = RowCodec.nullableBoolFromDb(
      row['navigator_voice_enabled'],
    )
    ..tags = RowCodec.stringListFromDb(row['tags'])
    ..note = row['note'] as String?
    ..createdAt = RowCodec.dateFromDb(row['created_at'])
    ..updatedAt = RowCodec.dateFromDb(row['updated_at']);
}
