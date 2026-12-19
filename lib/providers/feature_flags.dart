import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/providers/remote_config_providers.dart';

/// Feature flag provider for the sleep sound analysis proof-of-concept.
final sleepSoundFeatureEnabledProvider = Provider<bool>((ref) {
  final remoteConfig = ref.watch(remoteConfigProvider);
  return remoteConfig.maybeWhen(
    data: (snapshot) => snapshot.sleepSoundEnabled ?? true,
    orElse: () => true,
  );
});

/// Turns the community challenges and Life Buddy features on or off in the
/// app's screens. They are hidden for now so the app focuses on routines,
/// to-dos, the journal and backup; their code stays in place. Set this to
/// true to bring them back.
const bool kCommunityAndBuddyEnabled = false;

/// Whether community challenges and Life Buddy show in the UI. Read this
/// instead of [kCommunityAndBuddyEnabled] so tests can override it.
final communityAndBuddyEnabledProvider = Provider<bool>(
  (ref) => kCommunityAndBuddyEnabled,
);
