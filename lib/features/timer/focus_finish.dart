import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/models/session.dart';

enum StudyOutcome { complete, partial, unconfirmed }

enum FocusFinishPhase { idle, saving, failed, saved }

enum FocusCompletionSavePhase { idle, saving, failed }

final focusCompletionSaveProvider = StateProvider<FocusCompletionSavePhase>(
  (ref) => FocusCompletionSavePhase.idle,
);

/// Presentation state for a successfully closed study configuration. This is
/// not evidence of task completion and is not persisted as a study result.
final studyExecutionFinishedProvider = StateProvider<bool>((ref) => false);

/// Frozen payload used for both DB retries and the on-device receipt.
class FocusFinishReceipt {
  const FocusFinishReceipt(
      {required this.executionId,
      required this.seconds,
      required this.startedAt,
      required this.endedAt,
      required this.deviceId,
      required this.note,
      required this.outcome,
      required this.daySecondsJson});

  final String executionId;
  final int seconds;
  final DateTime startedAt;
  final DateTime endedAt;
  final String deviceId;
  final String note;
  final StudyOutcome outcome;
  final String? daySecondsJson;

  Map<String, dynamic> toJson() => {
        'version': 1,
        'executionId': executionId,
        'seconds': seconds,
        'startedAt': startedAt.toIso8601String(),
        'endedAt': endedAt.toIso8601String(),
        'deviceId': deviceId,
        'note': note,
        'outcome': outcome.name,
        'daySecondsJson': daySecondsJson,
      };

  factory FocusFinishReceipt.fromJson(Map<String, dynamic> map) {
    final seconds = map['seconds'];
    final key = map['executionId'];
    if (map['version'] != 1 ||
        seconds is! int ||
        seconds <= 0 ||
        key is! String ||
        key.isEmpty) {
      throw const FormatException('Invalid focus finish receipt');
    }
    final days = map['daySecondsJson'] as String?;
    if (days != null && jsonDecode(days) is! Map) {
      throw const FormatException('Invalid focus day allocation');
    }
    return FocusFinishReceipt(
        executionId: key,
        seconds: seconds,
        startedAt: DateTime.parse(map['startedAt'] as String),
        endedAt: DateTime.parse(map['endedAt'] as String),
        deviceId: map['deviceId'] as String,
        note: map['note'] as String,
        outcome: StudyOutcome.values.byName(map['outcome'] as String),
        daySecondsJson: days);
  }

  Session toSession() => Session()
    ..executionId = executionId
    ..type = 'focus'
    ..startedAt = startedAt
    ..endedAt = endedAt
    ..activeSeconds = seconds
    ..activeDaySecondsJson = daySecondsJson
    ..deviceId = deviceId
    ..note = note
    ..tags = ['timer_end:user', 'study_outcome:${outcome.name}'];
}

class FocusFinishState {
  const FocusFinishState({this.phase = FocusFinishPhase.idle, this.receipt});
  final FocusFinishPhase phase;
  final FocusFinishReceipt? receipt;
}

final focusFinishStateProvider = StateProvider<FocusFinishState>(
  (ref) => const FocusFinishState(),
);
