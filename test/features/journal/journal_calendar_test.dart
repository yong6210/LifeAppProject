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
}) {
  return pumpLife(
    tester,
    const JournalPage(),
    store: InMemoryScheduleStore(),
    prefs: _prefsWith(entries),
    locale: locale,
    extraOverrides: [premiumStatusProvider.overrideWithValue(_freePlan)],
  );
}

Finder get _list => find.byType(Scrollable).first;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('moods', () {
    test('older Korean labels are read as language-neutral codes', () {
      for (final mood in JournalMood.values) {
        final entry = JournalEntry.fromJson(
          _raw('a', kTestNow, mood.legacyLabel),
        );
        expect(entry.mood, mood.code);
        expect(entry.moodKind, mood);
      }
    });

    test('English words in any case are read as codes', () {
      expect(JournalEntry.fromJson(_raw('a', kTestNow, 'Tired')).mood, 'tired');
      expect(JournalEntry.fromJson(_raw('a', kTestNow, 'GREAT')).mood, 'great');
    });

    test('free text that is not a known mood is kept as written', () {
      final entry = JournalEntry.fromJson(_raw('a', kTestNow, 'Calm-ish'));
      expect(entry.mood, 'Calm-ish');
      expect(entry.moodKind, isNull);
    });

    test('a saved entry writes the code, not a label', () {
      final entry = JournalEntry.fromJson(_raw('a', kTestNow, '설레요'));
      expect(entry.toJson()['mood'], 'excited');
    });

    test('energy keeps its stored value and parses any case', () {
      expect(JournalEnergy.parse('low'), JournalEnergy.low);
      expect(JournalEnergy.parse('Balanced'), JournalEnergy.balanced);
      expect(JournalEnergy.parse('medium'), isNull);
    });

    test('Life Buddy reads codes and older Korean labels alike', () {
      const engine = LifeBuddyCommentEngine();
      final older = JournalEntry(
        id: 'o',
        date: kTestNow.subtract(const Duration(days: 1)),
        mood: '좋아요',
        sleepHours: 7,
      );
      final drainedCode = JournalEntry(
        id: 'n',
        date: kTestNow,
        mood: 'drained',
        sleepHours: 7,
      );
      final drainedKorean = JournalEntry(
        id: 'n',
        date: kTestNow,
        mood: '무기력해요',
        sleepHours: 7,
      );
      expect(
        engine.generate([drainedCode, older])?.ruleId,
        engine.generate([drainedKorean, older])?.ruleId,
      );
      expect(
        engine.generate([drainedCode, older])?.ruleId,
        'rule_10_no_workout',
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

    test('a date picked in the form (midnight) is that day', () {
      expect(journalDay(DateTime(2026, 12, 18), 4), DateTime(2026, 12, 18));
    });
  });

  test('journalEntriesProvider filters entries older than 30 days', () async {
    final now = DateTime.now();
    SharedPreferences.setMockInitialValues(
      _prefsWith([
        _raw('recent', now, 'great', energy: 'Energetic', notes: 'Recent'),
        _raw('old', now.subtract(const Duration(days: 45)), 'tired'),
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

  testWidgets('an entry saved in Korean shows its English label in English', (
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

    expect(find.text('Today: Drained'), findsOneWidget);
    expect(find.text('Slept 5.5 h · Energy Low'), findsWidgets);
    expect(find.textContaining('무기력해요'), findsNothing);
  });

  testWidgets(
    'tapping a mood opens the sheet with it picked and saves a code',
    (tester) async {
      await _pumpJournal(tester);

      expect(find.byKey(const Key('journal-today-empty')), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('journal-today-empty')),
          matching: find.byKey(const ValueKey('journal-mood-proud')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('하루 기록'), findsOneWidget);
      await tester.tap(find.byTooltip('잠 30분 늘리기'));
      await tester.pump();
      expect(find.text('7.5시간'), findsOneWidget);
      await tester.tap(find.text('보통'));
      await tester.enterText(
        find.byKey(const Key('journal-sheet-note')),
        '발표 끝!',
      );
      await tester.ensureVisible(find.byKey(const Key('journal-sheet-save')));
      await tester.tap(find.byKey(const Key('journal-sheet-save')));
      await tester.pumpAndSettle();

      final saved = await JournalStore.loadEntries();
      expect(saved, hasLength(1));
      expect(saved.single.mood, 'proud');
      expect(saved.single.sleepHours, 7.5);
      expect(saved.single.energyLevel, 'Balanced');
      expect(saved.single.notes, '발표 끝!');
      expect(journalDay(saved.single.date, 4), DateTime(2026, 12, 19));

      expect(find.byKey(const Key('journal-today-done')), findsOneWidget);
      expect(find.text('오늘은 뿌듯해요'), findsOneWidget);
      expect(find.text('기록했어요'), findsOneWidget);
    },
  );

  testWidgets('saving without a mood asks for one', (tester) async {
    await _pumpJournal(tester);

    await tester.tap(find.byKey(const Key('journal-fab')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('journal-sheet-save')));
    await tester.tap(find.byKey(const Key('journal-sheet-save')));
    await tester.pump();

    expect(find.text('기분을 하나 골라 주세요'), findsOneWidget);
    expect(await JournalStore.loadEntries(), isEmpty);
  });

  testWidgets('calendar days show the entry or a way to write one', (
    tester,
  ) async {
    await _pumpJournal(
      tester,
      entries: [
        _raw('d17', DateTime(2026, 12, 17, 22), '피곤해요', notes: '야근'),
        _raw('d19', kTestNow, 'great'),
      ],
    );

    final day15 = find.byKey(const ValueKey('journal-calendar-day-2026-12-15'));
    await tester.scrollUntilVisible(day15, 200, scrollable: _list);
    await tester.tap(day15);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journal-detail-card-empty')), findsOneWidget);
    expect(find.text('12월 15일 화요일에는 기록이 없어요'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('journal-calendar-day-2026-12-17')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journal-detail-card')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('journal-detail-card')),
        matching: find.text('피곤해요'),
      ),
      findsOneWidget,
    );

    // Days after today can't be picked.
    await tester.tap(
      find.byKey(const ValueKey('journal-calendar-day-2026-12-24')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journal-detail-card')), findsOneWidget);
  });

  testWidgets('week stats count days, average sleep and the top mood', (
    tester,
  ) async {
    await _pumpJournal(
      tester,
      entries: [
        _raw('a', kTestNow, 'great', sleep: 8),
        _raw('b', DateTime(2026, 12, 18, 23), 'great', sleep: 6),
        _raw('c', DateTime(2026, 12, 17, 22), 'tired', sleep: 7),
        // Outside the last seven days.
        _raw('d', DateTime(2026, 12, 10, 22), 'worried', sleep: 3),
      ],
    );

    expect(find.text('3/7'), findsOneWidget);
    expect(find.text('7시간'), findsOneWidget);
    expect(find.text('😊 좋아요'), findsOneWidget);
  });

  testWidgets('an entry can be changed and deleted from the recent list', (
    tester,
  ) async {
    await _pumpJournal(
      tester,
      entries: [_raw('d17', DateTime(2026, 12, 17, 22), 'tired')],
    );

    final row = find.byKey(const ValueKey('journal-entry-d17'));
    await tester.scrollUntilVisible(row, 200, scrollable: _list);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('기록 고치기'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('journal-mood-worried')).last);
    await tester.ensureVisible(find.byKey(const Key('journal-sheet-save')));
    await tester.tap(find.byKey(const Key('journal-sheet-save')));
    await tester.pumpAndSettle();

    var saved = await JournalStore.loadEntries();
    expect(saved.single.id, 'd17');
    expect(saved.single.mood, 'worried');
    expect(saved.single.date, DateTime(2026, 12, 17, 22));

    await tester.scrollUntilVisible(row, 200, scrollable: _list);
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('journal-sheet-delete')));
    await tester.pumpAndSettle();

    saved = await JournalStore.loadEntries();
    expect(saved, isEmpty);
    expect(find.text('기록을 지웠어요'), findsOneWidget);

    await tester.tap(find.text('되돌리기'));
    await tester.pumpAndSettle();
    saved = await JournalStore.loadEntries();
    expect(saved.single.id, 'd17');
  });

  testWidgets('writing for a day that has an entry changes that entry', (
    tester,
  ) async {
    await _pumpJournal(tester, entries: [_raw('t', kTestNow, 'tired')]);

    await tester.tap(find.byKey(const Key('journal-fab')));
    await tester.pumpAndSettle();
    expect(find.text('기록 고치기'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('journal-mood-great')).last);
    await tester.ensureVisible(find.byKey(const Key('journal-sheet-save')));
    await tester.tap(find.byKey(const Key('journal-sheet-save')));
    await tester.pumpAndSettle();

    final saved = await JournalStore.loadEntries();
    expect(saved, hasLength(1));
    expect(saved.single.id, 't');
    expect(saved.single.mood, 'great');
  });

  testWidgets('the free plan line shows for free users', (tester) async {
    await _pumpJournal(tester);
    const line = '무료 플랜은 최근 30일 기록을 보여줘요.';
    await tester.scrollUntilVisible(find.text(line), 300, scrollable: _list);
    expect(find.text(line), findsOneWidget);
  });
}
