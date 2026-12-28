import 'package:flutter/material.dart';

import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/services/schedule/logical_day.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

/// Short weekday name, 1 = Monday.
String weekdayShort(AppLocalizations l10n, int weekday) =>
    l10n.tr('life_weekday_short_$weekday');

/// "12월 19일" / "12/19".
String monthDayText(AppLocalizations l10n, DateTime day) => l10n.tr(
  'life_date_month_day',
  {'month': '${day.month}', 'day': '${day.day}'},
);

/// "12월 19일 토요일" / "Sat, 12/19".
String fullDayText(AppLocalizations l10n, DateTime day) =>
    l10n.tr('life_date_full', {
      'month': '${day.month}',
      'day': '${day.day}',
      'weekday': l10n.tr('life_weekday_long_${day.weekday}'),
    });

String timeSlotLabel(AppLocalizations l10n, ScheduleTimeSlot slot) =>
    l10n.tr('life_slot_${slot.name}');

IconData timeSlotIcon(ScheduleTimeSlot slot) => switch (slot) {
  ScheduleTimeSlot.morning => Icons.wb_twilight_rounded,
  ScheduleTimeSlot.day => Icons.wb_sunny_outlined,
  ScheduleTimeSlot.evening => Icons.nights_stay_outlined,
  ScheduleTimeSlot.night => Icons.bedtime_outlined,
  ScheduleTimeSlot.anytime => Icons.schedule_rounded,
};

/// "매일", "평일", "주말" or a list such as "수·토".
String repeatText(AppLocalizations l10n, List<int> weekdays) {
  final days = (weekdays.toSet().toList())..sort();
  if (days.length == 7) return l10n.tr('life_repeat_daily');
  if (_same(days, const [1, 2, 3, 4, 5])) {
    return l10n.tr('life_repeat_weekdays');
  }
  if (_same(days, const [6, 7])) return l10n.tr('life_repeat_weekend');
  return days.map((d) => weekdayShort(l10n, d)).join('·');
}

bool _same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// "07:30" in 24-hour form.
String clockText(DateTime time) {
  final local = time.toLocal();
  final h = local.hour.toString().padLeft(2, '0');
  final m = local.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

/// Due text for a one-off to-do, relative to [today]: "오늘", "내일",
/// "어제까지", "12월 24일 (목)". Null when the to-do has no date.
({String text, bool overdue})? dueText(
  AppLocalizations l10n,
  ScheduleEntry todo,
  DateTime today,
) {
  if (!todo.hasDueDate) return null;
  final due = todo.startTime.toLocal();
  final diff = daysBetween(today, due);
  if (diff < 0) {
    return (
      text: diff == -1
          ? l10n.tr('life_due_yesterday')
          : l10n.tr('life_due_until', {'date': monthDayText(l10n, due)}),
      overdue: true,
    );
  }
  if (diff == 0) return (text: l10n.tr('life_due_today'), overdue: false);
  if (diff == 1) return (text: l10n.tr('life_due_tomorrow'), overdue: false);
  return (
    text: '${monthDayText(l10n, due)} (${weekdayShort(l10n, due.weekday)})',
    overdue: false,
  );
}

/// "07:30" when a reminder is set, otherwise the slot name.
String routineTimeText(AppLocalizations l10n, ScheduleEntry entry) =>
    entry.reminderEnabled
    ? clockText(entry.startTime)
    : timeSlotLabel(l10n, entry.timeSlot);

/// "새벽 4시" or "자정".
String dayStartLabel(AppLocalizations l10n, int hour) =>
    l10n.tr('life_day_start_label_$hour');
