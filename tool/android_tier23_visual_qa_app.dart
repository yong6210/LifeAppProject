import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/backup/backup_page.dart';
import 'package:life_app/features/community/community_challenges_page.dart';
import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/features/journal/journal_page.dart';
import 'package:life_app/features/more/more_page.dart';
import 'package:life_app/features/onboarding/onboarding_page.dart';
import 'package:life_app/features/schedule/schedule_page.dart';
import 'package:life_app/features/stats/cross_domain_dashboard_page.dart';
import 'package:life_app/features/stats/stats_page.dart';
import 'package:life_app/features/subscription/paywall_page.dart';
import 'package:life_app/features/wearable/wearable_insights_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/community_challenge.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/automation_providers.dart';
import 'package:life_app/providers/backup_providers.dart';
import 'package:life_app/providers/community_challenges_provider.dart';
import 'package:life_app/providers/cross_domain_analytics_provider.dart';
import 'package:life_app/providers/journal_providers.dart';
import 'package:life_app/providers/remote_config_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/providers/stats_providers.dart';
import 'package:life_app/providers/wearable_providers.dart';
import 'package:life_app/services/analytics/cross_domain_analytics_service.dart';
import 'package:life_app/services/automation/calendar_automation_service.dart';
import 'package:life_app/services/engagement/engagement_store.dart';
import 'package:life_app/services/remote_config/remote_config_service.dart';
import 'package:life_app/services/schedule/schedule_models.dart';
import 'package:life_app/services/subscription/revenuecat_service.dart';
import 'package:life_app/services/wearable/wearable_repository.dart';
import 'package:life_app/utils/date_range.dart';

void main() {
  runApp(
    ProviderScope(
      overrides: [
        settingsFutureProvider.overrideWith((ref) async => _baseSettings()),
        remoteConfigProvider.overrideWith((ref) async => _remoteConfig()),
        authControllerProvider.overrideWith(_FakeAuthController.new),
        communityChallengesProvider.overrideWith(
          _FakeCommunityChallengesNotifier.new,
        ),
        engagementStoreProvider.overrideWith(_FakeEngagementStore.new),
        journalEntriesProvider.overrideWith(_FakeJournalEntriesNotifier.new),
        dailyTotalsProvider.overrideWith((ref) async => _dailyTotals),
        weeklyTotalsProvider.overrideWith((ref) async => _weeklyTotals),
        monthlyTotalsProvider.overrideWith((ref) async => _monthlyTotals),
        weeklyHighlightProvider.overrideWith((ref) async => _weeklyHighlight),
        statsTrendProvider.overrideWith((ref, request) async {
          return _fakeTrendEntries(request);
        }),
        crossDomainAnalyticsProvider.overrideWith((ref, range) async {
          return _fakeCrossDomainAnalytics(range);
        }),
        backupControllerProvider.overrideWith(_FakeBackupController.new),
        wearableSummaryProvider.overrideWith(
          (ref) => Stream<WearableSummary>.value(_wearableSummary),
        ),
        wearableRepositoryProvider.overrideWith(
          (ref) => _FakeWearableRepository(),
        ),
        nextCalendarEventProvider.overrideWith((ref) async => _calendarEvent),
        revenueCatControllerProvider
            .overrideWith(_FakeRevenueCatController.new),
        paywallVariantProvider.overrideWith(
          (ref) async => PaywallVariant.focusValue,
        ),
        premiumStatusProvider.overrideWithValue(_nonPremiumStatus),
        scheduleControllerProvider.overrideWith(_FakeScheduleController.new),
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
  static const _allScenarios = <_Scenario>[
    _Scenario(
      label: 'community_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.community,
    ),
    _Scenario(
      label: 'journal_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.journal,
    ),
    _Scenario(
      label: 'stats_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.stats,
    ),
    _Scenario(
      label: 'cross_domain_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.crossDomain,
    ),
    _Scenario(
      label: 'backup_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.backup,
    ),
    _Scenario(
      label: 'wearable_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.wearable,
    ),
    _Scenario(
      label: 'paywall_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.paywall,
    ),
    _Scenario(
      label: 'more_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.more,
    ),
    _Scenario(
      label: 'schedule_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.schedule,
    ),
    _Scenario(
      label: 'onboarding_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.onboarding,
    ),
    _Scenario(
      label: 'community_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.community,
    ),
    _Scenario(
      label: 'journal_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.journal,
    ),
    _Scenario(
      label: 'stats_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.stats,
    ),
    _Scenario(
      label: 'cross_domain_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.crossDomain,
    ),
    _Scenario(
      label: 'backup_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.backup,
    ),
    _Scenario(
      label: 'wearable_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.wearable,
    ),
    _Scenario(
      label: 'paywall_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.paywall,
    ),
    _Scenario(
      label: 'more_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.more,
    ),
    _Scenario(
      label: 'schedule_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.schedule,
    ),
    _Scenario(
      label: 'onboarding_dark_ko',
      locale: Locale('ko'),
      themeMode: ThemeMode.dark,
      screen: _QaScreen.onboarding,
    ),
  ];

  static const _lightRecheckScenarios = <_Scenario>[
    _Scenario(
      label: 'community_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.community,
    ),
    _Scenario(
      label: 'journal_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.journal,
    ),
    _Scenario(
      label: 'cross_domain_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.crossDomain,
    ),
    _Scenario(
      label: 'backup_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.backup,
    ),
    _Scenario(
      label: 'wearable_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.wearable,
    ),
    _Scenario(
      label: 'paywall_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.paywall,
    ),
    _Scenario(
      label: 'schedule_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.schedule,
    ),
    _Scenario(
      label: 'onboarding_light_en',
      locale: Locale('en'),
      themeMode: ThemeMode.light,
      screen: _QaScreen.onboarding,
    ),
  ];

  static const _scenarioSet = String.fromEnvironment(
    'QA_SCENARIO_SET',
    defaultValue: 'all',
  );
  static const _scenarioLabel = String.fromEnvironment(
    'QA_SCENARIO_LABEL',
    defaultValue: '',
  );
  static const _scenarioDelayMs = int.fromEnvironment(
    'QA_SCENARIO_DELAY_MS',
    defaultValue: 3000,
  );

  int _index = 0;
  Timer? _timer;
  late final List<_Scenario> _scenarios = _resolveScenarios();

  @override
  void initState() {
    super.initState();
    _logScenario();
    _timer = Timer.periodic(
      const Duration(milliseconds: _scenarioDelayMs),
      (timer) {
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
      },
    );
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
      case _QaScreen.community:
        return const CommunityChallengesPage();
      case _QaScreen.journal:
        return const JournalPage();
      case _QaScreen.stats:
        return const StatsPage();
      case _QaScreen.crossDomain:
        return const CrossDomainDashboardPage();
      case _QaScreen.backup:
        return const BackupPage();
      case _QaScreen.wearable:
        return const WearableInsightsPage();
      case _QaScreen.paywall:
        return const PaywallPage();
      case _QaScreen.more:
        return const MorePage();
      case _QaScreen.schedule:
        return const SchedulePage();
      case _QaScreen.onboarding:
        return const OnboardingPage();
    }
  }

  void _logScenario() {
    debugPrint('QA_SCENARIO ${_scenarios[_index].label}');
  }

  List<_Scenario> _resolveScenarios() {
    late final List<_Scenario> scenarios;
    switch (_scenarioSet) {
      case 'light_recheck':
        scenarios = _lightRecheckScenarios;
        break;
      case 'all':
      default:
        scenarios = _allScenarios;
        break;
    }
    if (_scenarioLabel.isEmpty) {
      return scenarios;
    }
    final filtered = scenarios
        .where((scenario) => scenario.label == _scenarioLabel)
        .toList(growable: false);
    return filtered.isEmpty ? scenarios : filtered;
  }
}

enum _QaScreen {
  community,
  journal,
  stats,
  crossDomain,
  backup,
  wearable,
  paywall,
  more,
  schedule,
  onboarding,
}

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
    ..locale = 'en'
    ..theme = 'light'
    ..focusMinutes = 45
    ..restMinutes = 10
    ..workoutMinutes = 30
    ..sleepMinutes = 480
    ..backupPreferredProvider = 'Google Drive'
    ..lastBackupAt = DateTime.now().subtract(const Duration(hours: 5)).toUtc()
    ..hasCompletedOnboarding = true
    ..lastKnownPremium = false;
}

RemoteConfigSnapshot _remoteConfig() {
  return const RemoteConfigSnapshot(
    paywallVariant: 'focus_value',
    onboardingVariant: 'default',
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

final SummaryTotals _dailyTotals = SummaryTotals(
  focusMinutes: 55,
  restMinutes: 18,
  workoutMinutes: 25,
  sleepMinutes: 430,
);

final SummaryTotals _weeklyTotals = SummaryTotals(
  focusMinutes: 320,
  restMinutes: 110,
  workoutMinutes: 160,
  sleepMinutes: 2950,
);

final SummaryTotals _monthlyTotals = SummaryTotals(
  focusMinutes: 1280,
  restMinutes: 420,
  workoutMinutes: 620,
  sleepMinutes: 12240,
);

final WeeklyHighlight _weeklyHighlight = WeeklyHighlight(
  date: DateTime.now().subtract(const Duration(days: 1)),
  focusMinutes: 92,
);

final WearableSummary _wearableSummary = WearableSummary(
  connected: true,
  source: 'Health Connect',
  lastSync: DateTime.now().subtract(const Duration(minutes: 18)),
  sleepMinutes: 442,
  restingHeartRate: 57,
  hrvScore: 48,
  steps: 8142,
);

final CalendarEvent _calendarEvent = CalendarEvent(
  id: 'qa-event-1',
  title: 'Evening training block',
  startsAt: DateTime.now().add(const Duration(hours: 2)),
  endsAt: DateTime.now().add(const Duration(hours: 3)),
  location: 'Gym',
);

List<CommunityChallenge> _sampleChallenges() {
  final now = DateTime.now();
  return [
    CommunityChallenge(
      id: 'focus-sprint',
      title: 'Focus Sprint',
      description: 'Five days of distraction-free work blocks.',
      template: ChallengeTemplate.focusSprint,
      startDate: now.subtract(const Duration(days: 2)),
      endDate: now.add(const Duration(days: 3)),
      goalMinutesPerDay: 25,
      privacy: ChallengePrivacy.public,
      status: ChallengeStatus.active,
      ownerId: 'owner-1',
      members: const [
        ChallengeMember(
          id: 'owner-1',
          displayName: 'Ari',
          focusMinutes: 88,
          premiumTier: 'plus',
        ),
        ChallengeMember(
          id: 'member-2',
          displayName: 'Min',
          focusMinutes: 72,
        ),
      ],
      memberIds: const ['owner-1', 'member-2'],
    ),
    CommunityChallenge(
      id: 'sleep-reset',
      title: 'Sleep Reset',
      description: 'Wind down with a consistent routine every night.',
      template: ChallengeTemplate.sleepWindDown,
      startDate: now.subtract(const Duration(days: 4)),
      endDate: now.add(const Duration(days: 5)),
      goalMinutesPerDay: 20,
      privacy: ChallengePrivacy.codeInvite,
      status: ChallengeStatus.active,
      ownerId: 'owner-3',
      members: const [
        ChallengeMember(
          id: 'owner-3',
          displayName: 'Jamie',
          focusMinutes: 45,
          restMinutes: 60,
        ),
      ],
      inviteCode: 'RESET7',
      memberIds: const ['owner-3'],
    ),
  ];
}

List<JournalEntry> _sampleJournalEntries() {
  final now = DateTime.now();
  return [
    JournalEntry(
      id: 'entry-1',
      date: now.subtract(const Duration(days: 2)),
      mood: 'calm',
      sleepHours: 7.6,
      energyLevel: 'balanced',
      notes: 'Felt steady after a light run.',
    ),
    JournalEntry(
      id: 'entry-2',
      date: now.subtract(const Duration(days: 1)),
      mood: 'happy',
      sleepHours: 8.1,
      energyLevel: 'energetic',
      notes: 'Deep focus session landed well.',
    ),
    JournalEntry(
      id: 'entry-3',
      date: now,
      mood: 'tired',
      sleepHours: 6.4,
      energyLevel: 'low',
      notes: 'Need an earlier wind-down tonight.',
    ),
  ];
}

List<StatsTrendEntry> _fakeTrendEntries(StatsTrendRequest request) {
  final ranges = switch (request.bucket) {
    StatsTrendBucket.daily => dailyRanges(request.count),
    StatsTrendBucket.weekly => weeklyRanges(request.count),
    StatsTrendBucket.monthly => monthlyRanges(request.count),
  };

  return List<StatsTrendEntry>.generate(ranges.length, (index) {
    final factor = index + 1;
    return StatsTrendEntry(
      range: ranges[index],
      totals: SummaryTotals(
        focusMinutes: 24 * factor,
        restMinutes: 8 * factor,
        workoutMinutes: 11 * factor,
        sleepMinutes: 300 + (12 * factor),
      ),
    );
  });
}

CrossDomainAnalytics _fakeCrossDomainAnalytics(CrossDomainRange range) {
  final days = range.days;
  final start = DateTime.now().subtract(Duration(days: days - 1));
  final points = List<CrossDomainDataPoint>.generate(days, (index) {
    final day = DateTime(start.year, start.month, start.day + index);
    return CrossDomainDataPoint(
      date: day,
      focusMinutes: 35 + (index * 4),
      sleepMinutes: 390 + ((index % 3) * 18),
      restMinutes: 12 + (index % 4) * 4,
      workoutMinutes: 18 + (index % 2) * 12,
      journalSleepHours: 6.5 + ((index % 3) * 0.4),
      moodScore: 0.52 + ((index % 4) * 0.08),
      energyScore: 0.48 + ((index % 3) * 0.1),
    );
  });

  return CrossDomainAnalytics(
    points: points,
    focusSleepCorrelation: 0.61,
    sleepMoodCorrelation: 0.54,
    focusMoodCorrelation: 0.33,
    averageFocusMinutes: 52,
    averageSleepMinutes: 428,
    averageMoodScore: 0.68,
    totalSleepDebtMinutes: 132,
    highlights: CrossDomainHighlights(
      bestFocusDate: points[days ~/ 2].date,
      bestSleepDate: points.last.date,
      lowMoodDate: points.first.date,
    ),
  );
}

ScheduleState _sampleScheduleState() {
  final now = DateTime.now();
  final morning = DateTime(now.year, now.month, now.day, 8, 30);
  final evening = DateTime(now.year, now.month, now.day, 20, 0);
  return ScheduleState(
    entries: [
      ScheduleEntry(
        id: 'morning-focus',
        startTime: morning,
        endTime: morning.add(const Duration(minutes: 45)),
        title: 'Morning focus block',
        routineId: 'focus_default',
        repeatRule: ScheduleRepeatRule.weekdays,
      ),
      ScheduleEntry(
        id: 'evening-winddown',
        startTime: evening,
        endTime: evening.add(const Duration(minutes: 30)),
        title: 'Sleep wind-down',
        routineId: 'sleep_default',
        repeatRule: ScheduleRepeatRule.daily,
        notes: 'Phone off, lights dim.',
      ),
    ],
    routines: [
      CustomRoutine(
        id: 'focus_default',
        title: 'Focus Default',
        durationMinutes: 45,
      ),
      CustomRoutine(
        id: 'sleep_default',
        title: 'Sleep Default',
        durationMinutes: 30,
      ),
    ],
    isLoading: false,
  );
}

class _FakeAuthController extends AuthController {
  @override
  Future<User?> build() async => null;
}

class _FakeCommunityChallengesNotifier extends CommunityChallengesNotifier {
  @override
  Future<List<CommunityChallenge>> build() async => _sampleChallenges();
}

class _FakeEngagementStore extends EngagementStore {
  @override
  Future<UserEngagementState> build() async {
    return const UserEngagementState(
      coins: 120,
      dailyQuestCompleted: true,
      streakDays: 6,
      totalCompletedDays: 18,
      premiumWeekPasses: 1,
    );
  }
}

class _FakeJournalEntriesNotifier extends JournalEntriesNotifier {
  @override
  Future<List<JournalEntry>> build() async => _sampleJournalEntries();
}

class _FakeBackupController extends BackupController {
  @override
  Future<void> build() async {
    state = const AsyncData(null);
  }
}

class _FakeRevenueCatController extends RevenueCatController {
  @override
  Future<RevenueCatState?> build() async => null;
}

class _FakeScheduleController extends ScheduleController {
  @override
  ScheduleState build() => _sampleScheduleState();
}

class _FakeWearableRepository implements WearableRepository {
  @override
  Future<WearableSummary> disconnect() async => _wearableSummary;

  @override
  void dispose() {}

  @override
  Future<WearableSummary> fetchTodaySummary() async => _wearableSummary;

  @override
  Future<WearableSummary> requestConnect({bool forceRefresh = false}) async {
    return _wearableSummary;
  }

  @override
  Stream<WearableSummary> watchTodaySummary() {
    return Stream<WearableSummary>.value(_wearableSummary);
  }
}
