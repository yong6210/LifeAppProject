import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/timer/timer_dependencies.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/features/timer/timer_plan.dart';
import 'package:life_app/features/timer/timer_state.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/l10n/l10n_loader.dart';
import 'package:life_app/models/routine.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/session_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/providers/feature_flags.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/providers/accessibility_providers.dart';
import 'package:life_app/services/audio/sleep_sound_catalog.dart';
import 'package:life_app/services/audio/sleep_sound_analyzer.dart';
import 'package:life_app/services/audio/workout_cue_service.dart';
import 'package:life_app/providers/sleep_analysis_providers.dart';
import 'package:life_app/services/audio/timer_audio_service.dart';
import 'package:life_app/providers/diagnostics_providers.dart';
import 'package:life_app/services/diagnostics/timer_diagnostics_service.dart';
import 'package:life_app/features/workout/models/workout_navigator_models.dart';
import 'package:life_app/features/workout/workout_light_presets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:life_app/services/notification_schedule_status.dart';
import 'package:life_app/utils/session_day_accounting.dart';

class _NavigatorCueTrigger {
  _NavigatorCueTrigger({required this.offsetSeconds, required this.message});

  final int offsetSeconds;
  final String message;
  bool triggered = false;
}

class TimerExecutionBusyException extends StateError {
  TimerExecutionBusyException()
      : super('Finish saving the current timer first');
}

class TimerController extends Notifier<TimerState> {
  TimerController(
      {DateTime Function()? now,
      Future<SharedPreferences> Function()? preferences})
      : _now = now ?? DateTime.now,
        _loadPreferences = preferences ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _loadPreferences;

  final DateTime Function() _now;
  bool _completingSegment = false;
  bool _finishingFocus = false;
  bool _preparingWorkout = false;
  FocusFinishReceipt? _pendingFocusFinish;
  FocusFinishReceipt? _lastFocusFinish;
  DateTime? _lastActiveEndedAt;

  void _ensureNoPendingFinish() {
    if (_preparingWorkout ||
        _finishingFocus ||
        _pendingFocusFinish != null ||
        _completingSegment ||
        ref.read(focusCompletionSaveProvider) !=
            FocusCompletionSavePhase.idle) {
      throw TimerExecutionBusyException();
    }
  }

  /// Only the final optional rest in the study flow may be discarded here.
  /// Focus records are already committed; pending writes cannot be bypassed.
  Future<void> endStudyRest() async {
    await _initialization;
    _ensureNoPendingFinish();
    if (!_studyFlow ||
        state.currentSegment.type != 'rest' ||
        !state.isLastSegment) {
      throw StateError('Only the final study rest can be ended here');
    }
    if (state.isRunning) await _pause();
    await _reset();
    ref.read(studyExecutionFinishedProvider.notifier).state = true;
  }

  Future<void> retryFocusCompletion() async {
    await _initialization;
    if (ref.read(focusCompletionSaveProvider) !=
            FocusCompletionSavePhase.failed ||
        state.currentSegment.type != 'focus' ||
        state.segmentRemainingSeconds != 0) {
      return;
    }
    await _completeCurrentSegment(autoAdvance: false);
  }

  void _publishFinish(FocusFinishPhase phase, [FocusFinishReceipt? receipt]) {
    if (phase == FocusFinishPhase.idle) {
      ref.read(studyExecutionFinishedProvider.notifier).state = false;
    }
    ref.read(focusFinishStateProvider.notifier).state =
        FocusFinishState(phase: phase, receipt: receipt);
  }

  /// Pauses before showing the optional outcome question. Cancel leaves paused.
  Future<void> pauseForFocusFinish() async {
    await _initialization;
    _ensureNoPendingFinish();
    if (_completingSegment || state.currentSegment.type != 'focus') {
      throw StateError('Focus segment is not available to finish');
    }
    if (state.isRunning) await _pause();
  }

  Future<FocusFinishReceipt> finishFocusSession({
    StudyOutcome outcome = StudyOutcome.unconfirmed,
    String? task,
  }) async {
    await _initialization;
    if (_finishingFocus ||
        _completingSegment ||
        ref.read(focusCompletionSaveProvider) !=
            FocusCompletionSavePhase.idle) {
      throw StateError('A timer operation is already completing');
    }
    if (_pendingFocusFinish == null &&
        _lastFocusFinish != null &&
        state.sessionStartedAt == null) {
      return _lastFocusFinish!;
    }
    _finishingFocus = true;
    _publishFinish(FocusFinishPhase.saving, _pendingFocusFinish);
    try {
      if (_prefs == null) throw StateError('Recovery storage unavailable');
      if (_pendingFocusFinish == null) {
        if (state.currentSegment.type != 'focus') {
          throw StateError('Only a focus segment can be saved here');
        }
        if (state.isRunning) await _pause();
        final seconds =
            state.segmentTotalSeconds - state.segmentRemainingSeconds;
        if (seconds <= 0 || state.segmentStartedAt == null) {
          throw StateError('There is no elapsed focus time to save');
        }
        final settings = await ref.read(settingsFutureProvider.future);
        final l10n = await _localizations();
        _executionId ??= const Uuid().v4();
        _pendingFocusFinish = FocusFinishReceipt(
          executionId: _executionId!,
          seconds: seconds,
          startedAt: state.segmentStartedAt!,
          endedAt: _lastActiveEndedAt ?? _now(),
          deviceId: settings.deviceId,
          note: task?.trim().isNotEmpty == true
              ? task!.trim()
              : _focusTaskLabel ?? state.currentSegment.labelFor(l10n),
          outcome: outcome,
          daySecondsJson:
              _activeDaySeconds == null ? null : jsonEncode(_activeDaySeconds),
        );
      }
      final receipt = _pendingFocusFinish!;
      // Write the immutable payload before DB commit; retries keep the same ID.
      await _persistState();
      await ref.read(addSessionProvider(receipt.toSession()).future);
      // Keep the journal until both the record and the idle snapshot are durable.
      await _reset();
      _lastFocusFinish = receipt;
      _pendingFocusFinish = null;
      try {
        await _persistState();
      } catch (_) {
        _pendingFocusFinish = receipt;
        rethrow;
      }
      _publishFinish(FocusFinishPhase.saved, receipt);
      ref.read(studyExecutionFinishedProvider.notifier).state = _studyFlow;
      return receipt;
    } catch (_) {
      _publishFinish(
          _pendingFocusFinish == null
              ? FocusFinishPhase.idle
              : FocusFinishPhase.failed,
          _pendingFocusFinish);
      rethrow;
    } finally {
      _finishingFocus = false;
    }
  }

  bool _disposed = false;
  late Future<void> _initialization;
  Timer? _ticker;
  DateTime? _segmentEndAt;
  String? _executionId;
  String? _focusTaskLabel;
  bool _studyFlow = false;
  bool get isStudyFlow => _studyFlow;
  String? get focusTaskLabel => _focusTaskLabel;
  Map<String, int>? _activeDaySeconds = {};
  DateTime? _activeRunStartedAt;
  int _activeRunRemaining = 0;

  void _resetRecording() {
    _lastActiveEndedAt = null;
    _executionId = null;
    _activeDaySeconds = {};
    _activeRunStartedAt = null;
    _activeRunRemaining = 0;
  }

  void _beginActiveRun(DateTime now) {
    _executionId ??= const Uuid().v4();
    _activeRunStartedAt = now;
    _activeRunRemaining = state.segmentRemainingSeconds;
  }

  void _closeActiveRun(int remaining) {
    final start = _activeRunStartedAt;
    final days = _activeDaySeconds;
    if (start != null && days != null) {
      // Match the timer's whole-second pause accounting, excluding paused time.
      final elapsed =
          (_activeRunRemaining - remaining).clamp(0, _activeRunRemaining);
      addActiveSecondsByDay(days, start, elapsed);
      if (elapsed > 0) {
        _lastActiveEndedAt = start.add(Duration(seconds: elapsed));
      }
    }
    _activeRunStartedAt = null;
  }

  TimerPlan? _currentPlan;
  late TimerAudioEngine _audioService;
  late TimerNotificationBridge _notifications;
  late TimerForegroundBridge _foreground;
  late TimerBackgroundBridge _background;
  late WorkoutCueService _workoutCues;
  late TimerDependencies _deps;
  bool _allowHaptics = true;
  SharedPreferences? _prefs;
  String? _workoutPresetId;
  SleepSoundAnalyzer? _sleepSoundAnalyzer;
  bool _sleepCaptureActive = false;
  bool _sleepForegroundActive = false;
  WorkoutNavigatorRoute? _navigatorRoute;
  WorkoutNavigatorTarget? _navigatorTarget;
  final List<_NavigatorCueTrigger> _navigatorCueTriggers = [];
  bool _navigatorVoiceEnabled = true;
  int _navigatorChecklistCheckedCount = 0;

  static const _prefsKey = 'timer_state_v2';
  static const _prefsWorkoutPresetKey = 'workout_light_preset_id';
  static const _notificationIdBase = 4200;

  Future<AppLocalizations> _localizations() => loadAppLocalizations();

  @override
  TimerState build() {
    _deps = ref.read(timerDependenciesProvider);
    _audioService = _deps.audio;
    _notifications = _deps.notifications;
    _foreground = _deps.foreground;
    _background = _deps.background;
    _workoutCues = _deps.workoutCues;
    _allowHaptics = !ref.read(reducedMotionProvider);
    ref.listen<bool>(reducedMotionProvider, (previous, next) {
      _allowHaptics = !next;
    });
    final defaultPlan = TimerPlanFactory.createPlan('focus', Settings());
    _resetRecording();
    state = TimerState.idle(plan: defaultPlan, workoutPresetId: null);

    unawaited(_foreground.ensureInitialized());
    _initialization = Future.microtask(() async {
      await _foreground.ensureInitialized();
      try {
        final prefs = await _loadPreferences();
        _prefs = prefs;
        _workoutPresetId =
            prefs.getString(_prefsWorkoutPresetKey) ?? _workoutPresetId;
      } catch (_) {
        _prefs = null;
      }
      await _audioService.init();
      final savedMode = (await _readPersistedStateMap())?['mode'];
      await _loadPlanAndRestore(
        mode: savedMode is String &&
                const ['focus', 'rest', 'workout', 'sleep', 'custom_routine']
                    .contains(savedMode)
            ? savedMode
            : state.mode,
      );
    });

    final lifecycle = AppLifecycleListener(onResume: () {
      unawaited(refreshNotificationStatus());
    });
    ref.onDispose(() async {
      _disposed = true;
      lifecycle.dispose();
      await _stopTicker();
      await _audioService.dispose();
      // Persisted OS reservations survive provider/app teardown. Only an
      // explicit pause/reset/segment transition cancels them.
      await _foreground.stop();
      await _disposeSleepSoundAnalyzer();
      await _workoutCues.dispose();
    });

    return state;
  }

  void _clearNavigatorContext() {
    if (_navigatorRoute == null &&
        _navigatorTarget == null &&
        _navigatorCueTriggers.isEmpty) {
      return;
    }
    _navigatorRoute = null;
    _navigatorTarget = null;
    _navigatorCueTriggers.clear();
    _navigatorVoiceEnabled = true;
    _navigatorChecklistCheckedCount = 0;
    state = state.copyWith(
      navigatorRoute: null,
      navigatorTarget: null,
      navigatorVoiceEnabled: true,
      navigatorLastCueMessage: null,
      navigatorLastCueAt: null,
    );
  }

  bool get _hasUnfinishedExecution =>
      state.isRunning ||
      state.sessionStartedAt != null ||
      state.segmentStartedAt != null ||
      state.completedSeconds > 0;

  /// Read-only navigation check; never report the placeholder idle state while
  /// persisted execution or a pending save is still being restored.
  Future<bool> hasUnfinishedExecution() async {
    await _initialization;
    return _preparingWorkout ||
        _hasUnfinishedExecution ||
        _pendingFocusFinish != null ||
        _finishingFocus ||
        _completingSegment ||
        ref.read(focusCompletionSaveProvider) != FocusCompletionSavePhase.idle;
  }

  /// Navigation must wait for restoration and must not replace an execution.
  /// Explicit mode changes inside the timer continue to use [selectMode].
  Future<bool> selectModeIfIdle(String mode) async {
    await _initialization;
    _ensureNoPendingFinish();
    if (_hasUnfinishedExecution) return false;
    await _loadPlanAndRestore(mode: mode, forceReset: true);
    return true;
  }

  Future<void> selectMode(String mode) async {
    await _initialization;
    _ensureNoPendingFinish();
    await _loadPlanAndRestore(mode: mode, forceReset: true);
  }

  Future<void> setPreset(String mode, int minutes) async {
    await _initialization;
    _ensureNoPendingFinish();
    // Update settings based on mode
    final settingsRepo = await ref.read(settingsRepoProvider.future);

    switch (mode) {
      case 'focus':
        await settingsRepo.updateFocusMinutes(minutes);
        break;
      case 'rest':
        await settingsRepo.updateRestMinutes(minutes);
        break;
      case 'workout':
        await settingsRepo.updateWorkoutMinutes(minutes);
        break;
      case 'sleep':
        // Sleep doesn't use timer presets in the same way
        break;
    }

    // Invalidate settings and reload plan with new settings
    ref.invalidate(settingsFutureProvider);
    await selectMode(mode);
  }

  /// Reserve preparation before the first side effect. All workout entries
  /// preserve running/paused executions and reject a second overlapping start.
  Future<bool> _prepareWorkout(Future<void> Function() action) async {
    await _initialization;
    if (_preparingWorkout) return false;
    _ensureNoPendingFinish();
    if (_hasUnfinishedExecution) return false;
    _preparingWorkout = true;
    try {
      await action();
      return true;
    } finally {
      _preparingWorkout = false;
    }
  }

  Future<bool> startWorkoutLightPreset(String presetId) async {
    // Preserve the existing pending-save guard even for an invalid preset.
    await _initialization;
    if (_preparingWorkout) return false;
    _ensureNoPendingFinish();
    final preset = _findWorkoutPreset(presetId);
    if (preset == null) return false;
    return _prepareWorkout(() async {
      final soundEnabled = state.isSoundEnabled;
      _studyFlow = false;
      _focusTaskLabel = null;
      final plan = TimerPlanFactory.createWorkoutLightPlan(preset);
      _lastFocusFinish = null;
      _publishFinish(FocusFinishPhase.idle);
      _currentPlan = plan;
      _clearNavigatorContext();
      await _setWorkoutPreset(preset.id);
      unawaited(
        ref
            .read(settingsMutationControllerProvider.notifier)
            .saveLastMode('workout'),
      );

      _resetRecording();
      state = TimerState.idle(
        plan: plan,
        soundEnabled: soundEnabled,
        workoutPresetId: preset.id,
      );
      await _audioService.setEnabled(false);
      await _foreground.stop();
      await _background.cancelGuard();
      await _persistState();
    });
  }

  Future<bool> startCustomRoutine({
    required Routine routine,
    bool autoStart = false,
    bool onlyIfIdle = false,
    bool autoAdvance = true,
    String? focusTaskLabel,
    bool studyFlow = false,
  }) async {
    await _initialization;
    _ensureNoPendingFinish();
    if (onlyIfIdle && _hasUnfinishedExecution) {
      return false;
    }
    final plan =
        TimerPlanFactory.createRoutinePlan(routine, autoAdvance: autoAdvance);
    if (plan == null) {
      return false;
    }
    await _cancelScheduledNotifications();
    await _stopTicker();
    await _audioService.setEnabled(false);
    await _background.cancelGuard();
    await _cancelSleepSoundCapture();
    await _foreground.stop();

    _lastFocusFinish = null;
    _publishFinish(FocusFinishPhase.idle);
    _studyFlow = studyFlow;
    _focusTaskLabel = focusTaskLabel?.trim().isNotEmpty == true
        ? focusTaskLabel!.trim()
        : null;
    _currentPlan = plan;
    _clearNavigatorContext();

    _resetRecording();
    state = TimerState.idle(plan: plan, soundEnabled: state.isSoundEnabled);
    await _persistState();

    if (autoStart && !state.isRunning) {
      await _start();
    }
    return true;
  }

  /// A user-defined countdown. Its elapsed session is not a performance report.
  Future<bool> preparePersonalWorkout({
    required String name,
    required int minutes,
  }) async {
    if (name.trim().isEmpty ||
        name.length > 120 ||
        minutes < 1 ||
        minutes > 180) {
      return false;
    }
    return _prepareWorkout(() async {
      final plan = TimerPlan(mode: 'custom_routine', segments: [
        TimerSegment(
          id: 'personal_workout',
          type: 'workout',
          label: name.trim(),
          duration: Duration(minutes: minutes),
          autoStartNext: false,
        ),
      ]);
      await _cancelScheduledNotifications();
      await _stopTicker();
      await _audioService.setEnabled(false);
      await _background.cancelGuard();
      await _cancelSleepSoundCapture();
      await _foreground.stop();
      _lastFocusFinish = null;
      _publishFinish(FocusFinishPhase.idle);
      _studyFlow = false;
      _focusTaskLabel = null;
      _currentPlan = plan;
      _clearNavigatorContext();
      _resetRecording();
      state = TimerState.idle(plan: plan, soundEnabled: state.isSoundEnabled);
      await _persistState();
    });
  }

  Future<bool> startNavigatorWorkout({
    required WorkoutNavigatorRoute route,
    required WorkoutNavigatorTarget target,
    required bool voiceGuidanceEnabled,
    required int checklistCheckedCount,
  }) =>
      _prepareWorkout(() async {
        final soundEnabled = state.isSoundEnabled;
        await _cancelScheduledNotifications();
        await _stopTicker();
        await _audioService.setEnabled(false);
        await _background.cancelGuard();
        await _cancelSleepSoundCapture();
        await _foreground.stop();

        _navigatorRoute = route;
        _navigatorTarget = target;
        _navigatorCueTriggers
          ..clear()
          ..addAll(
            route.voiceCues
                .map(
                  (cue) => _NavigatorCueTrigger(
                    offsetSeconds:
                        cue.offset.inSeconds.clamp(0, 24 * 3600).toInt(),
                    message: cue.message,
                  ),
                )
                .toList()
              ..sort((a, b) => a.offsetSeconds.compareTo(b.offsetSeconds)),
          );
        _navigatorVoiceEnabled = voiceGuidanceEnabled;
        _navigatorChecklistCheckedCount = checklistCheckedCount;

        _studyFlow = false;
        _focusTaskLabel = null;
        final plan = _buildNavigatorPlan(route);
        _lastFocusFinish = null;
        _publishFinish(FocusFinishPhase.idle);
        _currentPlan = plan;
        _resetRecording();
        state = TimerState.idle(
          plan: plan,
          soundEnabled: soundEnabled,
          navigatorRoute: route,
          navigatorTarget: target,
          navigatorVoiceEnabled: voiceGuidanceEnabled,
          navigatorLastSummary: null,
          workoutPresetId: null,
        );

        await AnalyticsService.logEvent('workout_navigator_start_session', {
          'route_id': route.id,
          'target_type': target.type.name,
          'target_value': target.value,
          'voice_guidance_enabled': voiceGuidanceEnabled,
          'checklist_checked_count': checklistCheckedCount,
        });

        await _persistState();
        await _start();
      });

  Future<void> refreshCurrentPlan() async {
    await _initialization;
    _ensureNoPendingFinish();
    await _loadPlanAndRestore(mode: state.mode, forceReset: true);
  }

  Future<void> toggleSound() async {
    await _initialization;
    _ensureNoPendingFinish();
    final enabled = !state.isSoundEnabled;
    state = state.copyWith(isSoundEnabled: enabled);
    if (enabled) {
      await _audioService.setEnabled(
        true,
        profile: state.currentSegment.playSoundProfile,
      );
    } else {
      await _audioService.setEnabled(false);
    }
    await _persistState();
  }

  Future<void> toggleStartStop() async {
    await _initialization;
    _ensureNoPendingFinish();
    // A user action can arrive after the deadline but before the next tick.
    // Commit that elapsed segment instead of pausing at zero (which could
    // later reset without a record). Also recover older paused-zero snapshots.
    if (state.isRunning) _recalculateRemaining();
    if (state.segmentStartedAt != null && state.segmentRemainingSeconds == 0) {
      await _completeCurrentSegment(autoAdvance: false);
    } else if (state.isRunning) {
      await _pause();
    } else {
      await _start();
    }
  }

  Future<void> reset() async {
    await _initialization;
    _ensureNoPendingFinish();
    await _reset();
  }

  /// Stops execution before the app is locked for deletion on its next launch.
  /// Records are deliberately left intact until that fresh-process cleanup.
  Future<void> stopForLocalDeletion() async {
    await _initialization;
    _disposed = true;
    final errors = <Object>[];
    for (final stop in <Future<void> Function()>[
      _stopTicker,
      () => _audioService.setEnabled(false),
      _cancelScheduledNotifications,
      _background.cancelGuard,
      () async {
        if (_sleepSoundAnalyzer != null) await _sleepSoundAnalyzer!.stop();
        _sleepCaptureActive = false;
      },
      _foreground.stop,
      _workoutCues.dispose,
    ]) {
      try {
        await stop();
      } catch (error) {
        errors.add(error);
      }
    }
    if (errors.isNotEmpty) throw StateError('Some timer services did not stop');
  }

  Future<void> _reset({int? preserveNotificationId}) async {
    if (!_finishingFocus) {
      _lastFocusFinish = null;
      _publishFinish(FocusFinishPhase.idle);
    }
    _clearNavigatorContext();
    final previousPresetId = state.workoutPresetId;
    final plan =
        _currentPlan ?? TimerPlanFactory.createPlan(state.mode, Settings());
    _resetRecording();
    state = TimerState.idle(
      plan: plan,
      soundEnabled: state.isSoundEnabled,
      workoutPresetId: previousPresetId,
    );
    await _stopTicker();
    await _audioService.setEnabled(false);
    await _cancelScheduledNotifications(preserveId: preserveNotificationId);
    await _foreground.stop();
    await _background.cancelGuard();
    await _cancelSleepSoundCapture();
    await _persistState();
    await AnalyticsService.logEvent('session_reset', {'mode': state.mode});
  }

  Future<void> skipSegment() async {
    await _initialization;
    _ensureNoPendingFinish();
    if (_currentPlan == null) return;
    if (state.isLastSegment) {
      await reset();
      return;
    }
    await _completeCurrentSegment(record: false, autoAdvance: true);
    await AnalyticsService.logEvent('segment_skip', {
      'mode': state.mode,
      'navigator_route_id': _navigatorRoute?.id,
    });
  }

  Future<void> previousSegment() async {
    await _initialization;
    _ensureNoPendingFinish();
    if (_currentPlan == null) return;
    final idx = state.currentSegmentIndex;
    if (idx == 0) {
      await reset();
      return;
    }
    await _stopTicker();
    _resetRecording();
    final remainingAfter = _remainingSecondsAfter(idx - 1) +
        state.segments[idx - 1].duration.inSeconds;
    state = state.copyWith(
      currentSegmentIndex: idx - 1,
      segmentRemainingSeconds: state.segments[idx - 1].duration.inSeconds,
      remainingSeconds: remainingAfter,
      isRunning: false,
      segmentStartedAt: null,
      sessionStartedAt: state.sessionStartedAt,
    );
    await _audioService.updateProfile(
      state.isSoundEnabled ? state.currentSegment.playSoundProfile : null,
    );
    await _cancelScheduledNotifications();
    await _persistState();
    await AnalyticsService.logEvent('segment_rewind', {
      'mode': state.mode,
      'target_segment': state.currentSegment.id,
      'navigator_route_id': _navigatorRoute?.id,
    });
  }

  Future<void> _loadPlanAndRestore({
    required String mode,
    bool forceReset = false,
  }) async {
    final settings = await ref.read(settingsFutureProvider.future);
    await _audioService.configureSleepAmbience(
      white: settings.sleepMixerWhiteLevel,
      pink: settings.sleepMixerPinkLevel,
      brown: settings.sleepMixerBrownLevel,
      presetId: settings.sleepMixerPresetId.isEmpty
          ? SleepSoundCatalog.defaultPresetId
          : settings.sleepMixerPresetId,
    );
    final persistedState = forceReset ? null : await _readPersistedStateMap();
    // A pending DB write belongs to its execution, not the current plan. Keep
    // it even when settings or an app update change the reconstructed segments.
    _restoreFinishReceipt(persistedState);
    _focusTaskLabel = persistedState?['focusTaskLabel'] as String?;
    _studyFlow = persistedState?['studyFlow'] == true;
    final resolution = _resolvePlan(
      mode: mode,
      settings: settings,
      persistedState: persistedState,
    );
    final plan = resolution.plan;
    final presetId = resolution.presetId;
    _currentPlan = plan;
    _clearNavigatorContext();

    final restored =
        forceReset ? false : await _restoreState(plan, persistedState);
    if (!restored) {
      _resetRecording();
      state = TimerState.idle(
        plan: plan,
        soundEnabled: state.isSoundEnabled,
        workoutPresetId: presetId,
      );
      await _stopTicker();
      if (forceReset || persistedState != null) {
        await _cancelScheduledNotifications();
      }
      await _foreground.stop();
      await _background.cancelGuard();
      await _persistState();
    }
  }

  void _restoreFinishReceipt(Map<String, dynamic>? map) {
    final pending = map?['pendingFocusFinish'];
    final lastFinish = map?['lastFocusFinish'];
    _pendingFocusFinish = pending is Map
        ? FocusFinishReceipt.fromJson(Map<String, dynamic>.from(pending))
        : null;
    _lastFocusFinish = lastFinish is Map
        ? FocusFinishReceipt.fromJson(Map<String, dynamic>.from(lastFinish))
        : null;
    _publishFinish(
        _pendingFocusFinish != null
            ? FocusFinishPhase.failed
            : _lastFocusFinish != null
                ? FocusFinishPhase.saved
                : FocusFinishPhase.idle,
        _pendingFocusFinish ?? _lastFocusFinish);
  }

  Future<Map<String, dynamic>?> _readPersistedStateMap() async {
    final prefs = _prefs;
    if (prefs == null) return null;
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  ({TimerPlan plan, String? presetId}) _resolvePlan({
    required String mode,
    required Settings settings,
    Map<String, dynamic>? persistedState,
  }) {
    if (mode == 'custom_routine') {
      final customPlan = persistedState?['customPlan'];
      if (customPlan is Map<String, dynamic>) {
        final rawSegments = customPlan['segments'];
        if (rawSegments is List) {
          final segments = rawSegments
              .map<Map<String, dynamic>>(
                (item) => Map<String, dynamic>.from(item as Map),
              )
              .toList();
          final plan = TimerPlanFactory.planFromSerializedSegments(
            segments,
            mode: 'custom_routine',
          );
          if (plan != null) {
            return (plan: plan, presetId: null);
          }
        }
      }
    }
    if (mode == 'workout') {
      final hasPersistedKey =
          persistedState?.containsKey('workoutPresetId') ?? false;
      final storedPreset = persistedState?['workoutPresetId'];
      final candidateId =
          hasPersistedKey ? storedPreset as String? : _workoutPresetId;
      final preset = _findWorkoutPreset(candidateId);
      if (preset != null) {
        _workoutPresetId = preset.id;
        return (
          plan: TimerPlanFactory.createWorkoutLightPlan(preset),
          presetId: preset.id,
        );
      }
    }
    return (plan: TimerPlanFactory.createPlan(mode, settings), presetId: null);
  }

  Future<bool> _restoreState(
    TimerPlan plan,
    Map<String, dynamic>? persistedState,
  ) async {
    var map = persistedState;
    map ??= await _readPersistedStateMap();
    if (map == null) {
      return false;
    }

    if (map['mode'] != plan.mode) {
      return false;
    }
    final segmentsData =
        (map['segments'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
    if (!_segmentsMatch(plan.segments, segmentsData)) {
      return false;
    }

    final storedPresetId = map['workoutPresetId'];
    final workoutPresetId =
        storedPresetId is String && storedPresetId.isNotEmpty
            ? storedPresetId
            : null;
    if (workoutPresetId != null) {
      _workoutPresetId = workoutPresetId;
    }

    final currentIndex = (map['currentIndex'] as num?)?.toInt() ?? 0;
    if (currentIndex < 0 || currentIndex >= plan.segments.length) return false;
    final segmentRemaining = (map['segmentRemaining'] as num?)?.toInt() ??
        plan.segments[currentIndex].duration.inSeconds;
    _lastActiveEndedAt =
        DateTime.tryParse(map['lastActiveEndedAt'] as String? ?? '');
    final isRunning = map['isRunning'] as bool? ?? false;
    final soundEnabled = map['isSoundEnabled'] as bool? ?? false;
    final sessionStartedAt = map['sessionStartedAt'] != null
        ? DateTime.parse(map['sessionStartedAt'] as String)
        : null;
    final segmentStartedAt = map['segmentStartedAt'] != null
        ? DateTime.parse(map['segmentStartedAt'] as String)
        : null;

    _executionId = map['executionId'] as String?;
    if (_executionId == null && segmentStartedAt != null) {
      // Deterministic fallback for pre-key snapshots; no random key on replay.
      _executionId = 'legacy:${segmentStartedAt.toUtc().toIso8601String()}:'
          '${plan.mode}:$currentIndex:${plan.segments[currentIndex].id}';
    }
    final savedDays = map['activeDaySeconds'];
    _activeDaySeconds = savedDays is Map
        ? savedDays.map(
            (key, value) => MapEntry(key as String, (value as num).toInt()))
        : null;
    _activeRunStartedAt =
        DateTime.tryParse(map['activeRunStartedAt'] as String? ?? '');
    _activeRunRemaining = (map['activeRunRemaining'] as num?)?.toInt() ?? 0;

    // Older snapshots lack a deadline. Preserve their remaining time paused:
    // their start timestamp may describe a previous resume, not the saved tick.
    final deadline = DateTime.tryParse(map['segmentEndAt'] as String? ?? '');
    final canResume = _pendingFocusFinish == null &&
        (isRunning || map['completionPending'] == true) &&
        deadline != null;
    final computedSegmentRemaining = canResume
        ? _secondsUntil(
            deadline, plan.segments[currentIndex].duration.inSeconds)
        : segmentRemaining.clamp(
            0, plan.segments[currentIndex].duration.inSeconds);
    final newRemaining = computedSegmentRemaining +
        _remainingSecondsAfter(currentIndex + 1, plan: plan);

    final navigatorVoiceEnabled = map['navigatorVoiceEnabled'] as bool? ?? true;

    state = TimerState(
      mode: plan.mode,
      segments: plan.segments,
      currentSegmentIndex: currentIndex.clamp(0, plan.segments.length - 1),
      totalSeconds: plan.totalSeconds,
      remainingSeconds: newRemaining,
      segmentRemainingSeconds: computedSegmentRemaining,
      isRunning: canResume && computedSegmentRemaining > 0,
      sessionStartedAt: sessionStartedAt,
      segmentStartedAt: segmentStartedAt,
      isSoundEnabled: soundEnabled,
      navigatorRoute: null,
      navigatorTarget: null,
      navigatorVoiceEnabled: navigatorVoiceEnabled,
      workoutPresetId: workoutPresetId,
    );

    final lastCueMessage = map['navigatorLastCueMessage'] as String?;
    final lastCueAtRaw = map['navigatorLastCueAt'] as String?;
    final lastCueAt =
        lastCueAtRaw != null ? DateTime.tryParse(lastCueAtRaw) : null;
    if (lastCueMessage != null) {
      state = state.copyWith(
        navigatorLastCueMessage: lastCueMessage,
        navigatorLastCueAt: lastCueAt,
      );
    }

    final l10n = await _localizations();
    if (canResume && computedSegmentRemaining == 0) {
      _segmentEndAt = deadline;
      await _completeCurrentSegment(autoAdvance: false);
      return true;
    }
    if (state.isRunning) {
      _segmentEndAt = deadline;
      await _startTicker(resume: true);
      await _audioService.setEnabled(
        state.isSoundEnabled,
        profile: state.currentSegment.playSoundProfile,
      );
      await _scheduleNotification(deadline!, state.currentSegment);
      final smartConfig = state.currentSegment.smartAlarm;
      final segmentLabel = state.currentSegment.labelFor(l10n);
      final runningText = l10n.tr('foreground_notification_segment_remaining', {
        'segment': segmentLabel,
        'time': _formatForegroundDuration(l10n, state.segmentRemainingSeconds),
      });
      await _foreground.start(
        title: l10n.tr('foreground_notification_running_title'),
        text: runningText,
        mode: state.mode,
        segmentLabel: segmentLabel,
        segmentEndAt: _segmentEndAt!,
        smartWindowStart: smartConfig != null
            ? _segmentEndAt!.subtract(smartConfig.windowDuration)
            : null,
        smartInterval: smartConfig?.intervalDuration,
      );
      await _background.scheduleGuard();
    } else {
      // A prior pause may have saved while cancellation failed. Reconcile with
      // the pending request list instead of assuming the alarm disappeared.
      await _cancelScheduledNotifications();
      await _audioService.setEnabled(false);
      await _foreground.stop();
      await _background.cancelGuard();
    }

    return true;
  }

  bool _segmentsMatch(
    List<TimerSegment> planSegments,
    List<Map<String, dynamic>> savedSegments,
  ) {
    if (planSegments.length != savedSegments.length) return false;
    for (var i = 0; i < planSegments.length; i++) {
      if (planSegments[i].id != savedSegments[i]['id']) return false;
      if (planSegments[i].duration.inSeconds !=
          (savedSegments[i]['duration'] as num?)?.toInt()) {
        return false;
      }
    }
    return true;
  }

  Future<void> _start() async {
    _lastFocusFinish = null;
    _publishFinish(FocusFinishPhase.idle);
    if (_currentPlan == null) {
      await _loadPlanAndRestore(mode: state.mode, forceReset: true);
    }
    if (state.remainingSeconds <= 0) {
      await reset();
      return;
    }
    final existingSessionStart = state.sessionStartedAt;
    final now = _now();
    final l10n = await _localizations();
    if (_allowHaptics) {
      HapticFeedback.mediumImpact();
    }
    state = state.copyWith(
      isRunning: true,
      sessionStartedAt: state.sessionStartedAt ?? now,
      segmentStartedAt: state.segmentStartedAt ?? now,
    );
    _segmentEndAt = now.add(Duration(seconds: state.segmentRemainingSeconds));
    _beginActiveRun(now);
    // Write the identity before any tick can commit a completed record.
    await _persistState();
    await _startTicker();
    await _audioService.setEnabled(
      state.isSoundEnabled,
      profile: state.currentSegment.playSoundProfile,
    );
    await _scheduleNotification(_segmentEndAt!, state.currentSegment);
    final smartConfig = state.currentSegment.smartAlarm;
    final segmentLabel = state.currentSegment.labelFor(l10n);
    final runningTitle = l10n.tr('foreground_notification_running_title');
    final runningText = l10n.tr('foreground_notification_segment_remaining', {
      'segment': segmentLabel,
      'time': _formatForegroundDuration(l10n, state.segmentRemainingSeconds),
    });
    await _foreground.start(
      title: runningTitle,
      text: runningText,
      mode: state.mode,
      segmentLabel: segmentLabel,
      segmentEndAt: _segmentEndAt!,
      smartWindowStart: smartConfig != null
          ? _segmentEndAt!.subtract(smartConfig.windowDuration)
          : null,
      smartInterval: smartConfig?.intervalDuration,
    );
    await _persistState();
    await _background.scheduleGuard();
    await _startSleepSoundCaptureIfNeeded(state.currentSegment);
    if (state.mode == 'workout') {
      await _maybeSpeakWorkoutCue(state.currentSegment, l10n);
    }

    final sessionStartedAt = state.sessionStartedAt ?? now;
    final elapsed = now.difference(sessionStartedAt).inSeconds;
    final eventName =
        existingSessionStart == null ? 'session_start' : 'session_resume';
    await AnalyticsService.logEvent(eventName, {
      'mode': state.mode,
      'segment_id': state.currentSegment.id,
      'segment_label': segmentLabel,
      'plan_segments': state.segments.length,
      'sound_enabled': state.isSoundEnabled,
      'elapsed_sec': elapsed,
      'navigator_route_id': _navigatorRoute?.id,
      'navigator_target_type': _navigatorTarget?.type.name,
      'navigator_target_value': _navigatorTarget?.value,
      'navigator_voice_enabled': _navigatorVoiceEnabled,
      'navigator_checklist_checked_count': _navigatorChecklistCheckedCount,
    });
  }

  Future<void> _pause() async {
    _recalculateRemaining();
    _closeActiveRun(state.segmentRemainingSeconds);
    state = state.copyWith(isRunning: false);
    await _stopTicker();
    await _cancelScheduledNotifications();
    await _audioService.setEnabled(false);
    await _foreground.stop();
    await _background.cancelGuard();
    await _cancelSleepSoundCapture();
    await _persistState();
    final startedAt = state.sessionStartedAt;
    final elapsed =
        startedAt != null ? _now().difference(startedAt).inSeconds : 0;
    await AnalyticsService.logEvent('session_pause', {
      'mode': state.mode,
      'segment_id': state.currentSegment.id,
      'remaining_sec': state.remainingSeconds,
      'elapsed_sec': elapsed,
      'navigator_route_id': _navigatorRoute?.id,
      'navigator_voice_enabled': _navigatorVoiceEnabled,
      'navigator_checklist_checked_count': _navigatorChecklistCheckedCount,
    });
  }

  Future<void> _startTicker({bool resume = false}) async {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    if (!resume) {
      _tick();
    }
  }

  Future<void> _stopTicker() async {
    _ticker?.cancel();
    _ticker = null;
    _segmentEndAt = null;
  }

  Future<void> _tick() async {
    if (!state.isRunning || _completingSegment || _finishingFocus) return;
    if (_segmentEndAt == null) return;
    final now = _now();
    final segmentRemaining =
        _secondsUntil(_segmentEndAt!, state.segmentTotalSeconds);

    final remaining = segmentRemaining +
        _remainingSecondsAfter(state.currentSegmentIndex + 1);

    state = state.copyWith(
      segmentRemainingSeconds: segmentRemaining,
      remainingSeconds: remaining,
    );

    if (_navigatorRoute != null) {
      _processNavigatorCues(now);
    }

    if (segmentRemaining <= 0) {
      await _completeCurrentSegment();
    } else {
      await _persistState();
    }
  }

  Future<void> _completeCurrentSegment({
    bool record = true,
    bool autoAdvance = true,
  }) async {
    if (_completingSegment || _finishingFocus) return;
    _completingSegment = true;
    _ticker?.cancel();
    _ticker = null;
    // The OS owns delivery at the deadline. Keep that reservation/delivered
    // alert through natural completion, even if its receiver runs after us.
    final preserveNotificationId = record &&
            state.isLastSegment &&
            _segmentEndAt != null &&
            !_segmentEndAt!.isAfter(_now())
        ? _notificationRepairId
        : null;
    try {
      await _cancelScheduledNotifications(preserveId: preserveNotificationId);

      final segment = state.currentSegment;
      if (_allowHaptics) {
        HapticFeedback.lightImpact();
      }
      final now = _now();
      final l10n = await _localizations();
      final segmentLabel = segment.labelFor(l10n);
      if (_segmentEndAt != null) {
        final skewMs = now.difference(_segmentEndAt!).inMilliseconds;
        await AnalyticsService.logEvent('timer_accuracy_sample', {
          'mode': state.mode,
          'segment_id': segment.id,
          'segment_label': segmentLabel,
          'skew_ms': skewMs,
        });
        final diagnostics = await ref.read(
          timerDiagnosticsServiceProvider.future,
        );
        unawaited(
          diagnostics.appendAccuracySample(
            TimerAccuracySample(
              recordedAt: now.toUtc(),
              mode: state.mode,
              segmentId: segment.id,
              segmentLabel: segmentLabel,
              skewMs: skewMs,
            ),
          ),
        );
      }
      if (record && segment.recordSession) {
        if (segment.type == 'focus') {
          ref.read(focusCompletionSaveProvider.notifier).state =
              FocusCompletionSavePhase.saving;
          try {
            await _recordSession(segment, l10n: l10n);
          } catch (_) {
            // Keep the completed segment and its deadline for a same-ID retry.
            // Never advance or report success before the DB acknowledges it.
            state = state.copyWith(isRunning: false);
            ref.read(focusCompletionSaveProvider.notifier).state =
                FocusCompletionSavePhase.failed;
            try {
              await _persistState();
            } catch (_) {/* Retry remains visible. */}
            try {
              await _audioService.setEnabled(false);
            } catch (_) {/* Best effort. */}
            try {
              await _foreground.stop();
            } catch (_) {/* Best effort. */}
            try {
              await _background.cancelGuard();
            } catch (_) {/* Best effort. */}
            return;
          }
        } else {
          await _recordSession(segment, l10n: l10n);
        }
      }

      final isSleepRecordingSegment =
          segment.type == 'sleep' && segment.recordSession;
      if (isSleepRecordingSegment) {
        await _finalizeSleepSoundCapture(saveSummary: record);
      }

      await AnalyticsService.logEvent('segment_complete', {
        'mode': state.mode,
        'segment_id': segment.id,
        'segment_label': segmentLabel,
        'segment_type': segment.type,
        'duration_sec': segment.duration.inSeconds,
        'navigator_route_id': _navigatorRoute?.id,
        'navigator_voice_enabled': _navigatorVoiceEnabled,
      });

      if (state.isLastSegment) {
        if (state.mode == 'workout') {
          await _workoutCues.speakComplete(l10n: l10n);
        }
        await _audioService.setEnabled(false);
        final startedAt = state.sessionStartedAt;
        final elapsed = startedAt != null
            ? now.difference(startedAt).inSeconds
            : _currentPlan?.totalSeconds ?? 0;
        await AnalyticsService.logEvent('session_end', {
          'mode': state.mode,
          'duration_sec': elapsed,
          'segments': state.segments.length,
          'navigator_route_id': _navigatorRoute?.id,
          'navigator_target_type': _navigatorTarget?.type.name,
          'navigator_target_value': _navigatorTarget?.value,
          'navigator_voice_enabled': _navigatorVoiceEnabled,
          'navigator_checklist_checked_count': _navigatorChecklistCheckedCount,
        });
        await AnalyticsService.logEvent('routine_complete', {
          'mode': state.mode,
          'duration_sec': elapsed,
          'segments': state.segments.length,
          'navigator_route_id': _navigatorRoute?.id,
          'navigator_voice_enabled': _navigatorVoiceEnabled,
          'navigator_checklist_checked_count': _navigatorChecklistCheckedCount,
        });
        NavigatorCompletionSummary? summary;
        if (_navigatorRoute != null) {
          summary = NavigatorCompletionSummary(
            routeId: _navigatorRoute!.id,
            completedAt: now,
            elapsedSeconds: elapsed,
            targetType: _navigatorTarget?.type,
            targetValue: _navigatorTarget?.value,
            voiceGuidanceEnabled: _navigatorVoiceEnabled,
            checklistCheckedCount: _navigatorChecklistCheckedCount,
          );
        }
        await _reset(preserveNotificationId: preserveNotificationId);
        if (summary != null) {
          state = state.copyWith(
            navigatorLastSummary: summary,
            navigatorLastCueMessage: null,
            navigatorLastCueAt: null,
          );
        }
        await _clearPersistedState();
        ref.read(studyExecutionFinishedProvider.notifier).state = _studyFlow;
        // Do not send an additional immediate alert. A failed reservation is
        // reported while running; finishing/late restoration must not re-alert.
        return;
      }

      _resetRecording();
      final nextIndex = state.currentSegmentIndex + 1;
      final nextSegment = state.segments[nextIndex];
      final remaining = nextSegment.duration.inSeconds +
          _remainingSecondsAfter(nextIndex + 1);

      final continueRunning =
          autoAdvance && segment.autoStartNext && state.isRunning;
      state = state.copyWith(
        currentSegmentIndex: nextIndex,
        segmentRemainingSeconds: nextSegment.duration.inSeconds,
        remainingSeconds: remaining,
        isRunning: continueRunning,
        segmentStartedAt: continueRunning ? _now() : null,
      );

      if (continueRunning && state.isSoundEnabled) {
        await _audioService.updateProfile(nextSegment.playSoundProfile);
      } else if (!state.isRunning) {
        await _audioService.setEnabled(false);
      }

      if (state.mode == 'workout') {
        await _maybeSpeakWorkoutCue(nextSegment, l10n);
      }

      if (state.isRunning) {
        final runStart = _now();
        _beginActiveRun(runStart);
        _segmentEndAt = runStart.add(
          Duration(seconds: state.segmentRemainingSeconds),
        );
        await _persistState();
        await _scheduleNotification(_segmentEndAt!, nextSegment);
        await _startTicker();
        await _startSleepSoundCaptureIfNeeded(nextSegment);
        final smartConfig = nextSegment.smartAlarm;
        final nextLabel = nextSegment.labelFor(l10n);
        final nextText = l10n.tr('foreground_notification_segment_remaining', {
          'segment': nextLabel,
          'time':
              _formatForegroundDuration(l10n, state.segmentRemainingSeconds),
        });
        await _foreground.update(
          title: l10n.tr('foreground_notification_running_title'),
          text: nextText,
          mode: state.mode,
          segmentLabel: nextLabel,
          segmentEndAt: _segmentEndAt!,
          smartWindowStart: smartConfig != null
              ? _segmentEndAt!.subtract(smartConfig.windowDuration)
              : null,
          smartInterval: smartConfig?.intervalDuration,
        );
        await _background.scheduleGuard();
      } else {
        _segmentEndAt = null;
        await _foreground.stop();
        await _background.cancelGuard();
      }

      await _persistState();
    } finally {
      _completingSegment = false;
      if (!_disposed &&
          ref.read(focusCompletionSaveProvider) ==
              FocusCompletionSavePhase.saving) {
        ref.read(focusCompletionSaveProvider.notifier).state =
            FocusCompletionSavePhase.idle;
      }
    }
  }

  Future<void> _maybeSpeakWorkoutCue(
    TimerSegment segment,
    AppLocalizations l10n,
  ) async {
    if (state.mode != 'workout' || _navigatorRoute != null) {
      return;
    }
    final round = _workoutRoundFromSegment(segment);
    if (round == null) {
      return;
    }
    final totalRounds = _workoutRoundTotal();
    if (totalRounds == 0) {
      return;
    }
    if (segment.type == 'workout') {
      await _workoutCues.speakRoundStart(
        l10n: l10n,
        round: round,
        totalRounds: totalRounds,
      );
    } else if (segment.type == 'rest') {
      await _workoutCues.speakRest(
        l10n: l10n,
        seconds: segment.duration.inSeconds,
      );
    }
  }

  int? _workoutRoundFromSegment(TimerSegment segment) {
    if (!segment.id.startsWith('workout_')) {
      return null;
    }
    final parts = segment.id.split('_');
    if (parts.length < 3) {
      return null;
    }
    return int.tryParse(parts.last);
  }

  int _workoutRoundTotal() {
    return state.segments
        .where((segment) => segment.id.startsWith('workout_active_'))
        .length;
  }

  Future<void> _startSleepSoundCaptureIfNeeded(TimerSegment segment) async {
    if (segment.type != 'sleep' ||
        !segment.recordSession ||
        !ref.read(sleepSoundCaptureRequestedProvider)) {
      return;
    }
    _sleepSoundAnalyzer ??= SleepSoundAnalyzer();
    final started = await _sleepSoundAnalyzer!.start();
    if (started) {
      _sleepCaptureActive = true;
      if (Platform.isAndroid && ref.read(sleepSoundFeatureEnabledProvider)) {
        await _foreground.setSleepSoundActive(
          active: true,
          startedAt: _now(),
        );
        _sleepForegroundActive = true;
      }
      await AnalyticsService.logEvent('sleep_sound_capture_started', {
        'segment_id': segment.id,
        'duration_target_sec': segment.duration.inSeconds,
      });
    }
  }

  Future<void> _finalizeSleepSoundCapture({required bool saveSummary}) async {
    if (_sleepSoundAnalyzer == null || !_sleepCaptureActive) {
      return;
    }
    try {
      final summary = await _sleepSoundAnalyzer!.stop();
      _sleepCaptureActive = false;
      await _stopSleepSoundForegroundIfNeeded();
      if (!saveSummary) {
        return;
      }
      await ref.read(saveSleepSoundSummaryProvider(summary).future);
      ref.invalidate(latestSleepSoundSummaryProvider);
      await AnalyticsService.logEvent('sleep_sound_capture_saved', {
        'duration_sec': summary.duration.inSeconds,
        'loud_events': summary.loudEventCount,
        'restful_ratio': summary.restfulSampleRatio,
      });
    } catch (error, stack) {
      debugPrint('SleepSoundAnalyzer finalize error: $error');
      await AnalyticsService.recordError(
        error,
        stack,
        reason: 'sleep_sound_finalize',
      );
      _sleepCaptureActive = false;
      await _stopSleepSoundForegroundIfNeeded();
    }
  }

  Future<void> _cancelSleepSoundCapture() async {
    if (_sleepSoundAnalyzer == null) {
      return;
    }
    if (_sleepCaptureActive) {
      try {
        await _sleepSoundAnalyzer!.stop();
      } catch (error) {
        debugPrint('SleepSoundAnalyzer cancel error: $error');
      }
      _sleepCaptureActive = false;
    }
    await _stopSleepSoundForegroundIfNeeded();
  }

  Future<void> _disposeSleepSoundAnalyzer() async {
    if (_sleepSoundAnalyzer == null) {
      return;
    }
    await _cancelSleepSoundCapture();
    await _sleepSoundAnalyzer!.dispose();
    _sleepSoundAnalyzer = null;
  }

  Future<void> _stopSleepSoundForegroundIfNeeded() async {
    if (!_sleepForegroundActive) {
      return;
    }
    if (Platform.isAndroid) {
      await _foreground.setSleepSoundActive(active: false);
    }
    _sleepForegroundActive = false;
  }

  Future<void> _recordSession(
    TimerSegment segment, {
    AppLocalizations? l10n,
  }) async {
    final settings = await ref.read(settingsFutureProvider.future);
    final now = _now();
    final localizations = l10n ?? await _localizations();
    if (_prefs == null) {
      throw StateError('Cannot save a session without its recovery snapshot');
    }
    _closeActiveRun(0);
    _executionId ??= const Uuid().v4();
    // A crash after DB commit can replay this exact identity and allocation.
    await _persistState();
    final session = Session()
      ..executionId = _executionId
      ..activeDaySecondsJson =
          _activeDaySeconds == null ? null : jsonEncode(_activeDaySeconds)
      ..type = segment.type
      ..startedAt = (state.segmentStartedAt ?? now)
      // Paused-zero recovery has no live deadline. Its last active end was
      // persisted before the pause; time spent away must not move that end.
      ..endedAt = _segmentEndAt ?? _lastActiveEndedAt ?? now
      ..activeSeconds = segment.duration.inSeconds
      ..deviceId = settings.deviceId
      ..tags = segment.type == 'focus' ? ['timer_end:elapsed'] : []
      ..note = segment.type == 'focus' && _focusTaskLabel != null
          ? _focusTaskLabel
          : segment.labelFor(localizations);
    if (segment.type == 'workout' && state.navigatorRoute != null) {
      session.navigatorRouteId = state.navigatorRoute!.id;
      session.navigatorTargetType = state.navigatorTarget?.type.name;
      session.navigatorTargetValue = state.navigatorTarget?.value;
      session.navigatorVoiceEnabled = state.navigatorVoiceEnabled;
    }
    await ref.read(addSessionProvider(session).future);
  }

  void _recalculateRemaining() {
    if (_segmentEndAt == null) return;
    final segmentRemaining =
        _secondsUntil(_segmentEndAt!, state.segmentTotalSeconds);
    final totalRemaining = segmentRemaining +
        _remainingSecondsAfter(state.currentSegmentIndex + 1);
    state = state.copyWith(
      segmentRemainingSeconds: segmentRemaining,
      remainingSeconds: totalRemaining,
    );
  }

  int _secondsUntil(DateTime deadline, int maximum) {
    // Ceil prevents completing a segment before its actual deadline.
    return (deadline.difference(_now()).inMicroseconds /
            Duration.microsecondsPerSecond)
        .ceil()
        .clamp(0, maximum);
  }

  int _remainingSecondsAfter(int startIndex, {TimerPlan? plan}) {
    final segments = plan?.segments ?? state.segments;
    if (startIndex >= segments.length) return 0;
    var sum = 0;
    for (var i = startIndex; i < segments.length; i++) {
      sum += segments[i].duration.inSeconds;
    }
    return sum;
  }

  String _formatForegroundDuration(AppLocalizations l10n, int seconds) {
    final duration = Duration(seconds: seconds);
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final secs = duration.inSeconds.remainder(60);
    if (hours > 0) {
      return l10n.tr('duration_hours_minutes', {
        'hours': '$hours',
        'minutes': minutes.toString().padLeft(2, '0'),
      });
    }
    if (minutes > 0) {
      return l10n.tr('duration_minutes_seconds', {
        'minutes': '$minutes',
        'seconds': secs.toString().padLeft(2, '0'),
      });
    }
    return l10n.tr('duration_seconds_only', {'seconds': '$secs'});
  }

  int? get _notificationRepairId {
    final smart = state.currentSegment.smartAlarm;
    if (smart != null && !smart.fallbackExactAlarm) return null;
    return _notificationIdBase +
        state.currentSegmentIndex * 10 +
        (smart == null ? 0 : 3);
  }

  Future<void> refreshNotificationStatus() async {
    await _initialization;
    if (_disposed || !state.isRunning) return;
    final deadline = _segmentEndAt;
    final id = _notificationRepairId;
    if (deadline == null || !deadline.isAfter(_now()) || id == null) return;
    state =
        state.copyWith(notificationStatus: TimerNotificationStatus.checking);
    var status = TimerNotificationStatus.scheduled;
    try {
      await _notifications.verifyTimerNotification(id);
    } catch (error) {
      status =
          error is NotificationScheduleException && error.permissionRequired
              ? TimerNotificationStatus.permissionRequired
              : TimerNotificationStatus.failed;
    }
    if (!_disposed && state.isRunning && _segmentEndAt == deadline) {
      state = state.copyWith(notificationStatus: status);
    }
  }

  Future<void> _scheduleNotification(
    DateTime endAt,
    TimerSegment segment,
  ) async {
    state =
        state.copyWith(notificationStatus: TimerNotificationStatus.checking);
    try {
      final l10n = await _localizations();
      final segmentLabel = segment.labelFor(l10n);
      final index = state.currentSegmentIndex;
      final baseId = _notificationIdBase + index * 10;

      final smartAlarm = segment.smartAlarm;
      if (smartAlarm != null) {
        final windowStart = endAt.subtract(smartAlarm.windowDuration);
        await _notifications.scheduleSmartSleepAlarmWindow(
          baseId: baseId,
          label: segmentLabel,
          windowStart: windowStart,
          targetTime: endAt,
          interval: smartAlarm.intervalDuration,
          includeFallbackExact: smartAlarm.fallbackExactAlarm,
        );
      } else {
        await _notifications.scheduleTimerEnd(
          id: baseId,
          title: l10n.tr('notification_timer_generic_title'),
          body: l10n.tr('notification_timer_segment_body', {
            'segment': segmentLabel,
          }),
          scheduledAt: endAt,
        );
      }
      state =
          state.copyWith(notificationStatus: TimerNotificationStatus.scheduled);
    } catch (error) {
      state = state.copyWith(
          notificationStatus:
              error is NotificationScheduleException && error.permissionRequired
                  ? TimerNotificationStatus.permissionRequired
                  : TimerNotificationStatus.failed);
    }
  }

  Future<void> _setWorkoutPreset(String? presetId) async {
    _workoutPresetId = presetId;
    SharedPreferences? prefs = _prefs;
    if (prefs == null) {
      try {
        prefs = await SharedPreferences.getInstance();
        _prefs = prefs;
      } catch (_) {
        return;
      }
    }
    if (presetId == null || presetId.isEmpty) {
      await prefs.remove(_prefsWorkoutPresetKey);
    } else {
      await prefs.setString(_prefsWorkoutPresetKey, presetId);
    }
  }

  WorkoutLightPreset? _findWorkoutPreset(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final preset in workoutLightPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    return null;
  }

  Future<void> _persistState() async {
    final prefs = _prefs;
    if (prefs == null) return;
    final l10n = await _localizations();
    final data = {
      'focusTaskLabel': _focusTaskLabel,
      'studyFlow': _studyFlow,
      'mode': state.mode,
      'currentIndex': state.currentSegmentIndex,
      'remainingSeconds': state.remainingSeconds,
      'segmentRemaining': state.segmentRemainingSeconds,
      'isRunning': state.isRunning,
      'segments': state.segments
          .map(
            (s) => {
              'id': s.id,
              'duration': s.duration.inSeconds,
              'label': s.labelFor(l10n),
            },
          )
          .toList(),
      'sessionStartedAt': state.sessionStartedAt?.toIso8601String(),
      'segmentStartedAt': state.segmentStartedAt?.toIso8601String(),
      'segmentEndAt': _segmentEndAt?.toIso8601String(),
      'notificationRepairId': _notificationRepairId,
      'completionPending': _completingSegment &&
          state.segmentRemainingSeconds == 0 &&
          _segmentEndAt != null,
      'pendingFocusFinish': _pendingFocusFinish?.toJson(),
      'lastFocusFinish': _lastFocusFinish?.toJson(),
      'lastActiveEndedAt': _lastActiveEndedAt?.toIso8601String(),
      'executionId': _executionId,
      'activeDaySeconds': _activeDaySeconds,
      'activeRunStartedAt': _activeRunStartedAt?.toIso8601String(),
      'activeRunRemaining': _activeRunRemaining,
      'isSoundEnabled': state.isSoundEnabled,
      'navigatorRouteId': state.navigatorRoute?.id,
      'navigatorVoiceEnabled': state.navigatorVoiceEnabled,
      'navigatorLastCueMessage': state.navigatorLastCueMessage,
      'navigatorLastCueAt': state.navigatorLastCueAt?.toIso8601String(),
      'workoutPresetId': state.workoutPresetId,
    };
    if (state.mode == 'custom_routine') {
      data['customPlan'] = {
        'segments':
            state.segments.map(TimerPlanFactory.serializeSegment).toList(),
      };
    }
    if (!await prefs.setString(_prefsKey, jsonEncode(data))) {
      throw StateError('Could not persist the timer recovery snapshot');
    }
  }

  Future<void> _clearPersistedState() async {
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.remove(_prefsKey);
  }

  Future<void> _cancelScheduledNotifications(
      {int? segmentCount, int? preserveId}) async {
    var count = segmentCount ?? _currentPlan?.segments.length;
    count ??= state.segments.length;
    try {
      final endId = _notificationIdBase + count * 10 + 10;
      if (preserveId != null &&
          preserveId >= _notificationIdBase &&
          preserveId < endId) {
        if (preserveId > _notificationIdBase) {
          await _notifications.cancelNotificationRange(
              _notificationIdBase, preserveId - _notificationIdBase);
        }
        if (preserveId + 1 < endId) {
          await _notifications.cancelNotificationRange(
              preserveId + 1, endId - preserveId - 1);
        }
      } else {
        await _notifications.cancelNotificationRange(
            _notificationIdBase, endId - _notificationIdBase);
      }
      await _notifications.cancelTimerNotifications();
      state = state.copyWith(
          notificationStatus: TimerNotificationStatus.notScheduled);
    } catch (_) {
      state =
          state.copyWith(notificationStatus: TimerNotificationStatus.failed);
    }
  }

  TimerPlan _buildNavigatorPlan(WorkoutNavigatorRoute route) {
    final navigatorSegments = <TimerSegment>[];
    if (route.segments.isNotEmpty) {
      for (var i = 0; i < route.segments.length; i++) {
        final segment = route.segments[i];
        final duration = segment.endOffset - segment.startOffset;
        if (duration <= Duration.zero) continue;
        navigatorSegments.add(
          TimerSegment(
            id: '${route.id}_segment_${i + 1}',
            type: 'workout',
            duration: duration,
            label: segment.focus,
            playSoundProfile: 'workout',
          ),
        );
      }
    }

    if (navigatorSegments.isEmpty) {
      final minutes =
          route.estimatedMinutes > 1 ? route.estimatedMinutes.round() : 20;
      navigatorSegments.add(
        TimerSegment(
          id: '${route.id}_main',
          type: 'workout',
          duration: Duration(minutes: minutes),
          label: route.title,
          playSoundProfile: 'workout',
        ),
      );
    }

    return TimerPlan(mode: 'workout', segments: navigatorSegments);
  }

  void _processNavigatorCues(DateTime now) {
    if (_navigatorRoute == null) return;
    if (!_navigatorVoiceEnabled) return;
    final startedAt = state.sessionStartedAt;
    if (startedAt == null) return;
    final elapsed = now.difference(startedAt).inSeconds;
    for (final cue in _navigatorCueTriggers) {
      if (cue.triggered) continue;
      if (elapsed >= cue.offsetSeconds) {
        cue.triggered = true;
        unawaited(_workoutCues.speakNavigatorCue(cue.message));
        unawaited(
          AnalyticsService.logEvent('workout_navigator_voice_cue', {
            'route_id': _navigatorRoute?.id,
            'offset_sec': cue.offsetSeconds,
          }),
        );
        state = state.copyWith(
          navigatorLastCueMessage: cue.message,
          navigatorLastCueAt: _now(),
        );
      }
    }
  }
}

final timerControllerProvider = NotifierProvider<TimerController, TimerState>(
  TimerController.new,
);
