import 'package:flutter/material.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/features/routines/routine_labels.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

/// Month grid for one routine. Done days are green, missed days orange,
/// days off faded. Any scheduled day up to today can be tapped to fix it.
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.routine,
    required this.month,
    required this.today,
    required this.onToggle,
    required this.onMonthChanged,
  });

  final ScheduleEntry routine;

  /// First day of the month shown.
  final DateTime month;
  final DateTime today;
  final void Function(DateTime day, bool done) onToggle;
  final ValueChanged<DateTime> onMonthChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final first = DateTime(month.year, month.month);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday - 1;
    final start = routine.startTime.toLocal();
    final earliest = DateTime(start.year, start.month);
    final canGoBack = first.isAfter(earliest);
    final canGoForward = first.isBefore(DateTime(today.year, today.month));

    final cells = <Widget>[
      for (var d = 1; d <= 7; d++)
        Center(
          child: Text(
            weekdayShort(l10n, d),
            style: TextStyle(fontSize: LifeText.tiny, color: c.mute),
          ),
        ),
      for (var i = 0; i < lead; i++) const SizedBox.shrink(),
      for (var d = 1; d <= daysInMonth; d++)
        _DayCell(
          day: DateTime(month.year, month.month, d),
          routine: routine,
          today: today,
          onToggle: onToggle,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.tr('life_calendar_title', {
                  'year': '${month.year}',
                  'month': '${month.month}',
                }),
                style: const TextStyle(
                  fontSize: LifeText.label,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: l10n.tr('life_calendar_prev'),
              onPressed: canGoBack
                  ? () => onMonthChanged(DateTime(month.year, month.month - 1))
                  : null,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            IconButton(
              tooltip: l10n.tr('life_calendar_next'),
              onPressed: canGoForward
                  ? () => onMonthChanged(DateTime(month.year, month.month + 1))
                  : null,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 4),
        GridView.count(
          crossAxisCount: 7,
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: cells,
        ),
        const SizedBox(height: LifeSpace.md),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _Legend(color: c.primary, label: l10n.tr('life_day_state_done')),
            _Legend(
              color: c.streakSoft,
              border: c.streak,
              label: l10n.tr('life_day_state_missed'),
            ),
            _Legend(color: c.faint, label: l10n.tr('life_day_state_off')),
          ],
        ),
        const SizedBox(height: LifeSpace.sm),
        Text(
          l10n.tr('life_calendar_fix_hint'),
          style: TextStyle(fontSize: LifeText.caption, color: c.mute),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.routine,
    required this.today,
    required this.onToggle,
  });

  final DateTime day;
  final ScheduleEntry routine;
  final DateTime today;
  final void Function(DateTime day, bool done) onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final future = day.isAfter(today);
    final scheduled = routine.occursOn(day);
    final done = scheduled && routine.isCompletedOn(day);
    final isToday = day == today;
    final missed = scheduled && !done && !future && !isToday;
    final enabled = scheduled && !future;

    Color? background;
    Color text = c.ink;
    var opacity = 1.0;
    if (future) {
      text = c.mute;
      opacity = 0.4;
    } else if (!scheduled) {
      text = c.mute;
      opacity = 0.55;
    } else if (done) {
      background = c.primary;
      text = c.onPrimary;
    } else if (missed) {
      background = c.streakSoft;
      text = c.streak;
    }

    final state = !scheduled
        ? l10n.tr('life_day_state_off')
        : done
        ? l10n.tr('life_day_state_done')
        : missed
        ? l10n.tr('life_day_state_missed')
        : l10n.tr('life_day_state_open');

    return Semantics(
      button: enabled,
      label: '${monthDayText(l10n, day)} $state',
      excludeSemantics: true,
      child: Opacity(
        opacity: opacity,
        child: Material(
          color: background ?? Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: isToday
                ? BorderSide(color: c.primary, width: 2)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? () => onToggle(day, !done) : null,
            child: Center(
              child: Text(
                '${day.day}',
                style: TextStyle(
                  fontSize: LifeText.label,
                  fontWeight: FontWeight.w600,
                  color: text,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, this.border});

  final Color color;
  final Color? border;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border: border == null ? null : Border.all(color: border!),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: LifeText.tiny, color: c.mute),
        ),
      ],
    );
  }
}
