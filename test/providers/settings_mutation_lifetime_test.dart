import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/repositories/settings_repository.dart';

class _DelayedRepository extends Fake implements SettingsRepository {
  final started = Completer<void>();
  final finish = Completer<void>();
  final settings = Settings();
  @override
  Future<void> update(void Function(Settings) mutate) async {
    started.complete();
    await finish.future;
    mutate(settings);
  }
}

void main() {
  test('unobserved settings write survives auto-dispose until persistence ends',
      () async {
    final repo = _DelayedRepository();
    final container = ProviderContainer(overrides: [
      settingsRepoProvider.overrideWith((ref) async => repo),
    ]);
    addTearDown(container.dispose);
    final write = container
        .read(settingsMutationControllerProvider.notifier)
        .completeOnboarding();
    final checked = expectLater(write, completes);
    await repo.started.future;
    await container.pump();
    repo.finish.complete();
    await checked;
    expect(repo.settings.hasCompletedOnboarding, isTrue);
  });

  test(
      'failed settings write is reported to the caller without marking complete',
      () async {
    final repo = _DelayedRepository();
    final container = ProviderContainer(overrides: [
      settingsRepoProvider.overrideWith((ref) async => repo),
    ]);
    addTearDown(container.dispose);
    final write = container
        .read(settingsMutationControllerProvider.notifier)
        .completeOnboarding();
    final failure = StateError('storage unavailable');
    final checked = expectLater(write, throwsA(same(failure)));
    await repo.started.future;
    await container.pump();
    repo.finish.completeError(failure);
    await checked;
    expect(repo.settings.hasCompletedOnboarding, isFalse);
  });
}
