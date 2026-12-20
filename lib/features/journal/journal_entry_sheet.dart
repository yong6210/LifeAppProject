import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/design/life_widgets.dart';
import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/features/journal/journal_labels.dart';
import 'package:life_app/features/routines/routine_labels.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/journal_providers.dart';
import 'package:life_app/services/schedule/logical_day.dart';

/// Opens the sheet to write the entry for [day], or to change [existing].
/// [mood] preselects a mood, for example one tapped on the Record screen.
Future<void> showJournalEntrySheet(
  BuildContext context, {
  required DateTime day,
  JournalEntry? existing,
  JournalMood? mood,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) =>
        JournalEntrySheet(day: day, existing: existing, initialMood: mood),
  );
}

/// One day's entry: a mood (required), hours of sleep, energy and a note.
class JournalEntrySheet extends ConsumerStatefulWidget {
  const JournalEntrySheet({
    super.key,
    required this.day,
    this.existing,
    this.initialMood,
  });

  final DateTime day;
  final JournalEntry? existing;
  final JournalMood? initialMood;

  @override
  ConsumerState<JournalEntrySheet> createState() => _JournalEntrySheetState();
}

class _JournalEntrySheetState extends ConsumerState<JournalEntrySheet> {
  late final TextEditingController _note;
  late DateTime _day;
  JournalMood? _mood;
  String? _freeTextMood;
  late double _sleep;
  JournalEnergy? _energy;
  String? _freeTextEnergy;
  bool _showMoodError = false;
  bool _saving = false;

  static const double _sleepStep = 0.5;
  static const double _sleepMax = 14;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _day = DateTime(widget.day.year, widget.day.month, widget.day.day);
    _note = TextEditingController(text: existing?.notes ?? '');
    _mood = widget.initialMood ?? existing?.moodKind;
    if (_mood == null && existing != null && existing.mood.trim().isNotEmpty) {
      _freeTextMood = existing.mood;
    }
    _sleep = (existing?.sleepHours ?? 7).clamp(0, _sleepMax).toDouble();
    _energy = existing?.energyKind;
    if (_energy == null &&
        (existing?.energyLevel?.trim().isNotEmpty ?? false)) {
      _freeTextEnergy = existing!.energyLevel;
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final today = ref.read(logicalTodayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: _day.isAfter(today) ? today : _day,
      firstDate: addDays(today, -365),
      lastDate: today,
    );
    if (picked != null && mounted) {
      setState(() => _day = DateTime(picked.year, picked.month, picked.day));
    }
  }

  /// Date to save. Today's entry keeps the time it was written; another day
  /// is saved at midnight, which [journalDay] reads as that day.
  DateTime _dateToSave(List<JournalEntry> sameDay) {
    final existing = widget.existing ?? sameDay.firstOrNull;
    final dayStart = ref.read(dayStartHourProvider);
    if (existing != null && journalDay(existing.date, dayStart) == _day) {
      return existing.date;
    }
    final today = ref.read(logicalTodayProvider);
    if (_day == today) return ref.read(clockProvider)();
    return _day;
  }

  Future<void> _save() async {
    final mood = _mood?.code ?? _freeTextMood;
    if (mood == null) {
      setState(() => _showMoodError = true);
      return;
    }
    setState(() => _saving = true);
    final l10n = context.l10n;
    final dayStart = ref.read(dayStartHourProvider);
    final entries =
        ref.read(journalEntriesProvider).asData?.value ??
        const <JournalEntry>[];
    // One entry per day: writing for a day that already has one changes it.
    final sameDay = entries
        .where((e) => journalDay(e.date, dayStart) == _day)
        .toList();
    final id =
        widget.existing?.id ??
        sameDay.firstOrNull?.id ??
        ref.read(clockProvider)().millisecondsSinceEpoch.toString();
    final note = _note.text.trim();
    final entry = JournalEntry(
      id: id,
      date: _dateToSave(sameDay),
      mood: mood,
      sleepHours: _sleep,
      energyLevel: _energy?.code ?? _freeTextEnergy,
      notes: note.isEmpty ? null : note,
    );
    await ref.read(journalEntriesProvider.notifier).addEntry(entry);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.tr('life_journal_saved'))));
  }

  Future<void> _delete() async {
    final entry = widget.existing;
    if (entry == null) return;
    final l10n = context.l10n;
    final notifier = ref.read(journalEntriesProvider.notifier);
    final messenger = ScaffoldMessenger.maybeOf(context);
    await notifier.deleteEntry(entry);
    if (!mounted) return;
    Navigator.of(context).pop();
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.tr('life_journal_deleted')),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: l10n.tr('life_undo'),
            textColor: LifeColors.dark.primary,
            onPressed: () => notifier.addEntry(entry),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          LifeSpace.screen,
          LifeSpace.lg,
          LifeSpace.screen,
          LifeSpace.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.tr(
                        _editing
                            ? 'life_journal_sheet_edit'
                            : 'life_journal_sheet_new',
                      ),
                      style: const TextStyle(
                        fontSize: LifeText.heading,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                if (_editing)
                  TextButton(
                    key: const Key('journal-sheet-delete'),
                    onPressed: _saving ? null : _delete,
                    style: TextButton.styleFrom(foregroundColor: c.danger),
                    child: Text(l10n.tr('life_journal_delete')),
                  ),
              ],
            ),
            const SizedBox(height: LifeSpace.sm),
            _FieldLabel(l10n.tr('life_journal_field_date')),
            LifeCard(
              color: c.faint,
              padding: const EdgeInsets.symmetric(
                horizontal: LifeSpace.lg,
                vertical: 14,
              ),
              onTap: _pickDay,
              child: Row(
                children: [
                  Icon(Icons.calendar_today_rounded, size: 18, color: c.mute),
                  const SizedBox(width: LifeSpace.md),
                  Expanded(
                    child: Text(
                      fullDayText(l10n, _day),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.mute),
                ],
              ),
            ),
            _FieldLabel(l10n.tr('life_journal_field_mood')),
            MoodPicker(
              selected: _mood,
              onSelected: (mood) => setState(() {
                _mood = mood;
                _freeTextMood = null;
                _showMoodError = false;
              }),
            ),
            if (_freeTextMood != null && _mood == null)
              Padding(
                padding: const EdgeInsets.only(top: LifeSpace.sm),
                child: Text(
                  l10n.tr('life_journal_free_mood', {'mood': _freeTextMood!}),
                  style: TextStyle(color: c.mute, fontSize: LifeText.caption),
                ),
              ),
            if (_showMoodError)
              Padding(
                padding: const EdgeInsets.only(top: LifeSpace.sm),
                child: Text(
                  l10n.tr('life_journal_mood_required'),
                  style: TextStyle(color: c.danger, fontSize: LifeText.caption),
                ),
              ),
            _FieldLabel(l10n.tr('life_journal_field_sleep')),
            LifeCard(
              color: c.faint,
              padding: const EdgeInsets.symmetric(
                horizontal: LifeSpace.sm,
                vertical: LifeSpace.xs,
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: l10n.tr('life_journal_sleep_less'),
                    onPressed: _sleep <= 0
                        ? null
                        : () => setState(
                            () => _sleep = (_sleep - _sleepStep).clamp(
                              0,
                              _sleepMax,
                            ),
                          ),
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  Expanded(
                    child: Text(
                      l10n.tr('life_journal_hours', {
                        'hours': hoursText(_sleep),
                      }),
                      key: const Key('journal-sheet-sleep'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: LifeText.heading,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.tr('life_journal_sleep_more'),
                    onPressed: _sleep >= _sleepMax
                        ? null
                        : () => setState(
                            () => _sleep = (_sleep + _sleepStep).clamp(
                              0,
                              _sleepMax,
                            ),
                          ),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ),
            _FieldLabel(l10n.tr('life_journal_field_energy')),
            Wrap(
              spacing: LifeSpace.sm,
              runSpacing: LifeSpace.sm,
              children: [
                for (final energy in JournalEnergy.values)
                  ChoiceChip(
                    label: Text(l10n.tr(energy.labelKey)),
                    selected: _energy == energy,
                    showCheckmark: false,
                    onSelected: (on) => setState(() {
                      _energy = on ? energy : null;
                      _freeTextEnergy = null;
                    }),
                  ),
              ],
            ),
            _FieldLabel(l10n.tr('life_journal_field_note')),
            TextField(
              key: const Key('journal-sheet-note'),
              controller: _note,
              minLines: 3,
              maxLines: 6,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: l10n.tr('life_journal_note_hint'),
              ),
            ),
            const SizedBox(height: LifeSpace.md),
            LifeButtonRow(
              children: [
                LifeSecondaryButton(
                  label: l10n.tr('life_cancel'),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                FilledButton(
                  key: const Key('journal-sheet-save'),
                  onPressed: _saving ? null : _save,
                  child: Text(l10n.tr('life_save')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, LifeSpace.xl, 2, LifeSpace.sm),
      child: Text(
        text,
        style: TextStyle(
          color: c.mute,
          fontSize: LifeText.label,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// The six moods as tiles with an emoji over the label, three to a row.
class MoodPicker extends StatelessWidget {
  const MoodPicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final JournalMood? selected;
  final ValueChanged<JournalMood> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = LifeSpace.sm;
        final width = (constraints.maxWidth - gap * 2) / 3;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final mood in JournalMood.values)
              SizedBox(
                width: width,
                child: Semantics(
                  button: true,
                  selected: selected == mood,
                  label: l10n.tr(mood.labelKey),
                  excludeSemantics: true,
                  child: Material(
                    key: ValueKey('journal-mood-${mood.code}'),
                    color: selected == mood ? c.soft : c.faint,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(LifeRadius.button),
                      side: BorderSide(
                        color: selected == mood
                            ? c.primary
                            : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => onSelected(mood),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 64),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                mood.emoji,
                                style: const TextStyle(fontSize: 22),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.tr(mood.labelKey),
                                style: TextStyle(
                                  fontSize: LifeText.label,
                                  fontWeight: FontWeight.w600,
                                  color: selected == mood ? c.primary : c.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
