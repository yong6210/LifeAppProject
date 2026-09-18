import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Build-time rollout switches, not consent, entitlements, or a billing cap.
class OnlineServicesPolicy {
  const OnlineServicesPolicy({
    this.remoteConfig = false,
    this.purchases = false,
    this.accounts = false,
    this.sync = false,
    this.buddyRewards = false,
    this.community = false,
    this.telemetry = false,
  });

  const OnlineServicesPolicy.fromEnvironment()
      : remoteConfig = const bool.fromEnvironment('LIFEAPP_REMOTE_CONFIG'),
        purchases = const bool.fromEnvironment('LIFEAPP_PURCHASES'),
        accounts = const bool.fromEnvironment('LIFEAPP_ACCOUNTS'),
        sync = const bool.fromEnvironment('LIFEAPP_SYNC'),
        buddyRewards = const bool.fromEnvironment('LIFEAPP_BUDDY_REWARDS'),
        community = const bool.fromEnvironment('LIFEAPP_COMMUNITY'),
        telemetry = const bool.fromEnvironment('LIFEAPP_TELEMETRY');

  final bool remoteConfig;
  final bool purchases;
  final bool accounts;
  final bool sync;
  final bool buddyRewards;
  final bool community;
  final bool telemetry;

  bool get requiresFirebase => accounts || remoteConfig || telemetry;

  // User-scoped integrations require both account and feature enablement.
  bool get syncEnabled => accounts && sync;
  bool get buddyRewardsEnabled => accounts && buddyRewards;
  bool get communityEnabled => accounts && community;
}

final onlineServicesPolicyProvider = Provider<OnlineServicesPolicy>(
  (ref) => const OnlineServicesPolicy.fromEnvironment(),
);
