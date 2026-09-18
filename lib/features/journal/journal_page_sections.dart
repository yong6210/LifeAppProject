part of 'journal_page.dart';

class _DatePickerField extends StatelessWidget {
  const _DatePickerField({required this.initialDate, required this.onChanged});

  final DateTime initialDate;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final controller = TextEditingController(
      text: DateFormat.yMMMMd().format(initialDate),
    );

    return TextFormField(
      controller: controller,
      readOnly: true,
      decoration: InputDecoration(
        labelText: context.l10n.tr('journal_entry_date_label'),
        border: const OutlineInputBorder(),
      ),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: initialDate,
          firstDate: DateTime(2020),
          lastDate: DateTime.now().add(const Duration(days: 1)),
        );
        if (picked != null) {
          onChanged(picked);
        }
      },
    );
  }
}

class _MoodChipSelector extends StatelessWidget {
  const _MoodChipSelector({required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return FormField<String>(
      initialValue: value,
      validator: (selection) =>
          selection == null ? l10n.tr('journal_mood_required') : null,
      builder: (state) {
        if (state.value != value) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (state.mounted) {
              state.didChange(value);
            }
          });
        }
        final current = JournalMoodCodec.normalize(value ?? state.value);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.tr('journal_mood_title'),
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final option in JournalMoodCodec.ordered)
                  ChoiceChip(
                    label: Text(_moodLabel(option, l10n)),
                    selected: current == option,
                    onSelected: (selected) {
                      final next = selected ? option : null;
                      state.didChange(next);
                      onChanged(next);
                    },
                  ),
              ],
            ),
            if (state.hasError)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  state.errorText!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _EnergySelector extends StatelessWidget {
  const _EnergySelector({required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: context.l10n.tr('journal_energy_level_label'),
        border: const OutlineInputBorder(),
      ),
      items: [
        DropdownMenuItem(
          value: 'Low',
          child: Text(context.l10n.tr('journal_energy_low')),
        ),
        DropdownMenuItem(
          value: 'Balanced',
          child: Text(context.l10n.tr('journal_energy_balanced')),
        ),
        DropdownMenuItem(
          value: 'Energetic',
          child: Text(context.l10n.tr('journal_energy_energetic')),
        ),
      ],
      onChanged: onChanged,
    );
  }
}

class _TimelineSection extends StatelessWidget {
  const _TimelineSection({
    required this.entries,
    required this.onRemove,
    required this.onSelect,
  });

  final AsyncValue<List<JournalEntry>> entries;
  final ValueChanged<JournalEntry> onRemove;
  final ValueChanged<JournalEntry> onSelect;

  @override
  Widget build(BuildContext context) {
    return entries.when(
      data: (items) {
        if (items.isEmpty) {
          return AppFeedbackCard(
            icon: Icons.history_toggle_off_rounded,
            message: context.l10n.tr('journal_timeline_empty'),
            backgroundColor: AppTheme.brandSecondary.withValues(alpha: 0.16),
            foregroundColor: Theme.of(context).colorScheme.onSurface,
          );
        }
        return Column(
          children: [
            for (var index = 0; index < items.length; index++)
              _TimelineEntry(
                entry: items[index],
                isFirst: index == 0,
                isLast: index == items.length - 1,
                onTap: () => onSelect(items[index]),
                onRemove: () => onRemove(items[index]),
              ),
          ],
        );
      },
      error: (error, _) => AppFeedbackCard(
        icon: Icons.error_outline_rounded,
        message: context.l10n.tr('journal_timeline_error'),
        backgroundColor: Theme.of(context)
            .colorScheme
            .errorContainer
            .withValues(alpha: 0.38),
        foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
      ),
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _JournalCalendar extends StatelessWidget {
  const _JournalCalendar({
    required this.entries,
    required this.selectedDate,
    required this.visibleMonth,
    required this.onMonthChanged,
    required this.onDateSelected,
  });

  final AsyncValue<List<JournalEntry>> entries;
  final DateTime selectedDate;
  final DateTime visibleMonth;
  final ValueChanged<int> onMonthChanged;
  final ValueChanged<DateTime> onDateSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 380;
        final horizontalPadding = isCompact ? 12.0 : 16.0;
        final gridSpacing = isCompact ? 4.0 : 8.0;
        final dayCellAspectRatio = isCompact ? 0.68 : 0.78;
        return GlassCard(
          key: const Key('journal-calendar-card'),
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            20,
            horizontalPadding,
            12,
          ),
          child: entries.when(
            loading: () => const SizedBox(
              height: 240,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppFeedbackCard(
                  icon: Icons.event_busy,
                  message: l10n.tr('journal_calendar_error'),
                  padding: const EdgeInsets.all(16),
                  borderRadius: 16,
                  backgroundColor:
                      theme.colorScheme.errorContainer.withValues(alpha: 0.38),
                  foregroundColor: theme.colorScheme.onErrorContainer,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => onMonthChanged(0),
                  child: Text(l10n.tr('common_retry')),
                ),
              ],
            ),
            data: (items) {
              final entryMap = <DateTime, JournalEntry>{
                for (final entry in items)
                  DateUtils.dateOnly(entry.date): entry,
              };
              final today = DateUtils.dateOnly(DateTime.now());
              final earliestEntry = entryMap.keys.isEmpty
                  ? today
                  : entryMap.keys.reduce(
                      (value, element) =>
                          element.isBefore(value) ? element : value,
                    );
              final startOfEarliest = DateTime(
                earliestEntry.year,
                earliestEntry.month,
              );
              final startOfToday = DateTime(today.year, today.month);

              final canGoPrev =
                  _compareMonth(visibleMonth, startOfEarliest) > 0;
              final canGoNext = _compareMonth(visibleMonth, startOfToday) < 0;
              final monthLabel = DateFormat.yMMMM().format(visibleMonth);
              final days = _buildCalendarDays(visibleMonth);

              return Column(
                children: [
                  Row(
                    children: [
                      Text(
                        monthLabel,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: l10n.tr('journal_calendar_prev_month'),
                        onPressed: canGoPrev ? () => onMonthChanged(-1) : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      IconButton(
                        tooltip: l10n.tr('journal_calendar_next_month'),
                        onPressed: canGoNext ? () => onMonthChanged(1) : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _CalendarWeekdayLabel(
                        l10n.tr('journal_weekday_sun'),
                        compact: isCompact,
                      ),
                      _CalendarWeekdayLabel(
                        l10n.tr('journal_weekday_mon'),
                        compact: isCompact,
                      ),
                      _CalendarWeekdayLabel(
                        l10n.tr('journal_weekday_tue'),
                        compact: isCompact,
                      ),
                      _CalendarWeekdayLabel(
                        l10n.tr('journal_weekday_wed'),
                        compact: isCompact,
                      ),
                      _CalendarWeekdayLabel(
                        l10n.tr('journal_weekday_thu'),
                        compact: isCompact,
                      ),
                      _CalendarWeekdayLabel(
                        l10n.tr('journal_weekday_fri'),
                        compact: isCompact,
                      ),
                      _CalendarWeekdayLabel(
                        l10n.tr('journal_weekday_sat'),
                        compact: isCompact,
                      ),
                    ],
                  ),
                  SizedBox(height: isCompact ? 6 : 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: days.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: gridSpacing,
                      crossAxisSpacing: gridSpacing,
                      childAspectRatio: dayCellAspectRatio,
                    ),
                    itemBuilder: (context, index) {
                      final day = days[index];
                      final normalized = DateUtils.dateOnly(day);
                      final entry = entryMap[normalized];
                      final isCurrentMonth = day.month == visibleMonth.month;
                      final isSelected = DateUtils.isSameDay(
                        normalized,
                        selectedDate,
                      );
                      final isToday = DateUtils.isSameDay(normalized, today);
                      final isFuture = normalized.isAfter(today);
                      final cellKey =
                          DateFormat('yyyy-MM-dd').format(normalized);

                      final backgroundColor = isSelected
                          ? theme.colorScheme.primary.withValues(alpha: 0.15)
                          : Colors.transparent;
                      final borderColor = isSelected
                          ? theme.colorScheme.primary
                          : Colors.transparent;
                      final baseTextColor = isCurrentMonth
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.onSurface.withValues(alpha: 0.4);
                      final textColor = isFuture
                          ? baseTextColor.withValues(alpha: 0.35)
                          : baseTextColor;

                      Color? dotColor;
                      String? dotEmoji;
                      if (entry != null) {
                        dotColor = _colorForMood(entry.mood, theme);
                        dotEmoji = _emojiForMood(entry.mood);
                      }

                      return Tooltip(
                        message: entry != null
                            ? _moodLabel(entry.mood, l10n)
                            : l10n.tr('journal_calendar_no_entry'),
                        triggerMode: entry != null
                            ? TooltipTriggerMode.longPress
                            : TooltipTriggerMode.tap,
                        child: InkWell(
                          key: ValueKey('journal-calendar-day-$cellKey'),
                          onTap: isFuture ? null : () => onDateSelected(day),
                          borderRadius: BorderRadius.circular(12),
                          child: Ink(
                            decoration: BoxDecoration(
                              color: backgroundColor,
                              borderRadius: BorderRadius.circular(12),
                              border:
                                  Border.all(color: borderColor, width: 1.4),
                            ),
                            padding: EdgeInsets.symmetric(
                              vertical: isCompact ? 4 : 6,
                              horizontal: isCompact ? 2 : 4,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${day.day}',
                                  style: (isCompact
                                          ? theme.textTheme.bodySmall
                                          : theme.textTheme.bodyMedium)
                                      ?.copyWith(
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: textColor,
                                  ),
                                ),
                                SizedBox(height: isCompact ? 4 : 6),
                                if (entry != null)
                                  _MoodDot(
                                    color: dotColor!,
                                    emoji: dotEmoji,
                                    size: isCompact ? 18 : 24,
                                  )
                                else if (isToday)
                                  _MoodDot(
                                    color: theme.colorScheme.primary,
                                    emoji: '•',
                                    opacity: 0.3,
                                    size: isCompact ? 18 : 24,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  static List<DateTime> _buildCalendarDays(DateTime month) {
    final firstOfMonth = DateTime(month.year, month.month, 1);
    final weekdayFromSunday = firstOfMonth.weekday % 7;
    final start = firstOfMonth.subtract(Duration(days: weekdayFromSunday));
    return List<DateTime>.generate(
      42,
      (index) => DateTime(start.year, start.month, start.day + index),
    );
  }

  static int _compareMonth(DateTime a, DateTime b) {
    if (a.year == b.year && a.month == b.month) return 0;
    if (a.year > b.year || (a.year == b.year && a.month > b.month)) {
      return 1;
    }
    return -1;
  }
}

class _CalendarWeekdayLabel extends StatelessWidget {
  const _CalendarWeekdayLabel(this.label, {this.compact = false});

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Text(
        label,
        textAlign: TextAlign.center,
        style:
            (compact ? theme.textTheme.labelSmall : theme.textTheme.bodySmall)
                ?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _MoodDot extends StatelessWidget {
  const _MoodDot({
    required this.color,
    this.emoji,
    this.opacity = 1,
    this.size = 24,
  });

  final Color color;
  final String? emoji;
  final double opacity;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: opacity),
      ),
      alignment: Alignment.center,
      child: emoji != null
          ? Text(
              emoji!,
              style: TextStyle(fontSize: size <= 18 ? 10 : 13),
            )
          : null,
    );
  }
}

class _EntryDetailCard extends StatelessWidget {
  const _EntryDetailCard({
    required this.selectedDate,
    required this.entry,
    required this.onWriteEntry,
  });

  final DateTime selectedDate;
  final JournalEntry? entry;
  final VoidCallback onWriteEntry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final dateLabel = DateFormat.yMMMMd().format(selectedDate);
    if (entry == null) {
      return GlassCard(
        key: const Key('journal-detail-card-empty'),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              dateLabel,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            AppInfoBanner(
              icon: Icons.edit_note_rounded,
              message: l10n.tr('journal_detail_empty_message'),
              backgroundColor: AppTheme.brandSecondary.withValues(alpha: 0.16),
              foregroundColor: theme.colorScheme.onSurface,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onWriteEntry,
              child: Text(l10n.tr('journal_detail_write_entry')),
            ),
          ],
        ),
      );
    }

    final journalEntry = entry!;
    final moodColor = _colorForMood(journalEntry.mood, theme);
    final moodEmoji = _emojiForMood(journalEntry.mood);
    return GlassCard(
      key: const Key('journal-detail-card'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                dateLabel,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Chip(
                label: Text(_moodLabel(journalEntry.mood, l10n)),
                avatar: Text(moodEmoji),
                backgroundColor: moodColor.withValues(alpha: 0.12),
                labelStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: moodColor.darken(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            journalEntry.energyLevel != null
                ? l10n.tr('journal_detail_sleep_with_energy', {
                    'sleep': journalEntry.sleepHours.toStringAsFixed(1),
                    'energy': _energyLabel(journalEntry.energyLevel!, l10n) ??
                        journalEntry.energyLevel!,
                  })
                : l10n.tr('journal_detail_sleep_only', {
                    'sleep': journalEntry.sleepHours.toStringAsFixed(1),
                  }),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (journalEntry.notes != null && journalEntry.notes!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              journalEntry.notes!,
              key: const Key('journal-entry-note'),
              style: theme.textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: onWriteEntry,
            child: Text(l10n.tr('journal_detail_new_entry_for_date')),
          ),
        ],
      ),
    );
  }
}

class _JournalEntryDetailSheet extends StatelessWidget {
  const _JournalEntryDetailSheet({
    required this.entry,
    required this.comment,
    required this.suggestions,
    required this.onStartNewEntry,
  });

  final JournalEntry entry;
  final LifeBuddyComment? comment;
  final List<_RoutineSuggestion> suggestions;
  final VoidCallback onStartNewEntry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateLabel = DateFormat.yMMMMd().format(entry.date);
    final l10n = context.l10n;
    final sleepLabel = l10n.tr('journal_sleep_hours_short', {
      'hours': entry.sleepHours.toStringAsFixed(1),
    });
    final energyLabel = _energyLabel(entry.energyLevel, l10n);
    final notes = entry.notes?.trim();

    return FractionallySizedBox(
      heightFactor: 0.9,
      child: Container(
        key: const Key('journal-entry-detail-sheet'),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.3,
                ),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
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
                                dateLabel,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Chip(
                                label: Text(_moodLabel(entry.mood, l10n)),
                                avatar: Text(_emojiForMood(entry.mood)),
                                backgroundColor: theme.colorScheme.primary
                                    .withValues(alpha: 0.12),
                                labelStyle:
                                    theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.tr('common_close'),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _JournalStatChip(
                          icon: Icons.nightlight_round,
                          label: l10n.tr('journal_stat_sleep'),
                          value: sleepLabel,
                        ),
                        if (energyLabel != null)
                          _JournalStatChip(
                            icon: Icons.bolt_outlined,
                            label: l10n.tr('journal_stat_energy'),
                            value: energyLabel,
                          ),
                      ],
                    ),
                    if (notes != null && notes.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(notes, style: theme.textTheme.bodyLarge),
                    ],
                    if (comment != null) ...[
                      const SizedBox(height: 24),
                      GlassCard(
                        padding: const EdgeInsets.all(16),
                        borderRadius: 18,
                        gradient: LinearGradient(
                          colors: [
                            theme.colorScheme.secondaryContainer.withValues(
                              alpha: 0.58,
                            ),
                            theme.colorScheme.surface.withValues(alpha: 0.96),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.tr('journal_comment_title'),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              comment!.message,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    GlassCard(
                      padding: const EdgeInsets.all(16),
                      borderRadius: 18,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.tr('journal_suggestions_title'),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (final suggestion in suggestions)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(suggestion.icon),
                              title: Text(suggestion.title),
                              subtitle: Text(suggestion.description),
                              visualDensity: VisualDensity.compact,
                              onTap: () {
                                Navigator.of(context).pop();
                              },
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    GlassCard(
                      padding: const EdgeInsets.all(16),
                      borderRadius: 18,
                      gradient: LinearGradient(
                        colors: [
                          theme.colorScheme.surfaceContainerHighest.withValues(
                            alpha: 0.92,
                          ),
                          theme.colorScheme.surface.withValues(alpha: 0.98),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.tr('journal_premium_preview_title'),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.tr('journal_premium_preview_body'),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: onStartNewEntry,
                      icon: const Icon(Icons.edit_outlined),
                      label: Text(l10n.tr('journal_detail_new_entry_for_date')),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.tr('common_close')),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JournalStatChip extends StatelessWidget {
  const _JournalStatChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Text('$label · $value', style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _RoutineSuggestion {
  const _RoutineSuggestion({
    required this.title,
    required this.description,
    required this.icon,
  });

  final String title;
  final String description;
  final IconData icon;
}

class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({
    required this.entry,
    required this.isFirst,
    required this.isLast,
    required this.onTap,
    required this.onRemove,
  });

  final JournalEntry entry;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final moodColor = _colorForMood(entry.mood, theme);
    final dateLabel = DateFormat.yMMMMd().format(entry.date);

    return Padding(
      padding: EdgeInsets.only(top: isFirst ? 0 : 4, bottom: isLast ? 0 : 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: moodColor.withValues(alpha: 0.35),
                  border: Border.all(color: moodColor, width: 2),
                ),
                alignment: Alignment.center,
                child: Text(
                  _emojiForMood(entry.mood),
                  style: const TextStyle(fontSize: 10),
                ),
              ),
              if (!isLast)
                Container(
                  width: 2,
                  height: 86,
                  margin: const EdgeInsets.only(top: 4),
                  color: theme.colorScheme.outlineVariant,
                ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: GlassCard(
                key: ValueKey('timeline-entry-${entry.id}'),
                margin: EdgeInsets.zero,
                padding: const EdgeInsets.all(16),
                borderRadius: 18,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          dateLabel,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: l10n.tr('journal_delete_entry'),
                          icon: const Icon(Icons.delete_outline),
                          onPressed: onRemove,
                          color: theme.colorScheme.error,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Chip(
                          label: Text(_moodLabel(entry.mood, l10n)),
                          avatar: Text(_emojiForMood(entry.mood)),
                          backgroundColor: moodColor.withValues(alpha: 0.12),
                          labelStyle: theme.textTheme.bodyMedium?.copyWith(
                            color: moodColor.darken(),
                          ),
                        ),
                        if (entry.energyLevel != null)
                          Chip(
                            label: Text(
                              l10n.tr('journal_energy_chip_label', {
                                'energy':
                                    _energyLabel(entry.energyLevel!, l10n) ??
                                        entry.energyLevel!,
                              }),
                            ),
                            backgroundColor: theme
                                .colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.5),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.tr('journal_detail_sleep_only', {
                        'sleep': entry.sleepHours.toStringAsFixed(1),
                      }),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (entry.notes != null && entry.notes!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          entry.notes!,
                          style: theme.textTheme.bodyMedium,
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

Color _colorForMood(String mood, ThemeData theme) {
  switch (JournalMoodCodec.normalize(mood)) {
    case JournalMoodCodec.good:
      return theme.colorScheme.secondary;
    case JournalMoodCodec.proud:
      return const Color(0xFF6C63FF);
    case JournalMoodCodec.excited:
      return const Color(0xFF00BFA6);
    case JournalMoodCodec.tired:
      return const Color(0xFFF57C00);
    case JournalMoodCodec.drained:
      return const Color(0xFFEF5350);
    case JournalMoodCodec.worried:
      return const Color(0xFF8E24AA);
    default:
      return theme.colorScheme.primary;
  }
}

String _emojiForMood(String mood) {
  switch (JournalMoodCodec.normalize(mood)) {
    case JournalMoodCodec.good:
      return '😊';
    case JournalMoodCodec.proud:
      return '😌';
    case JournalMoodCodec.excited:
      return '✨';
    case JournalMoodCodec.tired:
      return '😴';
    case JournalMoodCodec.drained:
      return '🥱';
    case JournalMoodCodec.worried:
      return '😟';
    default:
      return '🙂';
  }
}

String _moodLabel(String mood, AppLocalizations l10n) {
  return switch (JournalMoodCodec.normalize(mood)) {
    JournalMoodCodec.good => l10n.tr('journal_mood_good'),
    JournalMoodCodec.proud => l10n.tr('journal_mood_proud'),
    JournalMoodCodec.excited => l10n.tr('journal_mood_excited'),
    JournalMoodCodec.tired => l10n.tr('journal_mood_tired'),
    JournalMoodCodec.drained => l10n.tr('journal_mood_drained'),
    JournalMoodCodec.worried => l10n.tr('journal_mood_worried'),
    _ => mood,
  };
}

String? _energyLabel(String? energy, AppLocalizations l10n) {
  if (energy == null || energy.trim().isEmpty) {
    return null;
  }
  return switch (energy.trim().toLowerCase()) {
    'low' => l10n.tr('journal_energy_low'),
    'balanced' => l10n.tr('journal_energy_balanced'),
    'energetic' => l10n.tr('journal_energy_energetic'),
    _ => energy,
  };
}

extension _MoodColorShade on Color {
  Color darken([double amount = 0.18]) {
    final hsl = HSLColor.fromColor(this);
    final lightness = (hsl.lightness - amount).clamp(0.0, 1.0);
    return hsl.withLightness(lightness).toColor();
  }
}

class _MonthlyRecapCard extends StatelessWidget {
  const _MonthlyRecapCard({required this.summary});

  final AsyncValue<JournalSummary?> summary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return summary.when(
      data: (value) {
        if (value == null) {
          return const _EmptyRecapMessage();
        }
        final buffer = StringBuffer();
        final averageSleep = value.averageSleepHours.toStringAsFixed(1);
        final streakLine = value.streakDays > 1
            ? l10n.tr('journal_recap_streak_days', {
                'days': '${value.streakDays}',
              })
            : l10n.tr('journal_recap_streak_start');
        final moodLine = value.commonMood != null
            ? l10n.tr('journal_recap_common_mood', {
                'mood': _moodLabel(value.commonMood!, l10n),
              })
            : l10n.tr('journal_recap_common_mood_empty');
        final energyLine = value.dominantEnergy != null
            ? l10n.tr('journal_recap_dominant_energy', {
                'energy': _energyLabel(value.dominantEnergy!, l10n) ??
                    value.dominantEnergy!,
              })
            : l10n.tr('journal_recap_dominant_energy_empty');
        final lastEntryDate = DateFormat.yMMMMd().format(
          value.latestEntry.date,
        );
        buffer
          ..writeln(l10n.tr('journal_recap_average_sleep', {
            'hours': averageSleep,
          }))
          ..writeln(
            l10n.tr('journal_recap_weekly_entries', {
              'days': '${value.entriesThisWeek}',
              'date': lastEntryDate,
            }),
          )
          ..writeln(streakLine)
          ..writeln(moodLine)
          ..writeln(energyLine);

        return GlassCard(
          padding: const EdgeInsets.all(20),
          borderRadius: 16,
          gradient: LinearGradient(
            colors: [
              Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest
                  .withValues(alpha: 0.56),
              Theme.of(context).colorScheme.surface.withValues(alpha: 0.96),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.tr('journal_recap_title'),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              Text(
                buffer.toString().trim(),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.tr('journal_recap_free_plan_note'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        );
      },
      error: (error, _) => const _EmptyRecapMessage(),
      loading: () => const _EmptyRecapMessage(isLoading: true),
    );
  }
}

class _BuddyCommentCard extends StatelessWidget {
  const _BuddyCommentCard({required this.comment});

  final AsyncValue<LifeBuddyComment?> comment;

  @override
  Widget build(BuildContext context) {
    return comment.when(
      data: (value) {
        if (value == null) {
          return const SizedBox.shrink();
        }
        return GlassCard(
          padding: const EdgeInsets.all(20),
          borderRadius: 18,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _BuddyAvatar(emoji: '✨'),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  value.message,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        );
      },
      error: (error, _) => const SizedBox.shrink(),
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: LinearProgressIndicator(),
      ),
    );
  }
}

class _BuddyAvatar extends StatelessWidget {
  const _BuddyAvatar({required this.emoji});

  final String emoji;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: 0.85),
            color.withValues(alpha: 0.55),
          ],
        ),
      ),
      alignment: Alignment.center,
      child: Text(emoji, style: const TextStyle(fontSize: 28)),
    );
  }
}

class _EmptyRecapMessage extends StatelessWidget {
  const _EmptyRecapMessage({this.isLoading = false});

  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: LinearProgressIndicator(),
      );
    }
    return AppFeedbackCard(
      icon: Icons.auto_awesome_outlined,
      message: context.l10n.tr('journal_recap_empty'),
      padding: const EdgeInsets.all(20),
      borderRadius: 16,
      backgroundColor: AppTheme.brandSecondary.withValues(alpha: 0.16),
      foregroundColor: Theme.of(context).colorScheme.onSurface,
    );
  }
}
