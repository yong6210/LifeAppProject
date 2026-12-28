/// The app's idea of "today".
///
/// Students living alone often go to bed after midnight, so the day does
/// not have to change at 00:00. With a day start of 4, checking a routine at
/// 02:00 still counts for the previous day.
library;

/// Hours the user can pick as the start of a new day.
const List<int> kDayStartHourChoices = [0, 4, 6];

/// Default start of the day: 4 AM.
const int kDefaultDayStartHour = 4;

/// Calendar date (time set to midnight) that [now] belongs to when the day
/// starts at [dayStartHour].
DateTime logicalDay(DateTime now, int dayStartHour) {
  final local = now.toLocal();
  final shifted = local.subtract(Duration(hours: dayStartHour));
  return DateTime(shifted.year, shifted.month, shifted.day);
}

/// Adds [days] calendar days to a date, ignoring daylight saving shifts.
DateTime addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// Monday of the week that contains [day].
DateTime startOfWeek(DateTime day) =>
    addDays(DateTime(day.year, day.month, day.day), -(day.weekday - 1));

/// Whole days from [from] to [to], both taken as calendar dates.
int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}
