import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/design/design_tokens.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/features/timer/widgets/natural_focus_result_panel.dart';
import 'package:life_app/features/timer/widgets/focus_finish_panel.dart';
import 'package:life_app/features/timer/timer_state.dart';
import 'package:life_app/features/timer/timer_plan.dart';
import 'package:life_app/features/timer/widgets/timer_coach_card.dart';
import 'package:life_app/features/timer/widgets/timer_notification_status_card.dart';
import 'package:life_app/features/timer/widgets/timer_permission_section.dart';
import 'package:life_app/features/timer/widgets/sleep_analysis_result_card.dart';
import 'package:life_app/models/routine.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/session_providers.dart';
import 'package:life_app/providers/sleep_analysis_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/providers/accessibility_providers.dart';
import 'package:life_app/services/accessibility/timer_announcer.dart';
import 'package:life_app/services/permission_service.dart';
import 'package:life_app/services/subscription/revenuecat_service.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/features/backup/backup_page.dart';
import 'package:life_app/features/community/community_challenges_page.dart';
import 'package:life_app/features/stats/stats_page.dart';
import 'package:life_app/features/workout/workout_navigator_page.dart';
import 'package:life_app/features/workout/models/workout_navigator_models.dart';
import 'package:life_app/features/workout/data/workout_routes.dart';
import 'package:life_app/features/workout/workout_navigator_localization.dart';
import 'package:life_app/features/workout/workout_light_presets.dart';
import 'package:life_app/features/subscription/paywall_page.dart';
import 'package:life_app/features/wearable/wearable_insights_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/services/audio/sleep_sound_catalog.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';

part 'timer_page_support.dart';
part 'timer_page_quick_cards.dart';
part 'timer_page_status_cards_core.dart';
part 'timer_page_sleep_tools.dart';
part 'timer_page_preset_editor.dart';
part 'timer_page_desktop.dart';

const _sleepPresetOrder = <String>[
  SleepSoundCatalog.defaultPresetId,
  'rain_light',
  'rain_heavy',
  'forest_birds',
  'ocean_waves',
  'fireplace_cozy',
];

/// Mac/desktop 전용 레이아웃은 설계/QA가 끝난 뒤 켭니다.
const bool _enableDesktopLayout = false;

class TimerPage extends ConsumerStatefulWidget {
  const TimerPage({
    super.key,
    this.initialMode,
    this.autoStart = false,
    this.useForegroundTask = true,
    this.initialRoutine,
    this.taskLabel,
  });

  final String? initialMode;
  final bool autoStart;
  final bool useForegroundTask;
  final Routine? initialRoutine;
  final String? taskLabel;

  @override
  ConsumerState<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends ConsumerState<TimerPage> {
  bool _initialModeApplied = false;
  bool _showingFocusDndDialog = false;
  bool _focusDndDialogDismissedByLifecycle = false;
  Route<bool>? _focusDndDialogRoute;
  AppLocalizations? _cachedL10n;
  TextDirection _cachedTextDirection = TextDirection.ltr;
  TimerAnnouncer? _announcer;
  AppLifecycleListener? _permissionLifecycle;
  ProviderSubscription<TimerState>? _timerStateSubscription;

  @override
  void initState() {
    super.initState();
    _permissionLifecycle = AppLifecycleListener(onResume: () {
      ref.invalidate(timerPermissionStatusProvider);
    });
    _announcer = ref.read(timerAnnouncerProvider);
    _timerStateSubscription = ref.listenManual<TimerState>(
      timerControllerProvider,
      (previous, next) {
        if (!mounted) return;
        final l10n = _cachedL10n;
        if (next.isRunning) {
          if (l10n != null) {
            _announcer?.maybeAnnounce(
              state: next,
              l10n: l10n,
              textDirection: _cachedTextDirection,
            );
          }
        } else {
          _announcer?.reset();
        }

        final previousMode = previous?.mode ?? '';
        if (next.mode == 'focus' && previousMode != 'focus') {
          _handleFocusModeEntered();
        }
      },
    );
    Future.microtask(() {
      if (!mounted) return;
      final current = ref.read(timerControllerProvider);
      if (current.mode == 'focus') {
        _handleFocusModeEntered();
      }
    });
  }

  @override
  void dispose() {
    _dismissFocusDndDialog();
    _permissionLifecycle?.dispose();
    _timerStateSubscription?.close();
    _announcer?.reset();
    super.dispose();
  }

  void _dismissFocusDndDialog() {
    final route = _focusDndDialogRoute;
    if (route == null || !route.isActive) {
      _focusDndDialogRoute = null;
      return;
    }
    _focusDndDialogDismissedByLifecycle = true;
    route.navigator?.removeRoute(route);
    _focusDndDialogRoute = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cachedL10n = context.l10n;
    _cachedTextDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
    _maybeApplyInitialMode();
  }

  void _maybeApplyInitialMode() {
    if (_initialModeApplied) return;
    if (widget.initialRoutine != null) {
      _initialModeApplied = true;
      Future<void>.microtask(() async {
        if (!mounted) return;
        final controller = ref.read(timerControllerProvider.notifier);
        final started = await controller.startCustomRoutine(
          routine: widget.initialRoutine!,
          autoStart: widget.autoStart,
        );
        if (!mounted) return;
        if (!started) {
          showAppMessageSnackBar(
            context,
            context.l10n.tr('timer_custom_routine_invalid'),
          );
          Navigator.of(context).maybePop();
        }
      }).catchError(_showInitialTimerError);
      return;
    }
    final initialMode = widget.initialMode;
    if (initialMode == null) {
      _initialModeApplied = true;
      return;
    }
    _initialModeApplied = true;
    Future<void>.microtask(() async {
      if (!mounted) return;
      final controller = ref.read(timerControllerProvider.notifier);
      final prepared = await controller.selectModeIfIdle(initialMode);
      if (!mounted) return;
      if (!prepared) {
        showAppMessageSnackBar(
            context, context.l10n.tr('timer_existing_execution_opened'));
        return;
      }
      if (widget.autoStart) {
        final currentState = ref.read(timerControllerProvider);
        if (!currentState.isRunning) {
          await controller.toggleStartStop();
        }
      }
    }).catchError(_showInitialTimerError);
  }

  void _showInitialTimerError(Object error) {
    if (!mounted) return;
    showAppMessageSnackBar(
        context,
        context.l10n.tr(ref.read(focusFinishStateProvider).receipt != null
            ? 'focus_finish_failed'
            : 'focus_finish_unavailable'));
  }

  Future<void> _handleFocusModeEntered() async {
    if (!mounted || _showingFocusDndDialog) {
      return;
    }
    if (!Platform.isAndroid) {
      return;
    }
    _showingFocusDndDialog = true;
    var promptDisplayed = false;
    try {
      final shouldShow =
          await TimerPermissionService.shouldShowFocusDndPrompt();
      if (!shouldShow || !mounted) {
        return;
      }
      promptDisplayed = true;
      _focusDndDialogDismissedByLifecycle = false;
      AnalyticsService.logEvent('focus_dnd_prompt', {'state': 'shown'});
      final navigator = Navigator.of(context, rootNavigator: true);
      final dialogRoute = DialogRoute<bool>(
        context: context,
        builder: (dialogContext) {
          final l10n = dialogContext.l10n;
          final theme = Theme.of(dialogContext);
          return Dialog(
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
                    title: l10n.tr('timer_focus_dnd_prompt_title'),
                    action: AppIconBadge(
                      icon: Icons.do_not_disturb_on,
                      size: 44,
                      iconSize: 22,
                      borderRadius: 14,
                      backgroundColor:
                          theme.colorScheme.secondaryContainer.withValues(
                        alpha: 0.7,
                      ),
                      foregroundColor: AppTheme.brandPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppInfoBanner(
                    icon: Icons.info_outline,
                    message: l10n.tr('timer_focus_dnd_prompt_message'),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          child: Text(l10n.tr('timer_focus_dnd_prompt_later')),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          child: Text(l10n.tr('timer_focus_dnd_prompt_action')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
      _focusDndDialogRoute = dialogRoute;
      final openSettings = await navigator.push(dialogRoute);
      if (identical(_focusDndDialogRoute, dialogRoute)) {
        _focusDndDialogRoute = null;
      }
      if (!mounted) {
        return;
      }
      if (openSettings == true) {
        AnalyticsService.logEvent('focus_dnd_prompt', {
          'state': 'open_settings',
        });
        await TimerPermissionService.openNotificationPolicySettings();
      } else {
        AnalyticsService.logEvent('focus_dnd_prompt', {'state': 'dismissed'});
      }
    } finally {
      if (promptDisplayed &&
          !_focusDndDialogDismissedByLifecycle &&
          _focusDndDialogRoute == null) {
        await TimerPermissionService.markFocusDndPromptAcknowledged();
        if (mounted) {
          ref.invalidate(timerPermissionStatusProvider);
        }
      }
      _showingFocusDndDialog = false;
    }
  }

  CoachNudge? _buildCoachNudge({
    required AppLocalizations l10n,
    required Settings settings,
    TodaySummary? summary,
  }) {
    final now = DateTime.now();
    final lastBackup = settings.lastBackupAt;
    final backupDays =
        lastBackup == null ? 7 : now.difference(lastBackup).inDays;

    final workoutGoal = settings.workoutMinutes.clamp(10, 120);
    if (summary == null || summary.workout < workoutGoal) {
      final remainingMinutes = summary == null
          ? workoutGoal
          : (workoutGoal - summary.workout).clamp(5, 120);
      return CoachNudge(
        title: l10n.tr('timer_coach_workout_title'),
        message: l10n.tr('timer_coach_workout_message', {
          'minutes': '$remainingMinutes',
        }),
        icon: Icons.directions_run,
        action: CoachAction.openWorkoutNavigator,
        actionLabel: l10n.tr('timer_coach_workout_action'),
      );
    }

    final focusGoal = settings.focusMinutes.clamp(10, 240);
    if (summary.focus < focusGoal) {
      final remaining = (focusGoal - summary.focus).clamp(1, 240);
      return CoachNudge(
        title: l10n.tr('timer_coach_focus_title'),
        message: l10n.tr('timer_coach_focus_message', {
          'minutes': '$remaining',
        }),
        icon: Icons.timer,
        action: CoachAction.startFocus,
        actionLabel: l10n.tr('timer_coach_focus_action'),
      );
    }

    if (backupDays >= 7) {
      final daysLabel = backupDays.toString();
      return CoachNudge(
        title: l10n.tr('timer_coach_backup_title'),
        message: l10n.tr('timer_coach_backup_message', {'days': daysLabel}),
        icon: Icons.cloud_upload,
        action: CoachAction.backup,
        actionLabel: l10n.tr('timer_coach_backup_action'),
      );
    }

    return CoachNudge(
      title: l10n.tr('timer_coach_default_title'),
      message: l10n.tr('timer_coach_default_message'),
      icon: Icons.insights,
      action: CoachAction.viewStats,
      actionLabel: l10n.tr('timer_coach_default_action'),
    );
  }

  Future<void> _handleCoachAction(CoachAction action) async {
    AnalyticsService.logEvent('coach_action', {'action': action.name});
    final controller = ref.read(timerControllerProvider.notifier);
    switch (action) {
      case CoachAction.backup:
        if (!mounted) return;
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(builder: (_) => const BackupPage()),
        );
        break;
      case CoachAction.startFocus:
        await controller.selectMode('focus');
        final current = ref.read(timerControllerProvider);
        if (!current.isRunning) {
          await controller.toggleStartStop();
        }
        break;
      case CoachAction.openWorkoutNavigator:
        AnalyticsService.logEvent('workout_navigator_open', {
          'source': 'coach_card',
        });
        if (!mounted) return;
        await Navigator.push<void>(context, WorkoutNavigatorPage.route());
        break;
      case CoachAction.viewStats:
        if (!mounted) return;
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(builder: (_) => const StatsPage()),
        );
        break;
      case CoachAction.none:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final l10n = context.l10n;
    final state = ref.watch(timerControllerProvider);
    final controller = ref.read(timerControllerProvider.notifier);
    final finishState = ref.watch(focusFinishStateProvider);
    final finishLocked = finishState.phase == FocusFinishPhase.saving ||
        (finishState.phase == FocusFinishPhase.failed &&
            finishState.receipt != null);

    final completionSave = ref.watch(focusCompletionSaveProvider);
    if (completionSave != FocusCompletionSavePhase.idle) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tr('timer_title'))),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Text(l10n.tr(completionSave == FocusCompletionSavePhase.saving
              ? 'focus_finish_saving'
              : 'focus_result_time_failed')),
          if (completionSave == FocusCompletionSavePhase.failed)
            FilledButton(
                onPressed: controller.retryFocusCompletion,
                child: Text(l10n.tr('focus_finish_retry'))),
        ]),
      );
    }

    if (finishLocked) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tr('timer_title'))),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          FocusFinishPanel(timer: state, task: widget.taskLabel),
        ]),
      );
    }

    if (_enableDesktopLayout && !(Platform.isAndroid || Platform.isIOS)) {
      return const _TimerDesktopLayout();
    }
    final currentSegment = state.currentSegment;
    final permissionStatus = ref.watch(timerPermissionStatusProvider);
    final isPremium = ref.watch(isPremiumProvider);
    final todaySummaryAsync = ref.watch(todaySummaryProvider);
    final TodaySummary? todaySummary = todaySummaryAsync.maybeWhen(
      data: (value) => value,
      orElse: () => null,
    );
    final settingsAsync = ref.watch(settingsFutureProvider);
    final settings = settingsAsync.asData?.value;
    final coachNudge = settingsAsync.maybeWhen(
      data: (settings) => _buildCoachNudge(
        l10n: l10n,
        settings: settings,
        summary: todaySummary,
      ),
      orElse: () => null,
    );

    final totalProgress = state.totalSeconds == 0
        ? 0.0
        : 1 - (state.remainingSeconds / state.totalSeconds);
    final segmentProgress = currentSegment.duration.inSeconds == 0
        ? 0.0
        : 1 -
            (state.segmentRemainingSeconds / currentSegment.duration.inSeconds);
    final featuredRoute = workoutNavigatorRoutes.first;

    final permissionTiles = permissionStatus.when<Widget?>(
      data: (status) {
        final tiles = <TimerPermissionActionItem>[];
        if (!status.notificationGranted) {
          tiles.add(
            TimerPermissionActionItem(
              icon: Icons.notifications_off,
              title: l10n.tr('timer_permission_notification_title'),
              message: l10n.tr('timer_permission_notification_message'),
              onPressed: () async {
                await TimerPermissionService.requestNotificationPermission(
                  context,
                );
                ref.invalidate(timerPermissionStatusProvider);
              },
              actionLabel: l10n.tr('timer_permission_notification_action'),
            ),
          );
        }
        if (Platform.isAndroid) {
          if (!status.exactAlarmGranted) {
            tiles.add(
              TimerPermissionActionItem(
                icon: Icons.alarm_on,
                title: l10n.tr('timer_permission_exact_title'),
                message: l10n.tr('timer_permission_exact_message'),
                onPressed: () async {
                  await TimerPermissionService.openExactAlarmSettings();
                  ref.invalidate(timerPermissionStatusProvider);
                },
                actionLabel: l10n.tr('timer_permission_action_open_settings'),
              ),
            );
          }
          if (!status.dndAccessGranted) {
            tiles.add(
              TimerPermissionActionItem(
                icon: Icons.do_not_disturb_on,
                title: l10n.tr('timer_permission_dnd_title'),
                message: l10n.tr('timer_permission_dnd_message'),
                onPressed: () async {
                  await TimerPermissionService.openNotificationPolicySettings();
                  ref.invalidate(timerPermissionStatusProvider);
                },
                actionLabel: l10n.tr('timer_permission_action_open_settings'),
              ),
            );
          }
        }
        if (tiles.isEmpty) {
          return null;
        }
        return TimerPermissionSection(items: tiles);
      },
      error: (error, _) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(l10n.tr('timer_permission_error', {'error': '$error'})),
      ),
      loading: () => const Padding(
        padding: EdgeInsets.only(top: 12),
        child: LinearProgressIndicator(),
      ),
    );

    Future<void> openWorkoutNavigatorQuick() async {
      AnalyticsService.logEvent('workout_quick_card_tap');
      AnalyticsService.logEvent('workout_navigator_open', {
        'source': 'quick_card',
      });
      if (!context.mounted) return;
      await Navigator.push<void>(context, WorkoutNavigatorPage.route());
    }

    final List<Widget> modeHeader = [
      if (widget.taskLabel?.trim().isNotEmpty ?? false) ...[
        Text(widget.taskLabel!, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
      ],
      _ModeMascot(mode: state.mode),
      const SizedBox(height: 12),
    ];
    if (settings != null) {
      switch (state.mode) {
        case 'focus':
          modeHeader
            ..add(_FocusQuickCard(settings: settings))
            ..add(const SizedBox(height: 12))
            ..add(_FocusPresetChips(settings: settings))
            ..add(const SizedBox(height: 16));
          break;
        case 'sleep':
          modeHeader
            ..add(_SleepQuickCard(settings: settings))
            ..add(SwitchListTile.adaptive(
              title: Text(l10n.tr('sleep_recording_opt_in_title')),
              subtitle: Text(l10n.tr('sleep_recording_opt_in_body')),
              value: ref.watch(sleepSoundCaptureRequestedProvider),
              onChanged: state.isRunning
                  ? null
                  : (enabled) async {
                      if (!enabled) {
                        ref
                            .read(sleepSoundCaptureRequestedProvider.notifier)
                            .state = false;
                        return;
                      }
                      final granted = await TimerPermissionService
                          .ensureSleepSoundPermissions(context);
                      if (!mounted) return;
                      ref
                          .read(sleepSoundCaptureRequestedProvider.notifier)
                          .state = granted;
                      ref.invalidate(timerPermissionStatusProvider);
                    },
            ))
            ..add(const SizedBox(height: 16));
          break;
        case 'workout':
          modeHeader
            ..add(
              _WorkoutQuickCard(
                route: featuredRoute,
                onOpen: openWorkoutNavigatorQuick,
              ),
            )
            ..add(const SizedBox(height: 16))
            ..add(const _WorkoutLightPresetChips())
            ..add(const SizedBox(height: 16));
          break;
        default:
          modeHeader
            ..add(_FocusQuickCard(settings: settings))
            ..add(const SizedBox(height: 12))
            ..add(_FocusPresetChips(settings: settings))
            ..add(const SizedBox(height: 16));
          break;
      }
    } else {
      modeHeader.add(const SizedBox(height: 4));
    }

    Widget buildTimerScaffold() {
      return Scaffold(
        appBar: AppBar(
          title: Text(l10n.tr('timer_title')),
          actions: [
            IconButton(
              tooltip: l10n.tr('wearable_title'),
              icon: const Icon(Icons.watch_rounded),
              onPressed: () async {
                await Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const WearableInsightsPage(),
                  ),
                );
              },
            ),
            IconButton(
              key: const Key('timer-open-workout-navigator'),
              tooltip: l10n.tr('timer_workout_navigator_button'),
              icon: const Icon(Icons.route_outlined),
              onPressed: () async {
                AnalyticsService.logEvent('workout_navigator_open', {
                  'source': 'app_bar',
                });
                await Navigator.push<void>(
                  context,
                  WorkoutNavigatorPage.route(),
                );
              },
            ),
            IconButton(
              tooltip: l10n.tr('community_title'),
              icon: const Icon(Icons.groups_rounded),
              onPressed: () async {
                await Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const CommunityChallengesPage(),
                  ),
                );
              },
            ),
          ],
        ),
        body: AppPageFrame(
          maxWidth: 960,
          safeArea: false,
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: DesignSpacing.screenPadding.copyWith(bottom: 16),
                    children: [
                      ...modeHeader,
                      TimerNotificationStatusCard(
                        status: state.notificationStatus,
                        isSleep: state.mode == 'sleep' ||
                            currentSegment.type == 'sleep',
                      ),
                      if (permissionTiles != null) ...[
                        const SizedBox(height: 12),
                        permissionTiles,
                      ],
                      if (coachNudge != null) ...[
                        const SizedBox(height: 16),
                        TimerCoachCard(
                          nudge: coachNudge,
                          onAction: (action) => _handleCoachAction(action),
                        ),
                      ],
                      if (state.mode == 'sleep') ...[
                        const SizedBox(height: 16),
                        _SleepSmartAlarmCard(
                          onUpdated: controller.refreshCurrentPlan,
                          isPremium: isPremium,
                          onRequestPremium: () async {
                            AnalyticsService.logEvent('premium_gate', {
                              'feature': 'sleep_sound_mixer',
                            });
                            await Navigator.push<void>(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => const PaywallPage(),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        const SleepAnalysisResultCard(),
                      ],
                      const SizedBox(height: 16),
                      _TimerStatusCard(
                        segment: currentSegment,
                        segmentProgress: segmentProgress,
                        totalProgress: totalProgress,
                        state: state,
                        l10n: l10n,
                      ),
                      if (currentSegment.type == 'focus' || finishLocked) ...[
                        const SizedBox(height: 16),
                        FocusFinishPanel(timer: state, task: widget.taskLabel),
                      ],
                      if (state.mode == 'focus' ||
                          state.mode == 'custom_routine')
                        const NaturalFocusResultPanel(),
                      if (state.mode == 'workout' &&
                          state.navigatorRoute != null) ...[
                        const SizedBox(height: 16),
                        _WorkoutNavigatorOverlay(state: state),
                      ],
                      if (state.navigatorLastSummary != null) ...[
                        const SizedBox(height: 16),
                        _NavigatorSummaryCard(
                          summary: state.navigatorLastSummary!,
                        ),
                      ],
                      const SizedBox(height: 16),
                      _SoundControlsCard(
                        isSoundEnabled: state.isSoundEnabled,
                        currentProfile: currentSegment.playSoundProfile,
                        onToggle: controller.toggleSound,
                      ),
                      const SizedBox(height: 16),
                      _SegmentTimelineCard(state: state),
                      const SizedBox(height: 16),
                      const _QuickPresetEditor(),
                    ],
                  ),
                ),
                if (!finishLocked)
                  _TimerControlBar(
                    state: state,
                    onPrevious: controller.previousSegment,
                    onToggle: () async {
                      if (state.isRunning) {
                        await controller.toggleStartStop();
                        return;
                      }
                      final granted =
                          await TimerPermissionService.ensureTimerPermissions(
                        context,
                      );
                      ref.invalidate(timerPermissionStatusProvider);
                      if (!granted) return;
                      await controller.toggleStartStop();
                    },
                    onReset: controller.reset,
                    onSkip: controller.skipSegment,
                    l10n: l10n,
                  ),
              ],
            ),
          ),
        ),
      );
    }

    final scaffold = buildTimerScaffold();
    if (!widget.useForegroundTask) {
      return scaffold;
    }
    return WithForegroundTask(child: scaffold);
  }
}
