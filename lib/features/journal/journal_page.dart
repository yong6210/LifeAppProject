import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/journal_providers.dart';
import 'package:life_app/services/journal/journal_mood_codec.dart';
import 'package:life_app/services/journal/life_buddy_comment_service.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';

part 'journal_page_sections.dart';

/// Stage 0 journal page with 30-day retention and monthly recap.
class JournalPage extends ConsumerStatefulWidget {
  const JournalPage({super.key});

  static Route<void> route() {
    return MaterialPageRoute<void>(builder: (_) => const JournalPage());
  }

  @override
  ConsumerState<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends ConsumerState<JournalPage> {
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();
  double _sleepHours = 7;
  String? _energyLevel;
  DateTime _entryDate = DateTime.now();
  DateTime _selectedDate = DateUtils.dateOnly(DateTime.now());
  DateTime _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month);
  String? _selectedMood;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final entriesAsync = ref.watch(journalEntriesProvider);
    final summaryAsync = ref.watch(journalSummaryProvider);
    final commentAsync = ref.watch(journalBuddyCommentProvider);
    final entries = entriesAsync.asData?.value ?? const <JournalEntry>[];
    final entryMap = <DateTime, JournalEntry>{
      for (final entry in entries) DateUtils.dateOnly(entry.date): entry,
    };
    final fallbackDate = entries.isNotEmpty
        ? DateUtils.dateOnly(entries.first.date)
        : _selectedDate;
    final effectiveDate =
        entryMap.containsKey(_selectedDate) ? _selectedDate : fallbackDate;
    final selectedEntry = entryMap[effectiveDate];

    final theme = Theme.of(context);

    return Scaffold(
      body: AppPageFrame(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.book_outlined,
                      color: theme.colorScheme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.tr('journal_title'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    _JournalCalendar(
                      entries: entriesAsync,
                      selectedDate: effectiveDate,
                      visibleMonth: _visibleMonth,
                      onMonthChanged: _changeMonth,
                      onDateSelected: _handleDateSelected,
                    ),
                    const SizedBox(height: 16),
                    _EntryDetailCard(
                      selectedDate: effectiveDate,
                      entry: selectedEntry,
                      onWriteEntry: () => _prefillEntryForDate(effectiveDate),
                    ),
                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 16),
                    _DatePickerField(
                      initialDate: _entryDate,
                      onChanged: (value) => setState(() => _entryDate = value),
                    ),
                    const SizedBox(height: 12),
                    _MoodChipSelector(
                      value: _selectedMood,
                      onChanged: (value) =>
                          setState(() => _selectedMood = value),
                    ),
                    const SizedBox(height: 12),
                    _EnergySelector(
                      value: _energyLevel,
                      onChanged: (value) =>
                          setState(() => _energyLevel = value),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.tr('journal_sleep_hours_label', {
                        'hours': _sleepHours.toStringAsFixed(1),
                      }),
                    ),
                    Slider(
                      min: 0,
                      max: 12,
                      divisions: 24,
                      value: _sleepHours,
                      label: _sleepHours.toStringAsFixed(1),
                      onChanged: (value) => setState(() => _sleepHours = value),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _notesController,
                      minLines: 3,
                      maxLines: 6,
                      maxLength: 1000,
                      decoration: InputDecoration(
                        labelText: l10n.tr('journal_notes_label'),
                        border: const OutlineInputBorder(),
                        hintText: l10n.tr('journal_notes_hint'),
                        helperText: l10n.tr('journal_notes_helper'),
                      ),
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _submit,
                      child: Text(l10n.tr('journal_add_entry')),
                    ),
                    const SizedBox(height: 24),
                    _MonthlyRecapCard(summary: summaryAsync),
                    const SizedBox(height: 16),
                    _BuddyCommentCard(comment: commentAsync),
                    const SizedBox(height: 24),
                    const Divider(),
                    Text(
                      l10n.tr('journal_timeline_title'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    _TimelineSection(
                      entries: entriesAsync,
                      onRemove: (entry) => ref
                          .read(journalEntriesProvider.notifier)
                          .deleteEntry(entry),
                      onSelect: (entry) => _handleTimelineTap(entry, entries),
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final entry = JournalEntry(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      date: _entryDate,
      mood: _selectedMood!,
      sleepHours: _sleepHours,
      energyLevel: _energyLevel,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
    );

    await ref.read(journalEntriesProvider.notifier).addEntry(entry);
    if (!mounted) return;

    setState(() {
      _notesController.clear();
      _sleepHours = 7;
      _energyLevel = null;
      _entryDate = DateTime.now();
      _selectedDate = DateUtils.dateOnly(entry.date);
      _visibleMonth = DateTime(entry.date.year, entry.date.month);
      _selectedMood = null;
    });
    _showJournalMessageSnackbar(
        context, context.l10n.tr('journal_entry_saved'));
  }

  void _changeMonth(int offset) {
    setState(() {
      _visibleMonth = DateTime(
        _visibleMonth.year,
        _visibleMonth.month + offset,
      );
    });
  }

  void _handleDateSelected(DateTime date) {
    final normalized = DateUtils.dateOnly(date);
    setState(() {
      _selectedDate = normalized;
      _visibleMonth = DateTime(normalized.year, normalized.month);
      _entryDate = DateTime(normalized.year, normalized.month, normalized.day);
    });
  }

  void _handleTimelineTap(JournalEntry entry, List<JournalEntry> allEntries) {
    _handleDateSelected(entry.date);
    const engine = LifeBuddyCommentEngine();
    final comment = engine.generate(allEntries, tr: context.l10n.tr);
    final suggestions = _suggestionsForEntry(entry, context.l10n);
    _showEntryDetailSheet(entry, comment, suggestions);
  }

  Future<void> _showEntryDetailSheet(
    JournalEntry entry,
    LifeBuddyComment? comment,
    List<_RoutineSuggestion> suggestions,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _JournalEntryDetailSheet(
        entry: entry,
        comment: comment,
        suggestions: suggestions,
        onStartNewEntry: () {
          Navigator.of(context).pop();
          _prefillEntryForDate(entry.date);
        },
      ),
    );
  }

  List<_RoutineSuggestion> _suggestionsForEntry(
    JournalEntry entry,
    AppLocalizations l10n,
  ) {
    final mood = JournalMoodCodec.normalize(entry.mood);
    final energy = entry.energyLevel?.toLowerCase() ?? '';
    final notes = entry.notes?.toLowerCase() ?? '';
    final suggestions = <_RoutineSuggestion>[];

    void addSuggestion({
      required String title,
      required String description,
      required IconData icon,
    }) {
      suggestions.add(
        _RoutineSuggestion(title: title, description: description, icon: icon),
      );
    }

    if (mood == JournalMoodCodec.drained || energy.contains('low')) {
      addSuggestion(
        title: l10n.tr('journal_suggestion_morning_stretch_title'),
        description: l10n.tr('journal_suggestion_morning_stretch_description'),
        icon: Icons.self_improvement_outlined,
      );
    }

    if (mood == JournalMoodCodec.tired || entry.sleepHours < 6) {
      addSuggestion(
        title: l10n.tr('journal_suggestion_deep_relax_title'),
        description: l10n.tr('journal_suggestion_deep_relax_description'),
        icon: Icons.bedtime_outlined,
      );
    }

    if (mood == JournalMoodCodec.worried || notes.contains('걱정')) {
      addSuggestion(
        title: l10n.tr('journal_suggestion_breathing_title'),
        description: l10n.tr('journal_suggestion_breathing_description'),
        icon: Icons.spa_outlined,
      );
    }

    if (notes.contains('야근') || notes.contains('overtime')) {
      addSuggestion(
        title: l10n.tr('journal_suggestion_recovery_title'),
        description: l10n.tr('journal_suggestion_recovery_description'),
        icon: Icons.nightlight_round,
      );
    }

    if (suggestions.isEmpty) {
      addSuggestion(
        title: l10n.tr('journal_suggestion_reflect_title'),
        description: l10n.tr('journal_suggestion_reflect_description'),
        icon: Icons.note_alt_outlined,
      );
    }

    return suggestions;
  }

  void _prefillEntryForDate(DateTime date) {
    setState(() {
      _entryDate = DateTime(date.year, date.month, date.day);
      _selectedDate = DateUtils.dateOnly(date);
    });
  }
}

void _showJournalMessageSnackbar(BuildContext context, String message) {
  showAppMessageSnackBar(context, message);
}
