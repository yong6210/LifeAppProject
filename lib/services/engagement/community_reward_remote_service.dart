import 'dart:math';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CommunityRewardRemoteState {
  const CommunityRewardRemoteState({
    required this.initialized,
    required this.coins,
    required this.streakDays,
    required this.totalCompletedDays,
    required this.routineBoostPasses,
    required this.musicUnlocked,
    required this.routineBoostActiveUntil,
    required this.lastQuestDateKey,
    required this.dailyQuestCompleted,
  });

  final bool initialized;
  final int coins;
  final int streakDays;
  final int totalCompletedDays;
  final int routineBoostPasses;
  final bool musicUnlocked;
  final DateTime? routineBoostActiveUntil;
  final int lastQuestDateKey;
  final bool dailyQuestCompleted;

  factory CommunityRewardRemoteState.fromResponse(
    Map<String, dynamic> response,
  ) {
    final stateRaw = response['state'];
    final state = stateRaw is Map
        ? Map<String, dynamic>.from(stateRaw)
        : <String, dynamic>{};

    DateTime? parseDate(dynamic raw) {
      if (raw is! String || raw.isEmpty) {
        return null;
      }
      return DateTime.tryParse(raw);
    }

    int parseInt(dynamic raw) {
      if (raw is int) {
        return raw;
      }
      if (raw is num) {
        return raw.toInt();
      }
      if (raw is String) {
        return int.tryParse(raw) ?? 0;
      }
      return 0;
    }

    return CommunityRewardRemoteState(
      initialized: response['initialized'] == true || state.isNotEmpty,
      coins: parseInt(state['coins']),
      streakDays: parseInt(state['streakDays']),
      totalCompletedDays: parseInt(state['totalCompletedDays']),
      routineBoostPasses: parseInt(state['routineBoostPasses']),
      musicUnlocked: state['musicUnlocked'] == true,
      routineBoostActiveUntil: parseDate(state['routineBoostActiveUntil']),
      lastQuestDateKey: parseInt(state['lastQuestDateKey']),
      dailyQuestCompleted: state['dailyQuestCompleted'] == true,
    );
  }
}

class CommunityRewardRemoteService {
  CommunityRewardRemoteService({FirebaseFunctions? functions})
      : _functions = functions;

  final FirebaseFunctions? _functions;
  final Random _random = Random();

  FirebaseFunctions get _instance => _functions ?? FirebaseFunctions.instance;

  Future<CommunityRewardRemoteState> getRewardState() async {
    final callable = _instance.httpsCallable('communityGetRewardState');
    final response = await callable.call<Map<String, dynamic>>(
      const <String, dynamic>{},
    );
    return CommunityRewardRemoteState.fromResponse(
      Map<String, dynamic>.from(response.data),
    );
  }

  Future<CommunityRewardRemoteState> claimDailyQuest({
    required String idempotencyKey,
  }) async {
    final callable = _instance.httpsCallable('communityClaimDailyQuest');
    final response = await callable.call<Map<String, dynamic>>({
      'idempotencyKey': idempotencyKey,
    });
    return CommunityRewardRemoteState.fromResponse(
      Map<String, dynamic>.from(response.data),
    );
  }

  Future<CommunityRewardRemoteState> redeemReward({
    required String idempotencyKey,
    required String rewardId,
  }) async {
    final callable = _instance.httpsCallable('communityRedeemReward');
    final response = await callable.call<Map<String, dynamic>>({
      'idempotencyKey': idempotencyKey,
      'rewardId': rewardId,
    });
    return CommunityRewardRemoteState.fromResponse(
      Map<String, dynamic>.from(response.data),
    );
  }

  String createIdempotencyKey(String operation) {
    final normalized = operation
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9:_-]'), '_')
        .toLowerCase();
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final randomSuffix = _random.nextInt(1 << 32).toRadixString(16);
    return '${normalized}_${timestamp}_$randomSuffix';
  }
}

final communityRewardRemoteServiceProvider =
    Provider<CommunityRewardRemoteService>((ref) {
  return CommunityRewardRemoteService();
});
