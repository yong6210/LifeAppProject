import 'dart:convert';

import 'package:life_app/services/db/row_codec.dart';

/// A timer routine: a named list of focus / rest / workout / sleep steps.
class Routine {
  static const String table = 'routines';

  /// `0` means "not saved yet"; the database assigns an id on insert.
  int id = 0;

  late String name;

  List<RoutineStep> steps = [];

  String colorTheme = 'default';

  DateTime createdAt = DateTime.now().toUtc();

  DateTime updatedAt = DateTime.now().toUtc();

  Map<String, Object?> toRow() => {
    if (id != 0) 'id': id,
    'name': name,
    'steps': jsonEncode([for (final step in steps) step.toJson()]),
    'color_theme': colorTheme,
    'created_at': RowCodec.dateToDb(createdAt),
    'updated_at': RowCodec.dateToDb(updatedAt),
  };

  static Routine fromRow(Map<String, Object?> row) {
    final steps = row['steps'];
    return Routine()
      ..id = RowCodec.intFromDb(row['id'])
      ..name = row['name'] as String
      ..steps = steps == null
          ? []
          : [
              for (final item in jsonDecode(steps as String) as List)
                RoutineStep.fromJson(Map<String, Object?>.from(item as Map)),
            ]
      ..colorTheme = row['color_theme'] as String? ?? 'default'
      ..createdAt = RowCodec.dateFromDb(row['created_at'])
      ..updatedAt = RowCodec.dateFromDb(row['updated_at']);
  }
}

class RoutineStep {
  /// 'focus' | 'rest' | 'workout' | 'sleep'
  String mode = 'focus';

  int durationMinutes = 25;

  bool playSound = false;

  String? soundId;

  Map<String, Object?> toJson() => {
    'mode': mode,
    'durationMinutes': durationMinutes,
    'playSound': playSound,
    'soundId': soundId,
  };

  static RoutineStep fromJson(Map<String, Object?> json) => RoutineStep()
    ..mode = json['mode'] as String? ?? 'focus'
    ..durationMinutes = (json['durationMinutes'] as num?)?.toInt() ?? 25
    ..playSound = json['playSound'] as bool? ?? false
    ..soundId = json['soundId'] as String?;
}
