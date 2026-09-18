import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/providers/db_provider.dart';
import 'package:life_app/repositories/session_repository.dart';

// The DB is the source of truth: no separate completion or report counter.
final latestFocusResultProvider =
    StreamProvider.autoDispose<Session?>((ref) async* {
  final db = await ref.watch(isarProvider.future);
  yield* SessionRepository(db).watchLatestFocus();
});

final saveFocusOutcomeProvider =
    Provider<Future<bool> Function(String executionId, StudyOutcome outcome)>(
        (ref) {
  return (executionId, outcome) async {
    final db = await ref.read(isarProvider.future);
    return SessionRepository(db).updateStudyOutcome(executionId, outcome.name);
  };
});

StudyOutcome? reportedStudyOutcome(Session session) {
  final tags = session.tags.where((tag) => tag.startsWith('study_outcome:'));
  if (tags.length != 1) return null;
  final name = tags.single.substring('study_outcome:'.length);
  for (final outcome in StudyOutcome.values) {
    if (outcome.name == name) return outcome;
  }
  return null;
}
