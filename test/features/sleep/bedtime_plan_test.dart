import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/sleep/bedtime_plan.dart';
import 'package:life_app/features/sleep/bedtime_plan_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final wake = DateTime(2026, 9, 19, 7);
  BedtimePlan plan() => BedtimePlan(
      wakeAt: wake, opportunityMinutes: 480, preparationMinutes: 20);

  test('preparation is separate from time in bed across midnight', () {
    expect(plan().bedtime, DateTime(2026, 9, 18, 23));
    expect(plan().prepareAt, DateTime(2026, 9, 18, 22, 40));
    expect(plan().availableMinutesAt(DateTime(2026, 9, 18, 20)), 480);
  });
  test('late night keeps wake time and exposes reduced opportunity', () {
    final now = DateTime(2026, 9, 19, 0, 30);
    expect(plan().isLateAt(now), isTrue);
    expect(plan().availableMinutesAt(now), 370);
    expect(plan().wakeAt, wake);
  });
  test('past wake or insufficient preparation is invalid without rolling a day',
      () {
    expect(plan().canSaveAt(DateTime(2026, 9, 19, 6, 40)), isFalse);
    expect(plan().canSaveAt(DateTime(2026, 9, 19, 6, 39)), isTrue);
    expect(plan().canSaveAt(DateTime(2026, 9, 20)), isFalse);
    expect(plan().availableMinutesAt(DateTime(2026, 9, 20)), 0);
  });
  test('stored plan preserves an exact instant on reload, even when expired',
      () async {
    SharedPreferences.setMockInitialValues({});
    final store = BedtimePlanStore();
    await store.save(plan());
    final loaded = await BedtimePlanStore().load();
    expect(loaded!.wakeAt, wake);
    expect(loaded.preparationMinutes, 20);
    expect(loaded.opportunityMinutes, 480);
    await store.clear();
    expect(await store.load(), isNull);
  });
  test('unreadable plan remains a load error rather than an empty plan',
      () async {
    SharedPreferences.setMockInitialValues(
        {BedtimePlanStore.storageKey: '{invalid'});
    await expectLater(BedtimePlanStore().load(), throwsFormatException);
  });
  test('rejects unsupported schema and duration values', () {
    expect(() => BedtimePlan.fromJson({...plan().toJson(), 'version': 2}),
        throwsFormatException);
    expect(
        () => BedtimePlan(
            wakeAt: wake, opportunityMinutes: 0, preparationMinutes: 20),
        throwsFormatException);
  });
}
