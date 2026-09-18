import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/remote_config_providers.dart';
import 'package:life_app/services/engagement/community_reward_remote_service.dart';
import 'package:life_app/services/engagement/engagement_store.dart';
import 'package:life_app/services/engagement/reward_store.dart';
import 'package:life_app/services/remote_config/remote_config_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/providers/online_services_policy.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Reward rollout guardrails', () {
    test('signed-in + remote disabled + fallback disabled blocks claim',
        () async {
      final remote = _FakeCommunityRewardRemoteService();
      final container = _containerWithOverrides(
        auth: MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(uid: 'guardrail-user'),
        ),
        snapshot: const RemoteConfigSnapshot(
          communityRewardsRemoteEnabled: false,
          communityRewardsLocalFallbackEnabled: false,
        ),
        remoteService: remote,
      );
      addTearDown(container.dispose);

      await container.read(engagementStoreProvider.future);

      await expectLater(
        container.read(engagementStoreProvider.notifier).completeDailyQuest(),
        throwsA(
          isA<FirebaseFunctionsException>().having(
            (error) => error.code,
            'code',
            'unavailable',
          ),
        ),
      );
      expect(remote.getStateCalls, 0);
      expect(remote.claimDailyCalls, 0);
    });

    test('signed-in + remote disabled + fallback future uses local quest path',
        () async {
      final remote = _FakeCommunityRewardRemoteService();
      final container = _containerWithOverrides(
        auth: MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(uid: 'fallback-user'),
        ),
        snapshot: RemoteConfigSnapshot(
          communityRewardsRemoteEnabled: false,
          communityRewardsLocalFallbackEnabled: true,
          communityRewardsFallbackUntil: DateTime.now()
              .toUtc()
              .add(const Duration(days: 1))
              .toIso8601String(),
        ),
        remoteService: remote,
        initialPrefs: <String, Object>{
          'engagement_coins': 10,
          'engagement_streak_days': 1,
          'engagement_total_days': 1,
        },
      );
      addTearDown(container.dispose);

      await container.read(engagementStoreProvider.future);
      await container
          .read(engagementStoreProvider.notifier)
          .completeDailyQuest();

      final state = container.read(engagementStoreProvider).asData?.value;
      expect(state, isNotNull);
      expect(state!.coins, 25);
      expect(state.dailyQuestCompleted, isTrue);
      expect(remote.claimDailyCalls, 0);
    });

    test('signed-in + invalid fallback_until blocks local fallback', () async {
      final remote = _FakeCommunityRewardRemoteService();
      final container = _containerWithOverrides(
        auth: MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(uid: 'invalid-date-user'),
        ),
        snapshot: const RemoteConfigSnapshot(
          communityRewardsRemoteEnabled: false,
          communityRewardsLocalFallbackEnabled: true,
          communityRewardsFallbackUntil: 'not-an-iso-datetime',
        ),
        remoteService: remote,
      );
      addTearDown(container.dispose);

      await container.read(engagementStoreProvider.future);

      await expectLater(
        container.read(engagementStoreProvider.notifier).completeDailyQuest(),
        throwsA(
          isA<FirebaseFunctionsException>().having(
            (error) => error.code,
            'code',
            'unavailable',
          ),
        ),
      );
      expect(remote.claimDailyCalls, 0);
    });

    test('rewardStore syncs from remote when remote path is enabled', () async {
      final remote = _FakeCommunityRewardRemoteService(
        getStateResult: _sampleRemoteState(
          musicUnlocked: true,
          routineBoostActiveUntil:
              DateTime.now().toUtc().add(const Duration(days: 2)),
        ),
      );
      final container = _containerWithOverrides(
        auth: MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(uid: 'remote-enabled-user'),
        ),
        snapshot: const RemoteConfigSnapshot(
          communityRewardsRemoteEnabled: true,
          communityRewardsLocalFallbackEnabled: false,
        ),
        remoteService: remote,
      );
      addTearDown(container.dispose);

      final state = await container.read(rewardStoreProvider.future);
      expect(remote.getStateCalls, 1);
      expect(state.musicUnlocked, isTrue);
      expect(state.routineBoostActive, isTrue);
    });

    test('rewardStore keeps local state when fallback window is expired',
        () async {
      final remote = _FakeCommunityRewardRemoteService(
        getStateResult: _sampleRemoteState(musicUnlocked: true),
      );
      final container = _containerWithOverrides(
        auth: MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(uid: 'expired-window-user'),
        ),
        snapshot: RemoteConfigSnapshot(
          communityRewardsRemoteEnabled: false,
          communityRewardsLocalFallbackEnabled: true,
          communityRewardsFallbackUntil: DateTime.now()
              .toUtc()
              .subtract(const Duration(minutes: 1))
              .toIso8601String(),
        ),
        remoteService: remote,
        initialPrefs: <String, Object>{
          'reward_music_unlocked': false,
        },
      );
      addTearDown(container.dispose);

      final state = await container.read(rewardStoreProvider.future);
      expect(remote.getStateCalls, 0);
      expect(state.musicUnlocked, isFalse);
    });

    test('signed-out users remain on local path regardless of flags', () async {
      final remote = _FakeCommunityRewardRemoteService();
      final container = _containerWithOverrides(
        auth: MockFirebaseAuth(signedIn: false),
        snapshot: const RemoteConfigSnapshot(
          communityRewardsRemoteEnabled: true,
          communityRewardsLocalFallbackEnabled: false,
        ),
        remoteService: remote,
      );
      addTearDown(container.dispose);

      await container.read(engagementStoreProvider.future);
      await container
          .read(engagementStoreProvider.notifier)
          .completeDailyQuest();

      final state = container.read(engagementStoreProvider).asData?.value;
      expect(state, isNotNull);
      expect(state!.dailyQuestCompleted, isTrue);
      expect(remote.getStateCalls, 0);
      expect(remote.claimDailyCalls, 0);
    });
  });
}

ProviderContainer _containerWithOverrides({
  required MockFirebaseAuth auth,
  required RemoteConfigSnapshot snapshot,
  required CommunityRewardRemoteService remoteService,
  Map<String, Object> initialPrefs = const <String, Object>{},
}) {
  SharedPreferences.setMockInitialValues(initialPrefs);
  return ProviderContainer(
    overrides: [
      onlineServicesPolicyProvider.overrideWithValue(
        const OnlineServicesPolicy(accounts: true, community: true),
      ),
      firebaseAuthProvider.overrideWithValue(auth),
      remoteConfigProvider.overrideWith((ref) => snapshot),
      communityRewardRemoteServiceProvider.overrideWithValue(remoteService),
    ],
  );
}

CommunityRewardRemoteState _sampleRemoteState({
  bool initialized = true,
  bool musicUnlocked = false,
  DateTime? routineBoostActiveUntil,
}) {
  return CommunityRewardRemoteState(
    initialized: initialized,
    coins: 100,
    streakDays: 3,
    totalCompletedDays: 12,
    routineBoostPasses: 1,
    musicUnlocked: musicUnlocked,
    routineBoostActiveUntil: routineBoostActiveUntil,
    lastQuestDateKey: 20260307,
    dailyQuestCompleted: false,
  );
}

class _FakeCommunityRewardRemoteService extends CommunityRewardRemoteService {
  _FakeCommunityRewardRemoteService({
    this.getStateResult,
  });

  final CommunityRewardRemoteState? getStateResult;

  int getStateCalls = 0;
  int claimDailyCalls = 0;
  int redeemCalls = 0;

  @override
  Future<CommunityRewardRemoteState> getRewardState() async {
    getStateCalls += 1;
    final result = getStateResult;
    if (result == null) {
      throw StateError('Unexpected getRewardState call in this test.');
    }
    return result;
  }

  @override
  Future<CommunityRewardRemoteState> claimDailyQuest({
    required String idempotencyKey,
  }) async {
    claimDailyCalls += 1;
    throw StateError('Unexpected claimDailyQuest call in this test.');
  }

  @override
  Future<CommunityRewardRemoteState> redeemReward({
    required String idempotencyKey,
    required String rewardId,
  }) async {
    redeemCalls += 1;
    throw StateError('Unexpected redeemReward call in this test.');
  }

  @override
  String createIdempotencyKey(String operation) => 'test-key-$operation';
}
