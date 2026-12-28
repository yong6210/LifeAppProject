import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/design/life_widgets.dart';
import 'package:life_app/features/routines/routine_labels.dart';
import 'package:life_app/features/today/daily_progress.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

/// The day streak and this week's seven days, with one line that changes
/// with how the user is doing. It never scolds: a missed day or a long
/// break gets a fresh start, not a broken streak.
class DailyMomentumCard extends StatelessWidget {
  const DailyMomentumCard({
    super.key,
    required this.active,
    required this.today,
  });

  final Set<DateTime> active;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final streak = dayStreak(active, today);
    final momentum = dailyMomentum(active, today);
    final line = switch (momentum) {
      DailyMomentum.firstDay => l10n.tr('life_momentum_first_day'),
      DailyMomentum.doneToday => l10n.tr('life_momentum_done_today'),
      DailyMomentum.keepGoing => l10n.tr('life_momentum_keep_going', {
        'next': '${streak + 1}',
      }),
      DailyMomentum.welcomeBack => l10n.tr('life_momentum_welcome_back'),
      DailyMomentum.fresh => l10n.tr('life_momentum_fresh'),
    };
    final showStreak = streak >= 2 && momentum != DailyMomentum.welcomeBack;

    return Padding(
      padding: const EdgeInsets.only(top: LifeSpace.md),
      child: LifeCard(
        key: const Key('daily-momentum-card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  l10n.tr('life_momentum_week'),
                  style: TextStyle(
                    fontSize: LifeText.label,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
                const Spacer(),
                if (showStreak) ...[
                  Icon(
                    Icons.local_fire_department_rounded,
                    size: 16,
                    color: c.streak,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    l10n.tr('life_momentum_streak', {'days': '$streak'}),
                    style: TextStyle(
                      fontSize: LifeText.label,
                      fontWeight: FontWeight.w700,
                      color: c.streak,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: LifeSpace.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final mark in weekMarks(active, today))
                  _DayDot(mark: mark),
              ],
            ),
            const SizedBox(height: LifeSpace.md),
            Text(
              line,
              style: TextStyle(color: c.mute, fontSize: LifeText.label),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.mark});

  final WeekDayMark mark;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final dayName = weekdayShort(l10n, mark.day.weekday);
    final state = mark.isFuture
        ? l10n.tr('life_momentum_day_upcoming')
        : (mark.active
              ? l10n.tr('life_momentum_day_done')
              : l10n.tr('life_momentum_day_empty'));
    final fill = mark.active ? c.primary : Colors.transparent;
    final border = mark.active
        ? c.primary
        : (mark.isToday ? c.primary : c.line);
    return Semantics(
      container: true,
      label: l10n.tr('life_momentum_day_semantics', {
        'day': dayName,
        'state': state,
      }),
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            dayName,
            style: TextStyle(
              fontSize: LifeText.tiny,
              color: mark.isToday ? c.ink : c.mute,
              fontWeight: mark.isToday ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: fill,
              shape: BoxShape.circle,
              border: Border.all(color: border, width: mark.isToday ? 2 : 1.5),
            ),
            alignment: Alignment.center,
            child: mark.active
                ? Icon(Icons.check_rounded, size: 18, color: c.onPrimary)
                : null,
          ),
        ],
      ),
    );
  }
}

/// Shown once every routine of the day is checked. Until the day's line is
/// written it leads to the journal; after that it just says the day is
/// closed.
class AllDoneCard extends StatelessWidget {
  const AllDoneCard({
    super.key,
    required this.journalWritten,
    required this.onWrite,
  });

  final bool journalWritten;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: LifeSpace.md),
      child: LifeCard(
        key: const Key('all-done-card'),
        color: c.soft,
        child: Row(
          children: [
            Icon(
              journalWritten
                  ? Icons.nights_stay_rounded
                  : Icons.celebration_rounded,
              color: c.primary,
            ),
            const SizedBox(width: LifeSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.tr(
                      journalWritten
                          ? 'life_day_closed_title'
                          : 'life_all_done_title',
                    ),
                    style: TextStyle(fontWeight: FontWeight.w700, color: c.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.tr(
                      journalWritten
                          ? 'life_day_closed_body'
                          : 'life_all_done_body',
                    ),
                    style: TextStyle(color: c.mute, fontSize: LifeText.label),
                  ),
                ],
              ),
            ),
            if (!journalWritten) ...[
              const SizedBox(width: LifeSpace.sm),
              FilledButton(
                onPressed: onWrite,
                child: Text(l10n.tr('life_all_done_action')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Week (as its Monday's date key) whose look-back card was put away.
final weekLookBackSeenProvider =
    NotifierProvider<WeekLookBackSeenController, String?>(
      WeekLookBackSeenController.new,
    );

class WeekLookBackSeenController extends Notifier<String?> {
  static const key = 'life_week_lookback_seen_v1';

  // Null until the saved value is read, so the card does not flash for a
  // week that was already put away. Empty when nothing was put away yet.
  @override
  String? build() {
    Future<void>.microtask(_load);
    return null;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getString(key) ?? '';
  }

  Future<void> dismiss(String weekKey) async {
    state = weekKey;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, weekKey);
  }
}

/// Last week in a few lines, shown at the top of Today until put away.
class WeekLookBackCard extends ConsumerWidget {
  const WeekLookBackCard({super.key, required this.lookBack});

  final WeekLookBack lookBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final lines = <String>[
      if (lookBack.routinePercent case final percent? when percent > 0)
        l10n.tr('life_lookback_routines', {'percent': '$percent'}),
      if (lookBack.routinePercent case final now? when now > 0)
        if (lookBack.previousPercent case final before?)
          switch (now - before) {
            > 0 => l10n.tr('life_lookback_routines_up', {
              'diff': '${now - before}',
            }),
            < 0 => l10n.tr('life_lookback_routines_down', {
              'diff': '${before - now}',
            }),
            _ => l10n.tr('life_lookback_routines_same'),
          },
      l10n.tr('life_lookback_active', {'days': '${lookBack.activeDays}'}),
      if (lookBack.journalDays > 0)
        l10n.tr('life_lookback_journal', {'days': '${lookBack.journalDays}'}),
      if (lookBack.steadiestRoutine case final title?)
        l10n.tr('life_lookback_steadiest', {'title': title}),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: LifeSpace.md),
      child: LifeCard(
        key: const Key('week-lookback-card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.insights_rounded, size: 18, color: c.primary),
                const SizedBox(width: 6),
                Text(
                  l10n.tr('life_lookback_title'),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                    fontSize: LifeText.body,
                  ),
                ),
              ],
            ),
            const SizedBox(height: LifeSpace.sm),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  line,
                  style: TextStyle(color: c.ink, fontSize: LifeText.label),
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => ref
                    .read(weekLookBackSeenProvider.notifier)
                    .dismiss(lookBack.key),
                child: Text(l10n.tr('life_lookback_dismiss')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A one-line field under the to-dos: type and press enter (or 추가) to
/// add an undated to-do without opening the sheet.
class QuickTodoField extends ConsumerStatefulWidget {
  const QuickTodoField({super.key});

  @override
  ConsumerState<QuickTodoField> createState() => _QuickTodoFieldState();
}

class _QuickTodoFieldState extends ConsumerState<QuickTodoField> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final title = _controller.text.trim();
    if (title.isEmpty || _saving) return;
    final l10n = context.l10n;
    setState(() => _saving = true);
    final store = ref.read(scheduleStoreProvider);
    final now = DateTime.now();
    // Same shape as an undated to-do from the add sheet: no due date, no
    // reminder, kept at 9 AM of the day it was added.
    final start = DateTime(now.year, now.month, now.day, 9);
    final stamp = now.toUtc();
    final entry = ScheduleEntry(
      id: store.generateId(),
      title: title,
      startTime: start,
      endTime: start.add(const Duration(minutes: 30)),
      routineId: 'custom_manual',
      routineType: ScheduleRoutineType.custom,
      repeatRule: ScheduleRepeatRule.none,
      timeSlot: ScheduleTimeSlot.anytime,
      reminderEnabled: false,
      hasDueDate: false,
      createdAt: stamp,
      updatedAt: stamp,
    );
    try {
      await ref
          .read(scheduleControllerProvider.notifier)
          .addOrUpdateEntry(entry);
      _controller.clear();
      if (mounted) {
        showLifeToast(
          context,
          l10n.tr('life_quick_todo_added', {'title': title}),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final canAdd = _controller.text.trim().isNotEmpty && !_saving;
    return Padding(
      padding: const EdgeInsets.only(top: LifeSpace.sm),
      child: LifeCard(
        padding: const EdgeInsets.fromLTRB(LifeSpace.lg, 2, 6, 2),
        child: Row(
          children: [
            Icon(Icons.add_rounded, color: c.mute, size: 20),
            const SizedBox(width: LifeSpace.sm),
            Expanded(
              child: TextField(
                key: const Key('quick-todo-field'),
                controller: _controller,
                focusNode: _focus,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _add(),
                decoration: InputDecoration(
                  hintText: l10n.tr('life_quick_todo_hint'),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                ),
              ),
            ),
            TextButton(
              onPressed: canAdd ? _add : null,
              child: Text(l10n.tr('life_quick_todo_add')),
            ),
          ],
        ),
      ),
    );
  }
}
