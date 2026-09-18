import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/account/account_page.dart';
import 'package:life_app/features/home/home_dashboard.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/timer_page.dart';
import 'package:life_app/features/timer/timer_plan.dart';
import 'package:life_app/features/timer/timer_state.dart';
import 'package:life_app/features/workout/workout_navigator_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/accessibility_providers.dart';
import 'package:life_app/providers/account_providers.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/backup_providers.dart';
import 'package:life_app/providers/diagnostics_providers.dart';
import 'package:life_app/providers/session_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/providers/stats_providers.dart';
import 'package:life_app/providers/sync_providers.dart';
import 'package:life_app/services/accessibility/accessibility_controller.dart';
import 'package:life_app/services/accessibility/timer_announcer.dart';
import 'package:life_app/services/account/account_deletion_service.dart';
import 'package:life_app/services/backup/backup_banner_service.dart';
import 'package:life_app/services/diagnostics/timer_diagnostics_service.dart';
import 'package:life_app/services/permission_service.dart';
import 'package:life_app/services/subscription/revenuecat_service.dart';
import 'package:life_app/services/audio/sleep_sound_catalog.dart';

void main() {
  runApp(
    ProviderScope(
      overrides: [
        settingsFutureProvider.overrideWith((ref) async => _baseSettings()),
        todaySummaryProvider.overrideWith(
          (ref) => Stream<TodaySummary>.value(
            const TodaySummary(focus: 50, workout: 18, sleep: 420),
          ),
        ),
        streakCountProvider.overrideWith((ref) async => 4),
        authControllerProvider.overrideWith(_FakeAuthController.new),
        syncControllerProvider.overrideWith(_FakeSyncController.new),
        timerControllerProvider.overrideWith(_FakeTimerController.new),
        timerPermissionStatusProvider.overrideWith(
          (ref) async => const TimerPermissionStatus(
            notificationGranted: true,
            exactAlarmGranted: true,
            dndAccessGranted: true,
            microphoneGranted: true,
          ),
        ),
        sleepSoundCatalogProvider.overrideWith((ref) async => _emptyCatalog()),
        isPremiumProvider.overrideWith((ref) => false),
        timerAnnouncerProvider.overrideWithValue(_SilentAnnouncer()),
        accessibilityControllerProvider.overrideWith(
          _StaticAccessibilityController.new,
        ),
        accountDeletionControllerProvider.overrideWith(
          _FakeAccountDeletionController.new,
        ),
        premiumStatusProvider.overrideWithValue(_nonPremiumStatus),
        timerAccuracySamplesProvider.overrideWith(
          (ref) async => [
            TimerAccuracySample(
              recordedAt: DateTime.utc(2025, 1, 1),
              mode: 'focus',
              segmentId: 'segment-1',
              segmentLabel: 'Focus',
              skewMs: 12,
            ),
          ],
        ),
        backupBannerServiceProvider.overrideWith((ref) async {
          return BackupBannerService.create();
        }),
      ],
      child: const _QaHarnessApp(),
    ),
  );
}

class _QaHarnessApp extends StatefulWidget {
  const _QaHarnessApp();

  @override
  State<_QaHarnessApp> createState() => _QaHarnessAppState();
}

class _QaHarnessAppState extends State<_QaHarnessApp> {
  static const _scenarios = <_Scenario>[
    _Scenario(
      label: 'home_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.home,
    ),
    _Scenario(
      label: 'timer_focus_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.timerFocus,
    ),
    _Scenario(
      label: 'timer_sleep_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.timerSleep,
    ),
    _Scenario(
      label: 'workout_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.workout,
    ),
    _Scenario(
      label: 'account_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.account,
    ),
    _Scenario(
      label: 'home_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.home,
    ),
    _Scenario(
      label: 'timer_focus_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.timerFocus,
    ),
    _Scenario(
      label: 'timer_sleep_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.timerSleep,
    ),
    _Scenario(
      label: 'workout_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.workout,
    ),
    _Scenario(
      label: 'account_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.account,
    ),
  ];

  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _logScenario();
    _timer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_index >= _scenarios.length - 1) {
        timer.cancel();
        return;
      }
      setState(() {
        _index += 1;
      });
      _logScenario();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scenario = _scenarios[_index];
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: scenario.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      themeMode: scenario.themeMode,
      home: Stack(
        children: [
          _screenFor(scenario.screen),
          Positioned(
            right: 16,
            top: 16,
            child: Material(
              color: Colors.black.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Text(
                  scenario.label,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _screenFor(_QaScreen screen) {
    switch (screen) {
      case _QaScreen.home:
        return const HomeDashboardTab();
      case _QaScreen.timerFocus:
        return const TimerPage(initialMode: 'focus', useForegroundTask: false);
      case _QaScreen.timerSleep:
        return const TimerPage(initialMode: 'sleep', useForegroundTask: false);
      case _QaScreen.workout:
        return const WorkoutNavigatorPage();
      case _QaScreen.account:
        return const AccountPage();
    }
  }

  void _logScenario() {
    debugPrint('QA_SCENARIO ${_scenarios[_index].label}');
  }
}

enum _QaScreen { home, timerFocus, timerSleep, workout, account }

class _Scenario {
  const _Scenario({
    required this.label,
    required this.locale,
    required this.themeMode,
    required this.screen,
  });

  final String label;
  final Locale locale;
  final ThemeMode themeMode;
  final _QaScreen screen;
}

Settings _baseSettings() {
  return Settings()
    ..deviceId = 'qa-device'
    ..focusMinutes = 30
    ..restMinutes = 5
    ..workoutMinutes = 20
    ..sleepMinutes = 45
    ..lastMode = 'focus'
    ..hasCompletedOnboarding = true
    ..lastBackupAt = DateTime.now().toUtc();
}

SleepSoundCatalog _emptyCatalog() {
  return SleepSoundCatalog(
    layers: const <String, SleepSoundLayer>{},
    presets: <String, SleepSoundPreset>{
      SleepSoundCatalog.defaultPresetId: SleepSoundPreset(
        id: SleepSoundCatalog.defaultPresetId,
        layers: const <String, double>{},
        custom: true,
      ),
    },
  );
}

const PremiumStatus _nonPremiumStatus = PremiumStatus(
  isPremium: false,
  usesCachedValue: false,
  hasCachedValue: true,
  isLoading: false,
  revenueCatAvailable: false,
  isInGracePeriod: false,
  gracePeriodEndsAt: null,
  expirationDate: null,
  isExpired: false,
);

class _FakeAuthController extends AuthController {
  @override
  Future<User?> build() async => null;
}

class _FakeSyncController extends SyncController {
  @override
  Future<void> build() async {
    state = const AsyncData(null);
  }
}

class _FakeAccountDeletionController extends AccountDeletionController {
  @override
  Future<AccountDeletionResult?> build() async => null;
}

class _StaticAccessibilityController extends AccessibilityController {
  @override
  Future<AccessibilityState> build() async =>
      const AccessibilityState(reducedMotion: false);

  @override
  Future<void> setReducedMotion(bool value) async {
    state = AsyncData(AccessibilityState(reducedMotion: value));
  }
}

class _FakeTimerController extends TimerController {
  late Settings _settings;

  @override
  TimerState build() {
    _settings = _baseSettings();
    final plan = TimerPlanFactory.createPlan(_settings.lastMode, _settings);
    return TimerState.idle(
      plan: plan,
      soundEnabled: true,
      workoutPresetId: null,
    );
  }

  TimerPlan _planFor(String mode) {
    _settings.lastMode = mode;
    return TimerPlanFactory.createPlan(mode, _settings);
  }

  @override
  Future<void> selectMode(String mode) async {
    state = TimerState.idle(
      plan: _planFor(mode),
      soundEnabled: state.isSoundEnabled,
      workoutPresetId: null,
    );
  }

  @override
  Future<void> setPreset(String mode, int minutes) async {
    switch (mode) {
      case 'focus':
        _settings.focusMinutes = minutes;
        break;
      case 'rest':
        _settings.restMinutes = minutes;
        break;
      case 'workout':
        _settings.workoutMinutes = minutes;
        break;
      case 'sleep':
        _settings.sleepMinutes = minutes;
        break;
    }
    await selectMode(mode);
  }

  @override
  Future<void> refreshCurrentPlan() async {
    state = TimerState.idle(
      plan: _planFor(state.mode),
      soundEnabled: state.isSoundEnabled,
      workoutPresetId: null,
    );
  }

  @override
  Future<void> toggleSound() async {
    state = state.copyWith(isSoundEnabled: !state.isSoundEnabled);
  }

  @override
  Future<void> previousSegment() async {
    if (state.currentSegmentIndex <= 0) {
      return;
    }
    state = state.copyWith(currentSegmentIndex: state.currentSegmentIndex - 1);
  }

  @override
  Future<void> toggleStartStop() async {
    state = state.copyWith(isRunning: !state.isRunning);
  }

  @override
  Future<void> reset() async {
    state = TimerState.idle(
      plan: _planFor(state.mode),
      soundEnabled: state.isSoundEnabled,
      workoutPresetId: null,
    );
  }

  @override
  Future<void> skipSegment() async {
    if (state.currentSegmentIndex >= state.segments.length - 1) {
      await reset();
      return;
    }
    state = state.copyWith(currentSegmentIndex: state.currentSegmentIndex + 1);
  }
}

class _SilentAnnouncer extends TimerAnnouncer {
  _SilentAnnouncer() : super(sendAnnouncement: (message, direction) async {});
}
