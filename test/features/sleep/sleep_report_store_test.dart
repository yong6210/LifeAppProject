import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/features/sleep/sleep_report.dart';
import 'package:life_app/features/sleep/sleep_report_store.dart';

class ReportPreferences extends Fake implements SharedPreferences {
  final values = <String, String>{};
  final _cache = <String, String>{};
  bool failWrite = false;
  int writes = 0;
  Completer<void>? pending;
  @override
  String? getString(String key) => _cache[key] ?? values[key];
  @override
  Future<void> reload() async => _cache.clear();
  @override
  Future<bool> setString(String key, String value) async {
    writes++;
    _cache[key] = value; // Match legacy SharedPreferences, even on failure.
    if (pending != null) await pending!.future;
    if (failWrite) return false;
    values[key] = value;
    return true;
  }
}

void main() {
  late ReportPreferences prefs;
  late SleepReportStore store;
  setUp(() {
    prefs = ReportPreferences();
    store = SleepReportStore(
        preferences: () async => prefs, now: () => DateTime(2026, 9, 20));
  });
  const report = SleepReport(day: '2026-09-19');
  test(
      'create, reload, update and delete leave plan/audio/timer/journal untouched',
      () async {
    prefs.values.addAll({
      'bedtime_plan_v1': 'plan',
      'bedtime_sound_v1': 'sound',
      'timer_state_v2': 'timer',
      'journal_entries': 'journal'
    });
    final saved = await store.save(report, expectedRevision: 0);
    final reopened = SleepReportStore(
        preferences: () async => prefs, now: () => DateTime(2026, 9, 20));
    expect((await reopened.load()).single.revision, saved.revision);
    final edited = await reopened.save(
        SleepReport(day: report.day, wokeAt: DateTime(2026, 9, 19, 7)),
        expectedRevision: saved.revision);
    expect((await store.load()).single.fellAsleepAt, isNull);
    expect((await store.load()).single.wokeAt!.hour,
        DateTime(2026, 9, 19, 7).toUtc().hour);
    await store.delete(edited);
    expect(await store.load(), isEmpty);
    expect(prefs.values['bedtime_plan_v1'], 'plan');
    expect(prefs.values['bedtime_sound_v1'], 'sound');
    expect(prefs.values['timer_state_v2'], 'timer');
    expect(prefs.values['journal_entries'], 'journal');
  });
  test('concurrent distinct dates serialize without losing history', () async {
    await Future.wait([
      store.save(report, expectedRevision: 0),
      store.save(const SleepReport(day: '2026-09-18'), expectedRevision: 0)
    ]);
    expect((await store.load()).map((value) => value.day),
        ['2026-09-19', '2026-09-18']);
  });
  test('duplicate create and stale edit/delete cannot overwrite another report',
      () async {
    final saved = await store.save(report, expectedRevision: 0);
    await expectLater(store.save(report, expectedRevision: 0),
        throwsA(isA<SleepReportConflict>()));
    final edited = await store.save(report, expectedRevision: saved.revision);
    await expectLater(store.delete(saved), throwsA(isA<SleepReportConflict>()));
    await expectLater(store.save(report, expectedRevision: saved.revision),
        throwsA(isA<SleepReportConflict>()));
    expect((await store.load()).single.revision, edited.revision);
  });
  test('delete then recreate never reuses a revision from an old editor',
      () async {
    final first = await store.save(report, expectedRevision: 0);
    await store.delete(first);
    final recreated = await store.save(report, expectedRevision: 0);
    expect(recreated.revision, greaterThan(first.revision));
    await expectLater(store.delete(first), throwsA(isA<SleepReportConflict>()));
  });
  test('failed saves/deletes retain stored history and allow retry', () async {
    final saved = await store.save(report, expectedRevision: 0);
    final before = prefs.values[SleepReportStore.storageKey];
    prefs.failWrite = true;
    await expectLater(
        store.save(report, expectedRevision: saved.revision), throwsStateError);
    await expectLater(store.delete(saved), throwsStateError);
    expect(prefs.values[SleepReportStore.storageKey], before);
    prefs.failWrite = false;
    await store.delete(saved);
    expect(await store.load(), isEmpty);
  });
  test('corrupt history blocks new saves rather than silently replacing it',
      () async {
    prefs.values[SleepReportStore.storageKey] = '{bad';
    await expectLater(store.load(), throwsFormatException);
    await expectLater(
        store.save(report, expectedRevision: 0), throwsFormatException);
    expect(prefs.values[SleepReportStore.storageKey], '{bad');
    expect(prefs.writes, 0);
  });
  test('future data rejected before persistence', () async {
    await expectLater(
        store.save(const SleepReport(day: '2026-09-21'), expectedRevision: 0),
        throwsFormatException);
    expect(prefs.writes, 0);
  });
}
