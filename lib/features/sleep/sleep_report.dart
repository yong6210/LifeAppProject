/// One voluntary report per civil date. Missing times remain unknown.
/// This is not a timer Session, sleep measurement, or inferred journal entry.
class SleepReport {
  const SleepReport({
    required this.day,
    this.fellAsleepAt,
    this.wokeAt,
    this.revision = 0,
  });

  final String day;
  final DateTime? fellAsleepAt;
  final DateTime? wokeAt;
  final int revision;

  static String dayKey(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  DateTime get date {
    final value = DateTime.tryParse(day);
    if (value == null || dayKey(value) != day || day.length != 10) {
      throw const FormatException('Invalid report date');
    }
    return value;
  }

  String? validateAt(DateTime now) {
    if (date.isAfter(DateTime(now.year, now.month, now.day)) ||
        (fellAsleepAt?.isAfter(now) ?? false) ||
        (wokeAt?.isAfter(now) ?? false)) {
      return 'sleep_report_future_error';
    }
    if (fellAsleepAt != null &&
        wokeAt != null &&
        !wokeAt!.isAfter(fellAsleepAt!)) {
      return 'sleep_report_order_error';
    }
    return null;
  }

  /// A reported interval, not measured sleep; unknown is never zero minutes.
  int? get intervalMinutes => fellAsleepAt == null || wokeAt == null
      ? null
      : wokeAt!.difference(fellAsleepAt!).inMinutes;

  SleepReport withRevision(int value) => SleepReport(
      day: day, fellAsleepAt: fellAsleepAt, wokeAt: wokeAt, revision: value);

  Map<String, dynamic> toJson() => {
        'day': day,
        'fellAsleepAt': fellAsleepAt?.toUtc().toIso8601String(),
        'wokeAt': wokeAt?.toUtc().toIso8601String(),
        'revision': revision,
      };

  factory SleepReport.fromJson(Map<String, dynamic> json) {
    final report = SleepReport(
        day: json['day'] as String,
        fellAsleepAt: json['fellAsleepAt'] == null
            ? null
            : DateTime.parse(json['fellAsleepAt'] as String),
        wokeAt: json['wokeAt'] == null
            ? null
            : DateTime.parse(json['wokeAt'] as String),
        revision: json['revision'] as int);
    report.date; // Check the civil key without adjusting it for today's zone.
    if (report.revision < 1 ||
        (report.fellAsleepAt != null &&
            report.wokeAt != null &&
            !report.wokeAt!.isAfter(report.fellAsleepAt!))) {
      throw const FormatException('Invalid sleep report');
    }
    return report;
  }
}
