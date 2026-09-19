import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/features/sleep/bedtime_sound_controller.dart';
import 'package:life_app/features/sleep/bedtime_sound_store.dart';
import 'package:life_app/services/audio/bedtime_sound_engine.dart';

class _NamespacedPreferences extends Fake implements SharedPreferences {
  _NamespacedPreferences(this.inner, this.prefix);
  final SharedPreferences inner;
  final String prefix;
  @override
  String? getString(String key) => inner.getString('$prefix$key');
  @override
  Future<bool> setString(String key, String value) =>
      inner.setString('$prefix$key', value);
}

// Real just_audio/audio_session, bundled asset, and native preferences.
// Only the wall clock and unfinished-timer guard are injected. No user data,
// notifications, microphone permissions, or external sources are used.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native finite rain, pause, deadline resume and stop',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: Center(child: Text('Bedtime audio QA')))));
    final prefs = await SharedPreferences.getInstance();
    final prefix = 'bedtime_sound_qa_${DateTime.now().microsecondsSinceEpoch}_';
    final store = BedtimeSoundStore(
        preferences: () async => _NamespacedPreferences(prefs, prefix));
    var offset = Duration.zero;
    DateTime now() => DateTime.now().add(offset);
    late AudioPlayer player;
    final engine = LocalBedtimeSoundEngine(
        now: now,
        playerFactory: () => player = AudioPlayer(handleInterruptions: false));
    final controller = BedtimeSoundController(
        engine: engine,
        store: store,
        canStart: () async => true,
        now: now,
        tick: false);
    try {
      await controller.ready;
      controller.selectMinutes(15);
      await controller.start().timeout(const Duration(seconds: 30));
      expect(controller.state.phase, BedtimeSoundPhase.playing);
      expect(player.playing, isTrue);
      expect(player.loopMode, LoopMode.off);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(player.position, greaterThan(Duration.zero));
      final deadline = controller.state.endsAt;
      await controller.pause();
      expect(player.playing, isFalse);
      expect(controller.state.endsAt, deadline);
      debugPrint(
          'BEDTIME_NATIVE: real rain progressed; pause kept original deadline');

      // Skip to the final two seconds of the actual 15-minute native playlist.
      // With no controller ticker, only native completion can finish this run.
      offset =
          deadline!.difference(DateTime.now()) - const Duration(seconds: 2);
      final completed = Completer<void>();
      final remove = controller.addListener((state) {
        if (state.phase == BedtimeSoundPhase.ended && !completed.isCompleted) {
          completed.complete();
        }
      });
      await controller.start().timeout(const Duration(seconds: 30));
      expect(controller.state.endsAt, deadline);
      await completed.future.timeout(const Duration(seconds: 15));
      remove();
      expect(player.playing, isFalse);
      expect((await store.load()).endsAt, isNull);
      debugPrint(
          'BEDTIME_NATIVE: finite playlist completed without Dart deadline timer');

      for (final minutes in [30, 60]) {
        controller.selectMinutes(minutes);
        await controller.start().timeout(const Duration(seconds: 30));
        expect(player.playing, isTrue);
        expect(await controller.stop(), isTrue);
        expect(player.playing, isFalse);
        expect((await store.load()).minutes, minutes);
        debugPrint(
            'BEDTIME_NATIVE: $minutes-minute finite source loaded, played, stopped');
      }
    } finally {
      controller.dispose();
      await prefs.remove('$prefix${BedtimeSoundStore.key}');
    }
  });
}
