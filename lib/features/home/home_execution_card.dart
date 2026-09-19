import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/next_action/study_action_page.dart';
import 'package:life_app/features/next_action/study_execution_page.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/timer_page.dart';
import 'package:life_app/l10n/app_localizations.dart';

/// Opening an execution is navigation only. In particular, it never resumes a
/// paused timer or supplies an initial mode that could replace restored state.
class HomeExecutionCard extends ConsumerStatefulWidget {
  const HomeExecutionCard({super.key});

  @override
  ConsumerState<HomeExecutionCard> createState() => _HomeExecutionCardState();
}

class _HomeExecutionCardState extends ConsumerState<HomeExecutionCard> {
  bool _opening = false;
  String? _error;

  Future<void> _open() async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      final controller = ref.read(timerControllerProvider.notifier);
      // The execution can finish between rendering this card and tapping it.
      if (!await controller.hasUnfinishedExecution()) {
        ref.invalidate(existingStudyTimerProvider);
        return;
      }
      if (!mounted) return;
      await Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (_) => controller.isStudyFlow
              ? const StudyExecutionPage()
              : const TimerPage()));
    } catch (_) {
      if (mounted) setState(() => _error = 'home_execution_error');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final existing = ref.watch(existingStudyTimerProvider);
    Widget box(List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Card(
            key: const Key('home-current-execution'),
            child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: children))));
    return existing.when(
      skipLoadingOnReload: false,
      skipLoadingOnRefresh: false,
      loading: () => box([Text(l10n.tr('home_execution_loading'))]),
      error: (_, __) => box([
        Text(l10n.tr('home_execution_error')),
        TextButton(
            key: const Key('home-execution-retry'),
            onPressed: () => ref.invalidate(existingStudyTimerProvider),
            child: Text(l10n.tr('bedtime_retry'))),
      ]),
      data: (hasExecution) {
        if (!hasExecution) return const SizedBox.shrink();
        final timer = ref.watch(timerControllerProvider);
        final controller = ref.read(timerControllerProvider.notifier);
        final finish = ref.watch(focusFinishStateProvider);
        final completion = ref.watch(focusCompletionSaveProvider);
        final needsSave = completion != FocusCompletionSavePhase.idle ||
            finish.phase == FocusFinishPhase.saving ||
            finish.phase == FocusFinishPhase.failed;
        final title = controller.isStudyFlow
            ? controller.focusTaskLabel ?? timer.currentSegment.labelFor(l10n)
            : timer.currentSegment.labelFor(l10n);
        final seconds = timer.segmentRemainingSeconds;
        final time =
            '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
        return box([
          Text(
              l10n.tr(needsSave
                  ? 'home_execution_save'
                  : timer.isRunning
                      ? 'home_execution_running'
                      : 'home_execution_paused'),
              key: const Key('home-execution-status'),
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(title, key: const Key('home-execution-name')),
          if (!needsSave)
            Text(l10n.tr('home_execution_remaining', {'time': time}),
                key: const Key('home-execution-remaining')),
          const SizedBox(height: 8),
          Text(l10n.tr('home_execution_help')),
          if (_error != null) Text(l10n.tr(_error!)),
          const SizedBox(height: 12),
          FilledButton.icon(
              key: const Key('home-open-execution'),
              onPressed: _opening ? null : _open,
              icon: const Icon(Icons.open_in_new),
              label: Text(l10n.tr('home_execution_open'))),
        ]);
      },
    );
  }
}
