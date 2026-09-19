import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/sleep/bedtime_date_label.dart';
import 'package:life_app/features/sleep/sleep_report.dart';
import 'package:life_app/features/sleep/sleep_report_editor.dart';
import 'package:life_app/features/sleep/sleep_report_store.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/widgets/page_frame.dart';

class SleepReportsPage extends ConsumerWidget {
  const SleepReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final reports = ref.watch(sleepReportsProvider);
    void open(String day, List<SleepReport> values) {
      final matching = values.where((report) => report.day == day);
      Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) => SleepReportEditor(
                day: day,
                initial: matching.isEmpty ? null : matching.first,
              )));
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('sleep_report_title'))),
      body: AppPageFrame(
          child: reports.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(l10n.tr('sleep_report_load_error')),
          TextButton(
              onPressed: () => ref.invalidate(sleepReportsProvider),
              child: Text(l10n.tr('bedtime_retry'))),
        ])),
        data: (values) =>
            ListView(padding: const EdgeInsets.all(20), children: [
          Text(l10n.tr('sleep_report_list_intro')),
          const SizedBox(height: 16),
          Wrap(spacing: 12, runSpacing: 8, children: [
            FilledButton.icon(
                key: const Key('sleep-report-today'),
                icon: const Icon(Icons.edit_outlined),
                onPressed: () =>
                    open(SleepReport.dayKey(DateTime.now()), values),
                label: Text(l10n.tr(values.any((report) =>
                        report.day == SleepReport.dayKey(DateTime.now()))
                    ? 'sleep_report_edit_today'
                    : 'sleep_report_today'))),
            OutlinedButton.icon(
                key: const Key('sleep-report-other-day'),
                icon: const Icon(Icons.calendar_today_outlined),
                onPressed: () async {
                  final now = DateTime.now();
                  final date = await showDatePicker(
                      context: context,
                      initialDate: now,
                      firstDate: DateTime(2000),
                      lastDate: now);
                  if (date != null && context.mounted) {
                    open(SleepReport.dayKey(date), values);
                  }
                },
                label: Text(l10n.tr('sleep_report_other_day'))),
          ]),
          const SizedBox(height: 24),
          if (values.isEmpty)
            Text(l10n.tr('sleep_report_empty'),
                key: const Key('sleep-report-empty')),
          for (final report in values)
            Card(
                key: Key('sleep-report-${report.day}'),
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              l10n.tr(
                                  'sleep_report_date', {'date': report.day}),
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Text(l10n.tr('sleep_report_asleep_value', {
                            'time': report.fellAsleepAt == null
                                ? l10n.tr('sleep_report_unknown')
                                : bedtimeDateLabel(
                                    context, report.fellAsleepAt!)
                          })),
                          Text(l10n.tr('sleep_report_awake_value', {
                            'time': report.wokeAt == null
                                ? l10n.tr('sleep_report_unknown')
                                : bedtimeDateLabel(context, report.wokeAt!)
                          })),
                          const SizedBox(height: 8),
                          Text(report.intervalMinutes == null
                              ? l10n.tr('sleep_report_no_interval')
                              : l10n.tr('sleep_report_interval',
                                  {'minutes': '${report.intervalMinutes}'})),
                          if (report.intervalMinutes != null)
                            Text(l10n.tr('sleep_report_interval_help')),
                          TextButton(
                              key: Key('sleep-report-edit-${report.day}'),
                              onPressed: () => open(report.day, values),
                              child: Text(l10n.tr('sleep_report_edit'))),
                        ]))),
        ]),
      )),
    );
  }
}
