import 'package:flutter/material.dart';
import 'package:life_app/features/sleep/sleep_reports_page.dart';
import 'package:life_app/features/sleep/bedtime_sound_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/sleep/bedtime_date_label.dart';
export 'package:life_app/features/sleep/bedtime_date_label.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/features/sleep/bedtime_plan.dart';
import 'package:life_app/features/sleep/bedtime_plan_store.dart';

class BedtimePlanPage extends ConsumerWidget {
  const BedtimePlanPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(bedtimePlanProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.tr('bedtime_title')), actions: [
        IconButton(
          key: const Key('bedtime-open-report'),
          tooltip: context.l10n.tr('sleep_report_title'),
          icon: const Icon(Icons.wb_sunny_outlined),
          onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const SleepReportsPage())),
        ),
        IconButton(
          key: const Key('bedtime-open-sound'),
          tooltip: context.l10n.tr('bed_sound_title'),
          icon: const Icon(Icons.headphones_outlined),
          onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const BedtimeSoundPage())),
        ),
      ]),
      body: AppPageFrame(
        child: plan.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(context.l10n.tr('bedtime_load_error')),
            TextButton(
                onPressed: () => ref.invalidate(bedtimePlanProvider),
                child: Text(context.l10n.tr('bedtime_retry'))),
          ])),
          data: (value) => _BedtimeEditor(initial: value),
        ),
      ),
    );
  }
}

class _BedtimeEditor extends ConsumerStatefulWidget {
  const _BedtimeEditor({this.initial});
  final BedtimePlan? initial;
  @override
  ConsumerState<_BedtimeEditor> createState() => _BedtimeEditorState();
}

class _BedtimeEditorState extends ConsumerState<_BedtimeEditor> {
  late DateTime _wake;
  late int _opportunity;
  late int _preparation;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _wake = widget.initial?.wakeAt.toLocal() ??
        DateTime(now.year, now.month, now.day + 1, 7);
    _opportunity = widget.initial?.opportunityMinutes ?? 480;
    _preparation = widget.initial?.preparationMinutes ?? 20;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final last = DateTime(now.year + 1, now.month, now.day);
    final initial =
        _wake.isBefore(today) ? today : (_wake.isAfter(last) ? last : _wake);
    final value = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: today,
        lastDate: last);
    if (value != null && mounted) {
      setState(() => _wake = DateTime(
          value.year, value.month, value.day, _wake.hour, _wake.minute));
    }
  }

  Future<void> _pickTime() async {
    final value = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(_wake));
    if (value != null && mounted) {
      setState(() => _wake = DateTime(
          _wake.year, _wake.month, _wake.day, value.hour, value.minute));
    }
  }

  Future<void> _save({bool remove = false}) async {
    final plan = BedtimePlan(
        wakeAt: _wake,
        opportunityMinutes: _opportunity,
        preparationMinutes: _preparation);
    if (!remove && !plan.canSaveAt(DateTime.now())) {
      setState(() => _error = 'bedtime_invalid');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final store = ref.read(bedtimePlanStoreProvider);
      if (remove) {
        await store.clear();
      } else {
        await store.save(plan);
      }
      ref.invalidate(bedtimePlanProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'bedtime_save_error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final now = ref.watch(dayClockProvider).asData?.value ?? DateTime.now();
    final plan = BedtimePlan(
        wakeAt: _wake,
        opportunityMinutes: _opportunity,
        preparationMinutes: _preparation);
    final valid = plan.canSaveAt(now);
    final late = plan.isLateAt(now);
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text(l10n.tr('bedtime_intro')),
      const SizedBox(height: 20),
      Text(l10n.tr('bedtime_wake'),
          style: Theme.of(context).textTheme.titleMedium),
      Text(bedtimeDateLabel(context, _wake),
          key: const Key('bedtime-wake-value'),
          style: Theme.of(context).textTheme.headlineSmall),
      Wrap(spacing: 12, children: [
        OutlinedButton.icon(
            key: const Key('bedtime-date'),
            onPressed: _saving ? null : _pickDate,
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(l10n.tr('bedtime_date'))),
        OutlinedButton.icon(
            key: const Key('bedtime-time'),
            onPressed: _saving ? null : _pickTime,
            icon: const Icon(Icons.schedule),
            label: Text(l10n.tr('bedtime_time'))),
      ]),
      const SizedBox(height: 16),
      Text(l10n.tr('bedtime_opportunity', {'minutes': '$_opportunity'})),
      Slider(
          key: const Key('bedtime-opportunity'),
          value: _opportunity.toDouble(),
          min: 15,
          max: 720,
          divisions: 47,
          label: '$_opportunity',
          onChanged: _saving
              ? null
              : (value) => setState(() => _opportunity = value.round())),
      Text(l10n.tr('bedtime_preparation', {'minutes': '$_preparation'})),
      Slider(
          key: const Key('bedtime-preparation'),
          value: _preparation.toDouble(),
          min: 0,
          max: 120,
          divisions: 24,
          label: '$_preparation',
          onChanged: _saving
              ? null
              : (value) => setState(() => _preparation = value.round())),
      Card(
          child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.tr('bedtime_original_plan'),
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(l10n.tr('bedtime_prepare_at',
                        {'time': bedtimeDateLabel(context, plan.prepareAt)})),
                    Text(l10n.tr('bedtime_bed_at',
                        {'time': bedtimeDateLabel(context, plan.bedtime)})),
                    Text(l10n.tr('bedtime_wake_at',
                        {'time': bedtimeDateLabel(context, plan.wakeAt)})),
                    if (late && valid) ...[
                      const SizedBox(height: 12),
                      Text(
                          l10n.tr('bedtime_late',
                              {'minutes': '${plan.availableMinutesAt(now)}'}),
                          key: const Key('bedtime-late')),
                    ],
                  ]))),
      const SizedBox(height: 12),
      Text(l10n.tr('bedtime_no_alarm'), key: const Key('bedtime-no-alarm')),
      const SizedBox(height: 8),
      Text(l10n.tr('bedtime_local_time')),
      if (!valid)
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(l10n.tr('bedtime_invalid'))),
      if (_error != null)
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(l10n.tr(_error!), key: const Key('bedtime-error'))),
      const SizedBox(height: 20),
      FilledButton(
          key: const Key('bedtime-save'),
          onPressed: _saving || !valid ? null : () => _save(),
          child: Text(l10n.tr(_saving
              ? 'bedtime_saving'
              : late
                  ? 'bedtime_keep_wake'
                  : 'bedtime_save'))),
      if (widget.initial != null)
        TextButton(
            key: const Key('bedtime-remove'),
            onPressed: _saving ? null : () => _save(remove: true),
            child: Text(l10n.tr('bedtime_remove'))),
    ]);
  }
}
