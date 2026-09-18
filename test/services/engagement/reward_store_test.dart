import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/services/engagement/reward_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('migrates legacy premium key to routine boost key', () async {
    final legacyUntil =
        DateTime.now().add(const Duration(days: 2)).toIso8601String();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'reward_premium_until': legacyUntil,
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);

    final state = await container.read(rewardStoreProvider.future);
    final prefs = await SharedPreferences.getInstance();

    expect(state.routineBoostActiveUntil, isNotNull);
    expect(state.routineBoostActive, isTrue);
    expect(
      prefs.getString('reward_routine_boost_until'),
      legacyUntil,
    );
    expect(
      prefs.getString('reward_premium_until'),
      isNull,
    );
  });

  test('activateRoutineBoostForDays stores boost window', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(rewardStoreProvider.future);
    await container
        .read(rewardStoreProvider.notifier)
        .activateRoutineBoostForDays(7);

    final state = container.read(rewardStoreProvider).asData?.value;
    final prefs = await SharedPreferences.getInstance();
    expect(state, isNotNull);
    expect(state!.routineBoostActive, isTrue);
    expect(prefs.getString('reward_routine_boost_until'), isNotNull);
  });
}
