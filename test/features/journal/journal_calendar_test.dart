import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/features/journal/journal_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/l10n/l10n_loader.dart';
import 'package:life_app/providers/journal_providers.dart';
import 'package:life_app/services/journal/journal_store.dart';

late AppLocalizations _testLocalizations;

class _TestLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _TestLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture<AppLocalizations>(_testLocalizations);

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) =>
      false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // Preload once before any widget test can start an asset read in fake async.
    // Loading midway through the file can wait on an earlier test's cached read.
    await loadAppLocalizations();
    _testLocalizations = AppLocalizations.testing(
      translations: _testTranslations,
    );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('journalEntriesProvider filters entries older than 30 days', () async {
    final now = DateTime.now();
    final recentEntry = {
      'id': 'recent',
      'date': now.toIso8601String(),
      'mood': 'Great',
      'sleepHours': 7.0,
      'energyLevel': 'Energetic',
      'notes': 'Recent note',
    };
    final oldEntry = {
      'id': 'old',
      'date': now.subtract(const Duration(days: 45)).toIso8601String(),
      'mood': 'Tired',
      'sleepHours': 5.0,
      'energyLevel': 'Low',
      'notes': 'Old note',
    };

    SharedPreferences.setMockInitialValues({
      'journal_entries_v1': jsonEncode([recentEntry, oldEntry]),
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);

    final entries = await container.read(journalEntriesProvider.future);
    expect(entries, hasLength(1));
    expect(entries.single.id, 'recent');

    await container
        .read(journalEntriesProvider.notifier)
        .deleteEntry(entries.single);

    await container.read(journalEntriesProvider.notifier).refresh();
    final refreshed = container.read(journalEntriesProvider);
    expect(refreshed.asData?.value, isEmpty);
  });

  testWidgets('Journal page shows calendar and toggles detail card state', (
    tester,
  ) async {
    final now = DateTime.now();
    final yesterday = DateUtils.dateOnly(now.subtract(const Duration(days: 1)));

    await JournalStore.saveEntry(
      JournalEntry(
        id: 'today',
        date: now,
        mood: '무기력해요',
        sleepHours: 5.5,
        energyLevel: 'Low',
        notes: '야근 때문에 너무 피곤했어',
      ),
    );
    await JournalStore.saveEntry(
      JournalEntry(
        id: 'yesterday',
        date: yesterday,
        mood: 'Tired',
        sleepHours: 5.5,
        energyLevel: 'Low',
        notes: 'Needed extra rest',
      ),
    );

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          locale: Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            _TestLocalizationsDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: JournalPage(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Sleep & Mood Journal'), findsOneWidget);
    expect(find.byKey(const Key('journal-calendar-card')), findsOneWidget);
    final context = tester.element(find.byType(JournalPage));
    final container = ProviderScope.containerOf(context, listen: false);
    final entriesState = container.read(journalEntriesProvider);
    expect(entriesState.hasValue, isTrue);

    final listFinder = find.byType(ListView);
    await tester.drag(listFinder, const Offset(0, -200));
    await tester.pumpAndSettle();
    final detailCard = find.byKey(
      const Key('journal-detail-card'),
      skipOffstage: false,
    );
    final emptyDetailCard = find.byKey(
      const Key('journal-detail-card-empty'),
      skipOffstage: false,
    );
    expect(
      detailCard.evaluate().isNotEmpty || emptyDetailCard.evaluate().isNotEmpty,
      isTrue,
    );

    final yesterdayKey = DateFormat('yyyy-MM-dd').format(yesterday);
    await tester.tap(
      find.byKey(ValueKey('journal-calendar-day-$yesterdayKey')).first,
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('journal-detail-card'), skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets(
    'Timeline entry opens detail sheet with buddy comment and suggestions',
    (tester) async {
      final now = DateTime.now();
      final today = DateUtils.dateOnly(now);
      final dayBefore = DateUtils.dateOnly(
        now.subtract(const Duration(days: 2)),
      );

      await JournalStore.saveEntry(
        JournalEntry(
          id: 'previous',
          date: dayBefore,
          mood: '좋아요',
          sleepHours: 7.0,
          notes: '회복한 하루',
        ),
      );
      await JournalStore.saveEntry(
        JournalEntry(
          id: 'focus-day',
          date: today,
          mood: '무기력해요',
          sleepHours: 5.0,
          energyLevel: 'Low',
          notes: '야근 때문에 너무 피곤했어',
        ),
      );

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            locale: Locale('en'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: [
              _TestLocalizationsDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: JournalPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
          tester.element(find.byType(JournalPage)),
          listen: false);
      expect(container.read(journalBuddyCommentProvider).hasValue, isTrue);
      final timelineCard =
          find.byKey(const ValueKey('timeline-entry-focus-day'));
      final pageScroll = find
          .descendant(
              of: find.byType(JournalPage),
              matching: find.byWidgetPredicate((widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down))
          .first;
      await tester.scrollUntilVisible(timelineCard, 250,
          scrollable: pageScroll, maxScrolls: 40);
      await tester.ensureVisible(timelineCard);
      await tester.pumpAndSettle();
      expect(timelineCard.hitTestable(), findsOneWidget);
      await tester.tap(timelineCard);
      await tester.pumpAndSettle();
      final exception = tester.takeException();
      expect(exception, isNull, reason: 'Unexpected exception $exception');

      final sheetFinder = find.byKey(const Key('journal-entry-detail-sheet'));
      expect(sheetFinder, findsOneWidget);
      expect(
        find.descendant(
          of: sheetFinder,
          matching: find
              .text(_testLocalizations.tr('journal_buddy_comment_overtime')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
            of: sheetFinder,
            matching: find.text(_testLocalizations
                .tr('journal_suggestion_morning_stretch_title'))),
        findsOneWidget,
      );
      expect(
        find.descendant(
            of: sheetFinder,
            matching: find.text(
                _testLocalizations.tr('journal_detail_new_entry_for_date'))),
        findsOneWidget,
      );
      expect(
          find.descendant(
              of: sheetFinder, matching: find.text('야근 때문에 너무 피곤했어')),
          findsOneWidget);
      // Opening and closing details must leave both saved entries intact.
      await tester.tap(find.descendant(
          of: sheetFinder,
          matching: find.byTooltip(_testLocalizations.tr('common_close'))));
      await tester.pumpAndSettle();
      expect(sheetFinder, findsNothing);
      expect(timelineCard.hitTestable(), findsOneWidget);
      expect(
          (await container.read(journalEntriesProvider.future))
              .map((entry) => entry.id)
              .toSet(),
          {'focus-day', 'previous'});
    },
  );
}

const Map<String, String> _testTranslations = <String, String>{
  'journal_title': 'Sleep & Mood Journal',
  'journal_sleep_hours_label': 'Sleep hours: {hours} h',
  'journal_notes_label': 'Notes (optional)',
  'journal_notes_hint': 'How was your day?',
  'journal_notes_helper': 'Capture your thoughts and feelings',
  'journal_add_entry': 'Add entry',
  'journal_timeline_title': 'Timeline',
  'journal_entry_saved': 'Entry saved',
  'journal_entry_date_label': 'Entry date',
  'journal_mood_required': 'Please select your mood for today',
  'journal_mood_title': "Today's mood",
  'journal_mood_good': 'Feeling good',
  'journal_mood_proud': 'Feeling proud',
  'journal_mood_excited': 'Feeling excited',
  'journal_mood_tired': 'Feeling tired',
  'journal_mood_drained': 'Feeling drained',
  'journal_mood_worried': 'Feeling worried',
  'journal_energy_level_label': 'Energy level',
  'journal_energy_low': 'Low',
  'journal_energy_balanced': 'Balanced',
  'journal_energy_energetic': 'Energetic',
  'journal_timeline_empty': 'No recent entries yet.',
  'journal_timeline_error': "Couldn't load your journal.",
  'journal_calendar_error': "Couldn't load the calendar.",
  'journal_calendar_prev_month': 'Previous month',
  'journal_calendar_next_month': 'Next month',
  'journal_weekday_sun': 'Sun',
  'journal_weekday_mon': 'Mon',
  'journal_weekday_tue': 'Tue',
  'journal_weekday_wed': 'Wed',
  'journal_weekday_thu': 'Thu',
  'journal_weekday_fri': 'Fri',
  'journal_weekday_sat': 'Sat',
  'journal_calendar_no_entry': 'No entry',
  'journal_detail_empty_message': 'No entry for this date yet.',
  'journal_detail_write_entry': 'Write for this date',
  'journal_detail_sleep_with_energy': 'Sleep {sleep} h · Energy {energy}',
  'journal_detail_sleep_only': 'Sleep {sleep} h',
  'journal_detail_new_entry_for_date': 'Create a new entry for this date',
  'journal_sleep_hours_short': '{hours} h',
  'journal_stat_sleep': 'Sleep',
  'journal_stat_energy': 'Energy',
  'journal_comment_title': 'Life Buddy comment',
  'journal_suggestions_title': 'Recommended routines',
  'journal_buddy_comment_empty':
      'Log your day and I will keep the conversation going.',
  'journal_buddy_comment_first_entry': 'First entry encouragement',
  'journal_buddy_comment_three_positive': 'Three positive streak',
  'journal_buddy_comment_three_negative': 'Three negative streak',
  'journal_buddy_comment_overtime': 'Overtime message',
  'journal_buddy_comment_lonely': 'Lonely message',
  'journal_buddy_comment_exam': 'Exam message',
  'journal_buddy_comment_time_short': 'Time short message',
  'journal_buddy_comment_gratitude': 'Gratitude message',
  'journal_buddy_comment_long_entry': 'Long entry message',
  'journal_buddy_comment_no_workout': 'No workout message',
  'journal_buddy_comment_focus_failed': 'Focus failed message',
  'journal_buddy_comment_sleep_missed': 'Sleep missed message',
  'journal_buddy_comment_short_positive': 'Short positive message',
  'journal_buddy_comment_no_entry_today': 'No entry today message',
  'journal_buddy_comment_fallback': 'Fallback buddy message',
  'journal_premium_preview_title': 'Premium report preview',
  'journal_premium_preview_body': 'Premium report preview body',
  'journal_delete_entry': 'Delete entry',
  'journal_energy_chip_label': 'Energy {energy}',
  'journal_recap_streak_days': '{days}-day journal streak!',
  'journal_recap_streak_start': 'Log today to start a new streak.',
  'journal_recap_common_mood': 'Mood {mood}',
  'journal_recap_common_mood_empty': 'No mood data',
  'journal_recap_dominant_energy': 'Energy {energy}',
  'journal_recap_dominant_energy_empty': 'No energy data',
  'journal_recap_average_sleep': 'Average sleep {hours}',
  'journal_recap_weekly_entries': 'Weekly {days}, last {date}',
  'journal_recap_title': 'Monthly recap',
  'journal_recap_free_plan_note': 'Free plan note',
  'journal_recap_empty': 'Monthly recap appears after entries.',
  'journal_suggestion_morning_stretch_title': '10-min morning stretch',
  'journal_suggestion_morning_stretch_description': 'Morning stretch',
  'journal_suggestion_deep_relax_title': 'Deep relax sleep routine',
  'journal_suggestion_deep_relax_description': 'Deep relax',
  'journal_suggestion_breathing_title': '5-min breathing meditation',
  'journal_suggestion_breathing_description': 'Breathing',
  'journal_suggestion_recovery_title': 'After-work recovery routine',
  'journal_suggestion_recovery_description': 'Recovery',
  'journal_suggestion_reflect_title': 'Daily reflection',
  'journal_suggestion_reflect_description': 'Reflect',
  'common_retry': 'Retry',
  'common_close': 'Close',
};
