import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:life_app/features/workout/workout_report.dart';
import 'package:life_app/features/workout/workout_report_store.dart';
import 'package:life_app/features/workout/workout_reports_page.dart'
    show workoutTimeLabel;
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/widgets/page_frame.dart';

class WorkoutReportEditor extends ConsumerStatefulWidget {
  const WorkoutReportEditor({super.key, this.initial, this.activity});
  final WorkoutReport? initial;
  final String? activity;
  @override
  ConsumerState<WorkoutReportEditor> createState() =>
      _WorkoutReportEditorState();
}

class _WorkoutReportEditorState extends ConsumerState<WorkoutReportEditor> {
  late final TextEditingController _activity;
  late final TextEditingController _note;
  late final String _id;
  late DateTime _activityAt;
  late WorkoutOutcome _outcome;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final draft = widget.initial;
    _activity =
        TextEditingController(text: draft?.activity ?? widget.activity ?? '');
    _note = TextEditingController(text: draft?.note ?? '');
    _id = widget.initial?.id ?? const Uuid().v4();
    _activityAt = widget.initial?.activityAt.toLocal() ?? DateTime.now();
    _outcome = draft?.outcome ?? WorkoutOutcome.unknown;
  }

  @override
  void dispose() {
    _activity.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final date = await showDatePicker(
        context: context,
        initialDate: _activityAt.isAfter(now) ? now : _activityAt,
        firstDate: DateTime(2000),
        lastDate: now);
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(_activityAt));
    if (time == null || !mounted) return;
    setState(() {
      _activityAt =
          DateTime(date.year, date.month, date.day, time.hour, time.minute);
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final entry = WorkoutReport(
        id: _id,
        activity: _activity.text.trim(),
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
        outcome: _outcome,
        activityAt: _activityAt,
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
          .read(workoutReportStoreProvider)
          .save(entry, expectedRevision: widget.initial?.revision ?? 0);
      ref.invalidate(workoutReportsProvider);
      if (mounted) Navigator.of(context).pop();
    } on WorkoutReportConflict {
      ref.invalidate(workoutReportsProvider);
      if (mounted) setState(() => _error = 'workout_report_conflict');
    } catch (_) {
      if (mounted) setState(() => _error = 'workout_report_save_error');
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
              title: Text(l10n.tr('workout_report_delete_confirm')),
              content: Text(l10n.tr('workout_report_delete_help')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(l10n.tr('workout_report_cancel'))),
                TextButton(
                    key: const Key('workout-report-confirm-delete'),
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l10n.tr('workout_report_delete'))),
              ],
            ));
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(workoutReportStoreProvider).delete(widget.initial!);
      ref.invalidate(workoutReportsProvider);
      if (mounted) Navigator.of(context).pop();
    } on WorkoutReportConflict {
      ref.invalidate(workoutReportsProvider);
      if (mounted) setState(() => _error = 'workout_report_conflict');
    } catch (_) {
      if (mounted) setState(() => _error = 'workout_report_delete_error');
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
              title: Text(l10n.tr(widget.initial == null
                  ? 'workout_report_add'
                  : 'workout_report_edit'))),
          bottomNavigationBar: SafeArea(
              minimum: const EdgeInsets.all(16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (_error != null)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(l10n.tr(_error!),
                          key: const Key('workout-report-error'),
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error))),
                FilledButton(
                    key: const Key('workout-report-save'),
                    onPressed: _busy ? null : _save,
                    child: Text(l10n.tr(_busy
                        ? 'bedtime_saving'
                        : widget.initial == null
                            ? 'workout_report_save_new'
                            : 'workout_report_save_changes'))),
              ])),
          body: AppPageFrame(
              child: ListView(padding: const EdgeInsets.all(20), children: [
            TextField(
                key: const Key('workout-report-activity'),
                controller: _activity,
                enabled: !_busy,
                maxLength: 120,
                decoration: InputDecoration(
                    labelText: l10n.tr('workout_report_activity'))),
            const SizedBox(height: 12),
            TextField(
                key: const Key('workout-report-note'),
                controller: _note,
                enabled: !_busy,
                maxLength: 240,
                minLines: 1,
                maxLines: 3,
                decoration: InputDecoration(
                    labelText: l10n.tr('workout_report_note'),
                    hintText: l10n.tr('workout_report_note_hint'))),
            const SizedBox(height: 12),
            Text(l10n.tr('workout_report_outcome')),
            Wrap(spacing: 8, children: [
              for (final outcome in WorkoutOutcome.values)
                ChoiceChip(
                    key: Key('workout-report-outcome-${outcome.name}'),
                    label:
                        Text(l10n.tr('workout_report_outcome_${outcome.name}')),
                    selected: _outcome == outcome,
                    onSelected: _busy
                        ? null
                        : (_) => setState(() => _outcome = outcome)),
            ]),
            const SizedBox(height: 16),
            Text(l10n.tr('workout_report_activity_at')),
            Text(workoutTimeLabel(context, _activityAt),
                key: const Key('workout-report-time-value')),
            OutlinedButton.icon(
                key: const Key('workout-report-pick-time'),
                onPressed: _busy ? null : _pickTime,
                icon: const Icon(Icons.schedule),
                label: Text(l10n.tr('workout_report_change_time'))),
            const SizedBox(height: 12),
            Text(l10n.tr('workout_report_timer_separate')),
            const SizedBox(height: 12),
            Text(l10n.tr('workout_report_local_notice')),
            if (widget.initial != null)
              TextButton(
                  key: const Key('workout-report-delete'),
                  onPressed: _busy ? null : _delete,
                  child: Text(l10n.tr('workout_report_delete'))),
          ])),
        ));
  }
}
