import 'dart:convert';

enum ScheduleRepeatRule { none, daily, weekdays, weekend }

/// Local calendar day key such as `2026-12-19`.
///
/// Completion of a repeating entry is tracked per local day, so the key is
/// always computed from the device's local time.
String scheduleDateKey(DateTime day) {
  final local = day.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final date = local.day.toString().padLeft(2, '0');
  return '${local.year}-$month-$date';
}

DateTime _localDateOnly(DateTime value) {
  final local = value.toLocal();
  return DateTime(local.year, local.month, local.day);
}

T _enumByName<T extends Enum>(List<T> values, Object? raw, T fallback) {
  if (raw is! String) return fallback;
  for (final value in values) {
    if (value.name == raw) return value;
  }
  return fallback;
}

enum ScheduleRoutineType { builtIn, custom }

class ScheduleEntry {
  ScheduleEntry({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.title,
    required this.routineId,
    this.routineType = ScheduleRoutineType.builtIn,
    this.repeatRule = ScheduleRepeatRule.none,
    this.isCompleted = false,
    Set<String>? completedDates,
    this.notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : completedDates = Set.unmodifiable(completedDates ?? const <String>{}),
        createdAt = createdAt ?? DateTime.now().toUtc(),
        updatedAt = updatedAt ?? DateTime.now().toUtc();

  factory ScheduleEntry.fromJson(Map<String, dynamic> json) {
    final repeatRule = _enumByName(
      ScheduleRepeatRule.values,
      json['repeatRule'],
      ScheduleRepeatRule.none,
    );
    final updatedAt = DateTime.tryParse(json['updatedAt'] as String? ?? '');
    final legacyCompleted = json['isCompleted'] as bool? ?? false;
    final completedDates = <String>{
      ...((json['completedDates'] as List?) ?? const [])
          .whereType<String>(),
    };

    // Files written before per-day completion stored a single flag for
    // repeating entries too. Keep that check on the day it was last edited
    // instead of showing the routine as done on every day.
    if (repeatRule != ScheduleRepeatRule.none &&
        legacyCompleted &&
        !json.containsKey('completedDates') &&
        updatedAt != null) {
      completedDates.add(scheduleDateKey(updatedAt));
    }

    return ScheduleEntry(
      id: json['id'] as String,
      startTime: DateTime.parse(json['startTime'] as String),
      endTime: DateTime.parse(json['endTime'] as String),
      title: json['title'] as String,
      routineId: json['routineId'] as String,
      routineType: _enumByName(
        ScheduleRoutineType.values,
        json['routineType'],
        ScheduleRoutineType.builtIn,
      ),
      repeatRule: repeatRule,
      isCompleted: repeatRule == ScheduleRepeatRule.none && legacyCompleted,
      completedDates: completedDates,
      notes: json['notes'] as String?,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
      updatedAt: updatedAt,
    );
  }

  final String id;
  final DateTime startTime;
  final DateTime endTime;
  final String title;
  final String routineId;
  final ScheduleRoutineType routineType;
  final ScheduleRepeatRule repeatRule;
  /// Completion of a one-off task. Repeating entries use [completedDates].
  final bool isCompleted;

  /// Local day keys (see [scheduleDateKey]) on which a repeating entry was
  /// completed.
  final Set<String> completedDates;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isRepeating => repeatRule != ScheduleRepeatRule.none;

  /// Whether this entry should appear on the given local [day].
  bool occursOn(DateTime day) {
    final target = _localDateOnly(day);
    final firstDay = _localDateOnly(startTime);
    if (!isRepeating) return target == firstDay;
    if (target.isBefore(firstDay)) return false;
    final isWeekend =
        target.weekday == DateTime.saturday || target.weekday == DateTime.sunday;
    return switch (repeatRule) {
      ScheduleRepeatRule.none => target == firstDay,
      ScheduleRepeatRule.daily => true,
      ScheduleRepeatRule.weekdays => !isWeekend,
      ScheduleRepeatRule.weekend => isWeekend,
    };
  }

  /// Whether the entry counts as done on the given local [day].
  bool isCompletedOn(DateTime day) {
    if (!isRepeating) return isCompleted;
    return completedDates.contains(scheduleDateKey(day));
  }

  /// Returns a copy with the completion for [day] set to [done].
  ScheduleEntry withCompletionOn(DateTime day, bool done, {DateTime? now}) {
    final stamp = (now ?? DateTime.now()).toUtc();
    if (!isRepeating) {
      return copyWith(isCompleted: done, updatedAt: stamp);
    }
    final key = scheduleDateKey(day);
    final next = {...completedDates};
    if (done) {
      next.add(key);
    } else {
      next.remove(key);
    }
    return copyWith(completedDates: next, updatedAt: stamp);
  }

  /// The start and end of this entry's occurrence on the given local [day],
  /// keeping the original time of day.
  ({DateTime start, DateTime end}) occurrenceOn(DateTime day) {
    final date = _localDateOnly(day);
    final localStart = startTime.toLocal();
    final start = DateTime(
      date.year,
      date.month,
      date.day,
      localStart.hour,
      localStart.minute,
    );
    return (start: start, end: start.add(endTime.difference(startTime)));
  }

  /// Number of consecutive scheduled days completed, counting back from
  /// [today]. If today is scheduled but not done yet, counting starts from
  /// the previous scheduled day so the streak is not shown as broken early.
  int streakAsOf(DateTime today) {
    if (!isRepeating) return 0;
    var cursor = _localDateOnly(today);
    final firstDay = _localDateOnly(startTime);
    if (occursOn(cursor) && !isCompletedOn(cursor)) {
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    var streak = 0;
    // A routine can only have as many scheduled days as days since it began.
    while (!cursor.isBefore(firstDay)) {
      if (occursOn(cursor)) {
        if (!isCompletedOn(cursor)) break;
        streak++;
      }
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }

  ScheduleEntry copyWith({
    String? id,
    DateTime? startTime,
    DateTime? endTime,
    String? title,
    String? routineId,
    ScheduleRoutineType? routineType,
    ScheduleRepeatRule? repeatRule,
    bool? isCompleted,
    Set<String>? completedDates,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ScheduleEntry(
      id: id ?? this.id,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      title: title ?? this.title,
      routineId: routineId ?? this.routineId,
      routineType: routineType ?? this.routineType,
      repeatRule: repeatRule ?? this.repeatRule,
      isCompleted: isCompleted ?? this.isCompleted,
      completedDates: completedDates ?? this.completedDates,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'startTime': startTime.toIso8601String(),
      'endTime': endTime.toIso8601String(),
      'title': title,
      'routineId': routineId,
      'routineType': routineType.name,
      'repeatRule': repeatRule.name,
      'isCompleted': isCompleted,
      'completedDates': (completedDates.toList()..sort()),
      'notes': notes,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }
}

class CustomRoutine {
  CustomRoutine({
    required this.id,
    required this.title,
    required this.durationMinutes,
    this.description,
    this.audioAsset,
    this.segments = const [],
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now().toUtc(),
        updatedAt = updatedAt ?? DateTime.now().toUtc();

  factory CustomRoutine.fromJson(Map<String, dynamic> json) {
    return CustomRoutine(
      id: json['id'] as String,
      title: json['title'] as String,
      durationMinutes: (json['durationMinutes'] as num).toInt(),
      description: json['description'] as String?,
      audioAsset: json['audioAsset'] as String?,
      segments: (json['segments'] as List?)
              ?.map(
                (item) => RoutineSegment.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ),
              )
              .toList() ??
          const [],
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
    );
  }

  final String id;
  final String title;
  final int durationMinutes;
  final String? description;
  final String? audioAsset;
  final List<RoutineSegment> segments;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'durationMinutes': durationMinutes,
      'audioAsset': audioAsset,
      'segments': segments.map((segment) => segment.toJson()).toList(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }
}

class RoutineSegment {
  const RoutineSegment({
    required this.label,
    required this.durationMinutes,
    this.audioAsset,
  });

  factory RoutineSegment.fromJson(Map<String, dynamic> json) {
    return RoutineSegment(
      label: json['label'] as String,
      durationMinutes: (json['durationMinutes'] as num).toInt(),
      audioAsset: json['audioAsset'] as String?,
    );
  }

  final String label;
  final int durationMinutes;
  final String? audioAsset;

  Map<String, dynamic> toJson() {
    return {
      'label': label,
      'durationMinutes': durationMinutes,
      'audioAsset': audioAsset,
    };
  }
}

String encodeScheduleEntries(List<ScheduleEntry> entries) {
  final data = entries.map((entry) => entry.toJson()).toList();
  return json.encode(data);
}

/// Decodes saved entries. A single malformed entry is skipped instead of
/// making the whole list (and the Tasks tab) fail to load.
List<ScheduleEntry> decodeScheduleEntries(String raw) {
  if (raw.trim().isEmpty) return const [];
  final decoded = json.decode(raw) as List<dynamic>;
  final entries = <ScheduleEntry>[];
  for (final item in decoded) {
    if (item is! Map) continue;
    try {
      entries.add(ScheduleEntry.fromJson(Map<String, dynamic>.from(item)));
    } catch (_) {
      // Skip entries that cannot be parsed.
    }
  }
  return entries;
}

String encodeCustomRoutines(List<CustomRoutine> routines) {
  final data = routines.map((routine) => routine.toJson()).toList();
  return json.encode(data);
}

List<CustomRoutine> decodeCustomRoutines(String raw) {
  if (raw.trim().isEmpty) return const [];
  final decoded = json.decode(raw) as List<dynamic>;
  return decoded
      .map(
        (item) =>
            CustomRoutine.fromJson(Map<String, dynamic>.from(item as Map)),
      )
      .toList();
}
