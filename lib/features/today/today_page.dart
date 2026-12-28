import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/design/life_widgets.dart';
import 'package:life_app/features/entry/add_entry_sheet.dart';
import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/features/journal/journal_labels.dart';
import 'package:life_app/features/journal/mood_face.dart';
import 'package:life_app/features/routines/routine_detail_page.dart';
import 'package:life_app/features/routines/routine_labels.dart';
import 'package:life_app/features/today/daily_progress.dart';
import 'package:life_app/features/today/routine_timer_page.dart';
import 'package:life_app/features/today/today_momentum.dart';
import 'package:life_app/features/today/today_selectors.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/journal_providers.dart';
import 'package:life_app/providers/routine_timer_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/services/schedule/routine_timer_store.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

/// "오늘": the screen the app opens on. Today's routines grouped by part of
/// the day, one-off to-dos below, and a link to the day's journal.
class TodayPage extends ConsumerStatefulWidget {
  const TodayPage({super.key});

  @override
  ConsumerState<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends ConsumerState<TodayPage>
    with WidgetsBindingObserver {
  Timer? _dayCheck;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The day can change while the app stays open (at the day start hour).
    _dayCheck = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _refreshDay(),
    );
  }

  @override
  void dispose() {
    _dayCheck?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshDay();
  }

  void _refreshDay() {
    if (!mounted) return;
    ref.invalidate(logicalTodayProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final schedule = ref.watch(scheduleControllerProvider);
    final today = ref.watch(logicalTodayProvider);
    final dayStart = ref.watch(dayStartHourProvider);

    final routines = routinesForDay(schedule.entries, today);
    final todos = todosForDay(schedule.entries, today, dayStartHour: dayStart);
    final done = routines.where((r) => r.isCompletedOn(today)).length;
    final streak = topStreak(schedule.entries, today);
    final loading = schedule.isLoading && schedule.entries.isEmpty;
    final journal =
        ref.watch(journalEntriesProvider).asData?.value ??
        const <JournalEntry>[];
    final active = activeDays(
      entries: schedule.entries,
      journal: journal,
      dayStartHour: dayStart,
    );
    final allDone = allRoutinesDone(schedule.entries, today);
    final seenWeek = ref.watch(weekLookBackSeenProvider);
    final lookBack = seenWeek == null
        ? null
        : lastWeekLookBack(
            entries: schedule.entries,
            journal: journal,
            today: today,
            dayStartHour: dayStart,
          );
    final showLookBack = lookBack != null && lookBack.key != seenWeek;

    return Scaffold(
      backgroundColor: c.background,
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.tr('life_add_semantics'),
        onPressed: () => showAddEntrySheet(context),
        child: const Icon(Icons.add_rounded, size: 28),
      ),
      body: SafeArea(
        bottom: false,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  LifeSpace.screen,
                  LifeSpace.xxl,
                  LifeSpace.screen,
                  120,
                ),
                children: [
                  LifeScreenHeader(
                    overline: fullDayText(l10n, today),
                    title: l10n.tr('life_tab_today'),
                    trailing: LifeProgressRing(
                      done: done,
                      total: routines.length,
                    ),
                  ),
                  const ActiveRoutineTimerBanner(),
                  if (streak != null)
                    _StreakBanner(
                      text: l10n.tr('life_today_streak_banner', {
                        'title': streak.entry.title,
                        'days': '${streak.days}',
                      }),
                    ),
                  if (allDone)
                    AllDoneCard(
                      journalWritten: journalWrittenOn(
                        journal,
                        today,
                        dayStart,
                      ),
                      onWrite: () =>
                          ref.read(appShellTabProvider.notifier).select(2),
                    ),
                  if (showLookBack) WeekLookBackCard(lookBack: lookBack),
                  DailyMomentumCard(active: active, today: today),
                  if (routines.isEmpty)
                    _EmptyRoutines(onAdd: () => showAddEntrySheet(context)),
                  for (final slot in ScheduleTimeSlot.values)
                    ..._slotSection(context, slot, routines, today),
                  LifeSectionLabel(
                    l10n.tr('life_today_todos'),
                    icon: Icons.check_rounded,
                  ),
                  if (todos.isEmpty)
                    LifeCard(
                      child: Text(
                        l10n.tr('life_today_todos_empty'),
                        style: TextStyle(color: c.mute),
                      ),
                    )
                  else ...[
                    LifeList(
                      children: [
                        for (final todo in todos)
                          _TodoRow(todo: todo, today: today),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                      child: Text(
                        l10n.tr('life_today_todos_note'),
                        style: TextStyle(
                          fontSize: LifeText.caption,
                          color: c.mute,
                        ),
                      ),
                    ),
                  ],
                  const QuickTodoField(),
                  const SizedBox(height: LifeSpace.xl),
                  _JournalCard(today: today),
                ],
              ),
      ),
    );
  }

  List<Widget> _slotSection(
    BuildContext context,
    ScheduleTimeSlot slot,
    List<ScheduleEntry> routines,
    DateTime today,
  ) {
    final inSlot = routines.where((r) => r.timeSlot == slot).toList();
    if (inSlot.isEmpty) return const [];
    return [
      LifeSectionLabel(
        timeSlotLabel(context.l10n, slot),
        icon: timeSlotIcon(slot),
      ),
      LifeList(
        children: [
          for (final routine in inSlot)
            TodayRoutineRow(routine: routine, today: today),
        ],
      ),
    ];
  }
}

class _StreakBanner extends StatelessWidget {
  const _StreakBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.streakSoft,
        borderRadius: BorderRadius.circular(LifeRadius.button),
      ),
      child: Row(
        children: [
          Icon(Icons.local_fire_department_rounded, size: 18, color: c.streak),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: c.streak,
                fontSize: LifeText.label,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyRoutines extends StatelessWidget {
  const _EmptyRoutines({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: LifeSpace.lg),
      child: LifeCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.tr('life_today_empty_title'),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: LifeText.body,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.tr('life_today_empty_body'),
              style: TextStyle(color: c.mute, fontSize: LifeText.label),
            ),
            const SizedBox(height: LifeSpace.md),
            FilledButton(
              onPressed: onAdd,
              child: Text(l10n.tr('life_today_empty_action')),
            ),
          ],
        ),
      ),
    );
  }
}

/// One routine on the Today screen: check, title with time and streak, and
/// a timer button when the routine has one.
class TodayRoutineRow extends ConsumerWidget {
  const TodayRoutineRow({
    super.key,
    required this.routine,
    required this.today,
  });

  final ScheduleEntry routine;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final checked = routine.isCompletedOn(today);
    final streak = routine.streakAsOf(today);

    Future<void> toggle(bool value) async {
      final controller = ref.read(scheduleControllerProvider.notifier);
      await controller.setCompletion(routine, today, value);
      if (!value || !context.mounted) return;
      final updated = ref
          .read(scheduleControllerProvider)
          .entries
          .firstWhere((e) => e.id == routine.id, orElse: () => routine);
      final days = updated.streakAsOf(today);
      showLifeToast(
        context,
        days >= 2
            ? l10n.tr('life_toast_streak', {
                'title': routine.title,
                'days': '$days',
              })
            : l10n.tr('life_toast_done', {'title': routine.title}),
        actionLabel: l10n.tr('life_undo'),
        onAction: () => controller.setCompletion(routine, today, false),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            LifeCheckButton(
              checked: checked,
              onChanged: toggle,
              semanticLabel: l10n.tr('life_check_semantics', {
                'title': routine.title,
              }),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RoutineDetailPage(routineId: routine.id),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        routine.title,
                        style: TextStyle(
                          fontSize: LifeText.body,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                          color: checked ? c.mute : c.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            routineTimeText(l10n, routine),
                            style: TextStyle(
                              fontSize: LifeText.caption,
                              color: c.mute,
                            ),
                          ),
                          if (streak >= 2) ...[
                            Text(
                              ' · ',
                              style: TextStyle(
                                fontSize: LifeText.caption,
                                color: c.mute,
                              ),
                            ),
                            Icon(
                              Icons.local_fire_department_rounded,
                              size: 13,
                              color: c.streak,
                            ),
                            Text(
                              l10n.tr('life_streak_days', {'days': '$streak'}),
                              style: TextStyle(
                                fontSize: LifeText.caption,
                                fontWeight: FontWeight.w600,
                                color: c.streak,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (routine.timerMinutes != null && !checked)
              _TimerPill(
                minutes: routine.timerMinutes!,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    fullscreenDialog: true,
                    builder: (_) =>
                        RoutineTimerPage(routineId: routine.id, day: today),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TimerPill extends StatelessWidget {
  const _TimerPill({required this.minutes, required this.onTap});

  final int minutes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    final l10n = context.l10n;
    return Semantics(
      container: true,
      button: true,
      label: l10n.tr('life_timer_start_semantics', {'minutes': '$minutes'}),
      excludeSemantics: true,
      child: Material(
        color: c.card,
        shape: StadiumBorder(side: BorderSide(color: c.line)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.timer_outlined, size: 15, color: c.ink),
                const SizedBox(width: 4),
                Text(
                  l10n.tr('life_minutes', {'minutes': '$minutes'}),
                  style: const TextStyle(
                    fontSize: LifeText.caption,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TodoRow extends ConsumerWidget {
  const _TodoRow({required this.todo, required this.today});

  final ScheduleEntry todo;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final checked = todo.isCompleted;
    final due = dueText(l10n, todo, today);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
      child: Row(
        children: [
          LifeCheckButton(
            checked: checked,
            onChanged: (value) => ref
                .read(scheduleControllerProvider.notifier)
                .setCompletion(todo, today, value),
            semanticLabel: l10n.tr('life_check_semantics', {
              'title': todo.title,
            }),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => showAddEntrySheet(context, existing: todo),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      todo.title,
                      style: TextStyle(
                        fontSize: LifeText.body,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        color: checked ? c.mute : c.ink,
                        decoration: checked ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if (due != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          due.text,
                          style: TextStyle(
                            fontSize: LifeText.caption,
                            color: due.overdue && !checked ? c.streak : c.mute,
                            fontWeight: due.overdue && !checked
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _JournalCard extends ConsumerWidget {
  const _JournalCard({required this.today});

  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final latest = ref.watch(latestJournalEntryProvider).asData?.value;
    final dayStart = ref.watch(dayStartHourProvider);
    // The journal dates entries by the clock, so one written at 1 AM has the
    // next calendar date while Today still shows the previous day.
    final JournalEntry? entry =
        latest != null &&
            (_sameDay(latest.date, today) ||
                journalDay(latest.date, dayStart) == today)
        ? latest
        : null;
    final note = entry?.notes?.trim();
    return LifeCard(
      onTap: () => ref.read(appShellTabProvider.notifier).select(2),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: c.soft,
              borderRadius: BorderRadius.circular(LifeRadius.button),
            ),
            alignment: Alignment.center,
            child: entry == null
                ? Icon(Icons.menu_book_rounded, color: c.primary)
                : MoodFace(mood: entry.moodKind, size: 30),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry == null
                      ? l10n.tr('life_today_journal_prompt')
                      : l10n.tr('life_today_journal_done', {
                          'mood': moodLabel(l10n, entry.mood),
                        }),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  entry == null
                      ? l10n.tr('life_today_journal_hint')
                      : (note != null && note.isNotEmpty
                            ? note
                            : l10n.tr('life_today_journal_sleep', {
                                'hours': _hours(entry.sleepHours),
                              })),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.mute, fontSize: LifeText.label),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) {
    final l = a.toLocal();
    return l.year == b.year && l.month == b.month && l.day == b.day;
  }

  static String _hours(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : '$value';
}

/// A routine timer that was left running or paused, for example because
/// the app was closed. Tapping it opens the timer again. A timer that ended
/// while the app was closed checks its routine, as it would have on screen.
class ActiveRoutineTimerBanner extends ConsumerStatefulWidget {
  const ActiveRoutineTimerBanner({super.key});

  @override
  ConsumerState<ActiveRoutineTimerBanner> createState() =>
      _ActiveRoutineTimerBannerState();
}

class _ActiveRoutineTimerBannerState
    extends ConsumerState<ActiveRoutineTimerBanner> {
  Timer? _ticker;
  bool _handling = false;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _syncTicker(bool running) {
    if (running && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!running && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  /// Runs after the frame, since it changes providers.
  void _later(Future<void> Function() action) {
    if (_handling) return;
    _handling = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await action();
      } finally {
        _handling = false;
      }
    });
  }

  Future<void> _finish(ScheduleEntry routine, SavedRoutineTimer saved) async {
    final l10n = context.l10n;
    await ref.read(activeRoutineTimerProvider.notifier).clear();
    ref.read(routineTimerAlertsProvider).cancel().catchError((Object _) {});
    await ref
        .read(scheduleControllerProvider.notifier)
        .setCompletion(routine, saved.day, true);
    if (!mounted) return;
    showLifeToast(
      context,
      l10n.tr('life_timer_done_toast', {'title': routine.title}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final saved = ref.watch(activeRoutineTimerProvider).asData?.value;
    final schedule = ref.watch(scheduleControllerProvider);
    // While the routines are loading, or failed to load, there is no way to
    // tell whether the routine still exists, so keep the timer for later.
    if (saved == null ||
        schedule.isLoading ||
        (schedule.error != null && schedule.entries.isEmpty)) {
      _syncTicker(false);
      return const SizedBox.shrink();
    }
    final routine = schedule.entries
        .where((e) => e.id == saved.routineId)
        .firstOrNull;
    if (routine == null ||
        routine.archived ||
        routine.isCompletedOn(saved.day)) {
      // The routine is gone or already checked, so the timer has no use.
      _syncTicker(false);
      _later(() => ref.read(activeRoutineTimerProvider.notifier).clear());
      return const SizedBox.shrink();
    }
    final now = ref.read(clockProvider)();
    if (saved.isFinishedAt(now)) {
      _syncTicker(false);
      _later(() => _finish(routine, saved));
      return const SizedBox.shrink();
    }
    _syncTicker(saved.isRunning);
    final left = saved.leftAt(now);
    final time =
        '${left.inMinutes.toString().padLeft(2, '0')}:'
        '${(left.inSeconds % 60).toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.only(bottom: LifeSpace.md),
      child: LifeCard(
        key: const Key('active-routine-timer-banner'),
        color: c.soft,
        padding: const EdgeInsets.fromLTRB(
          LifeSpace.lg,
          LifeSpace.sm,
          LifeSpace.sm,
          LifeSpace.sm,
        ),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (_) =>
                RoutineTimerPage(routineId: routine.id, day: saved.day),
          ),
        ),
        child: Row(
          children: [
            Icon(
              saved.isRunning ? Icons.timer_outlined : Icons.pause_rounded,
              color: c.primary,
              size: 20,
            ),
            const SizedBox(width: LifeSpace.sm),
            Expanded(
              child: Text(
                l10n.tr(
                  saved.isRunning
                      ? 'life_timer_banner_running'
                      : 'life_timer_banner_paused',
                  {'title': routine.title, 'time': time},
                ),
                style: TextStyle(
                  color: c.ink,
                  fontWeight: FontWeight.w600,
                  fontSize: LifeText.label,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: LifeSpace.sm,
                vertical: LifeSpace.md,
              ),
              child: Text(
                l10n.tr('life_timer_banner_open'),
                style: TextStyle(
                  color: c.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: LifeText.label,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
