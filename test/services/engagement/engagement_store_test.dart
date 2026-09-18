import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/services/engagement/engagement_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('daily quest grants +15 coins and marks completion', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'engagement_coins': 100,
      'engagement_streak_days': 4,
      'engagement_total_days': 10,
      'engagement_premium_passes': 0,
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(engagementStoreProvider.future);
    await container.read(engagementStoreProvider.notifier).completeDailyQuest();

    final updated = container.read(engagementStoreProvider).asData?.value;
    expect(updated, isNotNull);
    expect(updated!.coins, 115);
    expect(updated.dailyQuestCompleted, isTrue);
    expect(updated.streakDays, 5);
    expect(updated.totalCompletedDays, 11);
  });

  test('awards a routine boost pass every 45 completed days', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'engagement_coins': 0,
      'engagement_streak_days': 2,
      'engagement_total_days': 44,
      'engagement_premium_passes': 0,
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(engagementStoreProvider.future);
    await container.read(engagementStoreProvider.notifier).completeDailyQuest();

    final updated = container.read(engagementStoreProvider).asData?.value;
    expect(updated, isNotNull);
    expect(updated!.totalCompletedDays, 45);
    expect(updated.routineBoostPasses, 1);
  });

  test('consumeRoutineBoostPass decrements pass count', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'engagement_premium_passes': 2,
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(engagementStoreProvider.future);
    await container
        .read(engagementStoreProvider.notifier)
        .consumeRoutineBoostPass();

    final updated = container.read(engagementStoreProvider).asData?.value;
    expect(updated, isNotNull);
    expect(updated!.routineBoostPasses, 1);
  });

  test('completeDailyQuest logs local success analytics event', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'engagement_coins': 10,
      'engagement_streak_days': 1,
      'engagement_total_days': 1,
      'engagement_premium_passes': 0,
    });

    final events = <Map<String, Object?>>[];
    AnalyticsService.setTestConsent(const AnalyticsConsent.disabled());
    AnalyticsService.setTestObserver((name, parameters) {
      events.add(<String, Object?>{
        'name': name,
        ...Map<String, Object?>.from(parameters),
      });
    });

    final container = ProviderContainer();
    addTearDown(() {
      AnalyticsService.setTestObserver(null);
      container.dispose();
    });

    await container.read(engagementStoreProvider.future);
    await container.read(engagementStoreProvider.notifier).completeDailyQuest();

    final logged = events.where(
      (event) => event['name'] == 'community_reward_daily_claim_success',
    );
    expect(logged, hasLength(1));
    final event = logged.single;
    expect(event['source'], 'local');
    expect(event['coins_balance'], 25);
    expect(event['pass_granted'], false);
  });

  test('redeemMusicPack logs local failed analytics when coins are insufficient',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'engagement_coins': 100,
    });

    final events = <Map<String, Object?>>[];
    AnalyticsService.setTestConsent(const AnalyticsConsent.disabled());
    AnalyticsService.setTestObserver((name, parameters) {
      events.add(<String, Object?>{
        'name': name,
        ...Map<String, Object?>.from(parameters),
      });
    });

    final container = ProviderContainer();
    addTearDown(() {
      AnalyticsService.setTestObserver(null);
      container.dispose();
    });

    await container.read(engagementStoreProvider.future);
    final success = await container
        .read(engagementStoreProvider.notifier)
        .redeemMusicPack();

    expect(success, isFalse);
    final logged = events.where(
      (event) => event['name'] == 'community_reward_redeem_failed',
    );
    expect(logged, hasLength(1));
    final event = logged.single;
    expect(event['source'], 'local');
    expect(event['reward_id'], 'music_pack');
    expect(event['error_code'], 'failed-precondition');
  });
}
