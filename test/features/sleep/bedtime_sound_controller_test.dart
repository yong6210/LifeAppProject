import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/sleep/bedtime_sound_controller.dart';
import 'package:life_app/features/sleep/bedtime_sound_store.dart';
import 'package:life_app/services/audio/bedtime_sound_engine.dart';

class FakeBedtimeEngine implements BedtimeSoundEngine {
  final output = StreamController<BedtimeSoundEvent>.broadcast(sync: true);
  int starts = 0;
  int stops = 0;
  int prepares = 0;
  bool failStop = false;
  bool failPrepare = false;
  bool disposed = false;
  DateTime? deadline;
  Completer<void>? preparing;
  @override
  Stream<BedtimeSoundEvent> get events => output.stream;
  @override
  Future<void> prepare(Duration duration) async {
    prepares++;
    if (preparing != null) await preparing!.future;
    if (failPrepare) throw StateError('prepare');
  }

  @override
  Future<void> playUntil(DateTime value) async {
    starts++;
    deadline = value;
  }

  @override
  Future<void> stop() async {
    stops++;
    if (failStop) throw StateError('stop');
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await output.close();
  }
}

class FakeBedtimeStore extends BedtimeSoundStore {
  BedtimeSoundSnapshot value = BedtimeSoundSnapshot(minutes: 30);
  bool failLoad = false;
  bool failSave = false;
  Completer<void>? saving;
  @override
  Future<BedtimeSoundSnapshot> load() async {
    if (failLoad) throw StateError('load');
    return value;
  }

  @override
  Future<void> save(BedtimeSoundSnapshot snapshot) async {
    if (saving != null) await saving!.future;
    if (failSave) throw StateError('save');
    value = snapshot;
  }
}

void main() {
  late DateTime now;
  late FakeBedtimeEngine engine;
  late FakeBedtimeStore store;
  late BedtimeSoundController controller;
  bool allowed = true;
  setUp(() async {
    now = DateTime.utc(2026, 9, 19, 0, 30);
    engine = FakeBedtimeEngine();
    store = FakeBedtimeStore();
    allowed = true;
    controller = BedtimeSoundController(
        engine: engine,
        store: store,
        canStart: () async => allowed,
        now: () => now,
        tick: false);
    await controller.ready;
  });
  tearDown(() {
    controller.dispose();
  });

  test(
      '15/30/60 selections persist only on deliberate start and stop never changes other data',
      () async {
    for (final minutes in [15, 30, 60]) {
      controller.selectMinutes(minutes);
      await controller.start();
      expect(engine.deadline, now.add(Duration(minutes: minutes)));
      expect(store.value.endsAt, engine.deadline);
      expect(controller.state.phase, BedtimeSoundPhase.playing);
      await controller.stop();
      expect(store.value.endsAt, isNull);
      expect(store.value.minutes, minutes);
    }
  });
  test('pause and resume preserve deadline; expiry prevents an additional play',
      () async {
    controller.selectMinutes(15);
    await controller.start();
    final end = engine.deadline;
    now = now.add(const Duration(minutes: 4));
    await controller.pause();
    expect(controller.state.endsAt, end);
    now = now.add(const Duration(minutes: 3));
    await controller.start();
    expect(engine.deadline, end);
    await controller.pause();
    now = end!;
    await controller.start();
    expect(engine.starts, 2);
    expect(controller.state.phase, BedtimeSoundPhase.ended);
    expect(store.value.endsAt, isNull);
  });
  test('resume reconciliation expires a paused session after app suspension',
      () async {
    await controller.start();
    await controller.pause();
    now = now.add(const Duration(hours: 1));
    controller.checkDeadline();
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.phase, BedtimeSoundPhase.ended);
    expect(engine.starts, 1);
  });
  test('process restoration is paused, not automatic audio playback', () async {
    await controller.start();
    final end = store.value.endsAt;
    controller.dispose();
    engine = FakeBedtimeEngine();
    controller = BedtimeSoundController(
        engine: engine,
        store: store,
        canStart: () async => true,
        now: () => now,
        tick: false);
    await controller.ready;
    expect(engine.prepares, 0);
    expect(engine.starts, 0);
    expect(controller.state.phase, BedtimeSoundPhase.paused);
    expect(controller.state.endsAt, end);
    await controller.start();
    expect(engine.deadline, end);
  });
  test('unfinished timer blocks playback without preparing any audio',
      () async {
    allowed = false;
    await controller.start();
    expect(engine.prepares, 0);
    expect(engine.starts, 0);
    expect(controller.state.error, 'bed_sound_timer_busy');
  });
  test('save failure never starts sound; it remains retryable', () async {
    store.failSave = true;
    await controller.start();
    expect(engine.starts, 0);
    expect(controller.state.error, 'bed_sound_play_error');
    store.failSave = false;
    await controller.start();
    expect(engine.starts, 1);
  });
  test(
      'stop during source preparation cancels late playback and duplicate starts',
      () async {
    engine.preparing = Completer<void>();
    final start = controller.start();
    await Future<void>.delayed(Duration.zero);
    await controller.start();
    final stop = controller.stop();
    engine.preparing!.complete();
    await start;
    expect(await stop, isTrue);
    expect(engine.prepares, 1);
    expect(engine.starts, 0);
    expect(store.value.endsAt, isNull);
  });
  test('stop during persistence also prevents a late start', () async {
    store.saving = Completer<void>();
    final start = controller.start();
    await Future<void>.delayed(Duration.zero);
    final stop = controller.stop();
    store.saving!.complete();
    await start;
    await stop;
    expect(engine.starts, 0);
    expect(store.value.endsAt, isNull);
  });
  test(
      'interruption and late playback failure stop audio without automatic resume',
      () async {
    await controller.start();
    final end = controller.state.endsAt;
    engine.output.add(BedtimeSoundEvent.interrupted);
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.phase, BedtimeSoundPhase.paused);
    expect(controller.state.endsAt, end);
    expect(engine.starts, 1);
    await controller.start();
    engine.output.add(BedtimeSoundEvent.failed);
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.error, 'bed_sound_play_error');
    expect(controller.state.phase, BedtimeSoundPhase.paused);
    expect(engine.starts, 2);
  });
  test(
      'native completion ends playback even if the Dart deadline tick has not fired',
      () async {
    await controller.start();
    engine.output.add(BedtimeSoundEvent.completed);
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.phase, BedtimeSoundPhase.ended);
    expect(store.value.endsAt, isNull);
  });
  test('stop failure cannot claim silence, restart playback, or allow exit',
      () async {
    await controller.start();
    engine.failStop = true;
    expect(await controller.stop(), isFalse);
    expect(controller.state.stopFailed, isTrue);
    await controller.start();
    expect(engine.starts, 1);
    engine.failStop = false;
    expect(await controller.stop(), isTrue);
    expect(controller.state.stopFailed, isFalse);
  });
  test('load failure cannot be overwritten through start; retry recovers',
      () async {
    controller.dispose();
    store.failLoad = true;
    engine = FakeBedtimeEngine();
    controller = BedtimeSoundController(
        engine: engine, store: store, canStart: () async => true, tick: false);
    await controller.ready;
    await controller.start();
    expect(engine.starts, 0);
    expect(controller.state.error, 'bed_sound_load_error');
    store.failLoad = false;
    await controller.load();
    await controller.start();
    expect(engine.starts, 1);
  });
}
