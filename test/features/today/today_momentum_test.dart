import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/features/today/daily_progress.dart';
import 'package:life_app/features/today/today_momentum.dart';
import 'package:life_app/features/today/today_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/journal_providers.dart';
import 'package:life_app/services/schedule/schedule_models.dart';
import 'package:life_app/services/subscription/revenuecat_service.dart';
import 'package:life_app/services/widget/widget_update_service.dart';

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

Map<String, Object> _journalPrefs(List<DateTime> dates) => {
  'journal_entries_v1': jsonEncode([
    for (var i = 0; i < dates.length; i++)
      {
        'id': 'j$i',
        'date': dates[i].toIso8601String(),
        'mood': 'great',
        'sleepHours': 7,
      },
  ]),
};

Future<void> _pumpToday(
  WidgetTester tester,
  InMemoryScheduleStore store, {
  Map<String, Object> prefs = const {},
}) async {
  await pumpLife(
    tester,
    const TodayPage(),
    store: store,
    prefs: prefs,
    extraOverrides: [premiumStatusProvider.overrideWithValue(_freePlan)],
  );
}

AppLocalizations _ko() {
  Map<String, String> read(String code) {
    final map =
        json.decode(File('lib/l10n/intl_$code.arb').readAsStringSync())
            as Map<String, dynamic>;
    return {
      for (final e in map.entries)
        if (!e.key.startsWith('@') && e.value is String)
          e.key: e.value as String,
    };
  }

  return AppLocalizations.testing(
    locale: const Locale('ko'),
    translations: read('ko'),
    fallback: read('en'),
  );
}

void main() {
  testWidgets('the week strip shows the day streak and this week', (
    tester,
  ) async {
    await _pumpToday(
      tester,
      InMemoryScheduleStore([
        testRoutine('wake', '기상', doneDaysBack: const [0, 1, 2, 3]),
        testRoutine('water', '물 마시기'),
      ]),
    );

    expect(find.byKey(const Key('daily-momentum-card')), findsOneWidget);
    expect(find.text('4일 연속'), findsOneWidget);
    expect(find.text('오늘도 이어갔어요.'), findsOneWidget);
    expect(find.bySemanticsLabel('토요일, 한 일 있음'), findsOneWidget);
    expect(find.bySemanticsLabel('일요일, 아직 안 온 날'), findsOneWidget);
    // Not all done yet, so no closing card.
    expect(find.byKey(const Key('all-done-card')), findsNothing);
  });

  testWidgets('an open today invites one check to keep the run', (
    tester,
  ) async {
    await _pumpToday(
      tester,
      InMemoryScheduleStore([
        testRoutine('wake', '기상', doneDaysBack: const [1, 2]),
      ]),
    );
    expect(find.text('2일 연속'), findsOneWidget);
    expect(find.text('오늘 하나만 체크하면 3일째가 돼요.'), findsOneWidget);
  });

  testWidgets('after a break it says welcome back, not a broken streak', (
    tester,
  ) async {
    await _pumpToday(
      tester,
      InMemoryScheduleStore([
        testRoutine('wake', '기상', doneDaysBack: const [5, 6, 7, 8]),
      ]),
    );
    expect(find.text('다시 와줘서 반가워요. 오늘은 하나만 해봐도 충분해요.'), findsOneWidget);
    expect(find.textContaining('연속'), findsNothing);
  });

  testWidgets('a brand-new user sees the first-day line', (tester) async {
    await _pumpToday(tester, InMemoryScheduleStore());
    expect(find.text('오늘 하나만 체크해도 시작이에요.'), findsOneWidget);
    expect(find.byKey(const Key('week-lookback-card')), findsNothing);
  });

  testWidgets('finishing every routine leads to the journal', (tester) async {
    final container = await pumpLife(
      tester,
      const TodayPage(),
      store: InMemoryScheduleStore([
        testRoutine('wake', '기상', doneDaysBack: const [0]),
        testRoutine('water', '물 마시기'),
      ]),
      extraOverrides: [premiumStatusProvider.overrideWithValue(_freePlan)],
    );
    expect(find.byKey(const Key('all-done-card')), findsNothing);

    await tester.tap(find.bySemanticsLabel('물 마시기 완료'));
    await tester.pumpAndSettle();

    expect(find.text('오늘 루틴 다 끝냈어요'), findsOneWidget);
    await tester.tap(find.text('한 줄 쓰기'));
    await tester.pumpAndSettle();
    expect(container.read(appShellTabProvider), 2);
  });

  testWidgets('with today\'s line written the day reads as closed', (
    tester,
  ) async {
    await _pumpToday(
      tester,
      InMemoryScheduleStore([
        testRoutine('wake', '기상', doneDaysBack: const [0]),
      ]),
      prefs: _journalPrefs([DateTime(2026, 12, 19, 9)]),
    );
    expect(find.text('오늘 하루를 잘 닫았어요'), findsOneWidget);
    expect(find.text('한 줄 쓰기'), findsNothing);
  });

  testWidgets('last week\'s look-back shows until put away', (tester) async {
    await _pumpToday(
      tester,
      InMemoryScheduleStore([
        testRoutine(
          'wake',
          '기상',
          doneDaysBack: const [6, 7, 8, 9, 10, 11, 12, 13],
        ),
      ]),
      prefs: _journalPrefs([DateTime(2026, 12, 10, 22)]),
    );

    expect(find.text('지난주 돌아보기'), findsOneWidget);
    expect(find.text('루틴 100% 지켰어요'), findsOneWidget);
    expect(find.text('7일 중 7일 무언가 했어요'), findsOneWidget);
    expect(find.text('한 줄 기록 1일'), findsOneWidget);
    expect(find.text('가장 꾸준했던 루틴: 기상'), findsOneWidget);

    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(find.text('지난주 돌아보기'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(WeekLookBackSeenController.key), '2026-12-07');
  });

  testWidgets('a week already put away stays hidden', (tester) async {
    await _pumpToday(
      tester,
      InMemoryScheduleStore([
        testRoutine('wake', '기상', doneDaysBack: const [6, 7, 8]),
      ]),
      prefs: {WeekLookBackSeenController.key: '2026-12-07'},
    );
    expect(find.text('지난주 돌아보기'), findsNothing);
  });

  testWidgets('a to-do can be added right from Today', (tester) async {
    final store = InMemoryScheduleStore([testRoutine('wake', '기상')]);
    await _pumpToday(tester, store);

    final field = find.byKey(const Key('quick-todo-field'));
    await tester.scrollUntilVisible(
      field,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(field, '  우유 사기 ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    final todo = store.entries.singleWhere((e) => !e.isRepeating);
    expect(todo.title, '우유 사기');
    expect(todo.hasDueDate, isFalse);
    expect(todo.reminderEnabled, isFalse);
    expect(todo.repeatRule, ScheduleRepeatRule.none);
    expect(find.text('우유 사기'), findsOneWidget);
    expect(find.text('우유 사기 추가했어요'), findsOneWidget);
  });

  testWidgets('an empty quick to-do adds nothing', (tester) async {
    final store = InMemoryScheduleStore([testRoutine('wake', '기상')]);
    await _pumpToday(tester, store);
    final field = find.byKey(const Key('quick-todo-field'));
    await tester.scrollUntilVisible(
      field,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(field, '   ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(store.entries.where((e) => !e.isRepeating), isEmpty);
  });

  group('widget lines', () {
    final l10n = _ko();

    test('routines, next one and streak', () {
      final lines = todayWidgetLines(
        l10n,
        const TodayWidgetSnapshot(
          done: 1,
          total: 3,
          streak: 5,
          nextRoutine: '물 마시기',
        ),
      );
      expect(lines.routines, '오늘 루틴 1/3');
      expect(lines.next, '다음: 물 마시기');
      expect(lines.streak, '5일 연속');
    });

    test('all done, no streak yet', () {
      final lines = todayWidgetLines(
        l10n,
        const TodayWidgetSnapshot(done: 2, total: 2, streak: 1),
      );
      expect(lines.next, '오늘 루틴 다 끝냈어요');
      expect(lines.streak, isEmpty);
    });

    test('no routines today', () {
      final lines = todayWidgetLines(
        l10n,
        const TodayWidgetSnapshot(done: 0, total: 0, streak: 0),
      );
      expect(lines.routines, '오늘 루틴 없음');
      expect(lines.next, isEmpty);
    });
  });

  test(
    'saving or deleting a journal line re-syncs the evening reminder',
    () async {
      SharedPreferences.setMockInitialValues({});
      var syncs = 0;
      final container = ProviderContainer(
        overrides: [
          premiumStatusProvider.overrideWithValue(_freePlan),
          closeDayReminderSyncProvider.overrideWithValue(() async => syncs++),
        ],
      );
      addTearDown(container.dispose);
      await container.read(journalEntriesProvider.future);
      final entry = JournalEntry(
        id: 'today',
        date: DateTime.now(),
        mood: 'great',
        sleepHours: 7,
      );
      await container.read(journalEntriesProvider.notifier).addEntry(entry);
      await Future<void>.delayed(Duration.zero);
      expect(syncs, 1);
      await container.read(journalEntriesProvider.notifier).deleteEntry(entry);
      await Future<void>.delayed(Duration.zero);
      expect(syncs, 2);
    },
  );
}
