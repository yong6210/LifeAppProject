import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/design/life_widgets.dart';
import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/features/journal/journal_labels.dart';
import 'package:life_app/features/journal/mood_face.dart';
import 'package:life_app/features/routines/routine_labels.dart';
import 'package:life_app/features/today/today_selectors.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/feature_flags.dart';
import 'package:life_app/providers/journal_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/services/journal/life_buddy_comment_service.dart';
import 'package:life_app/services/schedule/logical_day.dart';
import 'package:life_app/services/subscription/revenuecat_service.dart';

/// Entries grouped by the day they belong to, newest first within a day.
Map<DateTime, List<JournalEntry>> journalEntriesByDay(
  Iterable<JournalEntry> entries,
  int dayStartHour,
) {
  final map = <DateTime, List<JournalEntry>>{};
  for (final entry in entries) {
    map.putIfAbsent(journalDay(entry.date, dayStartHour), () => []).add(entry);
  }
  for (final list in map.values) {
    list.sort((a, b) => b.date.compareTo(a.date));
  }
  return map;
}

/// Numbers for "이번 달 한눈에": days written, average sleep and how many
/// days had each mood, from the 1st of [today]'s month.
class JournalMonthStats {
  const JournalMonthStats({
    required this.daysLogged,
    required this.averageSleep,
    required this.moodDays,
  });

  factory JournalMonthStats.of(
    Map<DateTime, List<JournalEntry>> byDay,
    DateTime today,
  ) {
    final days = byDay.entries
        .where(
          (e) =>
              e.key.year == today.year &&
              e.key.month == today.month &&
              !e.key.isAfter(today),
        )
        .map((e) => e.value.first)
        .toList();
    final counts = {for (final mood in JournalMood.values) mood: 0};
    for (final entry in days) {
      final mood = entry.moodKind;
      if (mood != null) counts[mood] = counts[mood]! + 1;
    }
    return JournalMonthStats(
      daysLogged: days.length,
      averageSleep: days.isEmpty
          ? null
          : days.fold<double>(0, (sum, e) => sum + e.sleepHours) / days.length,
      moodDays: counts,
    );
  }

  final int daysLogged;
  final double? averageSleep;
  final Map<JournalMood, int> moodDays;
}

/// "기록": this week's seven days with a mood dot each, the picked day's
/// entry (written and changed right in the card), this month at a glance,
/// and earlier entries. Follows the HTML mockup's record screen.
class JournalPage extends ConsumerStatefulWidget {
  const JournalPage({super.key});

  static Route<void> route() {
    return MaterialPageRoute<void>(builder: (_) => const JournalPage());
  }

  @override
  ConsumerState<JournalPage> createState() => _JournalPageState();
}

class _Draft {
  _Draft({this.mood, this.sleep = 7, this.energy, this.freeEnergy});

  JournalMood? mood;
  double sleep;
  JournalEnergy? energy;

  /// Energy text from an older entry that is none of the three levels.
  String? freeEnergy;
}

class _JournalPageState extends ConsumerState<JournalPage> {
  DateTime? _selected;
  _Draft? _draft;
  final _note = TextEditingController();
  bool _saving = false;

  static const double _sleepStep = 0.5;
  static const double _sleepMax = 14;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _select(DateTime day) {
    setState(() {
      _selected = day;
      _draft = null;
    });
  }

  void _startEditing(JournalEntry? entry) {
    setState(() {
      _note.text = entry?.notes ?? '';
      _draft = _Draft(
        mood: entry?.moodKind,
        sleep: (entry?.sleepHours ?? 7).clamp(0, _sleepMax).toDouble(),
        energy: entry == null ? JournalEnergy.balanced : entry.energyKind,
        freeEnergy: entry != null && entry.energyKind == null
            ? entry.energyLevel
            : null,
      );
    });
  }

  /// Saves the draft for [day]. One entry per day: an existing entry for the
  /// day keeps its id and the time it was written.
  Future<void> _save(DateTime day, JournalEntry? existing) async {
    final draft = _draft;
    final mood = draft?.mood?.code ?? existing?.mood;
    if (draft == null || mood == null || mood.trim().isEmpty) return;
    setState(() => _saving = true);
    final l10n = context.l10n;
    final today = ref.read(logicalTodayProvider);
    final now = ref.read(clockProvider)();
    final note = _note.text.trim();
    final entry = JournalEntry(
      id: existing?.id ?? now.millisecondsSinceEpoch.toString(),
      // Today's entry keeps the time it was written; another day is saved at
      // midnight, which journalDay reads as that day.
      date: existing?.date ?? (day == today ? now : day),
      mood: mood,
      sleepHours: draft.sleep,
      energyLevel: draft.energy?.code ?? draft.freeEnergy,
      notes: note.isEmpty ? null : note,
    );
    await ref.read(journalEntriesProvider.notifier).addEntry(entry);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _draft = null;
    });
    showLifeToast(context, l10n.tr('life_journal_saved'));
  }

  Future<void> _delete(JournalEntry entry) async {
    final l10n = context.l10n;
    final notifier = ref.read(journalEntriesProvider.notifier);
    await notifier.deleteEntry(entry);
    if (!mounted) return;
    setState(() => _draft = null);
    showLifeToast(
      context,
      l10n.tr('life_journal_deleted'),
      actionLabel: l10n.tr('life_undo'),
      onAction: () => notifier.addEntry(entry),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final today = ref.watch(logicalTodayProvider);
    final dayStart = ref.watch(dayStartHourProvider);
    final entriesAsync = ref.watch(journalEntriesProvider);
    final entries = entriesAsync.asData?.value ?? const <JournalEntry>[];
    final schedule = ref.watch(scheduleControllerProvider);
    final byDay = journalEntriesByDay(entries, dayStart);
    final selected = _selected ?? today;
    final monday = startOfWeek(selected);
    final entry = byDay[selected]?.first;
    final stats = JournalMonthStats.of(byDay, today);
    final routineRate = monthCompletionPercent(schedule.entries, today);
    final isPremium = ref.watch(
      premiumStatusProvider.select((s) => s.isPremium),
    );
    final buddyEnabled = ref.watch(communityAndBuddyEnabledProvider);
    final canPop = Navigator.of(context).canPop();
    final past =
        (byDay.entries.where((e) => e.key != selected).toList()
              ..sort((a, b) => b.key.compareTo(a.key)))
            .take(6)
            .toList();

    return Scaffold(
      backgroundColor: c.background,
      appBar: canPop
          ? AppBar(backgroundColor: c.background, scrolledUnderElevation: 0)
          : null,
      body: SafeArea(
        bottom: false,
        child: ListView(
          key: const Key('journal-list'),
          padding: EdgeInsets.fromLTRB(
            LifeSpace.screen,
            canPop ? LifeSpace.sm : LifeSpace.xxl,
            LifeSpace.screen,
            120,
          ),
          children: [
            LifeScreenHeader(
              overline: l10n.tr('life_journal_week_of', {
                'date': monthDayText(l10n, monday),
              }),
              title: l10n.tr('life_tab_record'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: l10n.tr('life_journal_prev_week'),
                    onPressed: () => _select(addDays(selected, -7)),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  IconButton(
                    tooltip: l10n.tr('life_journal_next_week'),
                    onPressed: addDays(monday, 7).isAfter(today)
                        ? null
                        : () {
                            final next = addDays(selected, 7);
                            _select(next.isAfter(today) ? today : next);
                          },
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
            _WeekStrip(
              monday: monday,
              today: today,
              selected: selected,
              byDay: byDay,
              onSelect: _select,
            ),
            const SizedBox(height: 14),
            if (entriesAsync.hasError && !entriesAsync.hasValue)
              LifeCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.tr('life_journal_load_error'),
                        style: TextStyle(color: c.mute),
                      ),
                    ),
                    TextButton(
                      onPressed: () => ref.invalidate(journalEntriesProvider),
                      child: Text(l10n.tr('life_journal_retry')),
                    ),
                  ],
                ),
              )
            else if (_draft != null)
              _EntryEditor(
                dayLabel: _dayLabel(l10n, selected, today),
                draft: _draft!,
                note: _note,
                saving: _saving,
                existing: entry,
                onChanged: () => setState(() {}),
                onSleep: (delta) => setState(
                  () => _draft!.sleep = (_draft!.sleep + delta).clamp(
                    0,
                    _sleepMax,
                  ),
                ),
                sleepStep: _sleepStep,
                sleepMax: _sleepMax,
                onCancel: () => setState(() => _draft = null),
                onSave: () => _save(selected, entry),
                onDelete: entry == null ? null : () => _delete(entry),
              )
            else if (entry != null)
              _EntryView(
                key: const Key('journal-detail-card'),
                dayLabel: _dayLabel(l10n, selected, today),
                entry: entry,
                onEdit: () => _startEditing(entry),
              )
            else
              LifeCard(
                key: const Key('journal-detail-card-empty'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.tr('life_journal_empty_title', {
                        'day': _dayLabel(l10n, selected, today),
                      }),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.tr('life_journal_empty_hint'),
                      style: TextStyle(
                        color: c.mute,
                        fontSize: LifeText.caption,
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      key: const Key('journal-write'),
                      onPressed: () => _startEditing(null),
                      child: Text(l10n.tr('life_journal_write')),
                    ),
                  ],
                ),
              ),
            if (buddyEnabled) ...[
              const SizedBox(height: 10),
              _BuddyCard(entries: entries),
            ],
            LifeSectionLabel(
              l10n.tr('life_journal_month_title', {'month': '${today.month}'}),
            ),
            _MonthCard(stats: stats, routineRate: routineRate),
            if (past.isNotEmpty) ...[
              LifeSectionLabel(l10n.tr('life_journal_past')),
              LifeCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: LifeSpace.lg,
                  vertical: LifeSpace.xs,
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < past.length; i++)
                      _PastRow(
                        day: past[i].key,
                        entry: past[i].value.first,
                        first: i == 0,
                        onTap: () => _select(past[i].key),
                      ),
                  ],
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(4, LifeSpace.sm, 4, 0),
              child: Text(
                l10n.tr(
                  isPremium ? 'life_journal_kept' : 'life_journal_free_plan',
                ),
                style: TextStyle(fontSize: LifeText.caption, color: c.mute),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "오늘" for today, otherwise "12월 18일".
String _dayLabel(AppLocalizations l10n, DateTime day, DateTime today) =>
    day == today ? l10n.tr('life_journal_today') : monthDayText(l10n, day);

/// Seven day tiles, Monday first, each with a dot in that day's mood color.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.monday,
    required this.today,
    required this.selected,
    required this.byDay,
    required this.onSelect,
  });

  final DateTime monday;
  final DateTime today;
  final DateTime selected;
  final Map<DateTime, List<JournalEntry>> byDay;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    return Row(
      children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Builder(
              builder: (context) {
                final day = addDays(monday, i);
                final entry = byDay[day]?.first;
                final future = day.isAfter(today);
                final isSelected = day == selected;
                return Semantics(
                  button: !future,
                  selected: isSelected,
                  label: entry == null
                      ? l10n.tr('life_journal_day_empty_semantics', {
                          'date': monthDayText(l10n, day),
                        })
                      : l10n.tr('life_journal_day_semantics', {
                          'date': monthDayText(l10n, day),
                          'mood': moodLabel(l10n, entry.mood),
                        }),
                  excludeSemantics: true,
                  child: Material(
                    key: ValueKey(
                      'journal-day-${DateFormat('yyyy-MM-dd').format(day)}',
                    ),
                    color: c.card,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: isSelected
                          ? BorderSide(color: c.primary, width: 2)
                          : BorderSide.none,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: future ? null : () => onSelect(day),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 64),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(0, 8, 0, 10),
                          child: Opacity(
                            opacity: future ? 0.45 : 1,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  weekdayShort(l10n, day.weekday),
                                  style: TextStyle(
                                    fontSize: LifeText.tiny,
                                    color: c.mute,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${day.day}',
                                  style: TextStyle(
                                    fontSize: LifeText.body,
                                    fontWeight: FontWeight.w700,
                                    color: c.ink,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: entry == null
                                        ? c.faint
                                        : MoodFace.colorOf(entry.moodKind),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

/// "잠 7시간 · 에너지 보통".
String _facts(AppLocalizations l10n, JournalEntry entry) {
  final energy = entry.energyLevel?.trim();
  if (energy == null || energy.isEmpty) {
    return l10n.tr('life_today_journal_sleep', {
      'hours': hoursText(entry.sleepHours),
    });
  }
  return l10n.tr('life_journal_facts', {
    'hours': hoursText(entry.sleepHours),
    'energy': energyLabel(l10n, energy),
  });
}

class _EntryView extends StatelessWidget {
  const _EntryView({
    super.key,
    required this.dayLabel,
    required this.entry,
    required this.onEdit,
  });

  final String dayLabel;
  final JournalEntry entry;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final note = entry.notes?.trim();
    return LifeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MoodFace(mood: entry.moodKind),
              const SizedBox(width: LifeSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.tr('life_journal_entry_title', {
                        'day': dayLabel,
                        'mood': moodLabel(l10n, entry.mood),
                      }),
                      style: const TextStyle(
                        fontSize: LifeText.label,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _facts(l10n, entry),
                      style: TextStyle(color: c.mute, fontSize: LifeText.label),
                    ),
                    if (note != null && note.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        note,
                        style: TextStyle(
                          color: c.mute,
                          fontSize: LifeText.label,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LifeSecondaryButton(
            label: l10n.tr('life_journal_edit'),
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }
}

/// The form inside the card: five faces, sleep with − and +, energy chips
/// and one line. Save stays off until a mood is picked.
class _EntryEditor extends StatelessWidget {
  const _EntryEditor({
    required this.dayLabel,
    required this.draft,
    required this.note,
    required this.saving,
    required this.existing,
    required this.onChanged,
    required this.onSleep,
    required this.sleepStep,
    required this.sleepMax,
    required this.onCancel,
    required this.onSave,
    required this.onDelete,
  });

  final String dayLabel;
  final _Draft draft;
  final TextEditingController note;
  final bool saving;
  final JournalEntry? existing;
  final VoidCallback onChanged;
  final ValueChanged<double> onSleep;
  final double sleepStep;
  final double sleepMax;
  final VoidCallback onCancel;
  final VoidCallback onSave;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final freeMood = existing != null && existing!.moodKind == null;
    final canSave = !saving && (draft.mood != null || freeMood);
    return LifeCard(
      key: const Key('journal-editor'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FieldLabel(
            l10n.tr('life_journal_mood_title', {'day': dayLabel}),
            first: true,
          ),
          Row(
            children: [
              for (final mood in JournalMood.values)
                Expanded(
                  child: _MoodButton(
                    mood: mood,
                    selected: draft.mood == mood,
                    onTap: () {
                      draft.mood = mood;
                      onChanged();
                    },
                  ),
                ),
            ],
          ),
          _FieldLabel(l10n.tr('life_journal_sleep')),
          Row(
            children: [
              _StepButton(
                icon: Icons.remove_rounded,
                tooltip: l10n.tr('life_journal_sleep_less'),
                onPressed: draft.sleep <= 0 ? null : () => onSleep(-sleepStep),
              ),
              SizedBox(
                width: 100,
                child: Text(
                  l10n.tr('life_journal_hours', {
                    'hours': hoursText(draft.sleep),
                  }),
                  key: const Key('journal-sleep'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: LifeText.heading,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              _StepButton(
                icon: Icons.add_rounded,
                tooltip: l10n.tr('life_journal_sleep_more'),
                onPressed: draft.sleep >= sleepMax
                    ? null
                    : () => onSleep(sleepStep),
              ),
            ],
          ),
          _FieldLabel(l10n.tr('life_journal_energy')),
          Wrap(
            spacing: LifeSpace.sm,
            runSpacing: LifeSpace.sm,
            children: [
              for (final energy in JournalEnergy.values)
                ChoiceChip(
                  label: Text(l10n.tr(energy.labelKey)),
                  selected: draft.energy == energy,
                  showCheckmark: false,
                  onSelected: (on) {
                    draft.energy = on ? energy : null;
                    draft.freeEnergy = null;
                    onChanged();
                  },
                ),
            ],
          ),
          _FieldLabel(l10n.tr('life_journal_note')),
          TextField(
            key: const Key('journal-note'),
            controller: note,
            minLines: 2,
            maxLines: 3,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: l10n.tr('life_journal_note_hint'),
              counterText: '',
            ),
          ),
          const SizedBox(height: 14),
          LifeButtonRow(
            children: [
              if (existing != null)
                LifeSecondaryButton(
                  label: l10n.tr('life_cancel'),
                  onPressed: onCancel,
                ),
              FilledButton(
                key: const Key('journal-save'),
                onPressed: canSave ? onSave : null,
                child: Text(l10n.tr('life_save')),
              ),
            ],
          ),
          if (onDelete != null)
            Padding(
              padding: const EdgeInsets.only(top: LifeSpace.xs),
              child: TextButton(
                key: const Key('journal-delete'),
                onPressed: saving ? null : onDelete,
                style: TextButton.styleFrom(foregroundColor: c.danger),
                child: Text(l10n.tr('life_journal_delete')),
              ),
            ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {this.first = false});

  final String text;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: first ? 0 : LifeSpace.lg, bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: LifeText.label,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MoodButton extends StatelessWidget {
  const _MoodButton({
    required this.mood,
    required this.selected,
    required this.onTap,
  });

  final JournalMood mood;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Semantics(
        button: true,
        selected: selected,
        label: l10n.tr(mood.labelKey),
        excludeSemantics: true,
        child: Material(
          key: ValueKey('journal-mood-${mood.code}'),
          color: selected ? c.soft : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MoodFace(mood: mood, size: 38),
                    const SizedBox(height: 4),
                    Text(
                      l10n.tr(mood.labelKey),
                      style: TextStyle(
                        fontSize: LifeText.tiny,
                        color: selected ? c.ink : c.mute,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return SizedBox(
      width: 44,
      height: 44,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: c.faint,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: Icon(icon),
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.stats, required this.routineRate});

  final JournalMonthStats stats;
  final int routineRate;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final sleep = stats.averageSleep;
    final most = stats.moodDays.values.fold<int>(1, (m, v) => v > m ? v : m);
    return LifeCard(
      key: const Key('journal-month-card'),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MonthStat(
                  value: '$routineRate%',
                  label: l10n.tr('life_journal_stat_routines'),
                ),
                const SizedBox(width: LifeSpace.sm),
                _MonthStat(
                  value: sleep == null ? '-' : sleep.toStringAsFixed(1),
                  label: l10n.tr('life_journal_stat_sleep'),
                ),
                const SizedBox(width: LifeSpace.sm),
                _MonthStat(
                  value: l10n.tr('life_journal_days', {
                    'count': '${stats.daysLogged}',
                  }),
                  label: l10n.tr('life_journal_stat_days'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          for (final mood in JournalMood.values.reversed)
            Padding(
              padding: const EdgeInsets.only(top: LifeSpace.sm),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      l10n.tr(mood.labelKey),
                      style: TextStyle(
                        fontSize: LifeText.caption,
                        color: c.ink,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: SizedBox(
                        height: 10,
                        child: Stack(
                          children: [
                            Positioned.fill(child: ColoredBox(color: c.faint)),
                            FractionallySizedBox(
                              widthFactor: stats.moodDays[mood]! / most,
                              child: ColoredBox(
                                color: MoodFace.colorOf(mood),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 44,
                    child: Text(
                      l10n.tr('life_journal_days', {
                        'count': '${stats.moodDays[mood]}',
                      }),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: LifeText.caption,
                        color: c.mute,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MonthStat extends StatelessWidget {
  const _MonthStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(LifeSpace.md),
        decoration: BoxDecoration(
          color: c.background,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 24,
                height: 1.1,
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: LifeText.tiny, color: c.mute),
            ),
          ],
        ),
      ),
    );
  }
}

class _PastRow extends StatelessWidget {
  const _PastRow({
    required this.day,
    required this.entry,
    required this.first,
    required this.onTap,
  });

  final DateTime day;
  final JournalEntry entry;
  final bool first;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final note = entry.notes?.trim();
    return InkWell(
      key: ValueKey('journal-entry-${entry.id}'),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: first ? null : Border(top: BorderSide(color: c.line)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MoodFace(mood: entry.moodKind),
            const SizedBox(width: LifeSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.tr('life_journal_past_date', {
                      'date': monthDayText(l10n, day),
                      'weekday': weekdayShort(l10n, day.weekday),
                    }),
                    style: const TextStyle(
                      fontSize: LifeText.label,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    note != null && note.isNotEmpty
                        ? note
                        : l10n.tr('life_today_journal_sleep', {
                            'hours': hoursText(entry.sleepHours),
                          }),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.mute, fontSize: LifeText.label),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Life Buddy's comment. Shown only while Life Buddy is turned on.
class _BuddyCard extends StatelessWidget {
  const _BuddyCard({required this.entries});

  final List<JournalEntry> entries;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    final comment = const LifeBuddyCommentEngine().generate(entries);
    if (comment == null) return const SizedBox.shrink();
    return LifeCard(
      key: const Key('journal-buddy-card'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.pets_rounded, color: c.primary),
          const SizedBox(width: LifeSpace.md),
          Expanded(child: Text(comment.message)),
        ],
      ),
    );
  }
}
