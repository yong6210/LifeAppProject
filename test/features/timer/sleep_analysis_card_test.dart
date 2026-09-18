import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/timer/widgets/sleep_analysis_result_card.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/sleep_analysis_providers.dart';
import 'package:life_app/services/audio/sleep_sound_analyzer.dart';

late AppLocalizations _testLocalizations;

class _TestAppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _TestAppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(_testLocalizations);

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) =>
      false;
}

// A helper to pump the widget with necessary providers.
Future<void> pumpSleepCard(
  WidgetTester tester,
  Override summaryOverride,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [summaryOverride],
      child: const MaterialApp(
        localizationsDelegates: [
          _TestAppLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SleepAnalysisResultCard(),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    _testLocalizations = await AppLocalizations.load(const Locale('en'));
  });

  group('SleepAnalysisResultCard', () {
    testWidgets('shows loading indicator when provider is loading',
        (tester) async {
      final completer = Completer<SleepSoundSummary?>();
      addTearDown(() {
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      });
      await pumpSleepCard(
        tester,
        latestSleepSoundSummaryProvider.overrideWith(
          (ref) => completer.future,
        ),
      );
      // Pump a short duration to show the loading indicator
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows error message when provider has error', (tester) async {
      final error = Exception('Failed to load');
      await pumpSleepCard(
        tester,
        latestSleepSoundSummaryProvider
            .overrideWith((ref) => Future.error(error)),
      );
      await tester.pumpAndSettle(); // Settle the future
      expect(find.textContaining('Error:'), findsOneWidget);
    });

    testWidgets('shows no data message when summary is null', (tester) async {
      await pumpSleepCard(
        tester,
        latestSleepSoundSummaryProvider
            .overrideWith((ref) => Future.value(null)),
      );
      await tester.pumpAndSettle(); // Settle the future
      expect(find.textContaining('No sound samples'), findsOneWidget);
      expect(
        find.textContaining(
            _testLocalizations.tr('sleep_analysis_no_data_body')),
        findsOneWidget,
      );
    });

    testWidgets('empty recording does not produce a sound rating',
        (tester) async {
      await pumpSleepCard(
          tester,
          latestSleepSoundSummaryProvider.overrideWith(
            (ref) async => SleepSoundSummary(
                recordingPath: null,
                duration: const Duration(hours: 8),
                averageAmplitude: 0,
                maxAmplitude: 0,
                loudEventCount: 0,
                sampleCount: 0,
                restfulSampleRatio: 1),
          ));
      await tester.pumpAndSettle();
      expect(find.textContaining('No sound samples'), findsOneWidget);
      expect(find.text('Mostly quiet samples'), findsNothing);
    });

    testWidgets('shows restful state correctly', (tester) async {
      final summary = SleepSoundSummary(
        recordingPath: null,
        duration: const Duration(hours: 8),
        averageAmplitude: 0.1,
        maxAmplitude: 0.2,
        loudEventCount: 2,
        sampleCount: 100,
        restfulSampleRatio: 0.8,
      );

      await pumpSleepCard(
        tester,
        latestSleepSoundSummaryProvider
            .overrideWith((ref) => Future.value(summary)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mostly quiet samples'), findsOneWidget);
      expect(find.byIcon(Icons.volume_down_outlined), findsOneWidget);
      expect(find.textContaining('80% of recorded samples'), findsOneWidget);
      expect(find.textContaining('2 loud events'), findsOneWidget);
      expect(
          find.textContaining('do not measure sleep duration'), findsOneWidget);
      expect(find.textContaining('384'), findsNothing);
      await tester.tap(find.text('Mostly quiet samples'));
      await tester.pumpAndSettle();
      expect(find.text('Sound recording details'), findsOneWidget);
      expect(find.text('Recording session duration'), findsOneWidget);
      expect(find.text('Quiet-sample time estimate'), findsNothing);
    });

    testWidgets('shows moderate state correctly', (tester) async {
      final summary = SleepSoundSummary(
        recordingPath: null,
        duration: const Duration(hours: 8),
        averageAmplitude: 0.2,
        maxAmplitude: 0.5,
        loudEventCount: 6,
        sampleCount: 100,
        restfulSampleRatio: 0.6,
      );

      await pumpSleepCard(
        tester,
        latestSleepSoundSummaryProvider
            .overrideWith((ref) => Future.value(summary)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Some louder samples'), findsOneWidget);
      expect(find.byIcon(Icons.graphic_eq), findsOneWidget);
    });

    testWidgets('shows disrupted state correctly', (tester) async {
      final summary = SleepSoundSummary(
        recordingPath: null,
        duration: const Duration(hours: 8),
        averageAmplitude: 0.4,
        maxAmplitude: 0.8,
        loudEventCount: 10,
        sampleCount: 100,
        restfulSampleRatio: 0.4,
      );

      await pumpSleepCard(
        tester,
        latestSleepSoundSummaryProvider
            .overrideWith((ref) => Future.value(summary)),
      );
      await tester.pumpAndSettle();

      expect(find.text('More louder samples'), findsOneWidget);
      expect(find.byIcon(Icons.volume_up_outlined), findsOneWidget);
    });
  });
}
