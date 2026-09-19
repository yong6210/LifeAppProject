/// Voluntary performance report, independent of timer elapsed time.
enum WorkoutOutcome { unknown, all, some, none }

class WorkoutReport {
  const WorkoutReport({
    required this.id,
    required this.activity,
    required this.activityAt,
    required this.recordedAt,
    this.note,
    this.outcome = WorkoutOutcome.unknown,
    this.revision = 0,
  });

  final String id;
  final String activity;
  final String? note;
  final WorkoutOutcome outcome;
  final DateTime activityAt;
  final DateTime recordedAt;
  final int revision;

  String? validateAt(DateTime now) {
    if (id.isEmpty ||
        activity.trim().isEmpty ||
        activity.length > 120 ||
        (note?.length ?? 0) > 240) {
      return 'workout_report_invalid_activity';
    }
    if (activityAt.isAfter(now) || activityAt.isBefore(DateTime(2000))) {
      return 'workout_report_invalid_time';
    }
    return null;
  }

  WorkoutReport withRevision(int value) => WorkoutReport(
      id: id,
      activity: activity.trim(),
      note: note?.trim().isEmpty == true ? null : note?.trim(),
      outcome: outcome,
      activityAt: activityAt,
      recordedAt: recordedAt,
      revision: value);

  Map<String, dynamic> toJson() => {
        'id': id,
        'activity': activity,
        'note': note,
        'outcome': outcome.name,
        'activityAt': activityAt.toUtc().toIso8601String(),
        'recordedAt': recordedAt.toUtc().toIso8601String(),
        'revision': revision,
      };

  factory WorkoutReport.fromJson(Map<String, dynamic> json) {
    final entry = WorkoutReport(
      id: json['id'] as String,
      activity: json['activity'] as String,
      note: json['note'] as String?,
      outcome: WorkoutOutcome.values.byName(json['outcome'] as String),
      activityAt: DateTime.parse(json['activityAt'] as String),
      recordedAt: DateTime.parse(json['recordedAt'] as String),
      revision: json['revision'] as int,
    );
    if (entry.id.isEmpty ||
        entry.revision < 1 ||
        entry.activity.trim().isEmpty ||
        entry.activity.length > 120 ||
        (entry.note?.length ?? 0) > 240) {
      throw const FormatException('Invalid workout report');
    }
    return entry;
  }
}
