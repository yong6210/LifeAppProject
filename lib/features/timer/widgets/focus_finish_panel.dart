import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/features/timer/widgets/focus_buddy_reply.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/timer_state.dart';
import 'package:life_app/l10n/app_localizations.dart';

class FocusFinishPanel extends ConsumerWidget {
  const FocusFinishPanel({super.key, required this.timer, this.task});
  final TimerState timer;
  final String? task;

  Future<void> _finish(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(timerControllerProvider.notifier);
    try {
      await controller.pauseForFocusFinish();
      if (!context.mounted) return;
      final outcome = await showModalBottomSheet<StudyOutcome>(
        context: context,
        isScrollControlled: true,
        builder: (context) {
          final l10n = context.l10n;
          return SafeArea(
              child: SingleChildScrollView(
                  child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(l10n.tr('focus_finish_question'),
                                style: Theme.of(context).textTheme.titleLarge),
                            const SizedBox(height: 12),
                            Text(l10n.tr('focus_finish_paused')),
                            for (final outcome in StudyOutcome.values)
                              TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, outcome),
                                  child: Text(l10n.tr(
                                      'focus_finish_outcome_${outcome.name}'))),
                            TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: Text(l10n.tr('focus_finish_back'))),
                          ]))));
        },
      );
      if (outcome == null || !context.mounted) return;
      await controller.finishFocusSession(outcome: outcome, task: task);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.l10n.tr(
            ref.read(focusFinishStateProvider).receipt == null
                ? 'focus_finish_unavailable'
                : 'focus_finish_failed')),
      ));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(focusFinishStateProvider);
    final l10n = context.l10n;
    final eligible = timer.currentSegment.type == 'focus' &&
        timer.segmentStartedAt != null &&
        timer.segmentTotalSeconds > timer.segmentRemainingSeconds;
    if (!eligible && status.phase == FocusFinishPhase.idle) {
      return const SizedBox.shrink();
    }
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (status.phase == FocusFinishPhase.saving) ...[
                    const LinearProgressIndicator(),
                    Text(l10n.tr('focus_finish_saving')),
                  ] else if (status.phase == FocusFinishPhase.failed) ...[
                    Text(l10n.tr('focus_finish_failed')),
                    FilledButton(
                        onPressed: () async {
                          try {
                            await ref
                                .read(timerControllerProvider.notifier)
                                .finishFocusSession(task: task);
                          } catch (_) {
                            /* The frozen payload and retry status remain visible. */
                          }
                        },
                        child: Text(l10n.tr('focus_finish_retry'))),
                  ] else if (status.phase == FocusFinishPhase.saved &&
                      status.receipt != null) ...[
                    Text(l10n.tr('focus_finish_saved'),
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(l10n.tr('focus_finish_elapsed', {
                      'minutes': '${status.receipt!.seconds ~/ 60}',
                      'seconds': '${status.receipt!.seconds % 60}',
                    })),
                    Text(l10n.tr('focus_finish_report', {
                      'result': l10n.tr(
                          'focus_finish_outcome_${status.receipt!.outcome.name}'),
                    })),
                    const SizedBox(height: 8),
                    FocusBuddyReply(outcome: status.receipt!.outcome),
                  ] else if (eligible) ...[
                    OutlinedButton(
                        onPressed: () => _finish(context, ref),
                        child: Text(l10n.tr('focus_finish_action'))),
                    Text(l10n.tr('focus_finish_scope'),
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ])));
  }
}
