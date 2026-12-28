import 'package:life_app/services/schedule/logical_day.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

/// Pure helpers that decide what the Today and Routines tabs show. They
/// take the logical day (see [logicalDay]) so a check at 2 AM can still
/// belong to the previous day.

/// Routines that are not archived.
List<ScheduleEntry> activeRoutines(List<ScheduleEntry> entries) =>
    entries.where((e) => e.isRepeating && !e.archived).toList();

/// Routines that are scheduled on [today], in slot then time order.
List<ScheduleEntry> routinesForDay(
  List<ScheduleEntry> entries,
  DateTime today,
) {
  final list = activeRoutines(entries).where((e) => e.occursOn(today)).toList()
    ..sort(_bySlotThenTime);
  return list;
}

int _bySlotThenTime(ScheduleEntry a, ScheduleEntry b) {
  final slot = a.timeSlot.index.compareTo(b.timeSlot.index);
  if (slot != 0) return slot;
  final at = a.startTime.toLocal();
  final bt = b.startTime.toLocal();
  final time = (at.hour * 60 + at.minute).compareTo(bt.hour * 60 + bt.minute);
  if (time != 0) return time;
  return a.createdAt.compareTo(b.createdAt);
}

/// One-off to-dos for the Today screen: everything not done yet (overdue,
/// today, later and undated), plus those checked on [today]. Done ones go
/// to the bottom; the rest are ordered by date with undated ones last.
List<ScheduleEntry> todosForDay(
  List<ScheduleEntry> entries,
  DateTime today, {
  required int dayStartHour,
}) {
  bool doneToday(ScheduleEntry e) {
    final at = e.completedAt;
    if (at == null) return false;
    return logicalDay(at, dayStartHour) == today;
  }

  final list = entries
      .where((e) => !e.isRepeating && !e.archived)
      .where((e) => !e.isCompleted || doneToday(e))
      .toList();
  list.sort((a, b) {
    if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
    if (a.hasDueDate != b.hasDueDate) return a.hasDueDate ? -1 : 1;
    return a.startTime.compareTo(b.startTime);
  });
  return list;
}

/// Routine with the longest current streak, if any streak is at least 2.
({ScheduleEntry entry, int days})? topStreak(
  List<ScheduleEntry> entries,
  DateTime today,
) {
  ({ScheduleEntry entry, int days})? best;
  for (final routine in activeRoutines(entries)) {
    final days = routine.streakAsOf(today);
    if (days >= 2 && (best == null || days > best.days)) {
      best = (entry: routine, days: days);
    }
  }
  return best;
}

/// Share of scheduled routine days done this week (Monday to [today]),
/// as a whole percentage.
int weekCompletionPercent(List<ScheduleEntry> entries, DateTime today) {
  var done = 0;
  var scheduled = 0;
  final monday = startOfWeek(today);
  for (final routine in activeRoutines(entries)) {
    final result = routine.completionBetween(monday, today);
    done += result.done;
    scheduled += result.scheduled;
  }
  if (scheduled == 0) return 0;
  return (done * 100 / scheduled).round();
}

/// Share of scheduled routine days done this month (the 1st to [today]),
/// across all active routines, as a whole percentage.
int monthCompletionPercent(List<ScheduleEntry> entries, DateTime today) {
  var done = 0;
  var scheduled = 0;
  final first = DateTime(today.year, today.month);
  for (final routine in activeRoutines(entries)) {
    final result = routine.completionBetween(first, today);
    done += result.done;
    scheduled += result.scheduled;
  }
  if (scheduled == 0) return 0;
  return (done * 100 / scheduled).round();
}

/// Percentage of scheduled days done between [from] and [today].
int completionPercent(ScheduleEntry routine, DateTime from, DateTime today) {
  final result = routine.completionBetween(from, today);
  if (result.scheduled == 0) return 0;
  return (result.done * 100 / result.scheduled).round();
}
