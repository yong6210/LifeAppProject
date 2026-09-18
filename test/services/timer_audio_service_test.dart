import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:life_app/services/audio/timer_audio_service.dart';

class _LoopingPlayer extends Fake implements AudioPlayer {
  final ended = Completer<void>();
  bool started = false;
  bool stopped = false;
  AudioSource? source;
  @override
  bool get playing => started && !stopped;
  @override
  AudioSource? get audioSource => source;
  @override
  Future<void> play() {
    started = true;
    return ended.future;
  }

  @override
  Future<Duration?> setAudioSource(AudioSource source,
      {bool preload = true,
      int? initialIndex,
      Duration? initialPosition}) async {
    this.source = source;
    return const Duration(seconds: 1);
  }

  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> setLoopMode(LoopMode mode) async {}
  @override
  Future<void> stop() async {
    stopped = true;
    if (!ended.isCompleted) ended.complete();
  }

  @override
  Future<void> pause() => stop();
  @override
  Future<void> dispose() => stop();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory cache;
  setUp(() async {
    cache = await Directory.systemTemp.createTemp('timer_audio_qa_');
  });
  tearDown(() async => cache.delete(recursive: true));

  test('looping tone does not hold timer start until audio stops', () async {
    final player = _LoopingPlayer();
    final audio = TimerAudioService(
        playerFactory: () => player, temporaryDirectory: () async => cache);
    addTearDown(audio.dispose);
    await audio
        .setEnabled(true, profile: 'focus')
        .timeout(const Duration(seconds: 2));
    expect(player.started, isTrue);
    expect(player.ended.isCompleted, isFalse);
    final uri = (player.source as UriAudioSource).uri;
    expect(uri.scheme, 'file');
    expect((await File.fromUri(uri).readAsBytes()).take(4), 'RIFF'.codeUnits);
    await audio.setEnabled(false);
    expect(player.stopped, isTrue);
  });

  test('every mixer layer starts without waiting for the first loop to finish',
      () async {
    final players = <_LoopingPlayer>[];
    final audio = TimerAudioService(
        temporaryDirectory: () async => cache,
        playerFactory: () {
          final player = _LoopingPlayer();
          players.add(player);
          return player;
        });
    addTearDown(audio.dispose);
    await audio.configureSleepAmbience(
        white: 0.2, pink: 0.3, brown: 0.4, presetId: 'custom_mix');
    await audio
        .setEnabled(true, profile: 'sleep')
        .timeout(const Duration(seconds: 2));
    expect(players, hasLength(4));
    expect(players.skip(1).every((p) => p.started && !p.ended.isCompleted),
        isTrue);
    await audio.setEnabled(false);
    expect(players.every((p) => p.stopped), isTrue);
  });

  test('late playback errors are handled and audio can still be stopped',
      () async {
    final player = _LoopingPlayer();
    final audio = TimerAudioService(
        playerFactory: () => player, temporaryDirectory: () async => cache);
    addTearDown(audio.dispose);
    await audio
        .setEnabled(true, profile: 'focus')
        .timeout(const Duration(seconds: 2));
    player.ended.completeError(StateError('synthetic playback failure'));
    await Future<void>.delayed(Duration.zero);
    await audio.setEnabled(false);
    expect(player.stopped, isTrue);
  });
}
