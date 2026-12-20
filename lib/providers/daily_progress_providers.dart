import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/features/today/daily_progress.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/journal_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';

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
