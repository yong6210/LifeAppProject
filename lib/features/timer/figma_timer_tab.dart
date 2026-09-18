import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/stats/stats_page.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/widgets/circular_progress_ring.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';

part 'figma_timer_tab_sections.dart';

/// Timer preset configuration matching Figma design
class TimerPreset {
  const TimerPreset({
    required this.id,
    required this.nameKey,
    required this.duration,
    required this.emoji,
  });

  final String id;
  final String nameKey;
  final int duration; // in minutes
  final String emoji;

  String label(AppLocalizations l10n) => l10n.tr(nameKey);
}

/// Figma-styled timer tab with glassmorphism and beautiful animations
class FigmaTimerTab extends ConsumerStatefulWidget {
  const FigmaTimerTab({
    super.key,
    this.initialMode = 'focus',
    this.autoStart = false,
  });

  final String initialMode;
  final bool autoStart;

  @override
  ConsumerState<FigmaTimerTab> createState() => _FigmaTimerTabState();
}

class _FigmaTimerTabState extends ConsumerState<FigmaTimerTab>
    with SingleTickerProviderStateMixin {
  static const focusPresets = [
    TimerPreset(
      id: '1',
      nameKey: 'figma_timer_preset_focus_boost',
      duration: 25,
      emoji: '⚡',
    ),
    TimerPreset(
      id: '2',
      nameKey: 'figma_timer_preset_quick_reset',
      duration: 5,
      emoji: '🌊',
    ),
    TimerPreset(
      id: '3',
      nameKey: 'figma_timer_preset_deep_dive',
      duration: 52,
      emoji: '🧠',
    ),
    TimerPreset(
      id: '4',
      nameKey: 'figma_timer_preset_power_hour_focus',
      duration: 60,
      emoji: '🚀',
    ),
  ];

  static const workoutPresets = [
    TimerPreset(
      id: '1',
      nameKey: 'figma_timer_preset_quick_workout',
      duration: 15,
      emoji: '💪',
    ),
    TimerPreset(
      id: '2',
      nameKey: 'figma_timer_preset_full_session',
      duration: 30,
      emoji: '🔥',
    ),
    TimerPreset(
      id: '3',
      nameKey: 'figma_timer_preset_power_hour_workout',
      duration: 60,
      emoji: '⚡',
    ),
    TimerPreset(
      id: '4',
      nameKey: 'figma_timer_preset_endurance',
      duration: 90,
      emoji: '🏃',
    ),
  ];

  static const sleepPresets = [
    TimerPreset(
      id: '1',
      nameKey: 'figma_timer_preset_power_nap',
      duration: 20,
      emoji: '😴',
    ),
    TimerPreset(
      id: '2',
      nameKey: 'figma_timer_preset_short_rest',
      duration: 30,
      emoji: '🌙',
    ),
    TimerPreset(
      id: '3',
      nameKey: 'figma_timer_preset_deep_sleep',
      duration: 60,
      emoji: '💤',
    ),
    TimerPreset(
      id: '4',
      nameKey: 'figma_timer_preset_full_night',
      duration: 480,
      emoji: '🛌',
    ),
  ];

  late List<TimerPreset> _currentPresets;
  late TimerPreset _selectedPreset;
  late AnimationController _glowController;

  // Custom time selection
  int _customHours = 0;
  int _customMinutes = 25;
  late FixedExtentScrollController _hourController;
  late FixedExtentScrollController _minuteController;

  @override
  void initState() {
    super.initState();

    // Select presets based on mode
    _currentPresets = switch (widget.initialMode) {
      'workout' => workoutPresets,
      'sleep' => sleepPresets,
      _ => focusPresets,
    };
    _selectedPreset = _currentPresets[0];

    // Initialize time picker controllers
    _hourController = FixedExtentScrollController(initialItem: _customHours);
    _minuteController =
        FixedExtentScrollController(initialItem: _customMinutes ~/ 5);

    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    // Initialize timer with initial mode and preset
    Future.microtask(() async {
      final controller = ref.read(timerControllerProvider.notifier);
      await controller.selectMode(widget.initialMode);
      await controller.setPreset(widget.initialMode, _selectedPreset.duration);

      // Auto start if requested
      if (widget.autoStart) {
        await controller.toggleStartStop();
      }
    });
  }

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  Future<void> _handlePresetSelect(TimerPreset preset) async {
    final timerState = ref.read(timerControllerProvider);
    if (timerState.isRunning) return;

    setState(() {
      _selectedPreset = preset;
    });

    final controller = ref.read(timerControllerProvider.notifier);
    await controller.setPreset(widget.initialMode, preset.duration);

    AnalyticsService.logEvent('figma_timer_preset_select', {
      'mode': widget.initialMode,
      'preset_key': preset.nameKey,
      'duration': preset.duration,
    });
  }

  Future<void> _handleCustomTimeSet() async {
    final timerState = ref.read(timerControllerProvider);
    if (timerState.isRunning) return;

    final totalMinutes = (_customHours * 60) + _customMinutes;
    if (totalMinutes == 0) return;

    final controller = ref.read(timerControllerProvider.notifier);
    await controller.setPreset(widget.initialMode, totalMinutes);

    AnalyticsService.logEvent('figma_timer_custom_time_set', {
      'mode': widget.initialMode,
      'hours': _customHours,
      'minutes': _customMinutes,
      'total_minutes': totalMinutes,
    });
  }

  Future<void> _showDirectInputDialog({
    required BuildContext context,
    required String title,
    required String hintText,
    required int maxValue,
    required int currentValue,
    required ValueChanged<int> onSubmit,
  }) async {
    final l10n = context.l10n;
    final controller = TextEditingController(text: currentValue.toString());
    try {
      return showDialog(
        context: context,
        builder: (dialogContext) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: GlassCard(
            padding: const EdgeInsets.all(24),
            borderRadius: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSectionHeader(
                  title: title,
                  action: const AppIconBadge(
                    icon: Icons.timer_outlined,
                    size: 44,
                    iconSize: 20,
                    borderRadius: 14,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: hintText,
                    border: const OutlineInputBorder(),
                  ),
                  autofocus: true,
                  onSubmitted: (value) {
                    final num = int.tryParse(value);
                    if (num != null && num >= 0 && num <= maxValue) {
                      onSubmit(num);
                      Navigator.pop(dialogContext);
                    }
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: Text(l10n.tr('common_cancel')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          final num = int.tryParse(controller.text);
                          if (num != null && num >= 0 && num <= maxValue) {
                            onSubmit(num);
                            Navigator.pop(dialogContext);
                          }
                        },
                        child: Text(l10n.tr('common_ok')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _handlePlayPause() async {
    final controller = ref.read(timerControllerProvider.notifier);
    final timerState = ref.read(timerControllerProvider);

    if (!timerState.isRunning) {
      AnalyticsService.logEvent('figma_timer_start', {
        'preset_key': _selectedPreset.nameKey,
        'duration': _selectedPreset.duration,
      });
    }

    await controller.toggleStartStop();
  }

  Future<void> _handleReset() async {
    final controller = ref.read(timerControllerProvider.notifier);
    await controller.reset();

    AnalyticsService.logEvent('figma_timer_reset', {
      'preset_key': _selectedPreset.nameKey,
    });
  }

  String _formatTime(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  String _modeLabel(AppLocalizations l10n) {
    switch (widget.initialMode) {
      case 'workout':
        return l10n.tr('timer_mode_workout');
      case 'sleep':
        return l10n.tr('timer_mode_sleep');
      default:
        return l10n.tr('timer_mode_focus');
    }
  }

  String _badgeLabel(AppLocalizations l10n) {
    switch (widget.initialMode) {
      case 'workout':
        return l10n.tr('figma_timer_badge_workout');
      case 'sleep':
        return l10n.tr('figma_timer_badge_sleep');
      default:
        return l10n.tr('figma_timer_badge_focus');
    }
  }

  void _updateTimerView(VoidCallback updater) {
    setState(updater);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = context.l10n;
    final customTimeLabel = _customHours > 0
        ? l10n.tr('figma_timer_time_label_hours_minutes', {
            'hours': '$_customHours',
            'minutes': '$_customMinutes',
          })
        : l10n.tr('figma_timer_time_label_minutes', {
            'minutes': '$_customMinutes',
          });

    final timerState = ref.watch(timerControllerProvider);
    final timeRemaining = timerState.segmentRemainingSeconds;
    final isRunning = timerState.isRunning;
    final totalSeconds = timerState.segmentTotalSeconds;
    final progress = totalSeconds > 0
        ? ((totalSeconds - timeRemaining) / totalSeconds) * 100
        : 0.0;

    return _buildTimerScaffold(
      context: context,
      theme: theme,
      isDark: isDark,
      l10n: l10n,
      customTimeLabel: customTimeLabel,
      timeRemaining: timeRemaining,
      isRunning: isRunning,
      progress: progress,
    );
  }
}
