import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/features/today/daily_progress.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/daily_progress_providers.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/journal_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/services/subscription/revenuecat_service.dart';

import '../../helpers/life_test_app.dart';

const _freePlan = PremiumStatus(
  isPremium: false,
  usesCachedValue: false,
  hasCachedValue: false,
  isLoading: false,
  revenueCatAvailable: false,
  isInGracePeriod: false,
  gracePeriodEndsAt: null,
  expirationDate: null,
  isExpired: false,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  ProviderContainer container({
    required String Function() locale,
    Future<void> Function()? sync,
  }) {
    final c = ProviderContainer(
      overrides: [
        scheduleStoreProvider.overrideWithValue(
          InMemoryScheduleStore([
            testRoutine('wake', '기상', doneDaysBack: const [0, 1]),
          ]),
        ),
        routineReminderSyncProvider.overrideWithValue((_) async {}),
        clockProvider.overrideWithValue(() => kTestNow),
        premiumStatusProvider.overrideWithValue(_freePlan),
        settingsFutureProvider.overrideWith(
          (ref) async => Settings()..locale = locale(),
        ),
        closeDayReminderSyncProvider.overrideWithValue(sync ?? () async {}),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<TodayWidgetUpdate> loaded(ProviderContainer c) async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
      final value = c.read(todayWidgetUpdateProvider);
      if (value != null) return value;
    }
    fail('the widget update never loaded');
  }

  test('a language change alone rewrites the widget', () async {
    var code = 'ko';
    final c = container(locale: () => code);
    final updates = <TodayWidgetUpdate?>[];
    c.listen(todayWidgetUpdateProvider, (_, next) => updates.add(next));
    await c.read(settingsFutureProvider.future);
    final before = await loaded(c);
    expect(before.locale, const Locale('ko'));

    code = 'en';
    c.invalidate(settingsFutureProvider);
    await c.read(settingsFutureProvider.future);
    await Future<void>.delayed(Duration.zero);

    final after = c.read(todayWidgetUpdateProvider)!;
    expect(after.snapshot, before.snapshot); // same numbers
    expect(after.locale, const Locale('en'));
    expect(after, isNot(before));
    expect(updates.last, after);
  });

  test('a day start change alone rewrites the widget', () async {
    final c = container(locale: () => 'ko');
    await c.read(settingsFutureProvider.future);
    final before = await loaded(c);
    expect(before.dayStartHour, 4);

    await c.read(dayStartHourProvider.notifier).set(6);
    final after = c.read(todayWidgetUpdateProvider)!;
    expect(after.dayStartHour, 6);
    expect(after, isNot(before));
  });

  test('changing the day start re-schedules the evening reminder', () async {
    var syncs = 0;
    final c = container(locale: () => 'ko', sync: () async => syncs++);
    await c.read(dayStartHourProvider.notifier).set(6);
    await Future<void>.delayed(Duration.zero);
    expect(syncs, 1);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('life_day_start_hour_v1'), 6);

    // An hour that isn't offered changes nothing.
    await c.read(dayStartHourProvider.notifier).set(5);
    await Future<void>.delayed(Duration.zero);
    expect(syncs, 1);
  });

  test('TodayWidgetUpdate compares every part', () {
    const snapshot = TodayWidgetSnapshot(done: 1, total: 2, streak: 3);
    final day = DateTime(2026, 12, 19);
    TodayWidgetUpdate make({Locale? locale, int hour = 4}) => TodayWidgetUpdate(
      snapshot: snapshot,
      locale: locale,
      today: day,
      dayStartHour: hour,
    );
    expect(make(), make());
    expect(make(locale: const Locale('en')), isNot(make()));
    expect(make(hour: 6), isNot(make()));
  });
}
