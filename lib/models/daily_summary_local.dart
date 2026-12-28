import 'package:life_app/services/db/row_codec.dart';

/// Minutes per mode for one day on one device. Unique per (date, deviceId).
class DailySummaryLocal {
  static const String entityName = 'DailySummaryLocal';
  static const String table = 'daily_summaries';

  /// `0` means "not saved yet"; the database assigns an id on insert.
  int id = 0;

  late DateTime date;

  late String deviceId;

  int focusMinutes = 0;
  int restMinutes = 0;
  int workoutMinutes = 0;
  int sleepMinutes = 0;

  DateTime updatedAt = DateTime.now().toUtc();

  Map<String, Object?> toRow() => {
    if (id != 0) 'id': id,
    'date': RowCodec.dateToDb(date),
    'device_id': deviceId,
    'focus_minutes': focusMinutes,
    'rest_minutes': restMinutes,
    'workout_minutes': workoutMinutes,
    'sleep_minutes': sleepMinutes,
    'updated_at': RowCodec.dateToDb(updatedAt),
  };

  static DailySummaryLocal fromRow(Map<String, Object?> row) =>
      DailySummaryLocal()
        ..id = RowCodec.intFromDb(row['id'])
        ..date = RowCodec.dateFromDb(row['date'])
        ..deviceId = row['device_id'] as String
        ..focusMinutes = RowCodec.intFromDb(row['focus_minutes'])
        ..restMinutes = RowCodec.intFromDb(row['rest_minutes'])
        ..workoutMinutes = RowCodec.intFromDb(row['workout_minutes'])
        ..sleepMinutes = RowCodec.intFromDb(row['sleep_minutes'])
        ..updatedAt = RowCodec.dateFromDb(row['updated_at']);
}
