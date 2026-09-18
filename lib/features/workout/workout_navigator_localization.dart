import 'package:life_app/features/workout/models/workout_navigator_models.dart';
import 'package:life_app/l10n/app_localizations.dart';

WorkoutNavigatorRoute localizeWorkoutNavigatorRoute(
  WorkoutNavigatorRoute route,
  AppLocalizations l10n,
) {
  final id = route.id;
  final isDynamic = id.startsWith('dynamic_');
  final segments = <WorkoutNavigatorSegment>[
    for (var index = 0; index < route.segments.length; index++)
      WorkoutNavigatorSegment(
        startOffset: route.segments[index].startOffset,
        endOffset: route.segments[index].endOffset,
        focus: _trOrFallback(
          l10n,
          isDynamic
              ? 'workout_route_dynamic_segment_${index + 1}_focus'
              : 'workout_route_${id}_segment_${index + 1}_focus',
          route.segments[index].focus,
        ),
        cue: _trOrFallback(
          l10n,
          isDynamic
              ? 'workout_route_dynamic_segment_${index + 1}_cue'
              : 'workout_route_${id}_segment_${index + 1}_cue',
          route.segments[index].cue,
        ),
      ),
  ];

  final voiceCues = <WorkoutNavigatorCue>[
    for (var index = 0; index < route.voiceCues.length; index++)
      WorkoutNavigatorCue(
        offset: route.voiceCues[index].offset,
        message: _trOrFallback(
          l10n,
          isDynamic
              ? 'workout_route_dynamic_voice_${index + 1}'
              : 'workout_route_${id}_voice_${index + 1}',
          route.voiceCues[index].message,
        ),
      ),
  ];

  final dynamicTitle = _trWithParamsOrFallback(
    l10n,
    'workout_route_dynamic_title',
    {
      'intensity': _dynamicIntensityLabel(l10n, route.intensity),
      'discipline': _dynamicDisciplineLabel(l10n, route.discipline),
    },
    route.title,
  );
  final dynamicDescription = _trWithParamsOrFallback(
    l10n,
    'workout_route_dynamic_description',
    {
      'distance': route.distanceKm.toStringAsFixed(1),
      'minutes': route.estimatedMinutes.round().toString(),
    },
    route.description,
  );

  return WorkoutNavigatorRoute(
    id: route.id,
    title: isDynamic
        ? dynamicTitle
        : _trOrFallback(l10n, 'workout_route_${id}_title', route.title),
    description: isDynamic
        ? dynamicDescription
        : _trOrFallback(
            l10n,
            'workout_route_${id}_description',
            route.description,
          ),
    discipline: route.discipline,
    intensity: route.intensity,
    distanceKm: route.distanceKm,
    estimatedMinutes: route.estimatedMinutes,
    mapAssetPath: route.mapAssetPath,
    segments: segments,
    voiceCues: voiceCues,
    offlineSummary: isDynamic
        ? _trOrFallback(
            l10n,
            'workout_route_dynamic_offline_summary',
            route.offlineSummary,
          )
        : _trOrFallback(
            l10n,
            'workout_route_${id}_offline_summary',
            route.offlineSummary,
          ),
  );
}

String? localizedWorkoutRouteLabelFromId(
    String routeId, AppLocalizations l10n) {
  if (!routeId.startsWith('dynamic_')) {
    return null;
  }
  final parts = routeId.split('_');
  if (parts.length < 3) {
    return null;
  }
  final discipline = _disciplineFromName(parts[1]);
  final intensity = _intensityFromName(parts[2]);
  if (discipline == null || intensity == null) {
    return null;
  }
  return _trWithParamsOrFallback(
    l10n,
    'workout_route_dynamic_title',
    {
      'intensity': _dynamicIntensityLabel(l10n, intensity),
      'discipline': _dynamicDisciplineLabel(l10n, discipline),
    },
    routeId,
  );
}

List<String> localizedWorkoutNavigatorTips(
  WorkoutNavigatorRoute route,
  AppLocalizations l10n,
) {
  final pacing = switch (route.intensity) {
    WorkoutIntensity.light => _trOrFallback(
        l10n,
        'workout_route_tip_pacing_light',
        'Keep your heart rate low and focus on smooth breathing.',
      ),
    WorkoutIntensity.moderate => _trOrFallback(
        l10n,
        'workout_route_tip_pacing_moderate',
        'Aim for sustainable effort—breathing harder but still able to talk.',
      ),
    WorkoutIntensity.vigorous => _trOrFallback(
        l10n,
        'workout_route_tip_pacing_vigorous',
        'Use intervals: short surges followed by controlled recovery sections.',
      ),
  };

  final hydration = _trOrFallback(
    l10n,
    'workout_route_tip_hydrate',
    'Hydrate before starting. Bring a small bottle if you expect warmer weather.',
  );
  final mapAwareTip = route.mapAssetPath != null
      ? _trOrFallback(
          l10n,
          'workout_route_tip_map_preview',
          'Preview the map image before you head out so you recognise key turns.',
        )
      : _trOrFallback(
          l10n,
          'workout_route_tip_landmarks',
          'Decide on your loop in advance; note landmarks to keep track of distance.',
        );
  return [pacing, hydration, mapAwareTip];
}

String _trOrFallback(AppLocalizations l10n, String key, String fallback) {
  final translated = l10n.tr(key);
  return translated == key ? fallback : translated;
}

String _trWithParamsOrFallback(
  AppLocalizations l10n,
  String key,
  Map<String, String> params,
  String fallback,
) {
  final translated = l10n.tr(key, params);
  return translated == key ? fallback : translated;
}

String _dynamicIntensityLabel(
    AppLocalizations l10n, WorkoutIntensity intensity) {
  return switch (intensity) {
    WorkoutIntensity.light => _trOrFallback(
        l10n,
        'workout_route_dynamic_intensity_light',
        'Easy',
      ),
    WorkoutIntensity.moderate => _trOrFallback(
        l10n,
        'workout_route_dynamic_intensity_moderate',
        'Steady',
      ),
    WorkoutIntensity.vigorous => _trOrFallback(
        l10n,
        'workout_route_dynamic_intensity_vigorous',
        'Power',
      ),
  };
}

String _dynamicDisciplineLabel(
  AppLocalizations l10n,
  WorkoutDiscipline discipline,
) {
  return switch (discipline) {
    WorkoutDiscipline.running => _trOrFallback(
        l10n,
        'workout_route_dynamic_discipline_running',
        'Neighborhood Run',
      ),
    WorkoutDiscipline.cycling => _trOrFallback(
        l10n,
        'workout_route_dynamic_discipline_cycling',
        'City Ride',
      ),
  };
}

WorkoutDiscipline? _disciplineFromName(String raw) {
  return switch (raw) {
    'running' => WorkoutDiscipline.running,
    'cycling' => WorkoutDiscipline.cycling,
    _ => null,
  };
}

WorkoutIntensity? _intensityFromName(String raw) {
  return switch (raw) {
    'light' => WorkoutIntensity.light,
    'moderate' => WorkoutIntensity.moderate,
    'vigorous' => WorkoutIntensity.vigorous,
    _ => null,
  };
}
