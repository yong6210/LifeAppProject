import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/design/life_widgets.dart';
import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/features/journal/journal_entry_sheet.dart';
import 'package:life_app/features/journal/journal_labels.dart';
import 'package:life_app/features/routines/routine_labels.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/feature_flags.dart';
import 'package:life_app/providers/journal_providers.dart';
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

/// Counts for the last seven days, today included.
class JournalWeekStats {
  const JournalWeekStats({
    required this.daysLogged,
    required this.averageSleep,
    required this.topMood,
  });

  factory JournalWeekStats.of(
    Map<DateTime, List<JournalEntry>> byDay,
    DateTime today,
  ) {
    final week = <JournalEntry>[
      for (var i = 0; i < 7; i++) ...?byDay[addDays(today, -i)]?.take(1),
    ];
    final counts = <JournalMood, int>{};
    for (final entry in week) {
      final mood = entry.moodKind;
      if (mood != null) counts[mood] = (counts[mood] ?? 0) + 1;
    }
    JournalMood? top;
    for (final mood in JournalMood.values) {
      final n = counts[mood] ?? 0;
      if (n > 0 && (top == null || n > counts[top]!)) top = mood;
    }
    return JournalWeekStats(
      daysLogged: week.length,
      averageSleep: week.isEmpty
          ? null
          : week.fold<double>(0, (sum, e) => sum + e.sleepHours) / week.length,
      topMood: top,
    );
  }

  final int daysLogged;
  final double? averageSleep;
  final JournalMood? topMood;
}

/// "기록": today's entry, the last seven days, a month of moods and the
/// recent entries. Writing and changing an entry happen in a sheet.
class JournalPage extends ConsumerStatefulWidget {
  const JournalPage({super.key});

  static Route<void> route() {
    return MaterialPageRoute<void>(builder: (_) => const JournalPage());
  }

  @override
  ConsumerState<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends ConsumerState<JournalPage> {
  DateTime? _selected;
  DateTime? _month;

  void _write(DateTime day, {JournalEntry? existing, JournalMood? mood}) {
    showJournalEntrySheet(context, day: day, existing: existing, mood: mood);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final today = ref.watch(logicalTodayProvider);
    final dayStart = ref.watch(dayStartHourProvider);
    final entriesAsync = ref.watch(journalEntriesProvider);
    final entries = entriesAsync.asData?.value ?? const <JournalEntry>[];
    final byDay = journalEntriesByDay(entries, dayStart);
    final todayEntry = byDay[today]?.first;
    final selected = _selected ?? today;
    final month = _month ?? DateTime(today.year, today.month);
    final monthCount = byDay.keys
        .where((d) => d.year == today.year && d.month == today.month)
        .length;
    final stats = JournalWeekStats.of(byDay, today);
    final isPremium = ref.watch(
      premiumStatusProvider.select((s) => s.isPremium),
    );
    final buddyEnabled = ref.watch(communityAndBuddyEnabledProvider);
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: c.background,
      appBar: canPop
          ? AppBar(backgroundColor: c.background, scrolledUnderElevation: 0)
          : null,
      floatingActionButton: FloatingActionButton(
        key: const Key('journal-fab'),
        tooltip: l10n.tr('life_journal_write'),
        onPressed: () => _write(today, existing: todayEntry),
        child: const Icon(Icons.edit_rounded),
      ),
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
              overline: l10n.tr('life_journal_overline', {
                'month': l10n.tr('life_journal_month_short', {
                  'month': '${today.month}',
                }),
                'count': '$monthCount',
              }),
              title: l10n.tr('life_tab_record'),
            ),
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
            else
              _TodayCard(
                entry: todayEntry,
                onMood: (mood) => _write(today, mood: mood),
                onEdit: () => _write(today, existing: todayEntry),
              ),
            LifeSectionLabel(l10n.tr('life_journal_section_week')),
            _WeekStatsCard(stats: stats),
            LifeSectionLabel(l10n.tr('life_journal_section_month')),
            LifeCard(
              key: const Key('journal-calendar-card'),
              child: JournalMonthGrid(
                month: month,
                today: today,
                selected: selected,
                byDay: byDay,
                onSelect: (day) => setState(() => _selected = day),
                onMonthChanged: (m) => setState(() => _month = m),
              ),
            ),
            const SizedBox(height: 10),
            _DayDetailCard(
              day: selected,
              entry: byDay[selected]?.first,
              onWrite: () => _write(selected, existing: byDay[selected]?.first),
            ),
            if (buddyEnabled) ...[
              const SizedBox(height: 10),
              _BuddyCard(entries: entries),
            ],
            LifeSectionLabel(l10n.tr('life_journal_section_recent')),
            if (entries.isEmpty)
              LifeCard(
                child: Text(
                  l10n.tr('life_journal_empty'),
                  style: TextStyle(color: c.mute),
                ),
              )
            else
              LifeList(
                children: [
                  for (final entry in entries.take(14))
                    _EntryRow(
                      entry: entry,
                      day: journalDay(entry.date, dayStart),
                      onTap: () => _write(
                        journalDay(entry.date, dayStart),
                        existing: entry,
                      ),
                    ),
                ],
              ),
            if (!isPremium)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, LifeSpace.sm, 4, 0),
                child: Text(
                  l10n.tr('life_journal_free_plan'),
                  style: TextStyle(fontSize: LifeText.caption, color: c.mute),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Today's entry, or the six moods to start one with a tap.
class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.entry,
    required this.onMood,
    required this.onEdit,
  });

  final JournalEntry? entry;
  final ValueChanged<JournalMood> onMood;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final entry = this.entry;
    if (entry == null) {
      return LifeCard(
        key: const Key('journal-today-empty'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.tr('life_today_journal_prompt'),
              style: const TextStyle(
                fontSize: LifeText.body,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              l10n.tr('life_journal_today_hint'),
              style: TextStyle(color: c.mute, fontSize: LifeText.label),
            ),
            const SizedBox(height: LifeSpace.md),
            MoodPicker(selected: null, onSelected: onMood),
          ],
        ),
      );
    }
    final note = entry.notes?.trim();
    return LifeCard(
      key: const Key('journal-today-done'),
      color: c.soft,
      onTap: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(moodEmoji(entry.mood), style: const TextStyle(fontSize: 30)),
              const SizedBox(width: LifeSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.tr('life_journal_today_done', {
                        'mood': moodLabel(l10n, entry.mood),
                      }),
                      style: const TextStyle(
                        fontSize: LifeText.body,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _facts(l10n, entry),
                      style: TextStyle(color: c.mute, fontSize: LifeText.label),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onEdit,
                child: Text(l10n.tr('life_journal_edit')),
              ),
            ],
          ),
          if (note != null && note.isNotEmpty) ...[
            const SizedBox(height: LifeSpace.md),
            Text(note, style: TextStyle(color: c.ink, height: 1.45)),
          ],
        ],
      ),
    );
  }
}

/// "잠 7시간 · 에너지 보통".
String _facts(AppLocalizations l10n, JournalEntry entry) {
  final energy = entry.energyLevel?.trim();
  return [
    l10n.tr('life_today_journal_sleep', {'hours': hoursText(entry.sleepHours)}),
    if (energy != null && energy.isNotEmpty)
      l10n.tr('life_journal_energy_value', {
        'energy': energyLabel(l10n, energy),
      }),
  ].join(' · ');
}

class _WeekStatsCard extends StatelessWidget {
  const _WeekStatsCard({required this.stats});

  final JournalWeekStats stats;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final top = stats.topMood;
    final sleep = stats.averageSleep;
    return Row(
      children: [
        Expanded(
          child: _Stat(
            value: '${stats.daysLogged}/7',
            label: l10n.tr('life_journal_stat_days'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Stat(
            value: sleep == null
                ? '–'
                : l10n.tr('life_journal_hours', {
                    'hours': hoursText((sleep * 2).round() / 2),
                  }),
            label: l10n.tr('life_journal_stat_sleep'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Stat(
            value: top == null ? '–' : '${top.emoji} ${l10n.tr(top.labelKey)}',
            label: l10n.tr('life_journal_stat_mood'),
            small: top != null,
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.small = false});

  final String value;
  final String label;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return LifeCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 30,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: small ? LifeText.body : 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: small ? 0 : -0.5,
                    color: c.ink,
                  ),
                ),
              ),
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

/// Month grid with each written day's mood. Monday first, like the routine
/// calendar. Days after today can't be picked.
class JournalMonthGrid extends StatelessWidget {
  const JournalMonthGrid({
    super.key,
    required this.month,
    required this.today,
    required this.selected,
    required this.byDay,
    required this.onSelect,
    required this.onMonthChanged,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selected;
  final Map<DateTime, List<JournalEntry>> byDay;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<DateTime> onMonthChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final first = DateTime(month.year, month.month);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday - 1;
    final thisMonth = DateTime(today.year, today.month);
    final earliest = DateTime(today.year - 1, today.month);
    final canGoBack = first.isAfter(earliest);
    final canGoForward = first.isBefore(thisMonth);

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
          children: [
            for (var d = 1; d <= 7; d++)
              Center(
                child: Text(
                  weekdayShort(l10n, d),
                  style: TextStyle(fontSize: LifeText.tiny, color: c.mute),
                ),
              ),
            for (var i = 0; i < lead; i++) const SizedBox.shrink(),
            for (var d = 1; d <= daysInMonth; d++)
              _MoodDayCell(
                day: DateTime(month.year, month.month, d),
                entry: byDay[DateTime(month.year, month.month, d)]?.first,
                isToday: DateTime(month.year, month.month, d) == today,
                isSelected: DateTime(month.year, month.month, d) == selected,
                isFuture: DateTime(month.year, month.month, d).isAfter(today),
                onTap: onSelect,
              ),
          ],
        ),
      ],
    );
  }
}

class _MoodDayCell extends StatelessWidget {
  const _MoodDayCell({
    required this.day,
    required this.entry,
    required this.isToday,
    required this.isSelected,
    required this.isFuture,
    required this.onTap,
  });

  final DateTime day;
  final JournalEntry? entry;
  final bool isToday;
  final bool isSelected;
  final bool isFuture;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final entry = this.entry;
    final key = DateFormat('yyyy-MM-dd').format(day);
    final label = entry == null
        ? l10n.tr('life_journal_day_empty_semantics', {
            'date': monthDayText(l10n, day),
          })
        : l10n.tr('life_journal_day_semantics', {
            'date': monthDayText(l10n, day),
            'mood': moodLabel(l10n, entry.mood),
          });
    final Color fill = isSelected
        ? c.primary
        : entry != null
        ? c.soft
        : Colors.transparent;
    final Color text = isSelected
        ? c.onPrimary
        : isFuture
        ? c.mute.withValues(alpha: 0.5)
        : c.ink;

    return Semantics(
      button: !isFuture,
      selected: isSelected,
      label: label,
      excludeSemantics: true,
      child: Material(
        key: ValueKey('journal-calendar-day-$key'),
        color: fill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: isToday && !isSelected
              ? BorderSide(color: c.primary, width: 1.5)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: isFuture ? null : () => onTap(day),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (entry != null)
                Text(
                  moodEmoji(entry.mood),
                  style: const TextStyle(fontSize: 15, height: 1.1),
                ),
              Text(
                '${day.day}',
                style: TextStyle(
                  fontSize: entry != null ? LifeText.tiny : LifeText.label,
                  fontWeight: isToday || isSelected
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The entry for the day picked in the calendar, or a way to write one.
class _DayDetailCard extends StatelessWidget {
  const _DayDetailCard({
    required this.day,
    required this.entry,
    required this.onWrite,
  });

  final DateTime day;
  final JournalEntry? entry;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final entry = this.entry;
    if (entry == null) {
      return LifeCard(
        key: const Key('journal-detail-card-empty'),
        child: Row(
          children: [
            Expanded(
              child: Text(
                l10n.tr('life_journal_no_entry_day', {
                  'date': fullDayText(l10n, day),
                }),
                style: TextStyle(color: c.mute),
              ),
            ),
            TextButton(
              onPressed: onWrite,
              child: Text(l10n.tr('life_journal_write_for_day')),
            ),
          ],
        ),
      );
    }
    final note = entry.notes?.trim();
    return LifeCard(
      key: const Key('journal-detail-card'),
      onTap: onWrite,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            fullDayText(l10n, day),
            style: TextStyle(
              color: c.mute,
              fontSize: LifeText.caption,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(moodEmoji(entry.mood), style: const TextStyle(fontSize: 22)),
              const SizedBox(width: LifeSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      moodLabel(l10n, entry.mood),
                      style: const TextStyle(
                        fontSize: LifeText.body,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _facts(l10n, entry),
                      style: TextStyle(
                        color: c.mute,
                        fontSize: LifeText.caption,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (note != null && note.isNotEmpty) ...[
            const SizedBox(height: LifeSpace.sm),
            Text(note, style: const TextStyle(height: 1.45)),
          ],
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.entry,
    required this.day,
    required this.onTap,
  });

  final JournalEntry entry;
  final DateTime day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final note = entry.notes?.trim();
    return InkWell(
      key: ValueKey('journal-entry-${entry.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: LifeSpace.lg,
          vertical: 12,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.faint,
                borderRadius: BorderRadius.circular(LifeRadius.button),
              ),
              child: Text(
                moodEmoji(entry.mood),
                style: const TextStyle(fontSize: 20),
              ),
            ),
            const SizedBox(width: LifeSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${fullDayText(l10n, day)} · ${moodLabel(l10n, entry.mood)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    note != null && note.isNotEmpty
                        ? note
                        : _facts(l10n, entry),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.mute, fontSize: LifeText.caption),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.mute),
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
