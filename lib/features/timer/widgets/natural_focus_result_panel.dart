import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/features/timer/focus_result_providers.dart';
import 'package:life_app/features/timer/widgets/focus_buddy_reply.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/session.dart';

class NaturalFocusResultPanel extends ConsumerWidget {
  const NaturalFocusResultPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(latestFocusResultProvider).when(
          loading: () => Text(context.l10n.tr('focus_result_loading')),
          error: (_, __) => TextButton(
              onPressed: () => ref.invalidate(latestFocusResultProvider),
              child: Text(context.l10n.tr('focus_result_load_failed'))),
          data: (session) {
            // Legacy/manual records are not retrospectively labelled natural ends.
            if (session == null ||
                session.executionId == null ||
                !session.tags.contains('timer_end:elapsed')) {
              return const SizedBox.shrink();
            }
            return _Result(
                key: ValueKey(session.executionId), session: session);
          },
        );
  }
}

class _Result extends ConsumerStatefulWidget {
  const _Result({super.key, required this.session});
  final Session session;
  @override
  ConsumerState<_Result> createState() => _ResultState();
}

class _ResultState extends ConsumerState<_Result> {
  bool _saving = false;
  bool _missing = false;
  bool _editing = false;
  StudyOutcome? _retry;
  String? _error;

  Future<void> _save(StudyOutcome outcome) async {
    if (_saving || _missing) return;
    // Capture identity before awaiting: a newer completion may replace the card.
    final executionId = widget.session.executionId!;
    final save = ref.read(saveFocusOutcomeProvider);
    setState(() {
      _saving = true;
      _error = null;
      _retry = outcome;
    });
    try {
      final exists = await save(executionId, outcome);
      if (!mounted) return;
      setState(() {
        _missing = !exists;
        _editing = false;
        _retry = null;
        _error = exists ? null : 'focus_result_missing';
      });
      // The stream reads the committed report; do not synthesize a new record.
      ref.invalidate(latestFocusResultProvider);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'focus_result_save_failed';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final session = widget.session;
    final outcome = reportedStudyOutcome(session);
    final ended = (session.endedAt ?? session.startedAt).toLocal();
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.tr('focus_result_recent'),
                      style: Theme.of(context).textTheme.titleMedium),
                  Text(DateFormat('yyyy-MM-dd HH:mm').format(ended)),
                  if (session.note?.isNotEmpty == true) Text(session.note!),
                  const SizedBox(height: 8),
                  Text(l10n.tr('focus_result_natural')),
                  Text(l10n.tr('focus_finish_elapsed', {
                    'minutes': '${session.durationSeconds ~/ 60}',
                    'seconds': '${session.durationSeconds % 60}',
                  })),
                  const SizedBox(height: 8),
                  Text(l10n.tr('focus_finish_report', {
                    'result': outcome == null
                        ? l10n.tr('focus_result_unanswered')
                        : l10n.tr('focus_finish_outcome_${outcome.name}')
                  })),
                  if ((outcome == null || _editing) && !_missing) ...[
                    Text(l10n.tr('focus_result_question')),
                    for (final choice in StudyOutcome.values)
                      TextButton(
                          onPressed: _saving ? null : () => _save(choice),
                          child: Text(
                              l10n.tr('focus_finish_outcome_${choice.name}'))),
                  ],
                  if (outcome != null && !_missing)
                    TextButton(
                        onPressed: _saving
                            ? null
                            : () => setState(() {
                                  _editing = !_editing;
                                  _retry = null;
                                  _error = null;
                                }),
                        child: Text(l10n.tr(_editing
                            ? 'focus_result_cancel_edit'
                            : 'focus_result_edit'))),
                  if (_saving) Text(l10n.tr('focus_result_saving')),
                  if (_error != null)
                    Text(l10n.tr(_error!), semanticsLabel: l10n.tr(_error!)),
                  if (_error != null && _retry != null && !_missing)
                    OutlinedButton(
                        onPressed: _saving ? null : () => _save(_retry!),
                        child: Text(l10n.tr('focus_result_retry'))),
                  if (!_missing) ...[
                    const SizedBox(height: 12),
                    FocusBuddyReply(outcome: outcome),
                  ],
                ])));
  }
}
