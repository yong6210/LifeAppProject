import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/providers/remote_config_providers.dart';

/// Turns sleep analysis (overnight sound recording) and wearable / health
/// data on or off in the app's screens. They are hidden for now so the app
/// stays on "finish today's to-dos and routines on one screen, close the day
/// with one line". Sleep recording also lacks microphone permission entries
/// on Android and iOS. Their code stays in place; set this to true to bring
/// them back.
const bool kSleepAndWearableEnabled = false;

/// Whether sleep analysis and wearable insights show in the UI. Read this
/// instead of [kSleepAndWearableEnabled] so tests can override it.
final sleepAndWearableEnabledProvider = Provider<bool>(
  (ref) => kSleepAndWearableEnabled,
);

/// Feature flag provider for the sleep sound analysis proof-of-concept.
/// Always off while [sleepAndWearableEnabledProvider] is off.
final sleepSoundFeatureEnabledProvider = Provider<bool>((ref) {
  if (!ref.watch(sleepAndWearableEnabledProvider)) return false;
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
