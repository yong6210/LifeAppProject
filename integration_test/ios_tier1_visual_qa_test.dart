import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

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
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tier1 surfaces render in light/en on iOS simulator', (
    tester,
  ) async {
    await _verifyHome(
      tester,
      locale: const Locale('en'),
      themeMode: ThemeMode.light,
      expectedProgressTitle: "Today's progress",
      expectedRoutinesTitle: 'Your routines',
    );
    await _verifyTimer(
      tester,
      locale: const Locale('en'),
      themeMode: ThemeMode.light,
      initialMode: 'focus',
      expectedVisibleText: 'Focus',
    );
    await _verifyTimer(
      tester,
      locale: const Locale('en'),
      themeMode: ThemeMode.light,
      initialMode: 'sleep',
      expectedVisibleText: 'Smart wake window',
    );
    await _verifyWorkout(
      tester,
      locale: const Locale('en'),
      themeMode: ThemeMode.light,
      expectedTitle: 'Workout Navigator',
      expectedSubtitle: 'Choose your activity',
    );
    await _verifyAccount(
      tester,
      locale: const Locale('en'),
      themeMode: ThemeMode.light,
      expectedTitle: 'Account & Subscription',
      expectedLanguageTitle: 'App language',
      expectedThemeTitle: 'Appearance',
      expectedDiagnosticsTitle: 'Timer accuracy samples',
    );
  });

  testWidgets('tier1 surfaces render in dark/ko on iOS simulator', (
    tester,
  ) async {
    await _verifyHome(
      tester,
      locale: const Locale('ko'),
      themeMode: ThemeMode.dark,
      expectedProgressTitle: '오늘의 진행',
      expectedRoutinesTitle: '나의 루틴',
    );
    await _verifyTimer(
      tester,
      locale: const Locale('ko'),
      themeMode: ThemeMode.dark,
      initialMode: 'focus',
      expectedVisibleText: '집중',
    );
    await _verifyTimer(
      tester,
      locale: const Locale('ko'),
      themeMode: ThemeMode.dark,
      initialMode: 'sleep',
      expectedVisibleText: '스마트 기상 윈도우',
    );
    await _verifyWorkout(
      tester,
      locale: const Locale('ko'),
      themeMode: ThemeMode.dark,
      expectedTitle: '운동 내비게이터',
      expectedSubtitle: '운동 유형을 선택하세요',
    );
    await _verifyAccount(
      tester,
      locale: const Locale('ko'),
      themeMode: ThemeMode.dark,
      expectedTitle: '계정 & 구독',
      expectedLanguageTitle: '앱 언어',
      expectedThemeTitle: '화면 테마',
      expectedDiagnosticsTitle: '타이머 정확도 샘플',
    );
  });
}

Future<void> _verifyHome(
  WidgetTester tester, {
  required Locale locale,
  required ThemeMode themeMode,
  required String expectedProgressTitle,
  required String expectedRoutinesTitle,
}) async {
  final settings = _baseSettings();
  await _pumpSurface(
    tester,
    locale: locale,
    themeMode: themeMode,
    child: const HomeDashboardTab(),
    overrides: [
      settingsFutureProvider.overrideWith((ref) async => settings),
      todaySummaryProvider.overrideWith(
        (ref) => Stream<TodaySummary>.value(
          const TodaySummary(focus: 50, workout: 18, sleep: 420),
        ),
      ),
      streakCountProvider.overrideWith((ref) async => 4),
      authControllerProvider.overrideWith(_FakeAuthController.new),
      syncControllerProvider.overrideWith(_FakeSyncController.new),
    ],
  );

  expect(find.byType(HomeDashboardTab), findsOneWidget);
  expect(find.text(expectedProgressTitle), findsWidgets);
  final verticalScrollable = find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  );
  await tester.scrollUntilVisible(
    find.byKey(const Key('home_section_routines')),
    300,
    scrollable: verticalScrollable,
  );
  await tester.pump(const Duration(milliseconds: 300));
  expect(find.text(expectedRoutinesTitle), findsWidgets);
  _expectNoPendingException(
      tester, 'home/${locale.languageCode}/${themeMode.name}');
}

Future<void> _verifyTimer(
  WidgetTester tester, {
  required Locale locale,
  required ThemeMode themeMode,
  required String initialMode,
  required String expectedVisibleText,
}) async {
  final settings = _baseSettings()..lastMode = initialMode;
  _FakeTimerController.template = settings;

  await _pumpSurface(
    tester,
    locale: locale,
    themeMode: themeMode,
    child: TimerPage(initialMode: initialMode, useForegroundTask: false),
    overrides: [
      timerControllerProvider.overrideWith(_FakeTimerController.new),
      timerPermissionStatusProvider.overrideWith(
        (ref) async => const TimerPermissionStatus(
          notificationGranted: true,
          exactAlarmGranted: true,
          dndAccessGranted: true,
          microphoneGranted: true,
        ),
      ),
      todaySummaryProvider.overrideWith(
        (ref) => Stream<TodaySummary>.value(
          const TodaySummary(focus: 45, workout: 15, sleep: 360),
        ),
      ),
      settingsFutureProvider.overrideWith((ref) async => settings),
      sleepSoundCatalogProvider.overrideWith((ref) async => _emptyCatalog()),
      isPremiumProvider.overrideWith((ref) => false),
      timerAnnouncerProvider.overrideWithValue(_SilentAnnouncer()),
      accessibilityControllerProvider.overrideWith(
        _StaticAccessibilityController.new,
      ),
    ],
  );

  expect(find.byType(TimerPage), findsOneWidget);
  expect(find.textContaining(expectedVisibleText, skipOffstage: false),
      findsWidgets);
  _expectNoPendingException(
    tester,
    'timer-$initialMode/${locale.languageCode}/${themeMode.name}',
  );
}

Future<void> _verifyWorkout(
  WidgetTester tester, {
  required Locale locale,
  required ThemeMode themeMode,
  required String expectedTitle,
  required String expectedSubtitle,
}) async {
  await _pumpSurface(
    tester,
    locale: locale,
    themeMode: themeMode,
    child: const WorkoutNavigatorPage(),
  );

  expect(find.byType(WorkoutNavigatorPage), findsOneWidget);
  expect(find.text(expectedTitle), findsWidgets);
  expect(find.text(expectedSubtitle), findsWidgets);
  _expectNoPendingException(
    tester,
    'workout/${locale.languageCode}/${themeMode.name}',
  );
}

Future<void> _verifyAccount(
  WidgetTester tester, {
  required Locale locale,
  required ThemeMode themeMode,
  required String expectedTitle,
  required String expectedLanguageTitle,
  required String expectedThemeTitle,
  required String expectedDiagnosticsTitle,
}) async {
  final settings = _baseSettings()
    ..locale = locale.languageCode
    ..theme = themeMode == ThemeMode.dark ? 'dark' : 'light'
    ..lastBackupAt = DateTime.now().toUtc();

  await _pumpSurface(
    tester,
    locale: locale,
    themeMode: themeMode,
    child: const AccountPage(),
    overrides: [
      authControllerProvider.overrideWith(_FakeAuthController.new),
      accountDeletionControllerProvider.overrideWith(
        _FakeAccountDeletionController.new,
      ),
      accessibilityControllerProvider.overrideWith(
        _StaticAccessibilityController.new,
      ),
      premiumStatusProvider.overrideWithValue(_nonPremiumStatus),
      settingsFutureProvider.overrideWith((ref) async => settings),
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
  );

  expect(find.byType(AccountPage), findsOneWidget);
  expect(find.text(expectedTitle), findsWidgets);
  expect(find.text(expectedLanguageTitle, skipOffstage: false), findsWidgets);
  expect(find.text(expectedThemeTitle, skipOffstage: false), findsWidgets);
  expect(
      find.text(expectedDiagnosticsTitle, skipOffstage: false), findsWidgets);
  _expectNoPendingException(
    tester,
    'account/${locale.languageCode}/${themeMode.name}',
  );
}

Future<void> _pumpSurface(
  WidgetTester tester, {
  required Locale locale,
  required ThemeMode themeMode,
  required Widget child,
  List<Override> overrides = const [],
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: AppTheme.lightTheme(),
        darkTheme: AppTheme.darkTheme(),
        themeMode: themeMode,
        home: child,
      ),
    ),
  );

  await tester.pump();
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void _expectNoPendingException(WidgetTester tester, String label) {
  final exception = tester.takeException();
  expect(exception, isNull,
      reason: 'Unexpected exception while rendering $label');
}

Settings _baseSettings() {
  return Settings()
    ..deviceId = 'qa-device'
    ..focusMinutes = 30
    ..restMinutes = 5
    ..workoutMinutes = 20
    ..sleepMinutes = 45
    ..lastMode = 'focus'
    ..hasCompletedOnboarding = true;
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
  static Settings template = Settings();
  late Settings _settings;

  @override
  TimerState build() {
    _settings = template;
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
