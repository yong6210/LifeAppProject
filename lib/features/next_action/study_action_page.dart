import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/next_action/recent_study_action_store.dart';
import 'package:life_app/features/next_action/study_action.dart';
import 'package:life_app/features/next_action/study_recommendation_service.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/features/timer/widgets/focus_environment_help.dart';
import 'package:life_app/features/next_action/study_execution_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/routine.dart';

final existingStudyTimerProvider = FutureProvider<bool>((ref) async {
  // A tick must not restart this check: only execution presence/save state
  // changes matter. The controller also waits for initial restoration.
  ref.watch(timerControllerProvider.select((state) =>
      state.isRunning ||
      state.sessionStartedAt != null ||
      state.segmentStartedAt != null ||
      state.completedSeconds > 0));
  ref.watch(focusFinishStateProvider.select((state) => state.phase));
  ref.watch(focusCompletionSaveProvider);
  return ref.read(timerControllerProvider.notifier).hasUnfinishedExecution();
});

final prepareStudyRoutineProvider =
    Provider<Future<bool> Function(Routine)>((ref) {
  return (routine) => ref
      .read(timerControllerProvider.notifier)
      .startCustomRoutine(
          routine: routine,
          onlyIfIdle: true,
          autoAdvance: false,
          focusTaskLabel: routine.name,
          studyFlow: true);
});

Widget _timerPage(BuildContext context, String? task) =>
    const StudyExecutionPage();

class StudyActionPage extends ConsumerStatefulWidget {
  const StudyActionPage({super.key, this.timerBuilder = _timerPage});

  final Widget Function(BuildContext, String?) timerBuilder;

  @override
  ConsumerState<StudyActionPage> createState() => _StudyActionPageState();
}

class _StudyActionPageState extends ConsumerState<StudyActionPage> {
  final _scroll = ScrollController();
  final _task = TextEditingController();
  final _minutes = TextEditingController(text: '25');
  StudyPreference _preference = StudyPreference.steady;
  bool _suggest = true;
  bool _showCandidates = false;
  bool _busy = false;
  String? _errorKey;
  bool _unfinishedTimer = false;
  bool _loadingCandidates = false;
  int _requestVersion = 0;
  List<StudyAction> _candidates = const [];
  StudyRecommendationResult? _recommendation;

  @override
  void dispose() {
    _scroll.dispose();
    _task.dispose();
    _minutes.dispose();
    super.dispose();
  }

  int? get _available {
    final minutes = int.tryParse(_minutes.text);
    return minutes != null &&
            minutes >= StudyActionPlanner.minMinutes &&
            minutes <= StudyActionPlanner.maxMinutes
        ? minutes
        : null;
  }

  void _changed() => setState(() {
        _requestVersion++;
        _loadingCandidates = false;
        _candidates = const [];
        _recommendation = null;
        _showCandidates = false;
        _errorKey = null;
        _unfinishedTimer = false;
      });

  void _reuse(RecentStudyAction recent) {
    setState(() {
      _requestVersion++;
      _loadingCandidates = false;
      _recommendation = null;
      _candidates = StudyActionPlanner.all(recent.availableMinutes);
      _task.text = recent.task;
      _minutes.text = '${recent.availableMinutes}';
      _preference = recent.preference;
      _suggest = false;
      _showCandidates = true;
      _errorKey = null;
      _unfinishedTimer = false;
    });
  }

  Future<void> _loadCandidates() async {
    if (_busy || _loadingCandidates) return;
    FocusScope.of(context).unfocus();
    final available = _available;
    final version = ++_requestVersion;
    setState(() {
      _errorKey = available == null ? 'next_action_invalid_time' : null;
      _showCandidates = available != null;
      _candidates = const [];
      _recommendation = null;
      _loadingCandidates = available != null && _suggest;
    });
    if (available == null) return;
    if (!_suggest) {
      setState(() => _candidates = StudyActionPlanner.all(available));
      return;
    }
    final result = await ref
        .read(studyRecommendationServiceProvider)
        .recommend(StudyRecommendationRequest(available, _preference));
    // Editing, reusing, changing selection mode, or leaving invalidates the request.
    if (!mounted || version != _requestVersion) return;
    setState(() {
      _loadingCandidates = false;
      _recommendation = result;
      _candidates = result.actions;
    });
  }

  void _selectMode(bool suggest) {
    if (_suggest == suggest) return;
    final reload = _showCandidates;
    _suggest = suggest;
    _changed();
    if (reload) _loadCandidates();
  }

  Future<void> _clearRecent() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(recentStudyActionStoreProvider).clear();
      ref.invalidate(recentStudyActionProvider);
      if (mounted) setState(() => _errorKey = null);
    } catch (_) {
      if (mounted) setState(() => _errorKey = 'next_action_delete_failed');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showExisting() {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _unfinishedTimer = true;
    });
    // A conflicting execution can appear while a candidate is being chosen
    // near the bottom of the form. Bring the recovery action into view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.animateTo(0,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _openExisting() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _requestVersion++;
      _loadingCandidates = false;
    });
    try {
      await Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (context) => widget.timerBuilder(context, null)));
    } finally {
      if (mounted) {
        ref.invalidate(existingStudyTimerProvider);
        setState(() {
          _busy = false;
          _unfinishedTimer = false;
        });
      }
    }
  }

  Future<void> _prepare(StudyAction action) async {
    if (_busy) return;
    final available = _available;
    if (available == null || action.totalMinutes > available) return;
    setState(() {
      _requestVersion++;
      _loadingCandidates = false;
      _busy = true;
      _errorKey = null;
      _unfinishedTimer = false;
    });
    try {
      if (await ref.read(existingStudyTimerProvider.future)) {
        _showExisting();
        return;
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _errorKey = 'next_action_timer_check_failed';
        });
      }
      return;
    }
    if (!mounted) return;
    try {
      await ref.read(recentStudyActionStoreProvider).save(RecentStudyAction(
            task: _task.text.trim(),
            availableMinutes: available,
            preference: _preference,
            action: action,
          ));
      ref.invalidate(recentStudyActionProvider);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _errorKey = 'next_action_save_failed';
        });
      }
      return;
    }
    if (!mounted) return;
    try {
      final prepared = await ref
          .read(prepareStudyRoutineProvider)(action.toRoutine(_task.text));
      if (!mounted) return;
      if (!prepared) {
        _showExisting();
        return;
      }
      await Navigator.of(context).push<void>(MaterialPageRoute(
          builder: (context) =>
              widget.timerBuilder(context, _task.text.trim())));
    } on TimerExecutionBusyException {
      if (mounted) _showExisting();
    } catch (_) {
      if (mounted) setState(() => _errorKey = 'next_action_prepare_failed');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _summary(StudyAction action) =>
      context.l10n.tr('next_action_summary', {
        'focus': '${action.focusMinutes}',
        'rest': '${action.restMinutes}',
        'total': '${action.totalMinutes}',
      });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final recent = ref.watch(recentStudyActionProvider);
    final existing = ref.watch(existingStudyTimerProvider);
    final prepareLocked = _busy ||
        existing.isLoading ||
        existing.hasError ||
        existing.valueOrNull == true;
    final available = _available;
    final candidates = _showCandidates ? _candidates : const <StudyAction>[];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('next_action_title'))),
      body: ListView(
          controller: _scroll,
          padding: const EdgeInsets.all(20),
          children: [
            if (existing.isLoading)
              Text(l10n.tr('next_action_timer_check_loading')),
            if (existing.hasError)
              Text(l10n.tr('next_action_timer_check_failed')),
            if (existing.valueOrNull == true || _unfinishedTimer)
              Card(
                key: const Key('study-existing-execution'),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.tr('next_action_unfinished')),
                        FilledButton(
                            key: const Key('study-open-existing'),
                            onPressed: _busy ? null : _openExisting,
                            child: Text(l10n.tr('next_action_resume'))),
                      ]),
                ),
              ),
            Text(l10n.tr('next_action_intro'),
                style: Theme.of(context).textTheme.bodyLarge),
            FocusEnvironmentHelpButton(enabled: !_busy),
            const SizedBox(height: 16),
            recent.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, __) => Card(
                  child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.tr('next_action_load_failed')),
                            Wrap(spacing: 8, children: [
                              TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => ref.invalidate(
                                          recentStudyActionProvider),
                                  child: Text(l10n.tr('next_action_retry'))),
                              TextButton(
                                  onPressed: _busy ? null : _clearRecent,
                                  child: Text(
                                      l10n.tr('next_action_clear_recent'))),
                            ]),
                          ]))),
              data: (value) => value == null
                  ? const SizedBox.shrink()
                  : Card(
                      child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l10n.tr('next_action_recent_title'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                if (value.task.isNotEmpty) Text(value.task),
                                Text(_summary(value.action)),
                                OutlinedButton(
                                    onPressed: prepareLocked
                                        ? null
                                        : () {
                                            _reuse(value);
                                            _prepare(value.action);
                                          },
                                    child: Text(
                                        l10n.tr('next_action_reuse_exact'))),
                                Wrap(spacing: 8, children: [
                                  TextButton(
                                      onPressed:
                                          _busy ? null : () => _reuse(value),
                                      child:
                                          Text(l10n.tr('next_action_reuse'))),
                                  TextButton(
                                      onPressed: _busy ? null : _clearRecent,
                                      child: Text(
                                          l10n.tr('next_action_clear_recent'))),
                                ]),
                              ]))),
            ),
            const SizedBox(height: 16),
            TextField(
                key: const Key('study-task'),
                controller: _task,
                enabled: !_busy,
                maxLength: 120,
                onChanged: (_) => _changed(),
                decoration: InputDecoration(
                    labelText: l10n.tr('next_action_task'),
                    hintText: l10n.tr('next_action_task_hint'),
                    border: const OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(
                key: const Key('study-minutes'),
                controller: _minutes,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                inputFormatters: [LengthLimitingTextInputFormatter(3)],
                onChanged: (_) => _changed(),
                decoration: InputDecoration(
                    labelText: l10n.tr('next_action_minutes'),
                    helperText: l10n.tr('next_action_minutes_help'),
                    border: const OutlineInputBorder())),
            const SizedBox(height: 16),
            DropdownButtonFormField<StudyPreference>(
                key: ValueKey(_preference),
                initialValue: _preference,
                isExpanded: true,
                decoration: InputDecoration(
                    labelText: l10n.tr('next_action_preference'),
                    border: const OutlineInputBorder()),
                items: StudyPreference.values
                    .map((value) => DropdownMenuItem(
                        value: value,
                        child:
                            Text(l10n.tr('next_action_style_${value.name}'))))
                    .toList(),
                onChanged: _busy
                    ? null
                    : (value) {
                        if (value != null) {
                          _preference = value;
                          _changed();
                        }
                      }),
            const SizedBox(height: 16),
            Wrap(spacing: 8, children: [
              ChoiceChip(
                  label: Text(l10n.tr('next_action_suggest')),
                  selected: _suggest,
                  onSelected: _busy ? null : (_) => _selectMode(true)),
              ChoiceChip(
                  label: Text(l10n.tr('next_action_direct')),
                  selected: !_suggest,
                  onSelected: _busy ? null : (_) => _selectMode(false)),
            ]),
            const SizedBox(height: 12),
            FilledButton(
                onPressed: _busy || _loadingCandidates ? null : _loadCandidates,
                child: Text(l10n.tr('next_action_show'))),
            if (_busy) const LinearProgressIndicator(),
            if (_loadingCandidates) ...[
              const LinearProgressIndicator(
                  key: Key('study-recommendation-loading')),
              Text(l10n.tr('next_action_loading')),
            ],
            if (_recommendation case final result?)
              Text(l10n.tr(result.fallback != null
                  ? 'next_action_local_fallback'
                  : 'next_action_source_${result.source.name}')),
            if (_errorKey != null)
              Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(l10n.tr(_errorKey!),
                      semanticsLabel: l10n.tr(_errorKey!),
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error))),
            for (final action in candidates)
              Card(
                  key: ValueKey('study-choice-${action.signature}'),
                  child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                l10n.tr(
                                    'next_action_style_${action.preference.name}'),
                                style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 8),
                            Text(_summary(action)),
                            if (_suggest)
                              Text(l10n.tr('next_action_reason',
                                  {'minutes': '$available'})),
                            const SizedBox(height: 8),
                            OutlinedButton(
                                onPressed: prepareLocked ||
                                        recent.hasError ||
                                        recent.isLoading
                                    ? null
                                    : () => _prepare(action),
                                child: Text(l10n.tr('next_action_prepare'))),
                          ]))),
            const SizedBox(height: 12),
            Text(l10n.tr('next_action_scope'),
                style: Theme.of(context).textTheme.bodySmall),
          ]),
    );
  }
}
