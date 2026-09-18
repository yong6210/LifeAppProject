import 'package:cloud_functions/cloud_functions.dart';
import 'package:life_app/services/analytics/analytics_service.dart';

enum CommunityRewardEventSource {
  remote,
  local,
}

extension CommunityRewardEventSourceValue on CommunityRewardEventSource {
  String get value {
    switch (this) {
      case CommunityRewardEventSource.remote:
        return 'remote';
      case CommunityRewardEventSource.local:
        return 'local';
    }
  }
}

enum CommunityRewardEventRewardId {
  musicPack,
  routineBoost7d,
}

extension CommunityRewardEventRewardIdValue on CommunityRewardEventRewardId {
  String get value {
    switch (this) {
      case CommunityRewardEventRewardId.musicPack:
        return 'music_pack';
      case CommunityRewardEventRewardId.routineBoost7d:
        return 'routine_boost_7d';
    }
  }
}

class CommunityRewardAnalytics {
  const CommunityRewardAnalytics._();

  static const Set<String> _errorCodeWhitelist = <String>{
    'failed-precondition',
    'not-found',
    'unauthenticated',
    'permission-denied',
    'resource-exhausted',
    'invalid-argument',
    'internal',
    'unknown',
  };

  static Future<void> logDailyClaimSuccess({
    required CommunityRewardEventSource source,
    required int coinsBalance,
    required int streakDays,
    required int totalDays,
    required int routineBoostPasses,
    required bool passGranted,
  }) {
    return AnalyticsService.logEvent('community_reward_daily_claim_success', {
      'source': source.value,
      'coins_balance': coinsBalance,
      'streak_days': streakDays,
      'total_days': totalDays,
      'routine_boost_passes': routineBoostPasses,
      'pass_granted': passGranted,
    });
  }

  static Future<void> logDailyClaimFailed({
    required CommunityRewardEventSource source,
    required Object error,
  }) {
    return AnalyticsService.logEvent('community_reward_daily_claim_failed', {
      'source': source.value,
      'error_code': normalizeErrorCode(error),
    });
  }

  static Future<void> logRedeemSuccess({
    required CommunityRewardEventRewardId rewardId,
    required CommunityRewardEventSource source,
    required int coinsBalance,
    required int routineBoostPasses,
    required bool musicUnlocked,
    required bool routineBoostActive,
  }) {
    return AnalyticsService.logEvent('community_reward_redeem_success', {
      'reward_id': rewardId.value,
      'source': source.value,
      'coins_balance': coinsBalance,
      'routine_boost_passes': routineBoostPasses,
      'music_unlocked': musicUnlocked,
      'routine_boost_active': routineBoostActive,
    });
  }

  static Future<void> logRedeemFailed({
    required CommunityRewardEventRewardId rewardId,
    required CommunityRewardEventSource source,
    required Object error,
  }) {
    return AnalyticsService.logEvent('community_reward_redeem_failed', {
      'reward_id': rewardId.value,
      'source': source.value,
      'error_code': normalizeErrorCode(error),
    });
  }

  static String normalizeErrorCode(Object error) {
    if (error is FirebaseFunctionsException) {
      return _sanitizeErrorCode(error.code);
    }
    if (error is String) {
      return _sanitizeErrorCode(error);
    }
    return 'unknown';
  }

  static String _sanitizeErrorCode(String rawCode) {
    final normalized = rawCode.trim().toLowerCase();
    if (normalized.isEmpty) {
      return 'unknown';
    }
    final withoutPrefix = normalized.contains('/')
        ? normalized.split('/').last
        : normalized;
    if (_errorCodeWhitelist.contains(withoutPrefix)) {
      return withoutPrefix;
    }
    return 'unknown';
  }
}
