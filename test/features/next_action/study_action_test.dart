import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/next_action/study_action.dart';
import 'package:life_app/features/next_action/recent_study_action_store.dart';
import 'package:life_app/features/timer/timer_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FailedPreferences extends Fake implements SharedPreferences {
  @override
  Future<bool> setString(String key, String value) async => false;
  @override
  Future<bool> remove(String key) async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('all budgets and preferences keep a bounded shared candidate pool', () {
    for (var minutes = 2; minutes <= 90; minutes++) {
      final all = StudyActionPlanner.all(minutes);
      expect(all.map((a) => a.signature).toSet().length, all.length);
      for (final choice in all) {
        expect(choice.focusMinutes, greaterThan(0));
        expect(choice.restMinutes, greaterThanOrEqualTo(0));
        expect(choice.totalMinutes, lessThanOrEqualTo(minutes));
      }
      for (final preference in StudyPreference.values) {
        final suggested = StudyActionPlanner.suggested(minutes, preference);
        expect(suggested.length, lessThanOrEqualTo(2));
        expect(
            suggested.every((a) => all.any((b) => b.signature == a.signature)),
            isTrue);
        expect(
            suggested.map((a) => a.signature).toList(),
            StudyActionPlanner.suggested(minutes, preference)
                .map((a) => a.signature)
                .toList());
      }
    }
  });

  test('invalid budgets are rejected rather than silently clamped', () {
    for (final value in [-1, 0, 1, 91, 1000]) {
      expect(() => StudyActionPlanner.all(value), throwsArgumentError);
    }
  });

  test(
      'shorter availability recomputes the whole configuration including break',
      () {
    final before =
        StudyActionPlanner.suggested(40, StudyPreference.withBreak).first;
    final after =
        StudyActionPlanner.suggested(8, StudyPreference.withBreak).first;
    expect(before.totalMinutes, 40);
    expect(after.focusMinutes, 7);
    expect(after.restMinutes, 1);
    final plan = TimerPlanFactory.createRoutinePlan(after.toRoutine('Review'),
        autoAdvance: false)!;
    expect(plan.totalSeconds, 8 * 60);
    expect(plan.segments.last.recordSession, isFalse);
    expect(plan.segments.every((s) => !s.autoStartNext), isTrue);
    expect(plan.segments.every((s) => s.playSoundProfile == null), isTrue);
  });

  test('recent selection survives a new store without becoming an execution',
      () async {
    final selected = RecentStudyAction(
        task: 'Review',
        availableMinutes: 25,
        preference: StudyPreference.steady,
        action: StudyActionPlanner.all(25).first);
    await RecentStudyActionStore().save(selected);
    final restored = (await RecentStudyActionStore().load())!;
    expect(restored.task, 'Review');
    expect(restored.action.signature, '5:0');
    expect(restored.availableMinutes, 25);
    expect(restored.toJson().containsKey('executionId'), isFalse);
    final routine = restored.action.toRoutine(restored.task);
    expect(routine.steps.single.durationMinutes, 5);
    await RecentStudyActionStore().clear();
    expect(await RecentStudyActionStore().load(), isNull);
  });

  test('task length uses visible characters consistently with the input field',
      () async {
    final task = List.filled(120, '📚').join();
    final store = RecentStudyActionStore();
    await store.save(RecentStudyAction(
        task: task,
        availableMinutes: 25,
        preference: StudyPreference.steady,
        action: StudyActionPlanner.all(25).first));
    expect((await store.load())!.task, task);
  });

  test('corrupt or unknown-version recent data is surfaced and retained',
      () async {
    final prefs = await SharedPreferences.getInstance();
    for (final raw in ['not json', '[]', '{"version":2}']) {
      await prefs.setString(RecentStudyActionStore.storageKey, raw);
      await expectLater(RecentStudyActionStore().load(), throwsFormatException);
      expect(prefs.getString(RecentStudyActionStore.storageKey), raw);
    }
  });

  test('invalid configurations cannot overwrite the saved selection', () async {
    final store = RecentStudyActionStore();
    final valid = RecentStudyAction(
        task: 'Keep me',
        availableMinutes: 25,
        preference: StudyPreference.steady,
        action: StudyActionPlanner.all(25).first);
    await store.save(valid);
    await expectLater(
        store.save(RecentStudyAction(
            task: 'Invalid',
            availableMinutes: 2,
            preference: StudyPreference.steady,
            action: const StudyAction(
                preference: StudyPreference.steady,
                focusMinutes: 25,
                restMinutes: 0))),
        throwsFormatException);
    expect((await store.load())!.task, 'Keep me');
  });

  test('failed preference writes and deletion are reported', () async {
    final store =
        RecentStudyActionStore(preferences: () async => _FailedPreferences());
    await expectLater(
        store.save(RecentStudyAction(
            task: '',
            availableMinutes: 25,
            preference: StudyPreference.steady,
            action: StudyActionPlanner.all(25).first)),
        throwsStateError);
    await expectLater(store.clear(), throwsStateError);
  });
}
