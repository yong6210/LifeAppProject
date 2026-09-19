import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/sleep/sleep_report.dart';
import 'package:life_app/features/sleep/sleep_report_editor.dart';
import 'package:life_app/features/sleep/sleep_report_store.dart';
import '../../support/sleep_report_journey.dart';
import 'sleep_report_store_test.dart' show ReportPreferences;

void main() {
  for (final language in ['ko', 'en']) {
    testWidgets('unknown, date/time edit, cancel/delete at 320px in $language',
        (tester) async {
      tester.view.physicalSize = const Size(320, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final prefs = ReportPreferences();
      final store = SleepReportStore(preferences: () async => prefs);
      await pumpSleepReports(tester, store, language);
      await exerciseSleepReportJourney(tester, store);
    });
  }

  testWidgets('failed save retains choices; retry blocks duplicate writes/back',
      (tester) async {
    final prefs = ReportPreferences()..failWrite = true;
    final store = SleepReportStore(preferences: () async => prefs);
    final strings = await pumpSleepReports(tester, store, 'ko');
    await tapReportKey(tester, 'sleep-report-today');
    await tapReportKey(tester, 'sleep-report-asleep-unknown');
    await tapReportKey(tester, 'sleep-report-awake-unknown');
    await tapReportKey(tester, 'sleep-report-save');
    expect(find.text(strings.tr('sleep_report_save_error')), findsOneWidget);
    expect(await store.load(), isEmpty);
    expect(
        tester
            .widget<ChoiceChip>(
                find.byKey(const Key('sleep-report-awake-unknown')))
            .selected,
        isTrue);
    prefs.failWrite = false;
    prefs.pending = Completer<void>();
    await tester.tap(find.byKey(const Key('sleep-report-save')));
    await tester.pump();
    expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('sleep-report-save')))
            .onPressed,
        isNull);
    await tester.tap(find.byKey(const Key('sleep-report-save')));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    await navigator.maybePop();
    await tester.pump();
    expect(find.byType(SleepReportEditor), findsOneWidget);
    expect(prefs.writes, 2); // one failed attempt and one pending retry
    prefs.pending!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(SleepReportEditor), findsNothing);
    expect((await store.load()).length, 1);
  });

  testWidgets('cancelled picker leaves unknown; stale edit does not overwrite',
      (tester) async {
    final prefs = ReportPreferences();
    final store = SleepReportStore(preferences: () async => prefs);
    final initial = await store.save(
        SleepReport(day: SleepReport.dayKey(DateTime.now())),
        expectedRevision: 0);
    final strings = await pumpSleepReports(tester, store, 'en');
    await tapReportKey(tester, 'sleep-report-today');
    await tapReportKey(tester, 'sleep-report-asleep-time');
    await confirmReportPicker(tester);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<ChoiceChip>(
                find.byKey(const Key('sleep-report-asleep-unknown')))
            .selected,
        isTrue);
    final newer = await store.save(initial, expectedRevision: initial.revision);
    await tapReportKey(tester, 'sleep-report-save');
    expect(find.text(strings.tr('sleep_report_conflict')), findsOneWidget);
    expect((await store.load()).single.revision, newer.revision);
    expect(find.byType(SleepReportEditor), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapReportKey(tester, 'sleep-report-today');
    expect(
        tester
            .widget<SleepReportEditor>(find.byType(SleepReportEditor))
            .initial!
            .revision,
        newer.revision);
  });

  testWidgets('unreadable history exposes retry but no write entry',
      (tester) async {
    final prefs = ReportPreferences();
    prefs.values[SleepReportStore.storageKey] = '{broken';
    final store = SleepReportStore(preferences: () async => prefs);
    final strings = await pumpSleepReports(tester, store, 'ko');
    expect(find.text(strings.tr('sleep_report_load_error')), findsOneWidget);
    expect(find.byKey(const Key('sleep-report-today')), findsNothing);
    expect(find.byKey(const Key('sleep-report-other-day')), findsNothing);
    expect(prefs.writes, 0);
    prefs.values.remove(SleepReportStore.storageKey);
    await tester.tap(find.text(strings.tr('bedtime_retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sleep-report-today')), findsOneWidget);
  });
}
