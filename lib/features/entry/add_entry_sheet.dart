import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/design/life_widgets.dart';
import 'package:life_app/features/routines/routine_labels.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/services/schedule/logical_day.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

/// Opens the sheet to add a routine or to-do, or to edit [existing].
Future<void> showAddEntrySheet(
  BuildContext context, {
  ScheduleEntry? existing,
  bool startAsTodo = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => AddEntrySheet(existing: existing, startAsTodo: startAsTodo),
  );
}

/// Routines repeat on chosen weekdays and are checked per day. To-dos are
/// done once. Time is picked as a part of the day; an exact time is only
/// needed when a reminder is on.
class AddEntrySheet extends ConsumerStatefulWidget {
  const AddEntrySheet({super.key, this.existing, this.startAsTodo = false});

  final ScheduleEntry? existing;
  final bool startAsTodo;

  @override
  ConsumerState<AddEntrySheet> createState() => _AddEntrySheetState();
}

enum _Due { today, tomorrow, weekend, pick, none }

class _AddEntrySheetState extends ConsumerState<AddEntrySheet> {
  late final TextEditingController _title;
  late bool _isRoutine;
  late List<int> _weekdays;
  late ScheduleTimeSlot _slot;
  late bool _remind;
  late TimeOfDay _remindAt;
  int? _timerMinutes;
  _Due _due = _Due.today;
  DateTime? _pickedDate;
  bool _saving = false;

  static const _timerChoices = [10, 25, 50];

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _isRoutine = e?.isRepeating ?? !widget.startAsTodo;
    _weekdays = e == null || !e.isRepeating
        ? [1, 2, 3, 4, 5, 6, 7]
        : [...e.repeatWeekdays];
    _slot = e?.timeSlot ?? ScheduleTimeSlot.anytime;
    // New to-dos and routines start without a reminder.
    _remind = e?.reminderEnabled ?? false;
    final start = e?.startTime.toLocal();
    _remindAt = start == null
        ? const TimeOfDay(hour: 9, minute: 0)
        : TimeOfDay(hour: start.hour, minute: start.minute);
    _timerMinutes = e?.timerMinutes;
    if (e != null && !e.isRepeating) {
      if (!e.hasDueDate) {
        _due = _Due.none;
      } else {
        _due = _Due.pick;
        _pickedDate = DateTime(start!.year, start.month, start.day);
      }
    }
    _title.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  DateTime _dueDate(DateTime today) => switch (_due) {
    _Due.today || _Due.none => today,
    _Due.tomorrow => addDays(today, 1),
    _Due.weekend =>
      today.weekday >= DateTime.saturday
          ? today
          : addDays(today, DateTime.saturday - today.weekday),
    _Due.pick => _pickedDate ?? today,
  };

  bool get _canSave =>
      _title.text.trim().isNotEmpty &&
      (!_isRoutine || _weekdays.isNotEmpty) &&
      !_saving;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final today = ref.watch(logicalTodayProvider);
    final suggestions = _isRoutine
        ? l10n.tr('life_add_suggest_routines').split('|')
        : l10n.tr('life_add_suggest_todos').split('|');

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          LifeSpace.screen,
          0,
          LifeSpace.screen,
          LifeSpace.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _editing
                  ? l10n.tr('life_add_edit_title')
                  : l10n.tr('life_add_title'),
              style: const TextStyle(
                fontSize: LifeText.heading,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: LifeSpace.md),
            if (!_editing) ...[
              _KindSwitch(
                isRoutine: _isRoutine,
                onChanged: (value) => setState(() => _isRoutine = value),
              ),
              const SizedBox(height: 6),
            ],
            Text(
              _isRoutine
                  ? l10n.tr('life_add_routine_hint')
                  : l10n.tr('life_add_todo_hint'),
              style: TextStyle(fontSize: LifeText.caption, color: c.mute),
            ),
            _FieldLabel(l10n.tr('life_add_name')),
            TextField(
              key: const ValueKey('add-entry-title'),
              controller: _title,
              autofocus: !_editing,
              maxLength: 40,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                hintText: _isRoutine
                    ? l10n.tr('life_add_name_hint_routine')
                    : l10n.tr('life_add_name_hint_todo'),
                counterText: '',
              ),
            ),
            if (!_editing) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final suggestion in suggestions)
                    ActionChip(
                      label: Text(suggestion),
                      onPressed: () {
                        _title.text = suggestion;
                        _title.selection = TextSelection.collapsed(
                          offset: suggestion.length,
                        );
                      },
                    ),
                ],
              ),
            ],
            if (_isRoutine)
              ..._routineFields(l10n)
            else
              ..._todoFields(l10n, today),
            _FieldLabel(l10n.tr('life_add_reminder')),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilterChip(
                  label: Text(l10n.tr('life_add_reminder_off')),
                  selected: !_remind,
                  onSelected: (_) => setState(() => _remind = false),
                ),
                FilterChip(
                  label: Text(
                    _remind
                        ? l10n.tr('life_add_reminder_at', {
                            'time': _formatTime(_remindAt),
                          })
                        : l10n.tr('life_add_reminder_on'),
                  ),
                  selected: _remind,
                  onSelected: (_) => _pickReminderTime(),
                ),
              ],
            ),
            const SizedBox(height: LifeSpace.xxl),
            LifeButtonRow(
              children: [
                LifeSecondaryButton(
                  label: l10n.tr('life_close'),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                FilledButton(
                  key: const ValueKey('add-entry-save'),
                  onPressed: _canSave ? () => _save(today) : null,
                  child: Text(
                    _editing ? l10n.tr('life_save') : l10n.tr('life_add_save'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _routineFields(AppLocalizations l10n) {
    bool isPreset(List<int> preset) =>
        _weekdays.length == preset.length && preset.every(_weekdays.contains);
    final presets = <(String, List<int>)>[
      (l10n.tr('life_repeat_daily'), [1, 2, 3, 4, 5, 6, 7]),
      (l10n.tr('life_repeat_weekdays'), [1, 2, 3, 4, 5]),
      (l10n.tr('life_repeat_weekend'), [6, 7]),
    ];
    return [
      _FieldLabel(l10n.tr('life_add_repeat')),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (label, days) in presets)
            ChoiceChip(
              label: Text(label),
              selected: isPreset(days),
              onSelected: (_) => setState(() => _weekdays = [...days]),
            ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          for (var d = 1; d <= 7; d++) ...[
            if (d > 1) const SizedBox(width: 6),
            Expanded(
              child: _DayToggle(
                label: weekdayShort(l10n, d),
                semanticLabel: l10n.tr('life_weekday_long_$d'),
                selected: _weekdays.contains(d),
                onTap: () => setState(() {
                  _weekdays = _weekdays.contains(d)
                      ? _weekdays.where((x) => x != d).toList()
                      : ([..._weekdays, d]..sort());
                }),
              ),
            ),
          ],
        ],
      ),
      _FieldLabel(l10n.tr('life_add_slot')),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final slot in ScheduleTimeSlot.values)
            ChoiceChip(
              label: Text(timeSlotLabel(l10n, slot)),
              selected: _slot == slot,
              onSelected: (_) => setState(() => _slot = slot),
            ),
        ],
      ),
      _FieldLabel(l10n.tr('life_add_timer')),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(
            label: Text(l10n.tr('life_add_timer_none')),
            selected: _timerMinutes == null,
            onSelected: (_) => setState(() => _timerMinutes = null),
          ),
          for (final minutes in {
            ..._timerChoices,
            if (_timerMinutes != null) _timerMinutes!,
          })
            ChoiceChip(
              label: Text(l10n.tr('life_minutes', {'minutes': '$minutes'})),
              selected: _timerMinutes == minutes,
              onSelected: (_) => setState(() => _timerMinutes = minutes),
            ),
        ],
      ),
    ];
  }

  List<Widget> _todoFields(AppLocalizations l10n, DateTime today) {
    final choices = <(String, _Due)>[
      (l10n.tr('life_due_today'), _Due.today),
      (l10n.tr('life_due_tomorrow'), _Due.tomorrow),
      (l10n.tr('life_add_due_weekend'), _Due.weekend),
      (
        _due == _Due.pick && _pickedDate != null
            ? monthDayText(l10n, _pickedDate!)
            : l10n.tr('life_add_due_pick'),
        _Due.pick,
      ),
      (l10n.tr('life_add_due_none'), _Due.none),
    ];
    return [
      _FieldLabel(l10n.tr('life_add_due')),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (label, due) in choices)
            ChoiceChip(
              label: Text(label),
              selected: _due == due,
              onSelected: (_) async {
                if (due == _Due.pick) {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _pickedDate ?? today,
                    firstDate: addDays(today, -365),
                    lastDate: addDays(today, 365 * 2),
                  );
                  if (picked == null) return;
                  _pickedDate = picked;
                }
                setState(() => _due = due);
              },
            ),
        ],
      ),
    ];
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _remindAt,
    );
    if (picked == null) return;
    setState(() {
      _remindAt = picked;
      _remind = true;
    });
  }

  String _formatTime(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  Future<void> _save(DateTime today) async {
    final l10n = context.l10n;
    final controller = ref.read(scheduleControllerProvider.notifier);
    final store = ref.read(scheduleStoreProvider);
    final title = _title.text.trim();
    final existing = widget.existing;
    setState(() => _saving = true);

    final date = _isRoutine
        ? (existing == null
              ? today
              : DateTime(
                  existing.startTime.toLocal().year,
                  existing.startTime.toLocal().month,
                  existing.startTime.toLocal().day,
                ))
        : _dueDate(today);
    final hour = _remind
        ? _remindAt.hour
        : (_isRoutine ? _slot.defaultHour : 9);
    final minute = _remind ? _remindAt.minute : 0;
    final start = DateTime(date.year, date.month, date.day, hour, minute);
    final end = start.add(Duration(minutes: _timerMinutes ?? 30));
    final now = DateTime.now().toUtc();

    final entry = ScheduleEntry(
      id: existing?.id ?? store.generateId(),
      title: title,
      startTime: start,
      endTime: end,
      routineId: existing?.routineId ?? 'custom_manual',
      routineType: existing?.routineType ?? ScheduleRoutineType.custom,
      repeatRule: _isRoutine ? _ruleFor(_weekdays) : ScheduleRepeatRule.none,
      weekdays: _isRoutine && _ruleFor(_weekdays) == ScheduleRepeatRule.custom
          ? _weekdays
          : const [],
      timeSlot: _isRoutine ? _slot : ScheduleTimeSlot.anytime,
      reminderEnabled: _remind,
      timerMinutes: _isRoutine ? _timerMinutes : null,
      hasDueDate: _isRoutine || _due != _Due.none,
      isCompleted: existing?.isCompleted ?? false,
      completedDates: existing?.completedDates,
      completedAt: existing?.completedAt,
      archived: existing?.archived ?? false,
      notes: existing?.notes,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    await controller.addOrUpdateEntry(entry);
    if (!mounted) return;
    Navigator.of(context).pop();
    if (existing != null) return;
    final message = _isRoutine
        ? (entry.occursOn(today)
              ? l10n.tr('life_toast_routine_added', {'title': title})
              : l10n.tr('life_toast_routine_added_off_today', {'title': title}))
        : l10n.tr('life_toast_todo_added', {'title': title});
    showLifeToast(context, message);
  }

  static ScheduleRepeatRule _ruleFor(List<int> days) {
    final set = days.toSet();
    if (set.length == 7) return ScheduleRepeatRule.daily;
    if (set.length == 5 && set.containsAll(const [1, 2, 3, 4, 5])) {
      return ScheduleRepeatRule.weekdays;
    }
    if (set.length == 2 && set.containsAll(const [6, 7])) {
      return ScheduleRepeatRule.weekend;
    }
    return ScheduleRepeatRule.custom;
  }
}

class _DayToggle extends StatelessWidget {
  const _DayToggle({
    required this.label,
    required this.semanticLabel,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: Material(
        color: selected ? c.primary : c.card,
        shape: CircleBorder(
          side: BorderSide(color: selected ? c.primary : c.line),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: LifeText.label,
                  fontWeight: FontWeight.w600,
                  color: selected ? c.onPrimary : c.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KindSwitch extends StatelessWidget {
  const _KindSwitch({required this.isRoutine, required this.onChanged});

  final bool isRoutine;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(value: true, label: Text(l10n.tr('life_kind_routine'))),
          ButtonSegment(value: false, label: Text(l10n.tr('life_kind_todo'))),
        ],
        selected: {isRoutine},
        onSelectionChanged: (value) => onChanged(value.first),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: LifeSpace.lg, bottom: 6),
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
