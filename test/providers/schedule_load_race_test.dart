import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

import '../helpers/life_test_app.dart';

class _SlowStore extends InMemoryScheduleStore {
  _SlowStore(super.entries);

  final loadGate = Completer<void>();

  @override
  Future<List<ScheduleEntry>> loadEntries() async {
    await loadGate.future;
    return super.loadEntries();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an entry added while loading keeps the saved entries', () async {
    SharedPreferences.setMockInitialValues({});
    final store = _SlowStore([testRoutine('old', 'Old')]);
    final container = ProviderContainer(
      overrides: [
        scheduleStoreProvider.overrideWithValue(store),
        routineReminderSyncProvider.overrideWithValue((_) async {}),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(scheduleControllerProvider.notifier);

    final adding = controller.addOrUpdateEntry(testRoutine('new', 'New'));
    store.loadGate.complete();
    await adding;

    final ids = {for (final e in store.entries) e.id};
    expect(ids, {'old', 'new'});
    final state = container.read(scheduleControllerProvider);
    expect({for (final e in state.entries) e.id}, {'old', 'new'});
  });
}
