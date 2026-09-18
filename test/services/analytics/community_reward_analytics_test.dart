import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/services/analytics/community_reward_analytics.dart';

class _CapturedAnalyticsEvent {
  _CapturedAnalyticsEvent(this.name, this.parameters);

  final String name;
  final Map<String, Object?> parameters;
}

void main() {
  group('CommunityRewardAnalytics', () {
    final captured = <_CapturedAnalyticsEvent>[];

    setUp(() {
      captured.clear();
      AnalyticsService.setTestConsent(const AnalyticsConsent.disabled());
      AnalyticsService.setTestObserver((name, parameters) {
        captured.add(
          _CapturedAnalyticsEvent(
            name,
            Map<String, Object?>.from(parameters),
          ),
        );
      });
    });

    tearDown(() {
      AnalyticsService.setTestObserver(null);
    });

    test('logDailyClaimSuccess emits expected schema', () async {
      await CommunityRewardAnalytics.logDailyClaimSuccess(
        source: CommunityRewardEventSource.local,
        coinsBalance: 115,
        streakDays: 5,
        totalDays: 11,
        routineBoostPasses: 0,
        passGranted: false,
      );

      expect(captured, hasLength(1));
      final event = captured.single;
      expect(event.name, 'community_reward_daily_claim_success');
      expect(event.parameters['source'], 'local');
      expect(event.parameters['coins_balance'], 115);
      expect(event.parameters['streak_days'], 5);
      expect(event.parameters['total_days'], 11);
      expect(event.parameters['routine_boost_passes'], 0);
      expect(event.parameters['pass_granted'], false);
    });

    test('normalizeErrorCode keeps whitelist and maps unknown', () {
      expect(
        CommunityRewardAnalytics.normalizeErrorCode('failed-precondition'),
        'failed-precondition',
      );
      expect(
        CommunityRewardAnalytics.normalizeErrorCode(
          'functions/permission-denied',
        ),
        'permission-denied',
      );
      expect(
        CommunityRewardAnalytics.normalizeErrorCode('custom-error'),
        'unknown',
      );
      expect(
        CommunityRewardAnalytics.normalizeErrorCode(Exception('boom')),
        'unknown',
      );
    });

    test('logRedeemFailed emits normalized error code', () async {
      await CommunityRewardAnalytics.logRedeemFailed(
        rewardId: CommunityRewardEventRewardId.musicPack,
        source: CommunityRewardEventSource.remote,
        error: 'functions/not-found',
      );

      expect(captured, hasLength(1));
      final event = captured.single;
      expect(event.name, 'community_reward_redeem_failed');
      expect(event.parameters['reward_id'], 'music_pack');
      expect(event.parameters['source'], 'remote');
      expect(event.parameters['error_code'], 'not-found');
    });
  });
}
