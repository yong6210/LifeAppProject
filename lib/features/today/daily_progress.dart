import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/features/today/today_selectors.dart';
import 'package:life_app/services/schedule/logical_day.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

/// Pure helpers for the "keep coming back" parts of the Today screen: the
/// day streak, the week strip, the welcome-back line and the weekly
/// look-back. They work on logical days (see [logicalDay]).

/// Days on which the user did anything in the app that counts: checked a
/// routine, finished a to-do, or wrote the day's line in the journal.
Set<DateTime> activeDays({
  required List<ScheduleEntry> entries,
  required List<JournalEntry> journal,
  required int dayStartHour,
}) {
  final days = <DateTime>{};
  for (final entry in entries) {
    if (entry.isRepeating) {
      for (final key in entry.completedDates) {
        final day = _parseDateKey(key);
        if (day != null) days.add(day);
      }
    } else if (entry.isCompleted && entry.completedAt != null) {
      days.add(logicalDay(entry.completedAt!, dayStartHour));
    }
  }
  for (final item in journal) {
    days.add(journalDay(item.date, dayStartHour));
  }
  return days;
}

DateTime? _parseDateKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;
  return DateTime(year, month, day);
}

DateTime _dateOnly(DateTime day) => DateTime(day.year, day.month, day.day);

/// Days in a row with something done, ending today. A today with nothing
/// done yet does not break the run: it is still open, so counting starts
/// from yesterday until the day is over.
int dayStreak(Set<DateTime> active, DateTime today) {
  var cursor = _dateOnly(today);
  if (!active.contains(cursor)) cursor = addDays(cursor, -1);
  var streak = 0;
  while (active.contains(cursor)) {
    streak++;
    cursor = addDays(cursor, -1);
  }
  return streak;
}

/// Whole days since the last day with something done before [today], or
/// null when nothing was ever done. Today itself is not counted.
int? daysSinceLastActive(Set<DateTime> active, DateTime today) {
  final day = _dateOnly(today);
  DateTime? last;
  for (final d in active) {
    if (!d.isBefore(day)) continue;
    if (last == null || d.isAfter(last)) last = d;
  }
  if (last == null) return null;
  return daysBetween(last, day);
}

/// One cell of the week strip.
class WeekDayMark {
  const WeekDayMark({
    required this.day,
    required this.active,
    required this.isToday,
    required this.isFuture,
  });

  final DateTime day;
  final bool active;
  final bool isToday;
  final bool isFuture;
}

/// Monday to Sunday of the week that holds [today].
List<WeekDayMark> weekMarks(Set<DateTime> active, DateTime today) {
  final day = _dateOnly(today);
  final monday = startOfWeek(day);
  return [
    for (var i = 0; i < 7; i++)
      () {
        final d = addDays(monday, i);
        return WeekDayMark(
          day: d,
          active: active.contains(d),
          isToday: d == day,
          isFuture: d.isAfter(day),
        );
      }(),
  ];
}

/// What the line under the week strip says.
enum DailyMomentum {
  /// Nothing has ever been done: the first day.
  firstDay,

  /// Today is already done (something checked or written).
  doneToday,

  /// A run is going and today is still open.
  keepGoing,

  /// Back after a break of [kWelcomeBackGapDays] days or more.
  welcomeBack,

  /// Anything else: yesterday or the day before was quiet.
  fresh,
}

/// A break this long or longer gets the welcome-back line instead of
/// anything about a streak.
const int kWelcomeBackGapDays = 3;

DailyMomentum dailyMomentum(Set<DateTime> active, DateTime today) {
  final day = _dateOnly(today);
  if (active.contains(day)) return DailyMomentum.doneToday;
  final gap = daysSinceLastActive(active, day);
  if (gap == null) return DailyMomentum.firstDay;
  if (gap == 1) return DailyMomentum.keepGoing;
  if (gap >= kWelcomeBackGapDays) return DailyMomentum.welcomeBack;
  return DailyMomentum.fresh;
}

/// Whether every routine scheduled on [today] is checked (and there is at
/// least one).
bool allRoutinesDone(List<ScheduleEntry> entries, DateTime today) {
  final routines = routinesForDay(entries, today);
  if (routines.isEmpty) return false;
  return routines.every((r) => r.isCompletedOn(today));
}

/// Whether the journal has a line for [today].
bool journalWrittenOn(
  List<JournalEntry> journal,
  DateTime today,
  int dayStartHour,
) {
  final day = _dateOnly(today);
  return journal.any((e) => journalDay(e.date, dayStartHour) == day);
}

/// Last week in numbers, for the card shown at the start of a new week.
class WeekLookBack {
  const WeekLookBack({
    required this.weekStart,
    required this.routinePercent,
    required this.previousPercent,
    required this.routinesDone,
    required this.journalDays,
    required this.activeDays,
    this.steadiestRoutine,
  });

  /// Monday of the week looked back on.
  final DateTime weekStart;

  /// Share of scheduled routine days done, or null if none were scheduled.
  final int? routinePercent;

  /// The same share for the week before, or null if none were scheduled.
  final int? previousPercent;

  /// Routine checks during the week.
  final int routinesDone;

  /// Days with a journal line.
  final int journalDays;

  /// Days with anything done.
  final int activeDays;

  /// Title of the routine done on the most days (at least 2), if any.
  final String? steadiestRoutine;

  /// Key used to remember that this week's card was put away.
  String get key => scheduleDateKey(weekStart);
}

({int done, int scheduled}) _routineTotals(
  List<ScheduleEntry> routines,
  DateTime from,
  DateTime to,
) {
  var done = 0;
  var scheduled = 0;
  for (final routine in routines) {
    var cursor = from;
    while (!cursor.isAfter(to)) {
      if (routine.occursOn(cursor)) {
        scheduled++;
        if (routine.isCompletedOn(cursor)) done++;
      }
      cursor = addDays(cursor, 1);
    }
  }
  return (done: done, scheduled: scheduled);
}

/// The week before the one holding [today], Monday to Sunday. Null when
/// nothing was done that week, so a new or returning user never sees a
/// report of zeros.
WeekLookBack? lastWeekLookBack({
  required List<ScheduleEntry> entries,
  required List<JournalEntry> journal,
  required DateTime today,
  required int dayStartHour,
}) {
  final thisMonday = startOfWeek(_dateOnly(today));
  final monday = addDays(thisMonday, -7);
  final sunday = addDays(thisMonday, -1);
  final routines = activeRoutines(entries);

  final week = _routineTotals(routines, monday, sunday);
  final before = _routineTotals(
    routines,
    addDays(monday, -7),
    addDays(monday, -1),
  );

  final active = activeDays(
    entries: entries,
    journal: journal,
    dayStartHour: dayStartHour,
  );
  var activeCount = 0;
  for (var i = 0; i < 7; i++) {
    if (active.contains(addDays(monday, i))) activeCount++;
  }

  final journalDays = <DateTime>{
    for (final e in journal)
      if (!journalDay(e.date, dayStartHour).isBefore(monday) &&
          !journalDay(e.date, dayStartHour).isAfter(sunday))
        journalDay(e.date, dayStartHour),
  }.length;

  // Nothing done last week: no report. The welcome-back line on the week
  // strip says hello instead of a page of zeros.
  if (activeCount == 0) return null;

  String? steadiest;
  var best = 1;
  for (final routine in routines) {
    final done = _routineTotals([routine], monday, sunday).done;
    if (done > best) {
      best = done;
      steadiest = routine.title;
    }
  }

  int? percent(({int done, int scheduled}) t) =>
      t.scheduled == 0 ? null : (t.done * 100 / t.scheduled).round();

  return WeekLookBack(
    weekStart: monday,
    routinePercent: percent(week),
    previousPercent: percent(before),
    routinesDone: week.done,
    journalDays: journalDays,
    activeDays: activeCount,
    steadiestRoutine: steadiest,
  );
}

/// What the home screen widget shows.
class TodayWidgetSnapshot {
  const TodayWidgetSnapshot({
    required this.done,
    required this.total,
    required this.streak,
    this.nextRoutine,
  });

  final int done;
  final int total;
  final int streak;

  /// First routine today that is not checked yet, in Today's order.
  final String? nextRoutine;

  @override
  bool operator ==(Object other) =>
      other is TodayWidgetSnapshot &&
      other.done == done &&
      other.total == total &&
      other.streak == streak &&
      other.nextRoutine == nextRoutine;

  @override
  int get hashCode => Object.hash(done, total, streak, nextRoutine);
}

TodayWidgetSnapshot todayWidgetSnapshot({
  required List<ScheduleEntry> entries,
  required List<JournalEntry> journal,
  required DateTime today,
  required int dayStartHour,
}) {
  final routines = routinesForDay(entries, today);
  final done = routines.where((r) => r.isCompletedOn(today)).length;
  final next = routines.where((r) => !r.isCompletedOn(today)).firstOrNull;
  final active = activeDays(
    entries: entries,
    journal: journal,
    dayStartHour: dayStartHour,
  );
  return TodayWidgetSnapshot(
    done: done,
    total: routines.length,
    streak: dayStreak(active, today),
    nextRoutine: next?.title,
  );
}
