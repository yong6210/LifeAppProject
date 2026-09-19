import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/sleep/sleep_report.dart';
import 'package:life_app/features/sleep/sleep_report_editor.dart';
import 'package:life_app/features/sleep/sleep_report_store.dart';
import 'package:life_app/features/sleep/sleep_reports_page.dart';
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

Future<AppLocalizations> pumpSleepReports(
    WidgetTester tester, SleepReportStore store, String language) async {
  late AppLocalizations strings;
  await tester.runAsync(() async {
    strings = await AppLocalizations.load(Locale(language));
  });
  await tester.pumpWidget(ProviderScope(
      overrides: [sleepReportStoreProvider.overrideWithValue(store)],
      child: MaterialApp(
        theme: AppTheme.lightTheme(),
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          _Strings(strings),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!),
        home: const SleepReportsPage(),
      )));
  await tester.pumpAndSettle();
  return strings;
}

Future<void> tapReportKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 180);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> confirmReportPicker(WidgetTester tester) async {
  final material =
      MaterialLocalizations.of(tester.element(find.byType(SleepReportEditor)));
  await tester.tap(find.text(material.okButtonLabel).last);
  await tester.pumpAndSettle();
}

Future<void> exerciseSleepReportJourney(
    WidgetTester tester, SleepReportStore store,
    {Future<void> Function()? reloadPreferences}) async {
  final day = SleepReport.dayKey(DateTime.now());
  await tapReportKey(tester, 'sleep-report-today');
  expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('sleep-report-save')))
          .onPressed,
      isNull);
  // A blank form cannot silently become an unknown report.
  await tapReportKey(tester, 'sleep-report-asleep-unknown');
  expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('sleep-report-save')))
          .onPressed,
      isNull);
  await tapReportKey(tester, 'sleep-report-awake-unknown');
  await tapReportKey(tester, 'sleep-report-save');
  expect(find.byType(SleepReportEditor), findsNothing);
  await reloadPreferences?.call();
  var reports = await store.load();
  expect(reports.single.day, day);
  expect(reports.single.intervalMinutes, isNull);

  await tapReportKey(tester, 'sleep-report-today');
  await tapReportKey(tester, 'sleep-report-asleep-time');
  await confirmReportPicker(
      tester); // date, then time; neither is implicit data
  await confirmReportPicker(tester);
  await tapReportKey(tester, 'sleep-report-save');
  expect(find.byType(SleepReportEditor), findsNothing);
  await reloadPreferences?.call();
  reports = await store.load();
  final today = DateTime.now();
  expect(reports.single.fellAsleepAt!.toLocal(),
      DateTime(today.year, today.month, today.day - 1, 23));
  expect(reports.single.wokeAt, isNull);
  expect(reports.single.intervalMinutes, isNull);

  await tapReportKey(tester, 'sleep-report-today');
  await tapReportKey(tester, 'sleep-report-delete');
  final material =
      MaterialLocalizations.of(tester.element(find.byType(SleepReportEditor)));
  await tester.tap(find.text(material.cancelButtonLabel).last);
  await tester.pumpAndSettle();
  expect((await store.load()).length, 1);
  await tapReportKey(tester, 'sleep-report-delete');
  await tapReportKey(tester, 'sleep-report-confirm-delete');
  expect(find.byType(SleepReportEditor), findsNothing);
  await reloadPreferences?.call();
  expect(await store.load(), isEmpty);
  expect(find.byKey(const Key('sleep-report-empty')), findsOneWidget);
  expect(tester.takeException(), isNull);
}
