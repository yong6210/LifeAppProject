part of 'timer_page.dart';

class _FocusPresetOption {
  const _FocusPresetOption({required this.label, required this.minutes});

  final String label;
  final int minutes;
}

class _FocusPresetChips extends ConsumerWidget {
  const _FocusPresetChips({required this.settings});

  final Settings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final controller = ref.read(timerControllerProvider.notifier);
    final options = <_FocusPresetOption>[
      for (final preset in settings.presets)
        if (preset.mode == 'focus')
          _FocusPresetOption(
            label: preset.name,
            minutes: preset.durationMinutes,
          ),
    ];
    if (options.isEmpty) {
      options.addAll([
        _FocusPresetOption(
          label: l10n.tr('timer_focus_quick_preset_25'),
          minutes: 25,
        ),
        _FocusPresetOption(
          label: l10n.tr('timer_focus_quick_preset_45'),
          minutes: 45,
        ),
        _FocusPresetOption(
          label: l10n.tr('timer_focus_quick_preset_90'),
          minutes: 90,
        ),
      ]);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.tr('timer_focus_quick_routine_title'),
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: options.map((option) {
            return FilledButton.tonal(
              onPressed: () async {
                AnalyticsService.logEvent('focus_quick_preset_start', {
                  'minutes': option.minutes,
                  'label': option.label,
                });
                await controller.selectMode('focus');
                final current = ref.read(timerControllerProvider);
                if (!current.isRunning) {
                  await controller.toggleStartStop();
                }
              },
              child: Text(option.label),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _WorkoutLightPresetChips extends ConsumerWidget {
  const _WorkoutLightPresetChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;
    final controller = ref.read(timerControllerProvider.notifier);
    final state = ref.watch(timerControllerProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.tr('timer_workout_light_section_title'),
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.tr('timer_workout_light_section_subtitle'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth;
            final double cardWidth =
                maxWidth > 560 ? math.min(320.0, maxWidth / 2 - 12) : maxWidth;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: workoutLightPresets.map((preset) {
                final selected = state.workoutPresetId == preset.id;
                final cardColor =
                    selected ? colorScheme.primaryContainer : theme.cardColor;
                final onCardColor = selected
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSurface;
                final subtitleColor = selected
                    ? colorScheme.onPrimaryContainer.withValues(alpha: 0.85)
                    : colorScheme.onSurfaceVariant;
                final accentColor = selected
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.primary;

                return ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: cardWidth,
                    minWidth: math.min(cardWidth, 220.0),
                  ),
                  child: GlassCard(
                    backgroundOpacity: 1,
                    borderRadius: 16,
                    gradient: LinearGradient(
                      colors: [
                        cardColor,
                        cardColor.withValues(alpha: selected ? 0.92 : 0.98),
                      ],
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        AnalyticsService.logEvent(
                          'workout_light_preset_start',
                          {'preset_id': preset.id},
                        );
                        if (!await controller
                            .startWorkoutLightPreset(preset.id)) {
                          if (context.mounted) {
                            showAppMessageSnackBar(context,
                                context.l10n.tr('workout_existing_execution'));
                          }
                          return;
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.tr(preset.labelKey),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: onCardColor,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              l10n.tr(preset.descriptionKey, {
                                'minutes': '${preset.totalMinutes}',
                              }),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: subtitleColor,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.timer_outlined,
                                  size: 16,
                                  color: accentColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  l10n.tr('timer_workout_light_minutes', {
                                    'minutes': '${preset.totalMinutes}',
                                  }),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: accentColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

String _sleepPresetLabel(AppLocalizations l10n, String id) {
  final key = 'timer_sleep_preset_$id';
  final value = l10n.tr(key);
  return value == key ? id : value;
}

String _sleepPresetDescription(AppLocalizations l10n, String id) {
  final key = 'timer_sleep_preset_${id}_desc';
  final value = l10n.tr(key);
  return value == key ? '' : value;
}

String _sleepLayerLabel(AppLocalizations l10n, String id) {
  switch (id) {
    case 'white_noise':
      return l10n.tr('timer_sleep_noise_white');
    case 'pink_noise':
      return l10n.tr('timer_sleep_noise_pink');
    case 'brown_noise':
      return l10n.tr('timer_sleep_noise_brown');
    case 'rain_light':
      return l10n.tr('timer_sleep_noise_rain_light');
    case 'rain_heavy':
      return l10n.tr('timer_sleep_noise_rain_heavy');
    case 'forest_birds':
      return l10n.tr('timer_sleep_noise_forest_birds');
    case 'ocean_waves':
      return l10n.tr('timer_sleep_noise_ocean_waves');
    case 'fireplace_cozy':
      return l10n.tr('timer_sleep_noise_fireplace');
    default:
      return id;
  }
}

String _describePresetLayers(AppLocalizations l10n, SleepSoundPreset preset) {
  return preset.layers.entries
      .where((entry) => entry.value > 0)
      .map(
        (entry) =>
            '${_sleepLayerLabel(l10n, entry.key)} ${(entry.value * 100).round()}%',
      )
      .join(' • ');
}

String _formatTime(int seconds) {
  final minutesPart = (seconds ~/ 60).toString().padLeft(2, '0');
  final secondsPart = (seconds % 60).toString().padLeft(2, '0');
  return '$minutesPart:$secondsPart';
}

String _segmentTypeLabel(String type, AppLocalizations l10n) {
  switch (type) {
    case 'focus':
      return l10n.tr('session_type_focus');
    case 'rest':
      return l10n.tr('session_type_rest');
    case 'workout':
      return l10n.tr('session_type_workout');
    case 'sleep':
      return l10n.tr('session_type_sleep');
    default:
      return type;
  }
}
