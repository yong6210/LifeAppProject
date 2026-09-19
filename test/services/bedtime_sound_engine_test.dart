import 'dart:async';
import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:life_app/services/audio/bedtime_sound_engine.dart';

class _Session extends Fake implements AudioSession {
  final interruptions =
      StreamController<AudioInterruptionEvent>.broadcast(sync: true);
  final noisy = StreamController<void>.broadcast(sync: true);
  @override
  Stream<AudioInterruptionEvent> get interruptionEventStream =>
      interruptions.stream;
  @override
  Stream<void> get becomingNoisyEventStream => noisy.stream;
  @override
  Future<void> configure(AudioSessionConfiguration configuration) async {}
}

class _Player extends Fake implements AudioPlayer {
  final states = StreamController<PlayerState>.broadcast(sync: true);
  final ended = Completer<void>();
  final playback = StreamController<PlaybackEvent>.broadcast(sync: true);
  @override
  Stream<PlaybackEvent> get playbackEventStream => playback.stream;
  AudioSource? source;
  @override
  LoopMode loopMode = LoopMode.all;
  int starts = 0;
  int stops = 0;
  Duration? seekPosition;
  int? seekIndex;
  @override
  Stream<PlayerState> get playerStateStream => states.stream;
  @override
  Future<Duration?> setAudioSource(AudioSource source,
      {bool preload = true,
      int? initialIndex,
      Duration? initialPosition}) async {
    this.source = source;
    return const Duration(seconds: 8);
  }

  @override
  Future<void> setLoopMode(LoopMode mode) async {
    loopMode = mode;
  }

  @override
  Future<void> setVolume(double value) async {}
  @override
  Future<void> seek(Duration? position, {int? index}) async {
    seekPosition = position;
    seekIndex = index;
  }

  @override
  Future<void> play() {
    starts++;
    return ended.future;
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> dispose() async {
    if (!ended.isCompleted) ended.complete();
    await states.close();
    await playback.close();
  }
}

void main() {
  test(
      'finite playlist matches 15, 30, 60 minute limits without infinite looping',
      () {
    for (final minutes in [15, 30, 60]) {
      final source =
          LocalBedtimeSoundEngine.sourceFor(Duration(minutes: minutes))
              as ConcatenatingAudioSource;
      final loop = source.children.first as LoopingAudioSource;
      final total = loop.count * 8 +
          (source.children.length > 1
              ? (source.children.last as ClippingAudioSource).end!.inSeconds
              : 0);
      expect(total, minutes * 60);
      expect((loop.child as UriAudioSource).uri.path,
          '/${LocalBedtimeSoundEngine.asset}');
    }
  });
  test(
      'resume seeks to remaining native audio and play future does not block controls',
      () async {
    final player = _Player();
    final session = _Session();
    final now = DateTime.utc(2026, 9, 19);
    final engine = LocalBedtimeSoundEngine(
        playerFactory: () => player,
        session: () async => session,
        now: () => now);
    addTearDown(engine.dispose);
    await engine.prepare(const Duration(minutes: 30));
    await engine
        .playUntil(now.add(const Duration(seconds: 5)))
        .timeout(const Duration(seconds: 1));
    expect(player.loopMode, LoopMode.off);
    expect(player.seekIndex, 224);
    expect(player.seekPosition, const Duration(seconds: 3));
    expect(player.starts, 1);
    expect(player.ended.isCompleted, isFalse);
  });
  test(
      'native event stream errors are surfaced even with an unfinished play future',
      () async {
    final player = _Player();
    final session = _Session();
    final now = DateTime.utc(2026, 9, 19);
    final engine = LocalBedtimeSoundEngine(
        playerFactory: () => player,
        session: () async => session,
        now: () => now);
    addTearDown(engine.dispose);
    final events = <BedtimeSoundEvent>[];
    final subscription = engine.events.listen(events.add);
    addTearDown(subscription.cancel);
    await engine.prepare(const Duration(minutes: 15));
    await engine.playUntil(now.add(const Duration(minutes: 15)));
    player.playback.addError(StateError('decoder'));
    await Future<void>.delayed(Duration.zero);
    expect(events, [BedtimeSoundEvent.failed]);
    expect(player.ended.isCompleted, isFalse);
    await engine.stop();
  });
  test('expired deadline never calls play', () async {
    final player = _Player();
    final session = _Session();
    final now = DateTime.utc(2026, 9, 19);
    final engine = LocalBedtimeSoundEngine(
        playerFactory: () => player,
        session: () async => session,
        now: () => now);
    addTearDown(engine.dispose);
    await engine.prepare(const Duration(minutes: 15));
    await engine.playUntil(now);
    expect(player.starts, 0);
  });
  test(
      'headphone removal stops immediately and interruption end cannot restart',
      () async {
    final player = _Player();
    final session = _Session();
    final now = DateTime.utc(2026, 9, 19);
    final engine = LocalBedtimeSoundEngine(
        playerFactory: () => player,
        session: () async => session,
        now: () => now);
    addTearDown(engine.dispose);
    final events = <BedtimeSoundEvent>[];
    final subscription = engine.events.listen(events.add);
    addTearDown(subscription.cancel);
    await engine.prepare(const Duration(minutes: 15));
    await engine.playUntil(now.add(const Duration(minutes: 15)));
    session.noisy.add(null);
    session.interruptions
        .add(AudioInterruptionEvent(false, AudioInterruptionType.pause));
    await Future<void>.delayed(Duration.zero);
    expect(player.stops, 1);
    expect(player.starts, 1);
    expect(events, [BedtimeSoundEvent.interrupted]);
  });
  test('asynchronous play future errors reach the controller', () async {
    final player = _Player();
    final session = _Session();
    final now = DateTime.utc(2026, 9, 19);
    final engine = LocalBedtimeSoundEngine(
        playerFactory: () => player,
        session: () async => session,
        now: () => now);
    addTearDown(engine.dispose);
    final events = <BedtimeSoundEvent>[];
    final subscription = engine.events.listen(events.add);
    addTearDown(subscription.cancel);
    await engine.prepare(const Duration(minutes: 15));
    await engine.playUntil(now.add(const Duration(minutes: 15)));
    player.ended.completeError(StateError('playback'));
    await Future<void>.delayed(Duration.zero);
    expect(events, [BedtimeSoundEvent.failed]);
    await engine.stop();
  });
}
