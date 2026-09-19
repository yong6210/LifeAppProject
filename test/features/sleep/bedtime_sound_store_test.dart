import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/sleep/bedtime_sound_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
      'settings roundtrip preserves absolute deadline and unrelated preferences',
      () async {
    SharedPreferences.setMockInitialValues(
        {'bedtime_plan_v1': 'unchanged', 'timer_state_v2': 'unchanged'});
    final store = BedtimeSoundStore();
    final end = DateTime.utc(2026, 9, 19, 1);
    await store.save(BedtimeSoundSnapshot(minutes: 15, endsAt: end));
    expect((await BedtimeSoundStore().load()).endsAt, end);
    await store.save(BedtimeSoundSnapshot(minutes: 15));
    expect((await store.load()).endsAt, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('bedtime_plan_v1'), 'unchanged');
    expect(prefs.getString('timer_state_v2'), 'unchanged');
  });
  test('corrupt or unsupported data does not become a successful empty load',
      () async {
    SharedPreferences.setMockInitialValues({BedtimeSoundStore.key: '{bad'});
    await expectLater(BedtimeSoundStore().load(), throwsFormatException);
    expect(() => BedtimeSoundSnapshot(minutes: 20), throwsFormatException);
  });
}
