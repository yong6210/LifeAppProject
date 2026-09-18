import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/features/journal/journal_page.dart';
import 'package:life_app/l10n/app_localizations.dart';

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

  setUpAll(() {
    _testLocalizations = AppLocalizations.testing(
      translations: _testTranslations,
    );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Journal calendar maintains smooth scrolling performance', (
    tester,
  ) async {
    final now = DateTime.now();
    final entries = List.generate(60, (index) {
      final date = now.subtract(Duration(days: index));
      return {
        'id': 'entry_$index',
        'date': date.toIso8601String(),
        'mood': index.isEven ? 'Great' : 'Tired',
        'sleepHours': 7.0,
        'energyLevel': index.isEven ? 'Energetic' : 'Low',
        'notes': 'Sample note $index',
      };
    });

    SharedPreferences.setMockInitialValues({
      'journal_entries_v1': jsonEncode(entries),
    });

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

    final timings = <ui.FrameTiming>[];
    void captureTimings(List<ui.FrameTiming> captured) {
      timings.addAll(captured);
    }

    tester.binding.addTimingsCallback(captureTimings);

    final listFinder = find.byType(ListView);
    await tester.fling(listFinder, const Offset(0, -600), 1200);
    await tester.pumpAndSettle();
    await tester.fling(listFinder, const Offset(0, 600), 1200);
    await tester.pumpAndSettle();

    tester.binding.removeTimingsCallback(captureTimings);

    final buildAverageMs = timings.isEmpty
        ? 0
        : timings
                .map((t) => t.buildDuration.inMicroseconds)
                .fold<int>(0, (sum, value) => sum + value) /
            timings.length /
            1000;
    final rasterAverageMs = timings.isEmpty
        ? 0
        : timings
                .map((t) => t.rasterDuration.inMicroseconds)
                .fold<int>(0, (sum, value) => sum + value) /
            timings.length /
            1000;

    // Record to logs for documentation reference.
    // ignore: avoid_print
    print(
      'journal_calendar_perf: build=${buildAverageMs.toStringAsFixed(2)}ms '
      'raster=${rasterAverageMs.toStringAsFixed(2)}ms',
    );

    expect(buildAverageMs, lessThan(16.7));
    expect(rasterAverageMs, lessThan(16.7));
  });
}

const Map<String, String> _testTranslations = <String, String>{
  'journal_title': 'Sleep & Mood Journal',
  'journal_sleep_hours_label': 'Sleep hours: {hours} h',
  'journal_notes_label': 'Notes (optional)',
  'journal_notes_hint': 'How was your day?',
  'journal_notes_helper': 'Capture your thoughts and feelings',
  'journal_add_entry': 'Add entry',
  'journal_timeline_title': 'Timeline',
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
