import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

/// These events describe audio only, never sleep or waking.
enum BedtimeSoundEvent { interrupted, completed, failed }

abstract class BedtimeSoundEngine {
  Stream<BedtimeSoundEvent> get events;
  Future<void> prepare(Duration duration);
  Future<void> playUntil(DateTime deadline);
  Future<void> stop();
  Future<void> dispose();
}

/// One bundled, internally synthesized rain loop. A finite native playlist is a
/// second bound on playback if Dart timers are suspended in the background.
class LocalBedtimeSoundEngine implements BedtimeSoundEngine {
  LocalBedtimeSoundEngine({
    AudioPlayer Function()? playerFactory,
    Future<AudioSession> Function()? session,
    DateTime Function()? now,
  })  : _playerFactory =
            playerFactory ?? (() => AudioPlayer(handleInterruptions: false)),
        _session = session ?? (() => AudioSession.instance),
        _now = now ?? DateTime.now;

  static const asset = 'assets/audio/app/rain_light_loop.wav';
  static const loopDuration = Duration(seconds: 8);
  final AudioPlayer Function() _playerFactory;
  final Future<AudioSession> Function() _session;
  final DateTime Function() _now;
  final _events = StreamController<BedtimeSoundEvent>.broadcast();
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  AudioPlayer? _player;
  Duration _duration = Duration.zero;
  int _generation = 0;
  bool _active = false;
  bool _disposed = false;

  @override
  Stream<BedtimeSoundEvent> get events => _events.stream;

  static AudioSource sourceFor(Duration duration) {
    if (duration <= Duration.zero || duration > const Duration(hours: 1)) {
      throw ArgumentError.value(duration, 'duration');
    }
    final whole = duration.inMicroseconds ~/ loopDuration.inMicroseconds;
    final tail = duration.inMicroseconds % loopDuration.inMicroseconds;
    return ConcatenatingAudioSource(children: [
      if (whole > 0)
        LoopingAudioSource(child: AudioSource.asset(asset), count: whole),
      if (tail > 0)
        ClippingAudioSource(
          child: AudioSource.asset(asset),
          end: Duration(microseconds: tail),
        ),
    ]);
  }

  Future<AudioPlayer> _initialize() async {
    if (_player != null) return _player!;
    final session = await _session();
    if (_disposed) throw StateError('Disposed');
    await session.configure(const AudioSessionConfiguration.music());
    if (_disposed) throw StateError('Disposed');
    final player = _player = _playerFactory();
    // No automatic resume after phone calls, audio focus changes, or unplugging
    // headphones. The original deadline still applies to an explicit resume.
    _subscriptions.add(session.interruptionEventStream.listen((event) {
      if (event.begin && _active) _interrupt();
    }));
    _subscriptions.add(session.becomingNoisyEventStream.listen((_) {
      if (_active) _interrupt();
    }));
    _subscriptions.add(player.playbackEventStream.listen((_) {},
        onError: (Object _, StackTrace __) => _reportFailure()));
    _subscriptions.add(player.playerStateStream.listen((state) {
      if (_active && state.processingState == ProcessingState.completed) {
        _active = false;
        _events.add(BedtimeSoundEvent.completed);
      }
    }, onError: (Object _, StackTrace __) => _reportFailure()));
    return player;
  }

  void _reportFailure() {
    if (_disposed || !_active) return;
    _active = false;
    _events.add(BedtimeSoundEvent.failed);
  }

  void _interrupt() {
    _active = false;
    // Stop immediately, in addition to notifying the controller to update UI.
    unawaited(stop().catchError((Object _) {
      if (!_disposed) _events.add(BedtimeSoundEvent.failed);
    }));
    _events.add(BedtimeSoundEvent.interrupted);
  }

  @override
  Future<void> prepare(Duration duration) async {
    final source = sourceFor(duration);
    final generation = ++_generation;
    _active = false;
    final player = await _initialize();
    if (_disposed || generation != _generation) return;
    await player.setLoopMode(LoopMode.off);
    await player.setVolume(0.3);
    await player.setAudioSource(source);
    if (_disposed || generation != _generation) return;
    _duration = duration;
  }

  @override
  Future<void> playUntil(DateTime deadline) async {
    final player = _player;
    if (_disposed || player == null) throw StateError('Audio not prepared');
    final generation = _generation;
    final remaining = deadline.difference(_now());
    if (remaining <= Duration.zero) return;
    final elapsed = (_duration - remaining)
        .inMicroseconds
        .clamp(0, _duration.inMicroseconds);
    final index = elapsed ~/ loopDuration.inMicroseconds;
    final position =
        Duration(microseconds: elapsed % loopDuration.inMicroseconds);
    await player.seek(position, index: index);
    if (_disposed || generation != _generation || !deadline.isAfter(_now())) {
      return;
    }
    _active = true;
    // play() completes when playback ENDS, not when it starts.
    unawaited(player.play().catchError((Object _) {
      if (!_disposed && generation == _generation) {
        _reportFailure();
      }
    }));
  }

  @override
  Future<void> stop() async {
    _generation++;
    _active = false;
    await _player?.stop();
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _generation++;
    _active = false;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _player?.dispose();
    await _events.close();
  }
}
