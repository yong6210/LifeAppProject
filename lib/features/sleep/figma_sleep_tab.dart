import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/providers/session_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';

part 'figma_sleep_tab_sections.dart';

/// Sound preset configuration matching Figma design
class SoundPreset {
  const SoundPreset({
    required this.id,
    required this.nameKey,
    required this.emoji,
    required this.descriptionKey,
  });

  final String id;
  final String nameKey;
  final String emoji;
  final String descriptionKey;

  String label(AppLocalizations l10n) => l10n.tr(nameKey);
  String descriptionText(AppLocalizations l10n) => l10n.tr(descriptionKey);
}

/// Figma-styled sleep tab with cosmic dreams design
///
/// Features:
/// - iOS-style time picker with CupertinoPicker for hours and minutes
/// - 12-hour format with AM/PM selection
/// - Dual mode: duration-based or target time-based sleep scheduling
/// - Automatic hour adjustment when scrolling through minute boundaries
/// - AM/PM auto-toggle when crossing 11h↔12h boundary
/// - Tap-to-edit functionality for direct time input
/// - Looping dials for continuous scrolling
/// - Background sound selection with modal bottom sheet
/// - Minute-based time calculation (excludes seconds for accuracy)
class FigmaSleepTab extends ConsumerStatefulWidget {
  const FigmaSleepTab({super.key});

  @override
  ConsumerState<FigmaSleepTab> createState() => _FigmaSleepTabState();
}

class _FigmaSleepTabState extends ConsumerState<FigmaSleepTab>
    with TickerProviderStateMixin {
  static const soundPresets = [
    SoundPreset(
      id: 'rain',
      nameKey: 'figma_sleep_sound_rain',
      emoji: '🌧️',
      descriptionKey: 'figma_sleep_sound_rain_desc',
    ),
    SoundPreset(
      id: 'ocean',
      nameKey: 'figma_sleep_sound_ocean',
      emoji: '🌊',
      descriptionKey: 'figma_sleep_sound_ocean_desc',
    ),
    SoundPreset(
      id: 'wind',
      nameKey: 'figma_sleep_sound_wind',
      emoji: '🍃',
      descriptionKey: 'figma_sleep_sound_wind_desc',
    ),
    SoundPreset(
      id: 'cosmic',
      nameKey: 'figma_sleep_sound_cosmic',
      emoji: '✨',
      descriptionKey: 'figma_sleep_sound_cosmic_desc',
    ),
  ];

  SoundPreset _selectedSound = soundPresets[0];
  double _volume = 60;
  bool _isPlaying = false;
  int _duration = 0; // minutes - start from 0
  bool _useTargetTime = false; // false = duration mode, true = target time mode
  TimeOfDay? _targetTime;
  bool _isAM = true; // for 12-hour format
  int _previousMinute = 0; // for detecting minute boundary crossing

  // Picker controllers for duration
  late FixedExtentScrollController _durationHourController;
  late FixedExtentScrollController _durationMinuteController;
  // Picker controllers for target time (12-hour format)
  late FixedExtentScrollController _targetHourController;
  late FixedExtentScrollController _targetMinuteController;
  late FixedExtentScrollController _amPmController;

  late List<AnimationController> _starControllers;
  late List<Animation<double>> _starAnimations;
  late AnimationController _glowController;

  @override
  void initState() {
    super.initState();

    // Initialize picker controllers
    final durationHours = _duration ~/ 60;
    final durationMinutes = _duration % 60;
    _durationHourController =
        FixedExtentScrollController(initialItem: durationHours);
    _durationMinuteController =
        FixedExtentScrollController(initialItem: durationMinutes ~/ 5);

    // Set target time to current time
    final now = TimeOfDay.now();
    _targetTime = now;

    // Convert to 12-hour format
    int hour12 = now.hour % 12;
    if (hour12 == 0) hour12 = 12; // 0시 → 12시
    _isAM = now.hour < 12;

    _targetHourController =
        FixedExtentScrollController(initialItem: hour12 - 1); // 1-12 → 0-11
    _targetMinuteController =
        FixedExtentScrollController(initialItem: now.minute);
    _amPmController = FixedExtentScrollController(initialItem: _isAM ? 0 : 1);
    _previousMinute = now.minute; // Initialize previous minute

    // Create star animations
    _starControllers = List.generate(
      20,
      (index) => AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 1000 + (index * 100)),
      )..repeat(reverse: true),
    );

    _starAnimations = _starControllers.map((controller) {
      return Tween<double>(begin: 0.3, end: 1.0).animate(controller);
    }).toList();

    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _durationHourController.dispose();
    _durationMinuteController.dispose();
    _targetHourController.dispose();
    _targetMinuteController.dispose();
    _amPmController.dispose();
    for (var controller in _starControllers) {
      controller.dispose();
    }
    _glowController.dispose();
    super.dispose();
  }

  void _updateSleepState(VoidCallback updater) {
    setState(updater);
  }

  void _handleStartSleep() {
    setState(() {
      _isPlaying = !_isPlaying;
    });

    if (_isPlaying) {
      final l10n = context.l10n;
      AnalyticsService.logEvent('figma_sleep_start', {
        'sound_key': _selectedSound.nameKey,
        'duration': _duration,
        'volume': _volume,
      });
      _showSleepSnackbar(
        context,
        l10n.tr('figma_sleep_start_toast', {
          'sound': _selectedSound.label(l10n),
        }),
      );
    }
  }

  Future<void> _handleLogSleep() async {
    final l10n = context.l10n;
    final soundLabel = '${_selectedSound.emoji} ${_selectedSound.label(l10n)}';
    // Calculate actual duration based on mode
    int actualDuration;
    String note;

    if (_useTargetTime && _targetTime != null) {
      // Calculate duration until target time
      final now = DateTime.now();
      var target = DateTime(
        now.year,
        now.month,
        now.day,
        _targetTime!.hour,
        _targetTime!.minute,
      );

      if (target.isBefore(now)) {
        target = target.add(const Duration(days: 1));
      }

      actualDuration = target.difference(now).inMinutes;
      note = l10n.tr('figma_sleep_note_target', {
        'sound': soundLabel,
        'time': _targetTime!.format(context),
      });
    } else {
      actualDuration = _duration;
      note = l10n.tr('figma_sleep_note_duration', {
        'sound': soundLabel,
        'minutes': '$actualDuration',
      });
    }

    AnalyticsService.logEvent('figma_sleep_log', {
      'sound_key': _selectedSound.nameKey,
      'duration': actualDuration,
      'mode': _useTargetTime ? 'target_time' : 'duration',
    });

    // Get session repository and settings
    final repo = ref.read(sessionRepoProvider);
    final settings = await ref.read(settingsFutureProvider.future);

    if (repo == null) {
      if (!mounted) return;
      _showSleepSnackbar(
        context,
        l10n.tr('figma_sleep_db_not_ready'),
        isError: true,
      );
      return;
    }

    // Create and save sleep session
    final now = DateTime.now().toUtc();
    final session = Session()
      ..type = 'sleep'
      ..startedAt = now
      ..endedAt = now.add(Duration(minutes: actualDuration))
      ..deviceId = settings.deviceId
      ..tags = [_selectedSound.id, 'figma-sleep']
      ..note = note;

    try {
      await repo.add(session);

      setState(() {
        _isPlaying = false;
      });

      if (!mounted) return;
      _showSleepSnackbar(context, l10n.tr('figma_sleep_log_success'));
    } catch (e) {
      if (!mounted) return;
      _showSleepSnackbar(
        context,
        l10n.tr('figma_sleep_log_error', {'error': e.toString()}),
        isError: true,
      );
    }
  }

  /// Calculates time remaining until target wake-up time
  ///
  /// Uses minute-based calculation (excludes seconds) to prevent
  /// "23시간 59분" display issues when setting current time as target.
  /// If target is in the past or equal to current time, assumes next day.
  String _getTimeUntilTarget() {
    if (_targetTime == null) return '';

    final now = DateTime.now();
    // 초 단위를 0으로 설정하여 분 단위로만 계산
    final currentTime =
        DateTime(now.year, now.month, now.day, now.hour, now.minute);
    var target = DateTime(
      currentTime.year,
      currentTime.month,
      currentTime.day,
      _targetTime!.hour,
      _targetTime!.minute,
    );

    // If target time is earlier than now, it means tomorrow
    if (target.isBefore(currentTime) || target == currentTime) {
      target = target.add(const Duration(days: 1));
    }

    final difference = target.difference(currentTime);
    final hours = difference.inHours;
    final minutes = difference.inMinutes % 60;

    // 24시간 0분인 경우 0분으로 표시
    if (hours == 24 && minutes == 0) {
      return context.l10n.tr('figma_sleep_time_remaining_zero');
    } else if (hours > 0) {
      return context.l10n.tr('figma_sleep_time_remaining_hours_minutes', {
        'hours': '$hours',
        'minutes': '$minutes',
      });
    } else {
      return context.l10n.tr('figma_sleep_time_remaining_minutes', {
        'minutes': '$minutes',
      });
    }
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
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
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
              Navigator.pop(context);
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.tr('common_cancel')),
          ),
          FilledButton(
            onPressed: () {
              final num = int.tryParse(controller.text);
              if (num != null && num >= 0 && num <= maxValue) {
                onSubmit(num);
                Navigator.pop(context);
              }
            },
            child: Text(l10n.tr('common_ok')),
          ),
        ],
      ),
    );
  }

  void _showSoundSelectionModal(
      BuildContext context, ThemeData theme, bool isDark) {
    final l10n = context.l10n;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              theme.colorScheme.surface,
              theme.colorScheme.surfaceContainerLowest,
            ],
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.volume_up_rounded,
                      color: isDark ? Colors.white : AppTheme.brandPrimary,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      l10n.tr('figma_sleep_sound_modal_title'),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color:
                            isDark ? Colors.white : theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                ...soundPresets.map((sound) {
                  final isSelected = _selectedSound.id == sound.id;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GlassCard(
                      onTap: () {
                        setState(() => _selectedSound = sound);
                        Navigator.pop(context);
                      },
                      padding: const EdgeInsets.all(20),
                      borderRadius: 20,
                      gradient: isSelected
                          ? LinearGradient(
                              colors: [
                                AppTheme.brandPrimary.withValues(alpha: 0.3),
                                AppTheme.brandSecondary.withValues(alpha: 0.2),
                              ],
                            )
                          : null,
                      child: Row(
                        children: [
                          Text(
                            sound.emoji,
                            style: const TextStyle(fontSize: 32),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sound.label(l10n),
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? Colors.white
                                        : theme.colorScheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  sound.descriptionText(l10n),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.7)
                                        : theme.colorScheme.onSurface
                                            .withValues(alpha: 0.7),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isSelected)
                            const Icon(
                              Icons.check_circle_rounded,
                              color: AppTheme.brandPrimary,
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = context.l10n;

    final todaySummaryAsync = ref.watch(todaySummaryProvider);
    final todaySleepMinutes = todaySummaryAsync.maybeWhen(
      data: (summary) => summary.sleep,
      orElse: () => 0,
    );

    final sleepHours = todaySleepMinutes ~/ 60;
    final sleepMins = todaySleepMinutes % 60;
    final sleepPercent =
        (todaySleepMinutes / 480 * 100).clamp(0, 100).toDouble();

    return _buildSleepScaffold(
      context: context,
      theme: theme,
      isDark: isDark,
      l10n: l10n,
      sleepHours: sleepHours,
      sleepMins: sleepMins,
      sleepPercent: sleepPercent,
    );
  }
}
