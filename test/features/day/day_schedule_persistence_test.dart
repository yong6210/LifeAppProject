import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/services/schedule/schedule_models.dart';
import 'package:life_app/services/schedule/schedule_store.dart';

class _Store extends ScheduleStore {
  List<ScheduleEntry> entries = [];
  bool fail = false;
  Completer<void>? pending;
  @override
  Future<List<ScheduleEntry>> loadEntries() async => [...entries];
  @override
  Future<List<CustomRoutine>> loadRoutines() async => [];
  @override
  Future<void> saveEntries(List<ScheduleEntry> value) async {
    if (pending != null) await pending!.future;
    if (fail) throw StateError('write');
    entries = value;
  }
}

void main() {
  test('fresh disk store loads an empty day and accepts its first appointment',
      () async {
    final dir = await Directory.systemTemp.createTemp('day_first_schedule_');
    addTearDown(() => dir.delete(recursive: true));
    final store = ScheduleStore(documentsDirBuilder: () async => dir);
    final container = ProviderContainer(
        overrides: [scheduleStoreProvider.overrideWithValue(store)]);
    addTearDown(container.dispose);
    final loaded = Completer<void>();
    final subscription =
        container.listen(scheduleControllerProvider, (_, state) {
      if (!state.isLoading && !loaded.isCompleted) loaded.complete();
    });
    addTearDown(subscription.close);
    await loaded.future.timeout(const Duration(seconds: 5));
    final state = container.read(scheduleControllerProvider);
    expect(state.error, isNull);
    expect(state.entries, isEmpty);
    final entry = ScheduleEntry(
        id: 'first',
        startTime: DateTime(2026, 9, 19, 21),
        endTime: DateTime(2026, 9, 19, 22),
        title: 'First appointment',
        routineId: 'custom');
    await container
        .read(scheduleControllerProvider.notifier)
        .addOrUpdateEntry(entry);
    expect((await store.loadEntries()).single.id, 'first');
    await container.read(scheduleControllerProvider.notifier).refresh();
    expect(container.read(scheduleControllerProvider).error, isNull);
    expect(
        container.read(scheduleControllerProvider).entries.single.id, 'first');
  });

  test('disk replacement preserves the previous file if writing fails',
      () async {
    final dir = await Directory.systemTemp.createTemp('day_schedule_test_');
    addTearDown(() => dir.delete(recursive: true));
    final store = ScheduleStore(documentsDirBuilder: () async => dir);
    final entry = ScheduleEntry(
        id: 'one',
        startTime: DateTime(2026, 9, 19, 21),
        endTime: DateTime(2026, 9, 19, 22),
        title: 'Call',
        routineId: 'custom');
    await store.saveEntries([entry]);
    await store.saveEntries([entry, entry]);
    expect((await store.loadEntries()).length, 2);
    await Directory('${dir.path}/schedule_entries.json.tmp').create();
    await expectLater(
        store.saveEntries([]), throwsA(isA<FileSystemException>()));
    expect((await store.loadEntries()).length, 2);
  });

  test('failed update or deletion retains previous schedules and permits retry',
      () async {
    final entry = ScheduleEntry(
        id: 'one',
        startTime: DateTime(2026, 9, 19, 21),
        endTime: DateTime(2026, 9, 19, 22),
        title: 'Call',
        routineId: 'custom');
    final store = _Store()..entries = [entry];
    final container = ProviderContainer(
        overrides: [scheduleStoreProvider.overrideWithValue(store)]);
    addTearDown(container.dispose);
    final controller = container.read(scheduleControllerProvider.notifier);
    await Future<void>.delayed(Duration.zero);
    store.fail = true;
    await expectLater(controller.deleteEntry('one'), throwsStateError);
    expect(container.read(scheduleControllerProvider).entries, [entry]);
    expect(container.read(scheduleControllerProvider).isLoading, isFalse);
    final replacement = ScheduleEntry(
        id: 'one',
        startTime: entry.startTime,
        endTime: entry.endTime,
        title: 'New call',
        routineId: 'custom');
    await expectLater(
        controller.addOrUpdateEntry(replacement), throwsStateError);
    expect(container.read(scheduleControllerProvider).entries.single.title,
        'Call');
    store.fail = false;
    store.pending = Completer<void>();
    final write = controller.addOrUpdateEntry(replacement);
    expect(container.read(scheduleControllerProvider).entries.single.title,
        'Call');
    await expectLater(controller.deleteEntry('one'), throwsStateError);
    store.pending!.complete();
    await write;
    expect(container.read(scheduleControllerProvider).entries.single.title,
        'New call');
    await controller.deleteEntry('one');
    expect(container.read(scheduleControllerProvider).entries, isEmpty);
  });
}
