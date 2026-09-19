import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/workout/workout_report.dart';

void main() {
  test(
      'all four voluntary outcomes survive persistence without inferred fields',
      () {
    final now = DateTime.utc(2026, 9, 19);
    for (final outcome in WorkoutOutcome.values) {
      final report = WorkoutReport(
              id: 'report',
              activity: '걷기',
              activityAt: now,
              recordedAt: now,
              outcome: outcome)
          .withRevision(1);
      final json = report.toJson();
      expect(WorkoutReport.fromJson(json).outcome, outcome);
      expect(json.containsKey('calories'), isFalse);
      expect(json.containsKey('activeSeconds'), isFalse);
    }
    expect(
        WorkoutReport(
                id: 'draft', activity: '걷기', activityAt: now, recordedAt: now)
            .outcome,
        WorkoutOutcome.unknown);
  });
}
