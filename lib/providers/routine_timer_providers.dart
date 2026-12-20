import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/services/schedule/routine_timer_store.dart';

/// Where the running or paused routine timer is kept. Tests replace it.
final routineTimerStoreProvider = Provider<RoutineTimerStore>(
  (ref) => const RoutineTimerStore(),
);

/// The routine timer left running or paused, if any. It is read back when
/// the app starts, so a timer goes on after the app was closed or killed.
final activeRoutineTimerProvider =
    AsyncNotifierProvider<ActiveRoutineTimerController, SavedRoutineTimer?>(
      ActiveRoutineTimerController.new,
    );

class ActiveRoutineTimerController extends AsyncNotifier<SavedRoutineTimer?> {
  RoutineTimerStore get _store => ref.read(routineTimerStoreProvider);

  @override
  Future<SavedRoutineTimer?> build() =>
      ref.watch(routineTimerStoreProvider).load();

  Future<void> save(SavedRoutineTimer timer) async {
    state = AsyncData(timer);
    await _store.save(timer);
  }

  /// Also called while a screen is being torn down, where changing state
  /// right away is not allowed, so the state changes after the store does.
  Future<void> clear() async {
    await _store.clear();
    state = const AsyncData(null);
  }
}
