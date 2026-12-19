import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/services/schedule/life_preferences.dart';

void main() {
  test('nothing to export while the defaults are untouched', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await LifePreferences.exportRaw(), isNull);
  });

  test('day start and reminder switch round-trip through a backup', () async {
    SharedPreferences.setMockInitialValues({
      LifePreferences.dayStartHourKey: 6,
      LifePreferences.routineRemindersKey: false,
    });
    final raw = await LifePreferences.exportRaw();
    expect(raw, isNotNull);

    SharedPreferences.setMockInitialValues({});
    await LifePreferences.importRaw(raw!);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(LifePreferences.dayStartHourKey), 6);
    expect(prefs.getBool(LifePreferences.routineRemindersKey), isFalse);
  });

  test('invalid values in a backup are ignored', () async {
    SharedPreferences.setMockInitialValues({});
    await LifePreferences.importRaw(
      '{"dayStartHour": 13, "routineReminders": "yes"}',
    );
    await LifePreferences.importRaw('not json');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(LifePreferences.dayStartHourKey), isNull);
    expect(prefs.getBool(LifePreferences.routineRemindersKey), isNull);
  });
}
