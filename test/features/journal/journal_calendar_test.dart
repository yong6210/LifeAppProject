import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/features/journal/journal_page.dart';
import 'package:life_app/providers/journal_providers.dart';
import 'package:life_app/services/journal/journal_store.dart';
import 'package:life_app/services/journal/life_buddy_comment_service.dart';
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

Map<String, Object> _prefsWith(List<Map<String, Object?>> entries) => {
  'journal_entries_v1': jsonEncode(entries),
};

Map<String, Object?> _raw(
  String id,
  DateTime date,
  String mood, {
  double sleep = 7,
  String? energy,
  String? notes,
}) => {
  'id': id,
  'date': date.toIso8601String(),
  'mood': mood,
  'sleepHours': sleep,
  'energyLevel': energy,
  'notes': notes,
};

Future<ProviderContainer> _pumpJournal(
  WidgetTester tester, {
  List<Map<String, Object?>> entries = const [],
  Locale locale = const Locale('ko'),
  InMemoryScheduleStore? store,
}) {
  return pumpLife(
    tester,
    const JournalPage(),
    store: store ?? InMemoryScheduleStore(),
    prefs: _prefsWith(entries),
    locale: locale,
    extraOverrides: [premiumStatusProvider.overrideWithValue(_freePlan)],
  );
}

Finder get _list => find.byType(Scrollable).first;

Future<void> _tapSave(WidgetTester tester) async {
  // Let a mood tap rebuild the form, which turns Save on.
  await tester.pump();
  final save = find.byKey(const Key('journal-save'));
  await tester.ensureVisible(save);
  await tester.tap(save);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('moods', () {
    test('the six older Korean words map onto the five faces', () {
      const expected = {
        '좋아요': JournalMood.good,
        '뿌듯해요': JournalMood.great,
        '설레요': JournalMood.great,
        '피곤해요': JournalMood.bad,
        '걱정돼요': JournalMood.bad,
        '무기력해요': JournalMood.awful,
      };
      expected.forEach((word, mood) {
        final entry = JournalEntry.fromJson(_raw('a', kTestNow, word));
        expect(entry.mood, mood.code, reason: word);
        expect(entry.moodKind, mood, reason: word);
      });
    });

    test('codes in any case and Korean labels are read', () {
      expect(JournalEntry.fromJson(_raw('a', kTestNow, 'GREAT')).mood, 'great');
      expect(JournalEntry.fromJson(_raw('a', kTestNow, '보통')).mood, 'okay');
      expect(JournalEntry.fromJson(_raw('a', kTestNow, 'Tired')).mood, 'Tired');
    });

    test('free text that is not a known mood is kept as written', () {
      final entry = JournalEntry.fromJson(_raw('a', kTestNow, 'Calm-ish'));
      expect(entry.mood, 'Calm-ish');
      expect(entry.moodKind, isNull);
    });

    test('a saved entry writes the code, not a word', () {
      final entry = JournalEntry.fromJson(_raw('a', kTestNow, '설레요'));
      expect(entry.toJson()['mood'], 'great');
    });

    test('scores run from awful to great', () {
      expect(JournalMood.values.map((m) => m.score), [1, 2, 3, 4, 5]);
      expect(JournalMood.good.positive, isTrue);
      expect(JournalMood.bad.negative, isTrue);
      expect(JournalMood.okay.positive || JournalMood.okay.negative, isFalse);
    });

    test('energy keeps its stored value and parses any case', () {
      expect(JournalEnergy.parse('low'), JournalEnergy.low);
      expect(JournalEnergy.parse('Balanced'), JournalEnergy.balanced);
      expect(JournalEnergy.parse('medium'), isNull);
    });

    test('Life Buddy reads codes and older Korean words alike', () {
      const engine = LifeBuddyCommentEngine();
      final older = JournalEntry(
        id: 'o',
        date: kTestNow.subtract(const Duration(days: 1)),
        mood: '좋아요',
        sleepHours: 7,
      );
      JournalEntry latest(String mood) =>
          JournalEntry(id: 'n', date: kTestNow, mood: mood, sleepHours: 7);
      expect(
        engine.generate([latest('awful'), older])?.ruleId,
        'rule_10_no_workout',
      );
      expect(
        engine.generate([latest('무기력해요'), older])?.ruleId,
        'rule_10_no_workout',
      );
      expect(
        engine.generate([latest('피곤해요'), older])?.ruleId,
        engine.generate([latest('bad'), older])?.ruleId,
      );
    });
  });

  group('journalDay', () {
    test('an entry written after midnight counts for the evening before', () {
      expect(
        journalDay(DateTime(2026, 12, 20, 1, 30), 4),
        DateTime(2026, 12, 19),
      );
      expect(journalDay(DateTime(2026, 12, 20, 4), 4), DateTime(2026, 12, 20));
    });

    test('a day saved at midnight is that day', () {
      expect(journalDay(DateTime(2026, 12, 18), 4), DateTime(2026, 12, 18));
    });
  });

  test('journalEntriesProvider filters entries older than 30 days', () async {
    final now = DateTime.now();
    SharedPreferences.setMockInitialValues(
      _prefsWith([
        _raw('recent', now, 'great', energy: 'Energetic', notes: 'Recent'),
        _raw('old', now.subtract(const Duration(days: 45)), 'bad'),
      ]),
    );

    final container = ProviderContainer(
      overrides: [premiumStatusProvider.overrideWithValue(_freePlan)],
    );
    addTearDown(container.dispose);

    final entries = await container.read(journalEntriesProvider.future);
    expect(entries, hasLength(1));
    expect(entries.single.id, 'recent');

    await container
        .read(journalEntriesProvider.notifier)
        .deleteEntry(entries.single);
    await container.read(journalEntriesProvider.notifier).refresh();
    expect(container.read(journalEntriesProvider).asData?.value, isEmpty);
  });

  testWidgets('a Korean entry shows its English label in English', (
    tester,
  ) async {
    await _pumpJournal(
      tester,
      locale: const Locale('en'),
      entries: [
        _raw(
          'today',
          kTestNow,
          '무기력해요',
          sleep: 5.5,
          energy: 'Low',
          notes: 'Long day',
        ),
      ],
    );

    expect(find.text('Today · Awful'), findsOneWidget);
    expect(find.text('Slept 5.5 h · Energy Low'), findsOneWidget);
    expect(find.textContaining('무기력해요'), findsNothing);
  });

  testWidgets('the week strip starts on Monday and shows mood dots', (
    tester,
  ) async {
    await _pumpJournal(
      tester,
      entries: [_raw('d17', DateTime(2026, 12, 17, 22), 'good')],
    );

    expect(find.text('12월 14일 주'), findsOneWidget);
    for (var d = 14; d <= 20; d++) {
      expect(
        find.byKey(ValueKey('journal-day-2026-12-$d')),
        findsOneWidget,
        reason: 'day $d',
      );
    }
    expect(find.bySemanticsLabel('12월 17일, 좋음'), findsOneWidget);
  });

  testWidgets('writing today: pick a face, sleep, energy and one line', (
    tester,
  ) async {
    await _pumpJournal(tester);

    expect(find.text('오늘 기록이 아직 없어요'), findsOneWidget);
    await tester.tap(find.byKey(const Key('journal-write')));
    await tester.pumpAndSettle();

    // Save stays off until a mood is picked.
    final save = tester.widget<FilledButton>(
      find.byKey(const Key('journal-save')),
    );
    expect(save.onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('journal-mood-good')));
    await tester.tap(find.byTooltip('잠 30분 늘리기'));
    await tester.pump();
    expect(find.text('7.5시간'), findsOneWidget);
    await tester.tap(find.text('높음'));
    await tester.enterText(find.byKey(const Key('journal-note')), '발표 끝!');
    await _tapSave(tester);

    final saved = await JournalStore.loadEntries();
    expect(saved, hasLength(1));
    expect(saved.single.mood, 'good');
    expect(saved.single.sleepHours, 7.5);
    expect(saved.single.energyLevel, 'Energetic');
    expect(saved.single.notes, '발표 끝!');
    expect(journalDay(saved.single.date, 4), DateTime(2026, 12, 19));

    expect(find.byKey(const Key('journal-detail-card')), findsOneWidget);
    expect(find.text('오늘 · 좋음'), findsOneWidget);
    expect(find.text('기록했어요'), findsOneWidget);
  });

  testWidgets('another day of the week is written for that day', (
    tester,
  ) async {
    await _pumpJournal(tester);

    await tester.tap(find.byKey(const ValueKey('journal-day-2026-12-16')));
    await tester.pumpAndSettle();
    expect(find.text('12월 16일 기록이 아직 없어요'), findsOneWidget);
    await tester.tap(find.byKey(const Key('journal-write')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('journal-mood-okay')));
    await _tapSave(tester);

    final saved = await JournalStore.loadEntries();
    expect(saved.single.date, DateTime(2026, 12, 16));
    expect(saved.single.mood, 'okay');
  });

  testWidgets('days after today cannot be picked', (tester) async {
    await _pumpJournal(tester);

    await tester.tap(find.byKey(const ValueKey('journal-day-2026-12-20')));
    await tester.pumpAndSettle();
    expect(find.text('오늘 기록이 아직 없어요'), findsOneWidget);
  });

  testWidgets('an entry can be changed, cancelled and deleted with undo', (
    tester,
  ) async {
    await _pumpJournal(
      tester,
      entries: [_raw('t', DateTime(2026, 12, 19, 9), 'bad', notes: '피곤')],
    );

    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('journal-mood-great')));
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect((await JournalStore.loadEntries()).single.mood, 'bad');

    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('journal-mood-great')));
    await _tapSave(tester);
    var saved = await JournalStore.loadEntries();
    expect(saved.single.id, 't');
    expect(saved.single.mood, 'great');
    expect(saved.single.date, DateTime(2026, 12, 19, 9));

    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    final delete = find.byKey(const Key('journal-delete'));
    await tester.ensureVisible(delete);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(await JournalStore.loadEntries(), isEmpty);
    expect(find.text('기록을 지웠어요'), findsOneWidget);

    await tester.tap(find.text('되돌리기'));
    await tester.pumpAndSettle();
    saved = await JournalStore.loadEntries();
    expect(saved.single.id, 't');
  });

  testWidgets('this month at a glance counts days, sleep, moods, routines', (
    tester,
  ) async {
    await _pumpJournal(
      tester,
      store: InMemoryScheduleStore([
        // Daily since before December, done on 3 of the 19 days so far.
        testRoutine('w', '물 한 잔', doneDaysBack: [0, 1, 2]),
      ]),
      entries: [
        _raw('a', kTestNow, 'great', sleep: 8),
        _raw('b', DateTime(2026, 12, 18, 23), 'great', sleep: 6),
        _raw('c', DateTime(2026, 12, 10, 22), 'bad', sleep: 7),
        // Last month: not counted.
        _raw('d', DateTime(2026, 11, 28, 22), 'awful', sleep: 3),
      ],
    );

    final card = find.byKey(const Key('journal-month-card'));
    await tester.scrollUntilVisible(card, 200, scrollable: _list);
    expect(find.text('12월 한눈에'), findsOneWidget);
    Finder inCard(String text) =>
        find.descendant(of: card, matching: find.text(text));
    expect(inCard('16%'), findsOneWidget);
    expect(inCard('7.0'), findsOneWidget);
    expect(inCard('3일'), findsOneWidget);
    expect(inCard('2일'), findsOneWidget); // great
    expect(inCard('1일'), findsOneWidget); // bad
  });

  testWidgets('tapping an earlier entry opens its day', (tester) async {
    await _pumpJournal(
      tester,
      entries: [_raw('d3', DateTime(2026, 12, 3, 22), 'okay', notes: '시험 공부')],
    );

    final row = find.byKey(const ValueKey('journal-entry-d3'));
    await tester.scrollUntilVisible(row, 200, scrollable: _list);
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(find.text('11월 30일 주'), findsOneWidget);
    expect(find.text('12월 3일 · 보통'), findsOneWidget);
  });

  testWidgets('the free plan line shows for free users', (tester) async {
    await _pumpJournal(tester);
    const line = '무료 플랜에서는 최근 30일 기록만 보여요. 지난 기록도 지워지지 않아요.';
    await tester.scrollUntilVisible(find.text(line), 300, scrollable: _list);
    expect(find.text(line), findsOneWidget);
  });
}
