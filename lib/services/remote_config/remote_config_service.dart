import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:life_app/services/analytics/analytics_service.dart';

class RemoteConfigSnapshot {
  const RemoteConfigSnapshot({
    this.paywallVariant,
    this.onboardingVariant,
    this.telemetryDefault,
    this.fetchedAt,
    this.sleepSoundEnabled,
    this.challengeTemplatesJson,
    this.communityRewardsRemoteEnabled,
    this.communityRewardsLocalFallbackEnabled,
    this.communityRewardsFallbackUntil,
    this.backupProviderOptionsJson,
  });

  final String? paywallVariant;
  final String? onboardingVariant;
  final bool? telemetryDefault;
  final DateTime? fetchedAt;
  final bool? sleepSoundEnabled;
  final String? challengeTemplatesJson;
  final bool? communityRewardsRemoteEnabled;
  final bool? communityRewardsLocalFallbackEnabled;
  final String? communityRewardsFallbackUntil;
  final String? backupProviderOptionsJson;

  static const empty = RemoteConfigSnapshot();
  // Deliberately offline, rather than a failed fetch that might enable rollout
  // defaults. Remote reward operations stay unavailable in the local baseline.
  static const localDefaults = RemoteConfigSnapshot(
    communityRewardsRemoteEnabled: false,
    communityRewardsLocalFallbackEnabled: false,
  );
}

class RemoteConfigService {
  const RemoteConfigService._();

  static Future<RemoteConfigSnapshot> fetch() async {
    if (Firebase.apps.isEmpty) {
      return RemoteConfigSnapshot.empty;
    }
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('remote_config')
          .doc('app')
          .get();
      final data = snapshot.data();
      if (data == null) {
        return RemoteConfigSnapshot.empty;
      }
      return RemoteConfigSnapshot(
        paywallVariant: data['paywall_variant'] as String?,
        onboardingVariant: data['onboarding_variant'] as String?,
        telemetryDefault: data['telemetry_default'] as bool?,
        fetchedAt: DateTime.now().toUtc(),
        sleepSoundEnabled: data['sleep_sound_enabled'] as bool?,
        challengeTemplatesJson: data['challenge_templates'] as String?,
        communityRewardsRemoteEnabled:
            data['community_rewards_remote_enabled'] as bool?,
        communityRewardsLocalFallbackEnabled:
            data['community_rewards_local_fallback_enabled'] as bool?,
        communityRewardsFallbackUntil:
            data['community_rewards_fallback_until'] as String?,
        backupProviderOptionsJson: _readJsonLike(
          data['backup_provider_options'],
        ),
      );
    } catch (error, stack) {
      debugPrint('Remote config fetch failed: $error');
      await AnalyticsService.recordError(
        error,
        stack,
        reason: 'remote_config_fetch_failed',
      );
      return RemoteConfigSnapshot.empty;
    }
  }

  static String? _readJsonLike(Object? value) {
    if (value == null) {
      return null;
    }
    if (value is String) {
      return value;
    }
    try {
      return jsonEncode(value);
    } catch (_) {
      return null;
    }
  }
}
