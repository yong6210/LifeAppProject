import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/workout/workout_reports_page.dart';
import 'package:life_app/features/workout/workout_report_store.dart';
import 'package:life_app/features/workout/personal_workout_page.dart';
import 'package:life_app/l10n/app_localizations.dart';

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

Future<AppLocalizations> pumpWorkoutReports(
    WidgetTester tester, WorkoutReportStore store, String language,
    {Future<bool> Function({required String name, required int minutes})?
        prepare}) async {
  late AppLocalizations strings;
  await tester.runAsync(() async {
    strings = await AppLocalizations.load(Locale(language));
  });
  await tester.pumpWidget(ProviderScope(
    overrides: [
      workoutReportStoreProvider.overrideWithValue(store),
      if (prepare != null)
        preparePersonalWorkoutProvider.overrideWithValue(prepare),
    ],
    child: MaterialApp(
        theme: AppTheme.lightTheme(),
        locale: Locale(language),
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
        home: const WorkoutReportsPage()),
  ));
  await tester.pumpAndSettle();
  return strings;
}

Future<void> tapWorkout(WidgetTester tester, String key) async {
  await tester.pumpAndSettle();
  final finder = find.byKey(Key(key));
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 160,
        scrollable: find
            .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down)
            .first);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> exerciseWorkoutJourney(
    WidgetTester tester, WorkoutReportStore store) async {
  await tapWorkout(tester, 'workout-report-add');
  await tester.enterText(
      find.byKey(const Key('workout-report-activity')), '산책');
  await tester.enterText(
      find.byKey(const Key('workout-report-note')), '절반쯤 걷고 멈춤');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tapWorkout(tester, 'workout-report-outcome-some');
  await tapWorkout(tester, 'workout-report-save');
  final first = (await store.load()).single;
  expect(first.activity, '산책');
  expect(first.outcome.name, 'some');
  expect(first.note, '절반쯤 걷고 멈춤');

  await tapWorkout(tester, 'workout-report-edit-${first.id}');
  await tester.enterText(find.byKey(const Key('workout-report-note')), '');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tapWorkout(tester, 'workout-report-outcome-unknown');
  await tapWorkout(tester, 'workout-report-save');
  final edited = (await store.load()).single;
  expect(edited.id, first.id);
  expect(edited.recordedAt, first.recordedAt);
  expect(edited.outcome.name, 'unknown');
  expect(edited.note, isNull);

  await tapWorkout(tester, 'workout-report-add');
  await tester.enterText(
      find.byKey(const Key('workout-report-activity')), '스트레칭');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tapWorkout(tester, 'workout-report-outcome-none');
  await tapWorkout(tester, 'workout-report-save');
  expect(await store.load(), hasLength(2));
  await tapWorkout(tester, 'workout-report-edit-${first.id}');
  await tapWorkout(tester, 'workout-report-delete');
  await tapWorkout(tester, 'workout-report-confirm-delete');
  expect((await store.load()).single.outcome.name, 'none');
  expect(tester.takeException(), isNull);
}
