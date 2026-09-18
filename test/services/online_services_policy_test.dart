import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/online_services_policy.dart';
import 'package:life_app/providers/remote_config_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/services/remote_config/remote_config_service.dart';
import 'package:life_app/services/subscription/revenuecat_service.dart';

void main() {
  test('local policy skips loader construction, auth and entitlement writes',
      () async {
    final container = ProviderContainer(overrides: [
      onlineServicesPolicyProvider
          .overrideWithValue(const OnlineServicesPolicy()),
      remoteConfigLoaderProvider.overrideWith((ref) {
        fail('Remote loader must not be constructed');
      }),
      authStateProvider.overrideWith((ref) {
        fail('Purchases must not subscribe to authentication');
      }),
      settingsRepoProvider.overrideWith((ref) {
        fail('Disabled purchases must not overwrite entitlement cache');
      }),
    ]);
    addTearDown(container.dispose);
    // Loading must not briefly enable remote rewards before local defaults arrive.
    expect(container.read(communityRewardRolloutFlagsProvider).remoteEnabled,
        isFalse);
    expect(await container.read(remoteConfigProvider.future),
        RemoteConfigSnapshot.localDefaults);
    expect(container.read(communityRewardRolloutFlagsProvider).remoteEnabled,
        isFalse);
    expect(await container.read(revenueCatControllerProvider.future), isNull);
    final controller = container.read(revenueCatControllerProvider.notifier);
    await controller.refreshCustomerInfo();
    await expectLater(controller.restorePurchases(), throwsUnsupportedError);
  });

  test('local mode preserves existing premium cache without granting access',
      () async {
    for (final hadPremium in [false, true]) {
      final settings = Settings()..lastKnownPremium = hadPremium;
      final container = ProviderContainer(overrides: [
        onlineServicesPolicyProvider
            .overrideWithValue(const OnlineServicesPolicy()),
        settingsFutureProvider.overrideWith((ref) async => settings),
        settingsRepoProvider
            .overrideWith((ref) => throw StateError('Unexpected write')),
      ]);
      try {
        await container.read(settingsFutureProvider.future);
        await container.read(revenueCatControllerProvider.future);
        final status = container.read(premiumStatusProvider);
        expect(status.isPremium, hadPremium);
        expect(status.usesCachedValue, isTrue);
        expect(status.revenueCatAvailable, isFalse);
        expect(settings.lastKnownPremium, hadPremium);
      } finally {
        container.dispose();
      }
    }
  });

  test('explicit config enablement uses the injected integration once',
      () async {
    var reads = 0;
    final container = ProviderContainer(overrides: [
      onlineServicesPolicyProvider
          .overrideWithValue(const OnlineServicesPolicy(remoteConfig: true)),
      remoteConfigLoaderProvider.overrideWithValue(() async {
        reads++;
        return const RemoteConfigSnapshot(sleepSoundEnabled: false);
      }),
    ]);
    addTearDown(container.dispose);
    expect(
        (await container.read(remoteConfigProvider.future)).sleepSoundEnabled,
        isFalse);
    await container.read(remoteConfigProvider.future);
    expect(reads, 1);
  });
}
