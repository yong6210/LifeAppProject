import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/features/workout/workout_report.dart';
import 'package:life_app/features/workout/workout_report_store.dart';

class WorkoutPreferences extends Fake implements SharedPreferences {
  final values = <String, String>{};
  final cache = <String, String>{};
  bool failWrite = false;
  Completer<void>? pending;
  int writes = 0;
  @override
  String? getString(String key) => cache[key] ?? values[key];
  @override
  Future<void> reload() async => cache.clear();
  @override
  Future<bool> setString(String key, String value) async {
    writes++;
    cache[key] = value;
    if (pending != null) await pending!.future;
    if (failWrite) return false;
    values[key] = value;
    return true;
  }
}

void main() {
  final now = DateTime(2026, 9, 19, 20);
  WorkoutReport draft(String id,
          {String activity = '밥', String? note, DateTime? activityAt}) =>
      WorkoutReport(
          id: id,
          activity: activity,
          note: note,
          activityAt: activityAt ?? now.subtract(const Duration(hours: 1)),
          recordedAt: now);
  late WorkoutPreferences prefs;
  late WorkoutReportStore store;
  setUp(() {
    prefs = WorkoutPreferences();
    store = WorkoutReportStore(preferences: () async => prefs, now: () => now);
  });

  test(
      'create, reopen, edit same ID, delete only one report; unknown stays null',
      () async {
    prefs.values.addAll({
      'bedtime_plan_v1': 'plan',
      'sleep_self_reports_v1': 'sleep',
      'timer_state_v2': 'timer',
      'meal_entries_v1': 'meals'
    });
    final first = await store.save(draft('one'), expectedRevision: 0);
    await store.save(draft('two', activityAt: now), expectedRevision: 0);
    final reopened =
        WorkoutReportStore(preferences: () async => prefs, now: () => now);
    final entries = await reopened.load();
    expect(entries.map((e) => e.id), ['two', 'one']);
    expect(entries.last.note, isNull);
    expect(entries.last.activityAt.toLocal(),
        now.subtract(const Duration(hours: 1)));
    expect(entries.last.recordedAt.toLocal(), now);
    final edited = await reopened.save(draft('one', note: '반 그릇'),
        expectedRevision: first.revision);
    expect((await store.load()).length, 2);
    expect((await store.load()).last.note, '반 그릇');
    await reopened.delete(edited);
    expect((await store.load()).single.id, 'two');
    expect(prefs.values['bedtime_plan_v1'], 'plan');
    expect(prefs.values['sleep_self_reports_v1'], 'sleep');
    expect(prefs.values['timer_state_v2'], 'timer');
    expect(prefs.values['meal_entries_v1'], 'meals');
    expect(entries.last.outcome, WorkoutOutcome.unknown);
  });
  test(
      'same activity can be saved twice with distinct IDs and writes serialize',
      () async {
    await Future.wait([
      store.save(draft('one'), expectedRevision: 0),
      store.save(draft('two'), expectedRevision: 0)
    ]);
    expect((await store.load()).length, 2);
    await expectLater(store.save(draft('one'), expectedRevision: 0),
        throwsA(isA<WorkoutReportConflict>()));
  });
  test('stale edit/delete blocked, even after delete and recreate', () async {
    final first = await store.save(draft('one'), expectedRevision: 0);
    final newer = await store.save(draft('one', activity: '국'),
        expectedRevision: first.revision);
    await expectLater(
        store.delete(first), throwsA(isA<WorkoutReportConflict>()));
    await expectLater(
        store.save(draft('one'), expectedRevision: first.revision),
        throwsA(isA<WorkoutReportConflict>()));
    await store.delete(newer);
    final recreated = await store.save(draft('one'), expectedRevision: 0);
    expect(recreated.revision, greaterThan(newer.revision));
    await expectLater(
        store.delete(first), throwsA(isA<WorkoutReportConflict>()));
  });
  test('failed native write does not publish cached data and retry works',
      () async {
    prefs.failWrite = true;
    await expectLater(
        store.save(draft('one'), expectedRevision: 0), throwsStateError);
    expect(await store.load(), isEmpty);
    prefs.failWrite = false;
    final saved = await store.save(draft('one'), expectedRevision: 0);
    prefs.failWrite = true;
    await expectLater(store.delete(saved), throwsStateError);
    expect((await store.load()).single.id, 'one');
    prefs.failWrite = false;
    await store.delete(saved);
    expect(await store.load(), isEmpty);
  });
  test('unreadable history is preserved and blocks writes', () async {
    prefs.values[WorkoutReportStore.storageKey] = '{broken';
    await expectLater(store.load(), throwsFormatException);
    await expectLater(
        store.save(draft('one'), expectedRevision: 0), throwsFormatException);
    expect(prefs.values[WorkoutReportStore.storageKey], '{broken');
    expect(prefs.writes, 0);
  });
  test(
      'blank names and future activities cannot persist; blank note normalizes to unknown',
      () async {
    await expectLater(
        store.save(draft('one', activity: '  '), expectedRevision: 0),
        throwsFormatException);
    await expectLater(
        store.save(
            draft('one', activityAt: now.add(const Duration(minutes: 1))),
            expectedRevision: 0),
        throwsFormatException);
    final saved = await store.save(draft('one', activity: ' 밥 ', note: ' '),
        expectedRevision: 0);
    expect(saved.activity, '밥');
    expect(saved.note, isNull);
  });
}
