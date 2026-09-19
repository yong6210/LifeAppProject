import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/sleep/bedtime_sound_store.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/services/audio/bedtime_sound_engine.dart';

enum BedtimeSoundPhase {
  loading,
  idle,
  preparing,
  playing,
  paused,
  ended,
  stopping
}

class BedtimeSoundState {
  const BedtimeSoundState({
    this.phase = BedtimeSoundPhase.loading,
    this.minutes = 30,
    this.endsAt,
    this.error,
    this.stopFailed = false,
  });
  final BedtimeSoundPhase phase;
  final int minutes;
  final DateTime? endsAt;
  final String? error;
  final bool stopFailed;
  bool get busy => const [
        BedtimeSoundPhase.loading,
        BedtimeSoundPhase.preparing,
        BedtimeSoundPhase.stopping
      ].contains(phase);
  bool get hasDeadline => endsAt != null;
}

class BedtimeSoundController extends StateNotifier<BedtimeSoundState> {
  BedtimeSoundController({
    required BedtimeSoundEngine engine,
    required BedtimeSoundStore store,
    required Future<bool> Function() canStart,
    DateTime Function()? now,
    bool tick = true,
  })  : _engine = engine,
        _store = store,
        _canStart = canStart,
        _now = now ?? DateTime.now,
        super(const BedtimeSoundState()) {
    _events = engine.events.listen((event) {
      if (!mounted) return;
      switch (event) {
        case BedtimeSoundEvent.interrupted:
          unawaited(pause(reason: 'bed_sound_interrupted'));
        case BedtimeSoundEvent.completed:
          unawaited(stop(ended: true));
        case BedtimeSoundEvent.failed:
          unawaited(pause(reason: 'bed_sound_play_error'));
      }
    });
    ready = load();
    if (tick) {
      _ticker =
          Timer.periodic(const Duration(seconds: 1), (_) => checkDeadline());
    }
  }
  final BedtimeSoundEngine _engine;
  final BedtimeSoundStore _store;
  final Future<bool> Function() _canStart;
  final DateTime Function() _now;
  late final Future<void> ready;
  late final StreamSubscription<BedtimeSoundEvent> _events;
  Timer? _ticker;
  Future<void> _tail = Future.value();
  int _generation = 0;
  bool _loaded = false;

  Future<T> _queue<T>(Future<T> Function() operation) {
    final result = _tail.then((_) => operation());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  bool _current(int version) => mounted && version == _generation;

  Future<void> load() => _queue(() async {
        try {
          final saved = await _store.load();
          if (!mounted) return;
          _loaded = true;
          final expired =
              saved.endsAt != null && !saved.endsAt!.isAfter(_now());
          state = BedtimeSoundState(
            minutes: saved.minutes,
            phase: expired
                ? BedtimeSoundPhase.ended
                : saved.endsAt == null
                    ? BedtimeSoundPhase.idle
                    : BedtimeSoundPhase.paused,
            endsAt: expired ? null : saved.endsAt,
            error:
                !expired && saved.endsAt != null ? 'bed_sound_restored' : null,
          );
          // Restoration never loads an audio source or starts playback.
        } catch (_) {
          if (mounted) {
            state = const BedtimeSoundState(
                phase: BedtimeSoundPhase.idle, error: 'bed_sound_load_error');
          }
        }
      });

  void selectMinutes(int minutes) {
    if (!_loaded || state.busy || state.hasDeadline || state.stopFailed) return;
    BedtimeSoundSnapshot(minutes: minutes); // Validate public options.
    state = BedtimeSoundState(phase: BedtimeSoundPhase.idle, minutes: minutes);
  }

  Future<void> start() async {
    if (!_loaded ||
        state.busy ||
        state.stopFailed ||
        state.phase == BedtimeSoundPhase.playing) {
      return;
    }
    final previous = state;
    final version = ++_generation;
    state = BedtimeSoundState(
        phase: BedtimeSoundPhase.preparing,
        minutes: previous.minutes,
        endsAt: previous.endsAt);
    return _queue(() async {
      try {
        if (!await _canStart()) {
          if (_current(version)) {
            state = BedtimeSoundState(
                phase: previous.phase,
                minutes: previous.minutes,
                endsAt: previous.endsAt,
                error: 'bed_sound_timer_busy');
          }
          return;
        }
        if (!_current(version)) return;
        if (previous.endsAt != null && !previous.endsAt!.isAfter(_now())) {
          await _finish(ended: true);
          return;
        }
        await _engine.prepare(Duration(minutes: previous.minutes));
        if (!_current(version)) return;
        final deadline =
            previous.endsAt ?? _now().add(Duration(minutes: previous.minutes));
        if (!deadline.isAfter(_now())) {
          await _finish(ended: true);
          return;
        }
        // Commit the absolute deadline before any sound can start.
        await _store.save(
            BedtimeSoundSnapshot(minutes: previous.minutes, endsAt: deadline));
        if (!_current(version)) return;
        state = BedtimeSoundState(
            phase: BedtimeSoundPhase.preparing,
            minutes: previous.minutes,
            endsAt: deadline);
        await _engine.playUntil(deadline);
        if (!_current(version)) return;
        if (!deadline.isAfter(_now())) {
          await _finish(ended: true);
          return;
        }
        state = BedtimeSoundState(
            phase: BedtimeSoundPhase.playing,
            minutes: previous.minutes,
            endsAt: deadline);
      } catch (_) {
        if (!_current(version)) return;
        await _pauseNow('bed_sound_play_error');
      }
    });
  }

  Future<void> pause({String? reason}) {
    if (!mounted) return Future.value();
    ++_generation; // A late prepare/save result must never start playback.
    return _queue(() => _pauseNow(reason));
  }

  Future<void> _pauseNow(String? reason) async {
    try {
      await _engine.stop();
      if (!mounted) return;
      state = BedtimeSoundState(
          phase: state.endsAt == null
              ? BedtimeSoundPhase.idle
              : BedtimeSoundPhase.paused,
          minutes: state.minutes,
          endsAt: state.endsAt,
          error: reason);
      checkDeadline();
    } catch (_) {
      if (mounted) {
        state = BedtimeSoundState(
            phase: BedtimeSoundPhase.paused,
            minutes: state.minutes,
            endsAt: state.endsAt,
            error: 'bed_sound_stop_error',
            stopFailed: true);
      }
    }
  }

  Future<bool> stop({bool ended = false}) {
    if (!mounted) return Future.value(false);
    ++_generation;
    state = BedtimeSoundState(
        phase: BedtimeSoundPhase.stopping,
        minutes: state.minutes,
        endsAt: state.endsAt);
    return _queue(() => _finish(ended: ended));
  }

  Future<bool> _finish({required bool ended}) async {
    try {
      await _engine.stop();
    } catch (_) {
      if (mounted) {
        state = BedtimeSoundState(
            phase: BedtimeSoundPhase.paused,
            minutes: state.minutes,
            endsAt: state.endsAt,
            error: 'bed_sound_stop_error',
            stopFailed: true);
      }
      return false;
    }
    if (!mounted) return true;
    final minutes = state.minutes;
    String? error;
    if (_loaded) {
      try {
        await _store.save(BedtimeSoundSnapshot(minutes: minutes));
      } catch (_) {
        error = 'bed_sound_save_error';
      }
    }
    if (mounted) {
      state = BedtimeSoundState(
          phase: ended ? BedtimeSoundPhase.ended : BedtimeSoundPhase.idle,
          minutes: minutes,
          error: error);
    }
    return true;
  }

  void checkDeadline() {
    if (!mounted || state.busy || state.stopFailed) return;
    final end = state.endsAt;
    if (end != null && !end.isAfter(_now())) unawaited(stop(ended: true));
  }

  @override
  void dispose() {
    ++_generation;
    _ticker?.cancel();
    unawaited(_events.cancel());
    unawaited(_engine.dispose().catchError((Object _) {}));
    super.dispose();
  }
}

final bedtimeSoundEngineProvider = Provider.autoDispose<BedtimeSoundEngine>(
    (ref) => LocalBedtimeSoundEngine());
final bedtimeSoundStoreProvider = Provider((ref) => BedtimeSoundStore());
final bedtimeSoundCanStartProvider = Provider<Future<bool> Function()>((ref) =>
    () async => !await ref
        .read(timerControllerProvider.notifier)
        .hasUnfinishedExecution());

// A fresh controller/engine for each visit. Closing the page explicitly stops
// audio first; disposal is also a fallback for navigation/app teardown.
final bedtimeSoundControllerProvider = StateNotifierProvider.autoDispose<
    BedtimeSoundController, BedtimeSoundState>((ref) {
  final controller = BedtimeSoundController(
    engine: ref.watch(bedtimeSoundEngineProvider),
    store: ref.read(bedtimeSoundStoreProvider),
    canStart: ref.read(bedtimeSoundCanStartProvider),
  );
  final lifecycle = AppLifecycleListener(onResume: controller.checkDeadline);
  ref.onDispose(lifecycle.dispose);
  return controller;
});
