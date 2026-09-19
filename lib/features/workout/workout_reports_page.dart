import 'package:flutter/material.dart';
import 'package:life_app/features/workout/personal_workout_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:life_app/features/workout/workout_report.dart';
import 'package:life_app/features/workout/workout_report_editor.dart';
import 'package:life_app/features/workout/workout_report_store.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/widgets/page_frame.dart';

String workoutTimeLabel(BuildContext context, DateTime time) =>
    DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag())
        .add_jm()
        .format(time.toLocal());

class WorkoutReportsPage extends ConsumerWidget {
  const WorkoutReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    void open({WorkoutReport? initial}) =>
        Navigator.of(context).push<void>(MaterialPageRoute(
            builder: (_) => WorkoutReportEditor(initial: initial)));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('workout_report_title'))),
      body: AppPageFrame(
          child: ref.watch(workoutReportsProvider).when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(l10n.tr('workout_report_load_error')),
                  TextButton(
                      onPressed: () => ref.invalidate(workoutReportsProvider),
                      child: Text(l10n.tr('bedtime_retry'))),
                ])),
                data: (entries) => ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: entries.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.tr('workout_report_intro')),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                                key: const Key('personal-workout-open'),
                                onPressed: () => Navigator.of(context)
                                    .push<void>(MaterialPageRoute(
                                        builder: (_) =>
                                            const PersonalWorkoutPage())),
                                icon: const Icon(Icons.timer_outlined),
                                label: Text(l10n.tr('personal_workout_title'))),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                                key: const Key('workout-report-add'),
                                onPressed: () => open(),
                                icon: const Icon(Icons.add),
                                label: Text(l10n.tr('workout_report_add'))),
                            const SizedBox(height: 16),
                            Text(l10n.tr(entries.isEmpty
                                ? 'workout_report_empty'
                                : 'workout_report_recent')),
                            const SizedBox(height: 12),
                          ]);
                    }
                    final entry = entries[index - 1];
                    return Card(
                        key: Key('workout-report-entry-${entry.id}'),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(entry.activity,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                Text(
                                    '${l10n.tr('workout_report_outcome_${entry.outcome.name}')} · ${workoutTimeLabel(context, entry.activityAt)}'),
                                Text(entry.note ??
                                    l10n.tr('workout_report_note_unknown')),
                                Wrap(spacing: 8, children: [
                                  TextButton(
                                      key: Key(
                                          'workout-report-edit-${entry.id}'),
                                      onPressed: () => open(initial: entry),
                                      child:
                                          Text(l10n.tr('workout_report_edit'))),
                                ]),
                              ]),
                        ));
                  },
                ),
              )),
    );
  }
}
