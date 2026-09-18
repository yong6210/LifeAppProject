import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/next_action/study_action.dart';
import 'package:life_app/features/next_action/study_recommendation_service.dart';

class _Ranker implements StudyCandidateRanker {
  _Ranker(this.run);
  final Future<List<String>> Function(StudyRecommendationRequest) run;
  @override
  StudyRecommendationSource get source => StudyRecommendationSource.remote;
  @override
  Future<List<String>> rank(StudyRecommendationRequest request) => run(request);
}

void main() {
  final request = StudyRecommendationRequest(25, StudyPreference.steady);

  test('disabled enhancement never constructs its integration', () async {
    final service = StudyRecommendationService(rankerFactory: () {
      fail('Disabled integration was constructed');
    });
    final result = await service.recommend(request);
    expect(result.source, StudyRecommendationSource.rules);
    expect(result.fallback, isNull);
    expect(result.actions.map((a) => a.signature), ['25:0', '5:0']);
  });

  test('replacement ranking remains compatible with v1 saved data', () async {
    final result = await StudyRecommendationService(
      enhancedEnabled: true,
      rankerFactory: () => _Ranker((r) async {
        expect(() => r.candidates.clear(), throwsUnsupportedError);
        return ['20:5', '5:0'];
      }),
    ).recommend(request);
    expect(result.source, StudyRecommendationSource.remote);
    expect(result.actions.map((a) => a.signature), ['20:5', '5:0']);
    final saved = RecentStudyAction(
        task: 'Review',
        availableMinutes: 25,
        preference: StudyPreference.steady,
        action: result.actions.first);
    expect(RecentStudyAction.fromJson(saved.toJson()).action.signature, '20:5');
  });

  test('empty, duplicate, oversized and invented candidates fall back',
      () async {
    for (final ids in <List<String>>[
      [],
      ['5:0', '5:0'],
      ['5:0', '25:0', '20:5'],
      ['90:0'],
      ['24:1'],
    ]) {
      final result = await StudyRecommendationService(
        enhancedEnabled: true,
        rankerFactory: () => _Ranker((_) async => ids),
      ).recommend(request);
      expect(result.source, StudyRecommendationSource.rules);
      expect(result.fallback, StudyRecommendationFallback.invalidResult);
      expect(result.actions.map((a) => a.signature), ['25:0', '5:0']);
    }
  });

  test('missing integration and construction failures keep local choices',
      () async {
    for (final service in [
      const StudyRecommendationService(enhancedEnabled: true),
      StudyRecommendationService(
          enhancedEnabled: true,
          rankerFactory: () => throw StateError('Not available')),
      StudyRecommendationService(
          enhancedEnabled: true,
          rankerFactory: () =>
              _Ranker((_) async => throw StateError('Offline'))),
    ]) {
      final result = await service.recommend(request);
      expect(result.fallback, StudyRecommendationFallback.unavailable);
      expect(result.actions.first.signature, '25:0');
    }
  });

  test('timeout returns once; late backend failure does not replace fallback',
      () async {
    final pending = Completer<List<String>>();
    final result = await StudyRecommendationService(
      enhancedEnabled: true,
      timeout: const Duration(milliseconds: 1),
      rankerFactory: () => _Ranker((_) => pending.future),
    ).recommend(request);
    expect(result.fallback, StudyRecommendationFallback.timedOut);
    pending.completeError(StateError('Late failure'));
    await Future<void>.delayed(Duration.zero);
    expect(result.actions.first.signature, '25:0');
  });

  test('invalid budgets are rejected before integration is invoked', () {
    expect(() => StudyRecommendationRequest(0, StudyPreference.short),
        throwsArgumentError);
  });
}
