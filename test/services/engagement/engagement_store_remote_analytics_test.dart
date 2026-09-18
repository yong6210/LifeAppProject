import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/services/engagement/engagement_store.dart';

import 'support/remote_analytics_test_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    stopCommunityRewardAnalyticsCapture();
  });

  tearDown(() {
    stopCommunityRewardAnalyticsCapture();
  });

  group('EngagementStore remote analytics - daily claim', () {
    test('RC_DAILY_SUCCESS logs remote success event', () async {
      final remoteService = ScriptableCommunityRewardRemoteService(
        onGetRewardState: () async => buildRemoteRewardState(
          initialized: true,
          coins: 100,
          streakDays: 4,
          totalCompletedDays: 44,
          routineBoostPasses: 0,
          dailyQuestCompleted: false,
        ),
        onClaimDailyQuest: ({required String idempotencyKey}) async =>
            buildRemoteRewardState(
          initialized: true,
          coins: 115,
          streakDays: 5,
          totalCompletedDays: 45,
          routineBoostPasses: 1,
          dailyQuestCompleted: true,
        ),
      );
      final events = startCommunityRewardAnalyticsCapture();
      final container = buildRemoteAnalyticsProviderContainer(
        remoteService: remoteService,
      );
      addTearDown(container.dispose);

      await container.read(engagementStoreProvider.future);
      await container
          .read(engagementStoreProvider.notifier)
          .completeDailyQuest();

      final successEvents = eventsByName(
        events,
        'community_reward_daily_claim_success',
      ).toList(growable: false);
      expect(successEvents, hasLength(1));
      final event = successEvents.single;
      expect(event.parameters['source'], 'remote');
      expect(event.parameters['coins_balance'], 115);
      expect(event.parameters['streak_days'], 5);
      expect(event.parameters['total_days'], 45);
      expect(event.parameters['routine_boost_passes'], 1);
      expect(event.parameters['pass_granted'], true);
      expect(remoteService.getStateCalls, 1);
      expect(remoteService.claimDailyCalls, 1);
    });

    test('RC_DAILY_PRECONDITION logs failed event and does not throw',
        () async {
      final remoteService = ScriptableCommunityRewardRemoteService(
        onGetRewardState: () async => buildRemoteRewardState(
          initialized: true,
          coins: 130,
          streakDays: 6,
          totalCompletedDays: 50,
          routineBoostPasses: 1,
          dailyQuestCompleted: true,
        ),
        onClaimDailyQuest: ({required String idempotencyKey}) async {
          throw buildFunctionsException(code: 'failed-precondition');
        },
      );
      final events = startCommunityRewardAnalyticsCapture();
      final container = buildRemoteAnalyticsProviderContainer(
        remoteService: remoteService,
      );
      addTearDown(container.dispose);

      await container.read(engagementStoreProvider.future);
      await container
          .read(engagementStoreProvider.notifier)
          .completeDailyQuest();

      final failedEvents = eventsByName(
        events,
        'community_reward_daily_claim_failed',
      ).toList(growable: false);
      expect(failedEvents, hasLength(1));
      final event = failedEvents.single;
      expect(event.parameters['source'], 'remote');
      expect(event.parameters['error_code'], 'failed-precondition');
      expect(remoteService.getStateCalls, 2);
      expect(remoteService.claimDailyCalls, 1);
    });

    test('RC_DAILY_EXCEPTION logs failed event and rethrows', () async {
      final remoteService = ScriptableCommunityRewardRemoteService(
        onGetRewardState: () async => buildRemoteRewardState(
          initialized: true,
          coins: 70,
          streakDays: 2,
          totalCompletedDays: 7,
          routineBoostPasses: 0,
          dailyQuestCompleted: false,
        ),
        onClaimDailyQuest: ({required String idempotencyKey}) async {
          throw StateError('boom');
        },
      );
      final events = startCommunityRewardAnalyticsCapture();
      final container = buildRemoteAnalyticsProviderContainer(
        remoteService: remoteService,
      );
      addTearDown(container.dispose);

      await container.read(engagementStoreProvider.future);
      await expectLater(
        container.read(engagementStoreProvider.notifier).completeDailyQuest(),
        throwsA(isA<StateError>()),
      );

      final failedEvents = eventsByName(
        events,
        'community_reward_daily_claim_failed',
      ).toList(growable: false);
      expect(failedEvents, hasLength(1));
      final event = failedEvents.single;
      expect(event.parameters['source'], 'remote');
      expect(event.parameters['error_code'], 'unknown');
      expect(remoteService.getStateCalls, 1);
      expect(remoteService.claimDailyCalls, 1);
    });
  });

  group('EngagementStore remote analytics - redeem', () {
    test('RC_REDEEM_MUSIC_SUCCESS logs remote redeem success event', () async {
      final remoteService = ScriptableCommunityRewardRemoteService(
        onGetRewardState: () async => buildRemoteRewardState(
          initialized: true,
          coins: 250,
          streakDays: 10,
          totalCompletedDays: 70,
          routineBoostPasses: 2,
          musicUnlocked: false,
          dailyQuestCompleted: true,
        ),
        onRedeemReward: ({
          required String idempotencyKey,
          required String rewardId,
        }) async =>
            buildRemoteRewardState(
          initialized: true,
          coins: 50,
          streakDays: 10,
          totalCompletedDays: 70,
          routineBoostPasses: 2,
          musicUnlocked: true,
          dailyQuestCompleted: true,
        ),
      );
      final events = startCommunityRewardAnalyticsCapture();
      final container = buildRemoteAnalyticsProviderContainer(
        remoteService: remoteService,
      );
      addTearDown(container.dispose);

      await container.read(engagementStoreProvider.future);
      final result = await container
          .read(engagementStoreProvider.notifier)
          .redeemMusicPack();

      expect(result, isTrue);
      final successEvents = eventsByName(
        events,
        'community_reward_redeem_success',
      ).toList(growable: false);
      expect(successEvents, hasLength(1));
      final event = successEvents.single;
      expect(event.parameters['reward_id'], 'music_pack');
      expect(event.parameters['source'], 'remote');
      expect(event.parameters['coins_balance'], 50);
      expect(event.parameters['music_unlocked'], true);
      expect(remoteService.redeemCalls, 1);
      expect(remoteService.lastRedeemRewardId, 'music_pack');
    });

    test('RC_REDEEM_MUSIC_PRECONDITION logs failed event and returns false',
        () async {
      final remoteService = ScriptableCommunityRewardRemoteService(
        onGetRewardState: () async => buildRemoteRewardState(
          initialized: true,
          coins: 250,
          streakDays: 10,
          totalCompletedDays: 70,
          routineBoostPasses: 2,
          musicUnlocked: false,
          dailyQuestCompleted: true,
        ),
        onRedeemReward: ({
          required String idempotencyKey,
          required String rewardId,
        }) async {
          throw buildFunctionsException(code: 'failed-precondition');
        },
      );
      final events = startCommunityRewardAnalyticsCapture();
      final container = buildRemoteAnalyticsProviderContainer(
        remoteService: remoteService,
      );
      addTearDown(container.dispose);

      await container.read(engagementStoreProvider.future);
      final result = await container
          .read(engagementStoreProvider.notifier)
          .redeemMusicPack();

      expect(result, isFalse);
      final failedEvents = eventsByName(
        events,
        'community_reward_redeem_failed',
      ).toList(growable: false);
      expect(failedEvents, hasLength(1));
      final event = failedEvents.single;
      expect(event.parameters['reward_id'], 'music_pack');
      expect(event.parameters['source'], 'remote');
      expect(event.parameters['error_code'], 'failed-precondition');
      expect(remoteService.redeemCalls, 1);
      expect(remoteService.lastRedeemRewardId, 'music_pack');
    });

    test('RC_REDEEM_BOOST_SUCCESS logs remote redeem success event', () async {
      final activeUntil = DateTime.now().toUtc().add(const Duration(days: 7));
      final remoteService = ScriptableCommunityRewardRemoteService(
        onGetRewardState: () async => buildRemoteRewardState(
          initialized: true,
          coins: 120,
          streakDays: 10,
          totalCompletedDays: 70,
          routineBoostPasses: 1,
          musicUnlocked: true,
          dailyQuestCompleted: true,
        ),
        onRedeemReward: ({
          required String idempotencyKey,
          required String rewardId,
        }) async =>
            buildRemoteRewardState(
          initialized: true,
          coins: 120,
          streakDays: 10,
          totalCompletedDays: 70,
          routineBoostPasses: 0,
          musicUnlocked: true,
          routineBoostActiveUntil: activeUntil,
          dailyQuestCompleted: true,
        ),
      );
      final events = startCommunityRewardAnalyticsCapture();
      final container = buildRemoteAnalyticsProviderContainer(
        remoteService: remoteService,
      );
      addTearDown(container.dispose);

      await container.read(engagementStoreProvider.future);
      final result = await container
          .read(engagementStoreProvider.notifier)
          .redeemRoutineBoostWeek();

      expect(result, isTrue);
      final successEvents = eventsByName(
        events,
        'community_reward_redeem_success',
      ).toList(growable: false);
      expect(successEvents, hasLength(1));
      final event = successEvents.single;
      expect(event.parameters['reward_id'], 'routine_boost_7d');
      expect(event.parameters['source'], 'remote');
      expect(event.parameters['routine_boost_passes'], 0);
      expect(event.parameters['routine_boost_active'], true);
      expect(remoteService.redeemCalls, 1);
      expect(remoteService.lastRedeemRewardId, 'routine_boost_7d');
    });

    test('RC_REDEEM_BOOST_PRECONDITION logs failed event and returns false',
        () async {
      final remoteService = ScriptableCommunityRewardRemoteService(
        onGetRewardState: () async => buildRemoteRewardState(
          initialized: true,
          coins: 120,
          streakDays: 10,
          totalCompletedDays: 70,
          routineBoostPasses: 1,
          musicUnlocked: true,
          dailyQuestCompleted: true,
        ),
        onRedeemReward: ({
          required String idempotencyKey,
          required String rewardId,
        }) async {
          throw buildFunctionsException(code: 'failed-precondition');
        },
      );
      final events = startCommunityRewardAnalyticsCapture();
      final container = buildRemoteAnalyticsProviderContainer(
        remoteService: remoteService,
      );
      addTearDown(container.dispose);

      await container.read(engagementStoreProvider.future);
      final result = await container
          .read(engagementStoreProvider.notifier)
          .redeemRoutineBoostWeek();

      expect(result, isFalse);
      final failedEvents = eventsByName(
        events,
        'community_reward_redeem_failed',
      ).toList(growable: false);
      expect(failedEvents, hasLength(1));
      final event = failedEvents.single;
      expect(event.parameters['reward_id'], 'routine_boost_7d');
      expect(event.parameters['source'], 'remote');
      expect(event.parameters['error_code'], 'failed-precondition');
      expect(remoteService.redeemCalls, 1);
      expect(remoteService.lastRedeemRewardId, 'routine_boost_7d');
    });
  });
}
