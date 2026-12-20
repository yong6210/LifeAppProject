import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/providers/feature_flags.dart';

void main() {
  test('sleep analysis and wearables are hidden by default', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(kSleepAndWearableEnabled, isFalse);
    expect(container.read(sleepAndWearableEnabledProvider), isFalse);
    // Sleep recording never starts while the feature is hidden, whatever
    // remote config says.
    expect(container.read(sleepSoundFeatureEnabledProvider), isFalse);
  });

  test('turning the flag on lets remote config decide again', () {
    final container = ProviderContainer(
      overrides: [sleepAndWearableEnabledProvider.overrideWithValue(true)],
    );
    addTearDown(container.dispose);

    expect(container.read(sleepSoundFeatureEnabledProvider), isTrue);
  });
}
