import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/workout/workout_light_presets.dart';
import 'package:life_app/features/workout/models/workout_navigator_models.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/session_providers.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';

part 'figma_workout_tab_sections.dart';

/// Helper to get emoji and estimated calories for workout presets
class WorkoutPresetUI {
  static String getEmoji(WorkoutLightPreset preset) {
    switch (preset.discipline) {
      case WorkoutDiscipline.running:
        switch (preset.intensity) {
          case WorkoutIntensity.light:
            return '🏃';
          case WorkoutIntensity.moderate:
            return '🏃‍♂️';
          case WorkoutIntensity.vigorous:
            return '⚡';
        }
      case WorkoutDiscipline.cycling:
        switch (preset.intensity) {
          case WorkoutIntensity.light:
            return '🚴';
          case WorkoutIntensity.moderate:
            return '🚴‍♂️';
          case WorkoutIntensity.vigorous:
            return '🔥';
        }
    }
  }

  static int getEstimatedCalories(WorkoutLightPreset preset) {
    // Rough estimates: light=5 cal/min, moderate=7 cal/min, vigorous=10 cal/min
    switch (preset.intensity) {
      case WorkoutIntensity.light:
        return preset.totalMinutes * 5;
      case WorkoutIntensity.moderate:
        return preset.totalMinutes * 7;
      case WorkoutIntensity.vigorous:
        return preset.totalMinutes * 10;
    }
  }

  static int getIntensityLevel(WorkoutIntensity intensity) {
    switch (intensity) {
      case WorkoutIntensity.light:
        return 2;
      case WorkoutIntensity.moderate:
        return 3;
      case WorkoutIntensity.vigorous:
        return 5;
    }
  }
}

/// Figma-styled workout tab with energy flow design
class FigmaWorkoutTab extends ConsumerStatefulWidget {
  const FigmaWorkoutTab({super.key});

  @override
  ConsumerState<FigmaWorkoutTab> createState() => _FigmaWorkoutTabState();
}

class _FigmaWorkoutTabState extends ConsumerState<FigmaWorkoutTab>
    with SingleTickerProviderStateMixin {
  late AnimationController _energyController;
  WorkoutIntensity? _selectedIntensity; // null = All

  @override
  void initState() {
    super.initState();
    _energyController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _energyController.dispose();
    super.dispose();
  }

  Future<void> _handleStartWorkout(WorkoutLightPreset preset) async {
    final controller = ref.read(timerControllerProvider.notifier);
    if (!await controller.startWorkoutLightPreset(preset.id)) {
      if (mounted) {
        _showWorkoutSnackbar(
            context, context.l10n.tr('workout_existing_execution'));
      }
      return;
    }

    AnalyticsService.logEvent('figma_workout_start', {
      'preset_id': preset.id,
      'discipline': preset.discipline.name,
      'intensity': preset.intensity.name,
      'duration': preset.totalMinutes,
    });

    // Show confirmation
    if (!mounted) return;
    final emoji = WorkoutPresetUI.getEmoji(preset);
    final l10n = context.l10n;
    _showWorkoutSnackbar(
      context,
      l10n.tr('figma_workout_start_toast', {'emoji': emoji}),
    );
  }

  Future<void> _handlePlayPause() async {
    final controller = ref.read(timerControllerProvider.notifier);
    await controller.toggleStartStop();
  }

  Future<void> _handleReset() async {
    final controller = ref.read(timerControllerProvider.notifier);
    await controller.reset();
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      borderRadius: 20,
      gradient: isSelected
          ? const LinearGradient(
              colors: [
                AppTheme.brandPrimary,
                AppTheme.brandSecondary,
              ],
            )
          : null,
      child: Text(
        label,
        style: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: isSelected
              ? Colors.white
              : (isDark
                  ? AppTheme.brandPrimary.withValues(alpha: 0.9)
                  : AppTheme.brandPrimary),
        ),
      ),
    );
  }

  void _updateWorkoutView(VoidCallback updater) {
    setState(updater);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = context.l10n;

    final timerState = ref.watch(timerControllerProvider);
    final isWorkoutRunning =
        timerState.mode == 'workout' && timerState.isRunning;
    final currentSegmentLabel =
        isWorkoutRunning ? timerState.currentSegment.labelFor(l10n) : null;
    final workoutProgress =
        isWorkoutRunning && timerState.segmentTotalSeconds > 0
            ? ((timerState.segmentTotalSeconds -
                        timerState.segmentRemainingSeconds) /
                    timerState.segmentTotalSeconds *
                    100)
                .clamp(0, 100)
                .toDouble()
            : 0.0;

    final todaySummaryAsync = ref.watch(todaySummaryProvider);
    final todayWorkoutMinutes = todaySummaryAsync.maybeWhen(
      data: (summary) => summary.workout,
      orElse: () => 0,
    );

    final progressPercent =
        (todayWorkoutMinutes / 30 * 100).clamp(0, 100).toDouble();

    return _buildWorkoutScaffold(
      context: context,
      theme: theme,
      isDark: isDark,
      l10n: l10n,
      isWorkoutRunning: isWorkoutRunning,
      currentSegmentLabel: currentSegmentLabel,
      remainingSeconds: timerState.segmentRemainingSeconds,
      workoutProgress: workoutProgress,
      todayWorkoutMinutes: todayWorkoutMinutes,
      progressPercent: progressPercent,
    );
  }
}
