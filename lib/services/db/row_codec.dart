import 'dart:convert';

/// Helpers for storing model fields in SQLite columns.
///
/// Dates are stored as UTC microseconds since the epoch and read back in
/// local time, which is how Isar stored and returned them, so code that
/// compares dates keeps working after the switch.
abstract final class RowCodec {
  static int dateToDb(DateTime value) => value.toUtc().microsecondsSinceEpoch;

  static int? nullableDateToDb(DateTime? value) =>
      value == null ? null : dateToDb(value);

  static DateTime dateFromDb(Object? value) =>
      DateTime.fromMicrosecondsSinceEpoch(_asInt(value), isUtc: true).toLocal();

  static DateTime? nullableDateFromDb(Object? value) =>
      value == null ? null : dateFromDb(value);

  static int boolToDb(bool value) => value ? 1 : 0;

  static int? nullableBoolToDb(bool? value) =>
      value == null ? null : boolToDb(value);

  static bool boolFromDb(Object? value) => _asInt(value) != 0;

  static bool? nullableBoolFromDb(Object? value) =>
      value == null ? null : boolFromDb(value);

  static int intFromDb(Object? value, [int fallback = 0]) =>
      value == null ? fallback : _asInt(value);

  static double doubleFromDb(Object? value, [double fallback = 0]) =>
      value == null ? fallback : (value as num).toDouble();

  static double? nullableDoubleFromDb(Object? value) =>
      value == null ? null : (value as num).toDouble();

  static String stringListToDb(List<String> value) => jsonEncode(value);

  static List<String> stringListFromDb(Object? value) {
    if (value == null) return <String>[];
    final decoded = jsonDecode(value as String);
    return [for (final item in decoded as List) item.toString()];
  }

  static int _asInt(Object? value) => (value as num).toInt();
}
