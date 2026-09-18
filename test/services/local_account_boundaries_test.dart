import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/account/profile_repository.dart';
import 'package:life_app/features/community/community_repository.dart';
import 'package:life_app/models/community_challenge.dart';
import 'package:life_app/providers/account_providers.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/community_challenges_provider.dart';
import 'package:life_app/providers/db_provider.dart';
import 'package:life_app/providers/life_buddy_providers.dart';
import 'package:life_app/providers/online_services_policy.dart';
import 'package:life_app/providers/remote_config_providers.dart';
import 'package:life_app/providers/sync_providers.dart';
import 'package:life_app/services/remote_config/remote_config_service.dart';

void main() {
  test('local reads and actions never construct remote or sync dependencies',
      () async {
    var dependencyReads = 0;
    Never unexpected() {
      dependencyReads++;
      throw StateError('Unexpected remote dependency');
    }

    final container = ProviderContainer(overrides: [
      onlineServicesPolicyProvider
          .overrideWithValue(const OnlineServicesPolicy()),
      firebaseAuthProvider.overrideWith((ref) => unexpected()),
      firestoreSyncServiceProvider.overrideWith((ref) => unexpected()),
      isarProvider.overrideWith((ref) => unexpected()),
      profileRepositoryProvider.overrideWith((ref) => unexpected()),
      communityRepositoryProvider.overrideWith((ref) => unexpected()),
      lifeBuddyQuestStoreProvider.overrideWith((ref) => unexpected()),
    ]);
    addTearDown(container.dispose);

    expect(await container.read(authControllerProvider.future), isNull);
    expect(await container.read(authStateProvider.future), isNull);
    await container.read(syncControllerProvider.future);
    expect(await container.read(userProfileProvider.future), isNull);
    expect(await container.read(communityChallengesProvider.future), isEmpty);
    await container.read(lifeBuddyInventoryProvider.future);
    final inventory = container.read(lifeBuddyInventoryProvider).requireValue;
    final inventoryController =
        container.read(lifeBuddyInventoryProvider.notifier);
    await inventoryController.refresh();
    await inventoryController.applyQuestReward(20);
    await inventoryController.applyUnlock(
        decorId: 'desk_focus', remainingCoins: 100);
    expect(container.read(lifeBuddyInventoryProvider).requireValue,
        same(inventory));

    final auth = container.read(authControllerProvider.notifier);
    await expectLater(auth.signInAnonymously(), throwsUnsupportedError);
    await auth.signOut();
    expect(container.read(authControllerProvider).hasError, isFalse);
    await container.read(accountDeletionControllerProvider.future);
    await container
        .read(accountDeletionControllerProvider.notifier)
        .deleteAccount();
    expect(container.read(accountDeletionControllerProvider).error,
        isUnsupportedError);

    final buddy = container.read(lifeBuddyRemoteServiceProvider);
    await expectLater(buddy.claimDailyQuest('daily'), throwsUnsupportedError);
    await expectLater(buddy.unlockDecor('desk_focus'), throwsUnsupportedError);
    final community = container.read(communityChallengesProvider.notifier);
    await expectLater(
        community.createChallenge(
          template: ChallengeTemplate.focusSprint,
          title: 'Test',
          description: '',
          durationDays: 7,
          goalMinutes: 25,
          privacy: ChallengePrivacy.private,
        ),
        throwsUnsupportedError);
    await expectLater(
        community.join(
            'id',
            ChallengeMember(
              id: 'member',
              displayName: 'Member',
              joinedAt: DateTime(2026),
            )),
        throwsUnsupportedError);
    await expectLater(community.leave('id'), throwsUnsupportedError);
    await expectLater(
        community.updateProgress(challengeId: 'id', focusMinutes: 25),
        throwsUnsupportedError);
    await expectLater(
        community.joinByInviteCode('ABCDEF'), throwsUnsupportedError);
    expect(dependencyReads, 0);
  });

  test('local mode leaves a previously signed-in session intact', () async {
    final auth =
        MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'saved-user'));
    final container = ProviderContainer(overrides: [
      onlineServicesPolicyProvider
          .overrideWithValue(const OnlineServicesPolicy()),
      firebaseAuthProvider.overrideWithValue(auth),
    ]);
    addTearDown(container.dispose);
    expect(await container.read(authControllerProvider.future), isNull);
    await container.read(authControllerProvider.notifier).signOut();
    expect(auth.currentUser?.uid, 'saved-user');
  });

  test('each user-scoped feature needs account and feature opt-in', () {
    const accountOnly = OnlineServicesPolicy(accounts: true);
    const featureOnly =
        OnlineServicesPolicy(sync: true, buddyRewards: true, community: true);
    const enabled = OnlineServicesPolicy(
        accounts: true, sync: true, buddyRewards: true, community: true);
    for (final policy in [
      const OnlineServicesPolicy(),
      accountOnly,
      featureOnly
    ]) {
      expect(policy.syncEnabled, isFalse);
      expect(policy.buddyRewardsEnabled, isFalse);
      expect(policy.communityEnabled, isFalse);
    }
    expect(enabled.syncEnabled, isTrue);
    expect(enabled.buddyRewardsEnabled, isTrue);
    expect(enabled.communityEnabled, isTrue);
  });

  test('remote config cannot activate rewards without community opt-in',
      () async {
    final container = ProviderContainer(overrides: [
      onlineServicesPolicyProvider.overrideWithValue(
        const OnlineServicesPolicy(accounts: true, remoteConfig: true),
      ),
      remoteConfigProvider.overrideWith((ref) => const RemoteConfigSnapshot(
            communityRewardsRemoteEnabled: true,
            communityRewardsLocalFallbackEnabled: true,
          )),
    ]);
    addTearDown(container.dispose);
    await container.read(remoteConfigProvider.future);
    final flags = container.read(communityRewardRolloutFlagsProvider);
    expect(flags.remoteEnabled, isFalse);
    expect(flags.localFallbackEnabled, isFalse);
  });
}
