import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Build-time rollout switches, not consent, entitlements, or a billing cap.
class OnlineServicesPolicy {
  const OnlineServicesPolicy({
    this.remoteConfig = false,
    this.purchases = false,
  });

  const OnlineServicesPolicy.fromEnvironment()
      : remoteConfig = const bool.fromEnvironment('LIFEAPP_REMOTE_CONFIG'),
        purchases = const bool.fromEnvironment('LIFEAPP_PURCHASES');

  final bool remoteConfig;
  final bool purchases;
}

final onlineServicesPolicyProvider = Provider<OnlineServicesPolicy>(
  (ref) => const OnlineServicesPolicy.fromEnvironment(),
);
