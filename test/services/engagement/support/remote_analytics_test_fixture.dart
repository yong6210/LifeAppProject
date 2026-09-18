import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/remote_config_providers.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/services/engagement/community_reward_remote_service.dart';
import 'package:life_app/services/remote_config/remote_config_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/providers/online_services_policy.dart';

class CapturedAnalyticsEvent {
  const CapturedAnalyticsEvent({
    required this.name,
    required this.parameters,
  });

  final String name;
  final Map<String, Object?> parameters;
}

List<CapturedAnalyticsEvent> startCommunityRewardAnalyticsCapture() {
  final events = <CapturedAnalyticsEvent>[];
  AnalyticsService.setTestConsent(const AnalyticsConsent.disabled());
  AnalyticsService.setTestObserver((name, parameters) {
    events.add(
      CapturedAnalyticsEvent(
        name: name,
        parameters: Map<String, Object?>.from(parameters),
      ),
    );
  });
  return events;
}

void stopCommunityRewardAnalyticsCapture() {
  AnalyticsService.setTestObserver(null);
}

Iterable<CapturedAnalyticsEvent> eventsByName(
  List<CapturedAnalyticsEvent> events,
  String eventName,
) {
  return events.where((event) => event.name == eventName);
}

ProviderContainer buildRemoteAnalyticsProviderContainer({
  required ScriptableCommunityRewardRemoteService remoteService,
  Map<String, Object> initialPrefs = const <String, Object>{},
  bool signedIn = true,
  String uid = 'remote-analytics-user',
  RemoteConfigSnapshot? snapshot,
}) {
  SharedPreferences.setMockInitialValues(initialPrefs);
  final auth = signedIn
      ? MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(uid: uid),
        )
      : MockFirebaseAuth(signedIn: false);
  final remoteSnapshot = snapshot ??
      const RemoteConfigSnapshot(
        communityRewardsRemoteEnabled: true,
        communityRewardsLocalFallbackEnabled: false,
      );

  return ProviderContainer(
    overrides: [
      onlineServicesPolicyProvider.overrideWithValue(
        const OnlineServicesPolicy(accounts: true, community: true),
      ),
      firebaseAuthProvider.overrideWithValue(auth),
      remoteConfigProvider.overrideWith((ref) => remoteSnapshot),
      communityRewardRemoteServiceProvider.overrideWithValue(remoteService),
    ],
  );
}

CommunityRewardRemoteState buildRemoteRewardState({
  bool initialized = true,
  int coins = 0,
  int streakDays = 0,
  int totalCompletedDays = 0,
  int routineBoostPasses = 0,
  bool musicUnlocked = false,
  DateTime? routineBoostActiveUntil,
  int lastQuestDateKey = 20260307,
  bool dailyQuestCompleted = false,
}) {
  return CommunityRewardRemoteState(
    initialized: initialized,
    coins: coins,
    streakDays: streakDays,
    totalCompletedDays: totalCompletedDays,
    routineBoostPasses: routineBoostPasses,
    musicUnlocked: musicUnlocked,
    routineBoostActiveUntil: routineBoostActiveUntil,
    lastQuestDateKey: lastQuestDateKey,
    dailyQuestCompleted: dailyQuestCompleted,
  );
}

class ScriptableCommunityRewardRemoteService
    extends CommunityRewardRemoteService {
  ScriptableCommunityRewardRemoteService({
    this.onGetRewardState,
    this.onClaimDailyQuest,
    this.onRedeemReward,
  });

  final Future<CommunityRewardRemoteState> Function()? onGetRewardState;
  final Future<CommunityRewardRemoteState> Function({
    required String idempotencyKey,
  })? onClaimDailyQuest;
  final Future<CommunityRewardRemoteState> Function({
    required String idempotencyKey,
    required String rewardId,
  })? onRedeemReward;

  int getStateCalls = 0;
  int claimDailyCalls = 0;
  int redeemCalls = 0;
  String? lastClaimDailyIdempotencyKey;
  String? lastRedeemIdempotencyKey;
  String? lastRedeemRewardId;

  @override
  Future<CommunityRewardRemoteState> getRewardState() async {
    getStateCalls += 1;
    final handler = onGetRewardState;
    if (handler == null) {
      throw StateError('onGetRewardState handler is not configured.');
    }
    return handler();
  }

  @override
  Future<CommunityRewardRemoteState> claimDailyQuest({
    required String idempotencyKey,
  }) async {
    claimDailyCalls += 1;
    lastClaimDailyIdempotencyKey = idempotencyKey;
    final handler = onClaimDailyQuest;
    if (handler == null) {
      throw StateError('onClaimDailyQuest handler is not configured.');
    }
    return handler(idempotencyKey: idempotencyKey);
  }

  @override
  Future<CommunityRewardRemoteState> redeemReward({
    required String idempotencyKey,
    required String rewardId,
  }) async {
    redeemCalls += 1;
    lastRedeemIdempotencyKey = idempotencyKey;
    lastRedeemRewardId = rewardId;
    final handler = onRedeemReward;
    if (handler == null) {
      throw StateError('onRedeemReward handler is not configured.');
    }
    return handler(
      idempotencyKey: idempotencyKey,
      rewardId: rewardId,
    );
  }

  @override
  String createIdempotencyKey(String operation) => 'test-key-$operation';
}

FirebaseFunctionsException buildFunctionsException({
  required String code,
  String? message,
}) {
  return FirebaseFunctionsException(
    code: code,
    message: message ?? 'test-exception:$code',
  );
}
