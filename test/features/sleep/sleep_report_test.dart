import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/sleep/sleep_report.dart';

void main() {
  final now = DateTime(2026, 9, 19, 12);
  test('unknown endpoints do not produce a zero-duration sleep record', () {
    const report = SleepReport(day: '2026-09-19');
    expect(report.intervalMinutes, isNull);
    expect(report.validateAt(now), isNull);
    final partial =
        SleepReport(day: report.day, wokeAt: DateTime(2026, 9, 19, 7));
    expect(partial.intervalMinutes, isNull);
  });
  test('explicit dates across midnight produce only a reported interval', () {
    final report = SleepReport(
        day: '2026-09-19',
        fellAsleepAt: DateTime(2026, 9, 18, 23),
        wokeAt: DateTime(2026, 9, 19, 7));
    expect(report.intervalMinutes, 480);
    expect(report.validateAt(now), isNull);
    final restored = SleepReport.fromJson(report.withRevision(1).toJson());
    expect(
        restored.fellAsleepAt!.isAtSameMomentAs(report.fellAsleepAt!), isTrue);
    expect(restored.day, '2026-09-19');
  });
  test('future, reversed, and equal endpoints require explicit correction', () {
    expect(const SleepReport(day: '2026-09-20').validateAt(now),
        'sleep_report_future_error');
    expect(
        SleepReport(
                day: '2026-09-19', wokeAt: now.add(const Duration(minutes: 1)))
            .validateAt(now),
        'sleep_report_future_error');
    for (final awake in [now, now.subtract(const Duration(hours: 1))]) {
      expect(
          SleepReport(day: '2026-09-19', fellAsleepAt: now, wokeAt: awake)
              .validateAt(now),
          'sleep_report_order_error');
    }
  });
  test('civil date rejects normalized invalid dates and keeps leap dates', () {
    expect(
        () => const SleepReport(day: '2026-02-30').date, throwsFormatException);
    expect(const SleepReport(day: '2024-02-29').date, DateTime(2024, 2, 29));
  });
}
