/// A single, explicitly dated plan. It never creates a session or an OS alarm.
class BedtimePlan {
  BedtimePlan({
    required this.wakeAt,
    required this.opportunityMinutes,
    required this.preparationMinutes,
  }) {
    if (opportunityMinutes < 15 ||
        opportunityMinutes > 720 ||
        preparationMinutes < 0 ||
        preparationMinutes > 120) {
      throw const FormatException('Invalid bedtime durations');
    }
  }

  final DateTime wakeAt;
  final int opportunityMinutes;
  final int preparationMinutes;

  DateTime get bedtime =>
      wakeAt.subtract(Duration(minutes: opportunityMinutes));
  DateTime get prepareAt =>
      bedtime.subtract(Duration(minutes: preparationMinutes));

  bool canSaveAt(DateTime now) =>
      wakeAt.isAfter(now.add(Duration(minutes: preparationMinutes)));

  bool isLateAt(DateTime now) => now.isAfter(prepareAt);

  int availableMinutesAt(DateTime now) {
    final remaining = wakeAt
        .difference(now.add(Duration(minutes: preparationMinutes)))
        .inMinutes;
    return remaining.clamp(0, opportunityMinutes);
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'wakeAt': wakeAt.toUtc().toIso8601String(),
        'opportunityMinutes': opportunityMinutes,
        'preparationMinutes': preparationMinutes,
      };

  factory BedtimePlan.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Unknown bedtime plan');
    }
    return BedtimePlan(
      wakeAt: DateTime.parse(json['wakeAt'] as String).toLocal(),
      opportunityMinutes: json['opportunityMinutes'] as int,
      preparationMinutes: json['preparationMinutes'] as int,
    );
  }
}
