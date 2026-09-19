import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/features/meal/meal_entry.dart';
import 'package:life_app/features/meal/meal_entry_store.dart';

class MealPreferences extends Fake implements SharedPreferences {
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
  MealEntry draft(String id,
          {String food = '밥', String? portion, DateTime? eatenAt}) =>
      MealEntry(
          id: id,
          food: food,
          portion: portion,
          eatenAt: eatenAt ?? now.subtract(const Duration(hours: 1)),
          recordedAt: now);
  late MealPreferences prefs;
  late MealEntryStore store;
  setUp(() {
    prefs = MealPreferences();
    store = MealEntryStore(preferences: () async => prefs, now: () => now);
  });

  test('create, reopen, edit same ID, delete only one meal; unknown stays null',
      () async {
    prefs.values.addAll({
      'bedtime_plan_v1': 'plan',
      'sleep_self_reports_v1': 'sleep',
      'timer_state_v2': 'timer'
    });
    final first = await store.save(draft('one'), expectedRevision: 0);
    await store.save(draft('two', eatenAt: now), expectedRevision: 0);
    final reopened =
        MealEntryStore(preferences: () async => prefs, now: () => now);
    final entries = await reopened.load();
    expect(entries.map((e) => e.id), ['two', 'one']);
    expect(entries.last.portion, isNull);
    expect(
        entries.last.eatenAt.toLocal(), now.subtract(const Duration(hours: 1)));
    expect(entries.last.recordedAt.toLocal(), now);
    final edited = await reopened.save(draft('one', portion: '반 그릇'),
        expectedRevision: first.revision);
    expect((await store.load()).length, 2);
    expect((await store.load()).last.portion, '반 그릇');
    await reopened.delete(edited);
    expect((await store.load()).single.id, 'two');
    expect(prefs.values['bedtime_plan_v1'], 'plan');
    expect(prefs.values['sleep_self_reports_v1'], 'sleep');
    expect(prefs.values['timer_state_v2'], 'timer');
  });
  test('same food can be saved twice with distinct IDs and writes serialize',
      () async {
    await Future.wait([
      store.save(draft('one'), expectedRevision: 0),
      store.save(draft('two'), expectedRevision: 0)
    ]);
    expect((await store.load()).length, 2);
    await expectLater(store.save(draft('one'), expectedRevision: 0),
        throwsA(isA<MealEntryConflict>()));
  });
  test('stale edit/delete blocked, even after delete and recreate', () async {
    final first = await store.save(draft('one'), expectedRevision: 0);
    final newer = await store.save(draft('one', food: '국'),
        expectedRevision: first.revision);
    await expectLater(store.delete(first), throwsA(isA<MealEntryConflict>()));
    await expectLater(
        store.save(draft('one'), expectedRevision: first.revision),
        throwsA(isA<MealEntryConflict>()));
    await store.delete(newer);
    final recreated = await store.save(draft('one'), expectedRevision: 0);
    expect(recreated.revision, greaterThan(newer.revision));
    await expectLater(store.delete(first), throwsA(isA<MealEntryConflict>()));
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
    prefs.values[MealEntryStore.storageKey] = '{broken';
    await expectLater(store.load(), throwsFormatException);
    await expectLater(
        store.save(draft('one'), expectedRevision: 0), throwsFormatException);
    expect(prefs.values[MealEntryStore.storageKey], '{broken');
    expect(prefs.writes, 0);
  });
  test(
      'blank names and future meals cannot persist; blank portion normalizes to unknown',
      () async {
    await expectLater(store.save(draft('one', food: '  '), expectedRevision: 0),
        throwsFormatException);
    await expectLater(
        store.save(draft('one', eatenAt: now.add(const Duration(minutes: 1))),
            expectedRevision: 0),
        throwsFormatException);
    final saved = await store.save(draft('one', food: ' 밥 ', portion: ' '),
        expectedRevision: 0);
    expect(saved.food, '밥');
    expect(saved.portion, isNull);
  });
}
