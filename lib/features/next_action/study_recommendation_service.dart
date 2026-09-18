import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/next_action/study_action.dart';

enum StudyRecommendationSource { rules, onDevice, remote }

enum StudyRecommendationFallback { unavailable, timedOut, invalidResult }

/// Only catalog selection is extensible in v1. No task text is sent to a ranker.
class StudyRecommendationRequest {
  StudyRecommendationRequest(this.availableMinutes, this.preference)
      : candidates =
            List.unmodifiable(StudyActionPlanner.all(availableMinutes));

  final int availableMinutes;
  final StudyPreference preference;
  final List<StudyAction> candidates;
}

abstract interface class StudyCandidateRanker {
  StudyRecommendationSource get source;

  /// Returns one or two distinct signatures from the supplied candidate pool.
  Future<List<String>> rank(StudyRecommendationRequest request);
}

class StudyRecommendationResult {
  StudyRecommendationResult({
    required List<StudyAction> actions,
    required this.source,
    this.fallback,
  }) : actions = List.unmodifiable(actions);

  final List<StudyAction> actions;
  final StudyRecommendationSource source;
  final StudyRecommendationFallback? fallback;
}

class StudyRecommendationService {
  const StudyRecommendationService({
    this.enhancedEnabled = false,
    this.rankerFactory,
    this.timeout = const Duration(seconds: 3),
  });

  final bool enhancedEnabled;
  final StudyCandidateRanker Function()? rankerFactory;
  final Duration timeout;

  StudyRecommendationResult local(StudyRecommendationRequest request,
          [StudyRecommendationFallback? fallback]) =>
      StudyRecommendationResult(
        actions: StudyActionPlanner.suggested(
            request.availableMinutes, request.preference),
        source: StudyRecommendationSource.rules,
        fallback: fallback,
      );

  Future<StudyRecommendationResult> recommend(
      StudyRecommendationRequest request) async {
    // An off switch must prevent construction, not just discard its response.
    if (!enhancedEnabled) return local(request);
    final create = rankerFactory;
    if (create == null) {
      return local(request, StudyRecommendationFallback.unavailable);
    }
    try {
      final response = await Future.sync(() async {
        final ranker = create();
        return (source: ranker.source, ids: await ranker.rank(request));
      }).timeout(timeout);
      final ids = response.ids;
      final byId = {
        for (final action in request.candidates) action.signature: action
      };
      if (ids.isEmpty ||
          ids.length > 2 ||
          ids.toSet().length != ids.length ||
          ids.any((id) => !byId.containsKey(id))) {
        return local(request, StudyRecommendationFallback.invalidResult);
      }
      return StudyRecommendationResult(
          actions: [for (final id in ids) byId[id]!], source: response.source);
    } on TimeoutException {
      return local(request, StudyRecommendationFallback.timedOut);
    } catch (_) {
      return local(request, StudyRecommendationFallback.unavailable);
    }
  }
}

/// External integrations replace this provider after their rollout checks.
/// No external SDK, model, or network request is constructed by default.
final studyRecommendationServiceProvider = Provider<StudyRecommendationService>(
  (ref) => const StudyRecommendationService(),
);
