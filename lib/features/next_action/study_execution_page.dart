import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/timer_page.dart';
import 'package:life_app/features/timer/widgets/focus_finish_panel.dart';
import 'package:life_app/features/timer/widgets/focus_environment_help.dart';
import 'package:life_app/features/timer/widgets/natural_focus_result_panel.dart';
import 'package:life_app/features/timer/widgets/timer_notification_status_card.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/services/permission_service.dart';

/// The study entry uses the existing engine, records, and recovery paths.
/// It never applies an initial mode or replaces a paused foreign timer.
class StudyExecutionPage extends ConsumerStatefulWidget {
  const StudyExecutionPage({super.key});
  @override
  ConsumerState<StudyExecutionPage> createState() => _StudyExecutionPageState();
}

class _StudyExecutionPageState extends ConsumerState<StudyExecutionPage> {
  bool _busy = false;
  bool _allowPop = false;

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.tr('study_execution_failed'))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _back() => _perform(() async {
        if (ref.read(timerControllerProvider.notifier).isStudyFlow &&
            ref.read(timerControllerProvider).isRunning) {
          await ref.read(timerControllerProvider.notifier).toggleStartStop();
        }
        if (!mounted) return;
        setState(() => _allowPop = true);
        await WidgetsBinding.instance.endOfFrame;
        if (mounted) Navigator.of(context).pop();
      });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(timerControllerProvider);
    final controller = ref.read(timerControllerProvider.notifier);
    final finish = ref.watch(focusFinishStateProvider);
    final completion = ref.watch(focusCompletionSaveProvider);
    final finished = ref.watch(studyExecutionFinishedProvider) ||
        (finish.phase == FocusFinishPhase.saved && finish.receipt != null);
    final locked = finish.phase == FocusFinishPhase.saving ||
        (finish.phase == FocusFinishPhase.failed && finish.receipt != null) ||
        completion != FocusCompletionSavePhase.idle;
    final remaining = state.segmentRemainingSeconds;
    final time =
        '${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')}';
    final isRest = state.currentSegment.type == 'rest';
    return PopScope<void>(
        canPop: _allowPop,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) _back();
        },
        child: Scaffold(
          appBar: AppBar(
              title: Text(l10n.tr('study_execution_title')),
              leading: BackButton(onPressed: _busy ? null : _back)),
          body: ListView(padding: const EdgeInsets.all(20), children: [
            if (completion != FocusCompletionSavePhase.idle) ...[
              Text(l10n.tr(completion == FocusCompletionSavePhase.saving
                  ? 'focus_finish_saving'
                  : 'focus_result_time_failed')),
              if (completion == FocusCompletionSavePhase.failed)
                FilledButton(
                    onPressed: _busy
                        ? null
                        : () => _perform(controller.retryFocusCompletion),
                    child: Text(l10n.tr('focus_finish_retry'))),
            ] else if (locked) ...[
              FocusFinishPanel(timer: state, task: controller.focusTaskLabel),
            ] else if (!controller.isStudyFlow) ...[
              Text(l10n.tr('study_execution_existing')),
              OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => Navigator.of(context).pushReplacement(
                          MaterialPageRoute<void>(
                              builder: (_) => const TimerPage())),
                  child: Text(l10n.tr('next_action_resume'))),
            ] else if (finished) ...[
              Text(l10n.tr('study_execution_finished'),
                  key: const Key('study-execution-finished'),
                  style: Theme.of(context).textTheme.headlineSmall),
              if (controller.focusTaskLabel != null)
                Text(controller.focusTaskLabel!,
                    style: Theme.of(context).textTheme.titleLarge),
              Text(l10n.tr('study_execution_finished_hint')),
              const SizedBox(height: 12),
              FilledButton(
                  key: const Key('study-return-configuration'),
                  onPressed: _busy ? null : _back,
                  child: Text(l10n.tr('study_execution_back'))),
              if (finish.phase == FocusFinishPhase.saved)
                FocusFinishPanel(timer: state, task: controller.focusTaskLabel)
              else
                const NaturalFocusResultPanel(),
            ] else ...[
              if (controller.focusTaskLabel != null)
                Text(controller.focusTaskLabel!,
                    style: Theme.of(context).textTheme.titleLarge),
              Text(l10n.tr(
                  isRest ? 'study_execution_rest' : 'study_execution_focus')),
              Text(time,
                  key: const Key('study-execution-countdown'),
                  style: Theme.of(context).textTheme.displayLarge),
              Text(l10n.tr(state.isRunning
                  ? 'study_execution_running'
                  : 'study_execution_paused')),
              const SizedBox(height: 12),
              FilledButton(
                  key: const Key('study-execution-toggle'),
                  onPressed:
                      _busy ? null : () => _perform(controller.toggleStartStop),
                  child: Text(l10n.tr(state.isRunning
                      ? 'study_execution_pause'
                      : state.segmentStartedAt != null
                          ? 'study_execution_resume'
                          : isRest
                              ? 'study_execution_start_rest'
                              : 'study_execution_start'))),
              if (!state.isRunning && !isRest)
                FocusEnvironmentHelpButton(enabled: !_busy),
              if (isRest && state.isLastSegment)
                OutlinedButton(
                    key: const Key('study-end-rest'),
                    onPressed:
                        _busy ? null : () => _perform(controller.endStudyRest),
                    child: Text(l10n.tr('study_execution_end_rest'))),
              Text(l10n.tr('study_execution_back_hint')),
              TextButton(
                  key: const Key('study-return-configuration'),
                  onPressed: _busy ? null : _back,
                  child: Text(l10n.tr('study_execution_back'))),
              FocusFinishPanel(timer: state, task: controller.focusTaskLabel),
              const NaturalFocusResultPanel(),
              const SizedBox(height: 16),
              TimerNotificationStatusCard(
                  status: state.notificationStatus, isSleep: false),
              Text(l10n.tr('study_execution_notification_hint')),
              TextButton(
                  onPressed: _busy
                      ? null
                      : () => _perform(() async {
                            await TimerPermissionService.ensureTimerPermissions(
                                context);
                            await controller.refreshNotificationStatus();
                          }),
                  child: Text(l10n.tr('study_execution_notifications'))),
            ],
          ]),
        ));
  }
}
