import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/design/life_widgets.dart';
import 'package:life_app/features/entry/add_entry_sheet.dart';
import 'package:life_app/features/routines/month_calendar.dart';
import 'package:life_app/features/routines/routine_labels.dart';
import 'package:life_app/features/today/today_selectors.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

/// One routine: current and best streak, this month's rate and a month
/// calendar where a forgotten past day can be fixed.
class RoutineDetailPage extends ConsumerStatefulWidget {
  const RoutineDetailPage({super.key, required this.routineId});

  final String routineId;

  @override
  ConsumerState<RoutineDetailPage> createState() => _RoutineDetailPageState();
}

class _RoutineDetailPageState extends ConsumerState<RoutineDetailPage> {
  DateTime? _month;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final today = ref.watch(logicalTodayProvider);
    final entries = ref.watch(scheduleControllerProvider).entries;
    final routine = entries
        .where((e) => e.id == widget.routineId)
        .cast<ScheduleEntry?>()
        .firstWhere((_) => true, orElse: () => null);
    final month = _month ?? DateTime(today.year, today.month);

    if (routine == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.tr('life_detail_missing'))),
      );
    }

    final firstOfMonth = DateTime(today.year, today.month);
    final monthRate = completionPercent(routine, firstOfMonth, today);

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        title: Text(l10n.tr('life_tab_routines')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          LifeSpace.screen,
          LifeSpace.sm,
          LifeSpace.screen,
          LifeSpace.xxl * 2,
        ),
        children: [
          LifeScreenHeader(
            overline: [
              repeatText(l10n, routine.repeatWeekdays),
              timeSlotLabel(l10n, routine.timeSlot),
              if (routine.archived) l10n.tr('life_detail_archived_badge'),
            ].join(' · '),
            title: routine.title,
          ),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  value: l10n.tr('life_days_value', {
                    'days': '${routine.streakAsOf(today)}',
                  }),
                  label: l10n.tr('life_detail_current'),
                  highlight: true,
                ),
              ),
              const SizedBox(width: LifeSpace.sm),
              Expanded(
                child: _Stat(
                  value: l10n.tr('life_days_value', {
                    'days': '${routine.bestStreakAsOf(today)}',
                  }),
                  label: l10n.tr('life_detail_best'),
                ),
              ),
              const SizedBox(width: LifeSpace.sm),
              Expanded(
                child: _Stat(
                  value: '$monthRate%',
                  label: l10n.tr('life_detail_month_rate', {
                    'month': '${today.month}',
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: LifeSpace.lg),
          LifeCard(
            child: MonthCalendar(
              routine: routine,
              month: month,
              today: today,
              onMonthChanged: (value) => setState(() => _month = value),
              onToggle: (day, done) => ref
                  .read(scheduleControllerProvider.notifier)
                  .setCompletion(routine, day, done),
            ),
          ),
          const SizedBox(height: LifeSpace.md),
          LifeList(
            children: [
              LifeSettingsRow(
                label: l10n.tr('life_detail_reminder'),
                value: routine.reminderEnabled
                    ? clockText(routine.startTime)
                    : l10n.tr('life_off'),
              ),
              LifeSettingsRow(
                label: l10n.tr('life_detail_repeat'),
                value: repeatText(l10n, routine.repeatWeekdays),
              ),
              LifeSettingsRow(
                label: l10n.tr('life_detail_slot'),
                value: timeSlotLabel(l10n, routine.timeSlot),
              ),
              if (routine.timerMinutes != null)
                LifeSettingsRow(
                  label: l10n.tr('life_detail_timer'),
                  value: l10n.tr('life_detail_timer_value', {
                    'minutes': '${routine.timerMinutes}',
                  }),
                ),
            ],
          ),
          const SizedBox(height: LifeSpace.lg),
          LifeButtonRow(
            children: [
              LifeSecondaryButton(
                label: routine.archived
                    ? l10n.tr('life_detail_unarchive')
                    : l10n.tr('life_detail_archive'),
                onPressed: () => _toggleArchive(routine),
              ),
              FilledButton(
                onPressed: () => showAddEntrySheet(context, existing: routine),
                child: Text(l10n.tr('life_detail_edit')),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              l10n.tr('life_detail_archive_note'),
              style: TextStyle(fontSize: LifeText.caption, color: c.mute),
            ),
          ),
          const SizedBox(height: LifeSpace.lg),
          Center(
            child: TextButton(
              style: TextButton.styleFrom(foregroundColor: c.danger),
              onPressed: () => _confirmDelete(routine),
              child: Text(l10n.tr('life_detail_delete')),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleArchive(ScheduleEntry routine) async {
    final l10n = context.l10n;
    final archiving = !routine.archived;
    await ref
        .read(scheduleControllerProvider.notifier)
        .addOrUpdateEntry(
          routine.copyWith(
            archived: archiving,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
    if (!mounted) return;
    showLifeToast(
      context,
      archiving
          ? l10n.tr('life_toast_archived', {'title': routine.title})
          : l10n.tr('life_toast_unarchived', {'title': routine.title}),
    );
    if (archiving) Navigator.of(context).maybePop();
  }

  Future<void> _confirmDelete(ScheduleEntry routine) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.tr('life_delete_title', {'title': routine.title})),
        content: Text(l10n.tr('life_delete_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.tr('life_cancel')),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: LifeColors.of(dialogContext).danger,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.tr('life_delete_confirm')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(scheduleControllerProvider.notifier).deleteEntry(routine.id);
    if (mounted) Navigator.of(context).maybePop();
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    this.highlight = false,
  });

  final String value;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Container(
      padding: const EdgeInsets.all(LifeSpace.md),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            style: TextStyle(
              fontSize: 24,
              height: 1.1,
              fontWeight: FontWeight.w700,
              color: highlight ? c.streak : c.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: LifeText.tiny, color: c.mute),
          ),
        ],
      ),
    );
  }
}
