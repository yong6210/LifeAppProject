import 'package:flutter/foundation.dart';
import 'package:life_app/features/meal/meal_entries_page.dart';
import 'package:life_app/features/meal/meal_entry_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/day/day_overview_card.dart';
import 'package:life_app/features/sleep/bedtime_plan.dart';
import 'package:life_app/features/sleep/bedtime_plan_page.dart';
import 'package:life_app/features/sleep/bedtime_plan_store.dart';
import 'package:life_app/features/sleep/sleep_report_store.dart';
import 'package:life_app/features/sleep/sleep_reports_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

class _Schedule extends ScheduleController {
  _Schedule(this.initial);
  final ScheduleState initial;
  @override
  ScheduleState build() => initial;
}

class _Strings extends LocalizationsDelegate<AppLocalizations> {
  const _Strings(this.value);
  final AppLocalizations value;
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<AppLocalizations> load(Locale locale) => SynchronousFuture(value);
  @override
  bool shouldReload(_Strings old) => false;
}

void main() {
  final now = DateTime(2026, 9, 18, 20);
  final plan = BedtimePlan(
      wakeAt: DateTime(2026, 9, 19, 7),
      opportunityMinutes: 480,
      preparationMinutes: 20);
  Future<void> pump(WidgetTester tester,
      {BedtimePlan? saved,
      ScheduleState? schedules,
      bool error = false,
      String lang = 'en'}) async {
    tester.view.physicalSize = const Size(320, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    late AppLocalizations strings;
    await tester.runAsync(() async {
      strings = await AppLocalizations.load(Locale(lang));
    });
    await tester.pumpWidget(ProviderScope(
        overrides: [
          mealEntriesProvider.overrideWith((ref) async => []),
          sleepReportsProvider.overrideWith((ref) async => []),
          bedtimePlanProvider.overrideWith((ref) async {
            if (error) throw StateError('read');
            return saved;
          }),
          dayClockProvider.overrideWith((ref) => Stream.value(now)),
          scheduleControllerProvider.overrideWith(() =>
              _Schedule(schedules ?? ScheduleState(entries: [], routines: []))),
        ],
        child: MaterialApp(
          locale: Locale(lang),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            _Strings(strings),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate
          ],
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!),
          home: const Scaffold(
              body: SingleChildScrollView(child: DayOverviewCard())),
        )));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'shows overlap through next morning without modifying either plan',
      (tester) async {
    final entry = ScheduleEntry(
        id: 'call',
        startTime: DateTime(2026, 9, 19, 6),
        endTime: DateTime(2026, 9, 19, 6, 30),
        title: 'Morning call',
        routineId: 'custom');
    final state = ScheduleState(entries: [entry], routines: []);
    await pump(tester, saved: plan, schedules: state);
    expect(find.byKey(const Key('day-bedtime-conflict')), findsOneWidget);
    expect(find.textContaining('Morning call'), findsOneWidget);
    expect(state.entries.single.startTime, DateTime(2026, 9, 19, 6));
    expect(plan.wakeAt, DateTime(2026, 9, 19, 7));
    expect(tester.takeException(), isNull);
  });
  testWidgets('failed reads remain unknown rather than no schedules or no plan',
      (tester) async {
    await pump(tester,
        error: true,
        schedules: ScheduleState(
            entries: [], routines: [], error: StateError('read')));
    expect(find.textContaining('No saved schedules'), findsNothing);
    expect(find.textContaining('No bedtime plan saved'), findsNothing);
    expect(find.textContaining('availability is unknown'), findsOneWidget);
    expect(find.text('Could not load your bedtime plan.'), findsOneWidget);
  });
  testWidgets(
      'expired plan stays historical instead of repeating or reporting sleep',
      (tester) async {
    await pump(tester,
        saved: BedtimePlan(
            wakeAt: DateTime(2026, 9, 18, 7),
            opportunityMinutes: 480,
            preparationMinutes: 20));
    expect(find.text('Previous bedtime plan'), findsOneWidget);
    expect(
        find.textContaining('does not repeat automatically'), findsOneWidget);
    expect(find.byKey(const Key('day-bedtime-conflict')), findsNothing);
  });
  for (final lang in ['ko', 'en']) {
    testWidgets('meal entry opens independently of bedtime in $lang',
        (tester) async {
      await pump(tester, error: true, lang: lang);
      final entry = find.byKey(const Key('home-meal-record'));
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.byType(MealEntriesPage), findsOneWidget);
      expect(find.byKey(const Key('meal-add')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
    testWidgets('bedtime entry is available on a narrow screen in $lang',
        (tester) async {
      await pump(tester, saved: plan, lang: lang);
      final entry = find.byKey(const Key('home-bedtime-plan'));
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.byType(BedtimePlanPage), findsOneWidget);
      await tester.tap(find.byKey(const Key('bedtime-open-report')));
      await tester.pumpAndSettle();
      expect(find.byType(SleepReportsPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
    testWidgets('morning report entry works even if plan failed in $lang',
        (tester) async {
      await pump(tester, error: true, lang: lang);
      final entry = find.byKey(const Key('home-sleep-report'));
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.byType(SleepReportsPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
