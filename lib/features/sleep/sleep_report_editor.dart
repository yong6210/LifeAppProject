import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/sleep/bedtime_date_label.dart';
import 'package:life_app/features/sleep/sleep_report.dart';
import 'package:life_app/features/sleep/sleep_report_store.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/widgets/page_frame.dart';

class SleepReportEditor extends ConsumerStatefulWidget {
  const SleepReportEditor({super.key, required this.day, this.initial});
  final String day;
  final SleepReport? initial;
  @override
  ConsumerState<SleepReportEditor> createState() => _SleepReportEditorState();
}

class _SleepReportEditorState extends ConsumerState<SleepReportEditor> {
  DateTime? _asleep;
  DateTime? _awake;
  bool _asleepChosen = false;
  bool _awakeChosen = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _asleep = widget.initial?.fellAsleepAt?.toLocal();
    _awake = widget.initial?.wokeAt?.toLocal();
    _asleepChosen = _awakeChosen = widget.initial != null;
  }

  Future<void> _pick(bool asleep) async {
    final today = DateTime.now();
    final day = DateTime.parse(widget.day);
    final previous = asleep ? _asleep : _awake;
    final suggested = previous ??
        (asleep
            ? DateTime(day.year, day.month, day.day - 1, 23)
            : DateTime(day.year, day.month, day.day, 7));
    final first = DateTime(2000);
    final initial = suggested.isBefore(first)
        ? first
        : suggested.isAfter(today)
            ? today
            : suggested;
    final date = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: first,
        lastDate: today);
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(suggested));
    if (time == null || !mounted) return;
    final value =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      if (asleep) {
        _asleep = value;
        _asleepChosen = true;
      } else {
        _awake = value;
        _awakeChosen = true;
      }
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_busy || !_asleepChosen || !_awakeChosen) return;
    final report =
        SleepReport(day: widget.day, fellAsleepAt: _asleep, wokeAt: _awake);
    final error = report.validateAt(DateTime.now());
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
          .read(sleepReportStoreProvider)
          .save(report, expectedRevision: widget.initial?.revision ?? 0);
      ref.invalidate(sleepReportsProvider);
      if (mounted) Navigator.of(context).pop();
    } on SleepReportConflict {
      ref.invalidate(sleepReportsProvider);
      if (mounted) setState(() => _error = 'sleep_report_conflict');
    } catch (_) {
      if (mounted) setState(() => _error = 'sleep_report_save_error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (_busy || widget.initial == null) return;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(context.l10n.tr('sleep_report_delete_title')),
              content: Text(context.l10n
                  .tr('sleep_report_delete_body', {'date': widget.day})),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(context.l10n.tr('common_cancel'))),
                FilledButton(
                    key: const Key('sleep-report-confirm-delete'),
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(context.l10n.tr('sleep_report_delete'))),
              ],
            ));
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sleepReportStoreProvider).delete(widget.initial!);
      ref.invalidate(sleepReportsProvider);
      if (mounted) Navigator.of(context).pop();
    } on SleepReportConflict {
      ref.invalidate(sleepReportsProvider);
      if (mounted) setState(() => _error = 'sleep_report_conflict');
    } catch (_) {
      if (mounted) setState(() => _error = 'sleep_report_delete_error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _timeField(bool asleep) {
    final l10n = context.l10n;
    final chosen = asleep ? _asleepChosen : _awakeChosen;
    final value = asleep ? _asleep : _awake;
    final name = asleep ? 'asleep' : 'awake';
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  l10n.tr(
                      asleep ? 'sleep_report_asleep' : 'sleep_report_awake'),
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(
                  !chosen
                      ? l10n.tr('sleep_report_choose')
                      : value == null
                          ? l10n.tr('sleep_report_unknown')
                          : bedtimeDateLabel(context, value),
                  key: Key('sleep-report-$name-value')),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton.icon(
                    key: Key('sleep-report-$name-time'),
                    onPressed: _busy ? null : () => _pick(asleep),
                    icon: const Icon(Icons.schedule),
                    label: Text(l10n.tr('sleep_report_enter_time'))),
                ChoiceChip(
                    key: Key('sleep-report-$name-unknown'),
                    label: Text(l10n.tr('sleep_report_dont_remember')),
                    selected: chosen && value == null,
                    onSelected: _busy
                        ? null
                        : (_) => setState(() {
                              if (asleep) {
                                _asleepChosen = true;
                                _asleep = null;
                              } else {
                                _awakeChosen = true;
                                _awake = null;
                              }
                              _error = null;
                            })),
              ]),
            ])));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final report =
        SleepReport(day: widget.day, fellAsleepAt: _asleep, wokeAt: _awake);
    final interval = report.intervalMinutes;
    return PopScope(
        canPop: !_busy,
        child: Scaffold(
          appBar: AppBar(title: Text(l10n.tr('sleep_report_edit_title'))),
          bottomNavigationBar: SafeArea(
              minimum: const EdgeInsets.all(16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (_error != null)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(l10n.tr(_error!),
                          key: const Key('sleep-report-error'),
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error))),
                SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('sleep-report-save'),
                      onPressed: _busy || !_asleepChosen || !_awakeChosen
                          ? null
                          : _save,
                      child: Text(l10n.tr(_busy
                          ? 'bedtime_saving'
                          : _asleep == null && _awake == null
                              ? 'sleep_report_save_unknown'
                              : 'sleep_report_save')),
                    )),
              ])),
          body: AppPageFrame(
              child: ListView(padding: const EdgeInsets.all(20), children: [
            Text(l10n.tr('sleep_report_date', {'date': widget.day}),
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Text(l10n.tr('sleep_report_intro')),
            const SizedBox(height: 12),
            _timeField(true),
            _timeField(false),
            const SizedBox(height: 12),
            if (interval != null && interval > 0)
              Text(l10n.tr('sleep_report_interval', {'minutes': '$interval'}),
                  key: const Key('sleep-report-interval'))
            else
              Text(l10n.tr('sleep_report_no_interval')),
            const SizedBox(height: 8),
            Text(l10n.tr('sleep_report_interval_help')),
            if (widget.initial != null)
              TextButton(
                  key: const Key('sleep-report-delete'),
                  onPressed: _busy ? null : _delete,
                  child: Text(l10n.tr('sleep_report_delete'))),
          ])),
        ));
  }
}
