import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/features/today/daily_progress.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/journal_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/providers/settings_providers.dart';

/// What the home screen widget should show right now. Null while the
/// routines are still loading, so the widget is not cleared on launch.
final todayWidgetSnapshotProvider = Provider<TodayWidgetSnapshot?>((ref) {
  final schedule = ref.watch(scheduleControllerProvider);
  if (schedule.isLoading && schedule.entries.isEmpty) return null;
  final journal =
      ref.watch(journalEntriesProvider).asData?.value ?? const <JournalEntry>[];
  return todayWidgetSnapshot(
    entries: schedule.entries,
    journal: journal,
    today: ref.watch(logicalTodayProvider),
    dayStartHour: ref.watch(dayStartHourProvider),
  );
});

/// Everything the home screen widget is written from: what it shows, plus
/// the language of its text and the day start hour it uses to tell that a
/// day is over. A change to any of them rewrites the widget.
class TodayWidgetUpdate {
  const TodayWidgetUpdate({
    required this.snapshot,
    required this.locale,
    required this.today,
    required this.dayStartHour,
  });

  final TodayWidgetSnapshot snapshot;

  /// Language chosen in the app; null follows the phone.
  final Locale? locale;
  final DateTime today;
  final int dayStartHour;

  @override
  bool operator ==(Object other) =>
      other is TodayWidgetUpdate &&
      other.snapshot == snapshot &&
      other.locale == locale &&
      other.today == today &&
      other.dayStartHour == dayStartHour;

  @override
  int get hashCode => Object.hash(snapshot, locale, today, dayStartHour);
}

/// Null while the routines are loading, like [todayWidgetSnapshotProvider].
final todayWidgetUpdateProvider = Provider<TodayWidgetUpdate?>((ref) {
  final snapshot = ref.watch(todayWidgetSnapshotProvider);
  if (snapshot == null) return null;
  return TodayWidgetUpdate(
    snapshot: snapshot,
    locale: ref.watch(appLocaleControllerProvider),
    today: ref.watch(logicalTodayProvider),
    dayStartHour: ref.watch(dayStartHourProvider),
  );
});
