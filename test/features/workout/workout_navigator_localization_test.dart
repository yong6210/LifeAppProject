import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/workout/data/workout_routes.dart';
import 'package:life_app/features/workout/models/workout_navigator_models.dart';
import 'package:life_app/features/workout/workout_navigator_localization.dart';
import 'package:life_app/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('localizes predefined route content in Korean', () async {
    final l10n = await AppLocalizations.load(const Locale('ko'));
    final source = workoutNavigatorRoutes.firstWhere(
      (route) => route.id == 'run_park_loop',
    );

    final localized = localizeWorkoutNavigatorRoute(source, l10n);

    expect(localized.title, '공원 루프 (5 km)');
    expect(localized.description, contains('평탄한 포장 루프'));
    expect(localized.segments.first.focus, '워밍업');
    expect(localized.voiceCues.first.message, contains('안정 페이스'));
    expect(localized.offlineSummary, contains('20분 동안'));
  });

  test('localizes dynamic fallback route content in Korean', () async {
    final l10n = await AppLocalizations.load(const Locale('ko'));
    const source = WorkoutNavigatorRoute(
      id: 'dynamic_running_moderate',
      title: 'Steady Neighborhood Run',
      description:
          'Stay at a comfortable pace for 5.0 km. Adjust speed if breathing feels strained.',
      discipline: WorkoutDiscipline.running,
      intensity: WorkoutIntensity.moderate,
      distanceKm: 5.0,
      estimatedMinutes: 35.0,
      offlineSummary:
          '- Warm up for 3 minutes.\n- Hold your target effort through the middle of the session.\n- Finish with a short cooldown walk or spin.',
      segments: [
        WorkoutNavigatorSegment(
          startOffset: Duration.zero,
          endOffset: Duration(minutes: 3),
          focus: 'Warm-up',
          cue: 'Keep the opening minutes relaxed and let breathing settle.',
        ),
        WorkoutNavigatorSegment(
          startOffset: Duration(minutes: 3),
          endOffset: Duration(minutes: 35),
          focus: 'Main effort',
          cue:
              'Stay within sustainable effort. Adjust pace if breathing spikes.',
        ),
        WorkoutNavigatorSegment(
          startOffset: Duration(minutes: 33),
          endOffset: Duration(minutes: 35),
          focus: 'Cooldown',
          cue: 'Ease off the effort and finish with light breathing work.',
        ),
      ],
      voiceCues: [
        WorkoutNavigatorCue(
          offset: Duration(minutes: 3),
          message: 'Move into your main effort; keep shoulders relaxed.',
        ),
        WorkoutNavigatorCue(
          offset: Duration(minutes: 17),
          message: 'Final minutes-focus on smooth form before cooling down.',
        ),
      ],
    );

    final localized = localizeWorkoutNavigatorRoute(source, l10n);

    expect(localized.title, '안정 동네 러닝');
    expect(localized.description, contains('약 35분'));
    expect(localized.description, contains('5.0km'));
    expect(localized.segments.first.focus, '워밍업');
    expect(localized.voiceCues.first.message, contains('메인 구간'));
    expect(localized.offlineSummary, contains('3분간 워밍업'));
  });

  test('builds localized label from dynamic route id', () async {
    final l10n = await AppLocalizations.load(const Locale('ko'));
    final label = localizedWorkoutRouteLabelFromId(
      'dynamic_running_moderate',
      l10n,
    );

    expect(label, '안정 동네 러닝');
    expect(localizedWorkoutRouteLabelFromId('run_park_loop', l10n), isNull);
    expect(localizedWorkoutRouteLabelFromId('dynamic_unknown_x', l10n), isNull);
  });
}
