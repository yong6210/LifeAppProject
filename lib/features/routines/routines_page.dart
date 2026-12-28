import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/design/life_widgets.dart';
import 'package:life_app/features/entry/add_entry_sheet.dart';
import 'package:life_app/features/routines/routine_detail_page.dart';
import 'package:life_app/features/routines/routine_labels.dart';
import 'package:life_app/features/today/today_selectors.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/services/schedule/logical_day.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

/// "루틴": every active routine with this week's seven days and its streak.
class RoutinesPage extends ConsumerWidget {
  const RoutinesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final schedule = ref.watch(scheduleControllerProvider);
    final today = ref.watch(logicalTodayProvider);
    final routines = activeRoutines(schedule.entries)
      ..sort((a, b) => a.timeSlot.index.compareTo(b.timeSlot.index));
    final archived = schedule.entries
        .where((e) => e.isRepeating && e.archived)
        .toList();
    final weekPercent = weekCompletionPercent(schedule.entries, today);

    return Scaffold(
      backgroundColor: c.background,
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.tr('life_add_semantics'),
        onPressed: () => showAddEntrySheet(context),
        child: const Icon(Icons.add_rounded, size: 28),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            LifeSpace.screen,
            LifeSpace.xxl,
            LifeSpace.screen,
            120,
          ),
          children: [
            LifeScreenHeader(
              overline: l10n.tr('life_routines_overline', {
                'count': '${routines.length}',
                'percent': '$weekPercent',
              }),
              title: l10n.tr('life_tab_routines'),
            ),
            if (routines.isEmpty)
              LifeCard(
                child: Text(
                  l10n.tr('life_routines_empty'),
                  style: TextStyle(color: c.mute),
                ),
              ),
            for (final routine in routines)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: RoutineCard(routine: routine, today: today),
              ),
            if (routines.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
                child: Text(
                  l10n.tr('life_routines_legend'),
                  style: TextStyle(fontSize: LifeText.caption, color: c.mute),
                ),
              ),
            if (archived.isNotEmpty) ...[
              LifeSectionLabel(l10n.tr('life_routines_archived')),
              LifeList(
                children: [
                  for (final routine in archived)
                    LifeSettingsRow(
                      label: routine.title,
                      value: repeatText(l10n, routine.repeatWeekdays),
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              RoutineDetailPage(routineId: routine.id),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Card with the routine's name, schedule, streak and this week's days.
class RoutineCard extends StatelessWidget {
  const RoutineCard({super.key, required this.routine, required this.today});

  final ScheduleEntry routine;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final streak = routine.streakAsOf(today);
    final schedule = [
      repeatText(l10n, routine.repeatWeekdays),
      timeSlotLabel(l10n, routine.timeSlot),
      if (routine.reminderEnabled) clockText(routine.startTime),
    ].join(' · ');
    return LifeCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RoutineDetailPage(routineId: routine.id),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      routine.title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      schedule,
                      style: TextStyle(
                        fontSize: LifeText.caption,
                        color: c.mute,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$streak',
                    style: TextStyle(
                      fontSize: 22,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: c.streak,
                    ),
                  ),
                  Text(
                    l10n.tr('life_routines_streak_unit'),
                    style: TextStyle(fontSize: LifeText.tiny, color: c.mute),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          WeekStrip(routine: routine, today: today),
        ],
      ),
    );
  }
}

/// Seven bars for Monday to Sunday of the current week.
class WeekStrip extends StatelessWidget {
  const WeekStrip({super.key, required this.routine, required this.today});

  final ScheduleEntry routine;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final monday = startOfWeek(today);
    return Row(
      children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(child: _day(l10n, c, addDays(monday, i))),
        ],
      ],
    );
  }

  Widget _day(AppLocalizations l10n, LifeColors c, DateTime day) {
    final scheduled = routine.occursOn(day);
    final done = scheduled && routine.isCompletedOn(day);
    final isToday = day == today;
    final missed = scheduled && !done && day.isBefore(today);
    final state = !scheduled
        ? l10n.tr('life_day_state_off')
        : done
        ? l10n.tr('life_day_state_done')
        : missed
        ? l10n.tr('life_day_state_missed')
        : l10n.tr('life_day_state_open');

    BoxDecoration decoration;
    if (done) {
      decoration = BoxDecoration(
        color: c.primary,
        borderRadius: BorderRadius.circular(5),
      );
    } else if (missed) {
      decoration = BoxDecoration(
        color: c.streakSoft,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: c.streak, width: 1.5),
      );
    } else if (!scheduled) {
      decoration = BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: c.line),
      );
    } else {
      decoration = BoxDecoration(
        color: isToday ? null : c.faint,
        borderRadius: BorderRadius.circular(5),
        border: isToday ? Border.all(color: c.primary, width: 2) : null,
      );
    }
    return Semantics(
      label: '${weekdayShort(l10n, day.weekday)} $state',
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            weekdayShort(l10n, day.weekday),
            style: TextStyle(fontSize: 11, color: c.mute),
          ),
          const SizedBox(height: 4),
          Container(height: 10, decoration: decoration),
        ],
      ),
    );
  }
}
