import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:life_app/features/home/home_dashboard.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/next_action/study_action_page.dart';
import 'package:life_app/features/next_action/recent_study_action_store.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/session_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/providers/stats_providers.dart';
import 'package:life_app/providers/sync_providers.dart';
import 'package:life_app/widgets/modern_section.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomeDashboardTab', () {
    testWidgets('shows progress section while settings are loading', (
      tester,
    ) async {
      final pendingSettings = Completer<Settings>();

      await _pumpDashboard(tester, settingsFuture: pendingSettings.future);

      expect(find.text("Today's progress"), findsWidgets);
      expect(find.byType(ModernSkeleton), findsNothing);
    });

    testWidgets(
        'shows unavailable records rather than zero when the summary fails',
        (tester) async {
      await _pumpDashboard(
        tester,
        todaySummaryStream: Stream<TodaySummary>.error('failed'),
      );

      expect(find.text("Can't load dashboard"), findsNothing);
      expect(find.text('home_records_unavailable'), findsOneWidget);
      expect(find.text('Records unavailable'), findsWidgets);
      expect(find.text('0 min'), findsNothing);
      expect(find.text("Today's progress"), findsWidgets);
    });

    testWidgets('renders progress and premium sections when data is ready', (
      tester,
    ) async {
      await _pumpDashboard(tester);

      expect(find.text("Today's progress"), findsWidgets);

      final verticalScrollable = find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      );

      await tester.scrollUntilVisible(
        find.byKey(const Key('home_section_routines')),
        300,
        scrollable: verticalScrollable,
      );
      expect(find.text('Your routines'), findsWidgets);

      await tester.scrollUntilVisible(
        find.byKey(const Key('home_section_integrations')),
        300,
        scrollable: verticalScrollable,
      );
      expect(find.text('Integrations'), findsWidgets);

      await tester.scrollUntilVisible(
        find.byKey(const Key('home_section_premium')),
        300,
        scrollable: verticalScrollable,
      );
      expect(find.text('Go premium'), findsWidgets);
    });

    testWidgets('sleep timer minutes do not become sleep goal progress',
        (tester) async {
      await _pumpDashboard(tester,
          todaySummaryStream: Stream.value(
            const TodaySummary(focus: 120, workout: 20, sleep: 480),
          ));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('home_lb_reco_success'), findsNothing);
      expect(find.text('home_dashboard_target_minutes'), findsNothing);
      expect(find.text('480 min'), findsWidgets);
      expect(find.text('home_sleep_timer_not_sleep'), findsOneWidget);
      expect(find.text('home_dashboard_target_hours'), findsNothing);
      expect(
          find.text('home_dashboard_overall_progress_complete'), findsNothing);
      expect(find.text('lifebuddy_quest_done'), findsNothing);
    });

    testWidgets('home study entries open the same preparation without starting',
        (tester) async {
      await _pumpDashboard(tester);
      await tester.tap(find.byKey(const Key('home-next-study-action')));
      await tester.pumpAndSettle();
      expect(find.byType(StudyActionPage), findsOneWidget);
      expect(find.byKey(const Key('study-minutes')), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
          find.byKey(const Key('home_section_routines')), 300,
          scrollable: find.byWidgetPredicate((widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down));
      final cardEntry = find.text('Choose study time').last;
      await tester.ensureVisible(cardEntry);
      await tester.pumpAndSettle();
      await tester.tap(cardEntry);
      await tester.pumpAndSettle();
      expect(find.byType(StudyActionPage), findsOneWidget);
      expect(find.byKey(const Key('study-minutes')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pending records are not shown as zero', (tester) async {
      final records = StreamController<TodaySummary>();
      addTearDown(records.close);
      await _pumpDashboard(tester, todaySummaryStream: records.stream);
      expect(find.text('home_records_loading'), findsOneWidget);
      expect(find.text('0 min'), findsNothing);
      records.add(const TodaySummary());
      await tester.pumpAndSettle();
      expect(find.text('home_records_loading'), findsNothing);
      expect(find.text('0 min'), findsWidgets);
    });

    for (final lang in ['ko', 'en']) {
      testWidgets('home fits narrow screens and larger text in $lang',
          (tester) async {
        late AppLocalizations strings;
        await tester.runAsync(() async {
          strings = await AppLocalizations.load(Locale(lang));
        });
        await _pumpDashboard(tester,
            translations: strings, size: const Size(320, 844), textScale: 1.3);
        expect(tester.takeException(), isNull);
        await tester
            .ensureVisible(find.byKey(const Key('home-next-study-action')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('home-next-study-action')));
        await tester.pumpAndSettle();
        expect(find.byType(StudyActionPage), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        final vertical = find.byWidgetPredicate((widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down);
        await tester.scrollUntilVisible(
            find.text(strings.tr('home_sleep_timer_not_sleep')), 200,
            scrollable: vertical);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
            find.byKey(const Key('home_section_routines')), 200,
            scrollable: vertical);
        await tester.pumpAndSettle();
        final horizontal = find.byWidgetPredicate((widget) =>
            widget is Scrollable &&
            widget.axisDirection == AxisDirection.right);
        await tester.scrollUntilVisible(
            find.text(strings.tr('home_sleep_open')), 200,
            scrollable: horizontal);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('formats routine stat using localized hour-minute labels', (
      tester,
    ) async {
      await _pumpDashboard(
        tester,
        todaySummaryStream: Stream<TodaySummary>.value(
          const TodaySummary(focus: 130, workout: 20, sleep: 30),
        ),
      );

      expect(find.text('Today 2 hr 10 min'), findsOneWidget);
    });
  });
}

Future<void> _pumpDashboard(
  WidgetTester tester, {
  Future<Settings>? settingsFuture,
  Stream<TodaySummary>? todaySummaryStream,
  Future<int>? streakFuture,
  AppLocalizations? translations,
  Size size = const Size(1080, 1920),
  double textScale = 1,
}) async {
  final view = tester.view;
  final originalPhysicalSize = view.physicalSize;
  final originalDevicePixelRatio = view.devicePixelRatio;
  view.physicalSize = size;
  view.devicePixelRatio = 1.0;
  addTearDown(() {
    view.physicalSize = originalPhysicalSize;
    view.devicePixelRatio = originalDevicePixelRatio;
  });

  final l10n =
      translations ?? AppLocalizations.testing(translations: _testTranslations);
  final settings = Settings()
    ..focusMinutes = 30
    ..restMinutes = 5
    ..workoutMinutes = 20
    ..sleepMinutes = 60;
  final summaryStream = todaySummaryStream ??
      Stream<TodaySummary>.value(
        const TodaySummary(focus: 30, workout: 20, sleep: 420),
      );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        // This suite checks home navigation/layout; native recovery is covered
        // by the timer controller tests, not by real plugins in fake time.
        existingStudyTimerProvider.overrideWith((ref) async => false),
        settingsFutureProvider.overrideWith(
          (ref) async => settingsFuture ?? Future.value(settings),
        ),
        todaySummaryProvider.overrideWith((ref) => summaryStream),
        recentStudyActionProvider.overrideWith((ref) async => null),
        streakCountProvider.overrideWith(
          (ref) async => streakFuture == null ? 3 : await streakFuture,
        ),
        authControllerProvider.overrideWith(() => _FakeAuthController()),
        syncControllerProvider.overrideWith(() => _FakeSyncController()),
      ],
      child: MaterialApp(
        localizationsDelegates: [
          _TestLocalizationsDelegate(l10n),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: l10n.locale,
        theme: AppTheme.lightTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const HomeDashboardTab(),
      ),
    ),
  );

  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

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

class _TestLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _TestLocalizationsDelegate(this._l10n);

  final AppLocalizations _l10n;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture<AppLocalizations>(_l10n);

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) =>
      false;
}

const Map<String, String> _testTranslations = <String, String>{
  'app_title': 'Life App',
  'home_sleep_timer_title': 'Bedtime timer',
  'home_study_prepare_title': 'Study with the time you have',
  'home_study_prepare_description': 'Choose focus and break periods.',
  'home_lb_hero': 'You can do enough today',
  'home_lb_subhero': 'Prepare at your pace',
  'next_action_home_entry': 'Choose study time',
  'home_workout_open': 'Workout options',
  'home_sleep_open': 'Bedtime timer',
  'home_dashboard_routine_duration_label': '{minutes} min',
  'home_records_unknown': 'Records unavailable',
  'home_dashboard_greeting_morning': 'Good morning',
  'home_dashboard_greeting_afternoon': 'Good afternoon',
  'home_dashboard_greeting_evening': 'Good evening',
  'home_dashboard_greeting_subtitle': "Let's build better habits today",
  'home_dashboard_quick_start_title': 'Quick start',
  'timer_mode_focus': 'Focus',
  'timer_mode_workout': 'Workout',
  'timer_mode_sleep': 'Sleep',
  'home_dashboard_card_focus_description': 'Focus description',
  'home_dashboard_card_workout_description': 'Workout description',
  'home_dashboard_card_sleep_description': 'Sleep description',
  'home_dashboard_action_start': 'Start now',
  'home_dashboard_action_customize': 'Adjust routine',
  'home_dashboard_action_explore': 'Explore',
  'home_dashboard_progress_title': "Today's progress",
  'home_dashboard_routines_title': 'Your routines',
  'home_dashboard_integrations_title': 'Integrations',
  'home_dashboard_integrations_wearables_title': 'Wearables',
  'home_dashboard_integrations_wearables_subtitle': 'Connect devices',
  'home_dashboard_integrations_backup_title': 'Backup',
  'home_dashboard_integrations_backup_subtitle': 'Automatic sync enabled',
  'home_dashboard_premium_title': 'Go premium',
  'home_dashboard_premium_subtitle': 'Unlock advanced features',
  'home_dashboard_premium_cta': 'Start trial',
  'home_dashboard_state_error_title': "Can't load dashboard",
  'home_dashboard_state_error_message': 'Check your connection and try again.',
  'home_dashboard_state_retry': 'Retry',
  'home_dashboard_routine_stat_today': 'Today {value}',
  'home_dashboard_routine_stat_streak': '{days}-day streak',
  'home_sync_error': 'Sync error',
  'home_sync_signed_out': 'Signed out',
  'home_sync_in_progress': 'Syncing',
  'duration_minutes_only': '{minutes} min',
  'duration_hours_only': '{hours} hr',
  'duration_hours_minutes': '{hours} hr {minutes} min',
};
