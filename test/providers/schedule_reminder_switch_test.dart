import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/services/schedule/life_preferences.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

import '../helpers/life_test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<List<List<ScheduleEntry>>> run(Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    final syncs = <List<ScheduleEntry>>[];
    final container = ProviderContainer(
      overrides: [
        scheduleStoreProvider.overrideWithValue(
          InMemoryScheduleStore([testRoutine('a', 'A', reminder: true)]),
        ),
        routineReminderSyncProvider.overrideWithValue((entries) async {
          syncs.add(entries);
        }),
      ],
    );
    addTearDown(container.dispose);
    container.read(scheduleControllerProvider);
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    return syncs;
  }

  test('a saved "off" wins even if entries load first', () async {
    final syncs = await run({LifePreferences.routineRemindersKey: false});
    expect(syncs, isNotEmpty);
    expect(syncs.last, isEmpty);
  });

  test('reminders are scheduled when the switch is on', () async {
    final syncs = await run({});
    expect(syncs.last, hasLength(1));
  });
}
