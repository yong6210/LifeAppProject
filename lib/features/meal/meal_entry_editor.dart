import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:life_app/features/meal/meal_entry.dart';
import 'package:life_app/features/meal/meal_entry_store.dart';
import 'package:life_app/features/meal/meal_entries_page.dart'
    show mealTimeLabel;
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/widgets/page_frame.dart';

class MealEntryEditor extends ConsumerStatefulWidget {
  const MealEntryEditor({super.key, this.initial, this.reuse})
      : assert(initial == null || reuse == null);
  final MealEntry? initial;
  final MealEntry? reuse;
  @override
  ConsumerState<MealEntryEditor> createState() => _MealEntryEditorState();
}

class _MealEntryEditorState extends ConsumerState<MealEntryEditor> {
  late final TextEditingController _food;
  late final TextEditingController _portion;
  late final String _id;
  late DateTime _eatenAt;
  late MealKind _kind;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final draft = widget.initial ?? widget.reuse;
    _food = TextEditingController(text: draft?.food ?? '');
    _portion = TextEditingController(text: draft?.portion ?? '');
    _id = widget.initial?.id ?? const Uuid().v4();
    _eatenAt = widget.initial?.eatenAt.toLocal() ?? DateTime.now();
    _kind = draft?.kind ?? MealKind.unspecified;
  }

  @override
  void dispose() {
    _food.dispose();
    _portion.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final date = await showDatePicker(
        context: context,
        initialDate: _eatenAt.isAfter(now) ? now : _eatenAt,
        firstDate: DateTime(2000),
        lastDate: now);
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(_eatenAt));
    if (time == null || !mounted) return;
    setState(() {
      _eatenAt =
          DateTime(date.year, date.month, date.day, time.hour, time.minute);
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final entry = MealEntry(
        id: _id,
        food: _food.text.trim(),
        portion: _portion.text.trim().isEmpty ? null : _portion.text.trim(),
        kind: _kind,
        eatenAt: _eatenAt,
        recordedAt: widget.initial?.recordedAt ?? now);
    final error = entry.validateAt(now);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(mealEntryStoreProvider)
          .save(entry, expectedRevision: widget.initial?.revision ?? 0);
      ref.invalidate(mealEntriesProvider);
      if (mounted) Navigator.of(context).pop();
    } on MealEntryConflict {
      ref.invalidate(mealEntriesProvider);
      if (mounted) setState(() => _error = 'meal_conflict');
    } catch (_) {
      if (mounted) setState(() => _error = 'meal_save_error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (_busy) return;
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(l10n.tr('meal_delete_confirm')),
              content: Text(l10n.tr('meal_delete_help')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(l10n.tr('meal_cancel'))),
                TextButton(
                    key: const Key('meal-confirm-delete'),
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l10n.tr('meal_delete'))),
              ],
            ));
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(mealEntryStoreProvider).delete(widget.initial!);
      ref.invalidate(mealEntriesProvider);
      if (mounted) Navigator.of(context).pop();
    } on MealEntryConflict {
      ref.invalidate(mealEntriesProvider);
      if (mounted) setState(() => _error = 'meal_conflict');
    } catch (_) {
      if (mounted) setState(() => _error = 'meal_delete_error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopScope(
        canPop: !_busy,
        child: Scaffold(
          appBar: AppBar(
              title: Text(
                  l10n.tr(widget.initial == null ? 'meal_add' : 'meal_edit'))),
          bottomNavigationBar: SafeArea(
              minimum: const EdgeInsets.all(16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (_error != null)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(l10n.tr(_error!),
                          key: const Key('meal-error'),
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error))),
                FilledButton(
                    key: const Key('meal-save'),
                    onPressed: _busy ? null : _save,
                    child: Text(l10n.tr(_busy
                        ? 'bedtime_saving'
                        : widget.initial == null
                            ? 'meal_save_new'
                            : 'meal_save_changes'))),
              ])),
          body: AppPageFrame(
              child: ListView(padding: const EdgeInsets.all(20), children: [
            if (widget.reuse != null) ...[
              Text(l10n.tr('meal_reuse_help')),
              const SizedBox(height: 16),
            ],
            TextField(
                key: const Key('meal-food'),
                controller: _food,
                enabled: !_busy,
                maxLength: 120,
                decoration: InputDecoration(labelText: l10n.tr('meal_food'))),
            const SizedBox(height: 12),
            TextField(
                key: const Key('meal-portion'),
                controller: _portion,
                enabled: !_busy,
                maxLength: 240,
                minLines: 1,
                maxLines: 3,
                decoration: InputDecoration(
                    labelText: l10n.tr('meal_portion'),
                    hintText: l10n.tr('meal_portion_hint'))),
            const SizedBox(height: 12),
            Text(l10n.tr('meal_kind')),
            Wrap(spacing: 8, children: [
              for (final kind in MealKind.values)
                ChoiceChip(
                    key: Key('meal-kind-${kind.name}'),
                    label: Text(l10n.tr('meal_kind_${kind.name}')),
                    selected: _kind == kind,
                    onSelected:
                        _busy ? null : (_) => setState(() => _kind = kind)),
            ]),
            const SizedBox(height: 16),
            Text(l10n.tr('meal_eaten_at')),
            Text(mealTimeLabel(context, _eatenAt),
                key: const Key('meal-time-value')),
            OutlinedButton.icon(
                key: const Key('meal-pick-time'),
                onPressed: _busy ? null : _pickTime,
                icon: const Icon(Icons.schedule),
                label: Text(l10n.tr('meal_change_time'))),
            const SizedBox(height: 12),
            Text(l10n.tr('meal_nutrition_unknown')),
            const SizedBox(height: 12),
            Text(l10n.tr('meal_local_notice')),
            if (widget.initial != null)
              TextButton(
                  key: const Key('meal-delete'),
                  onPressed: _busy ? null : _delete,
                  child: Text(l10n.tr('meal_delete'))),
          ])),
        ));
  }
}
