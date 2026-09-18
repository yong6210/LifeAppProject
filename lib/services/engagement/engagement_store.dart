import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/remote_config_providers.dart';
import 'package:life_app/services/analytics/community_reward_analytics.dart';
import 'package:life_app/services/engagement/community_reward_remote_service.dart';
import 'package:life_app/services/engagement/reward_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserEngagementState {
  const UserEngagementState({
    required this.coins,
    required this.dailyQuestCompleted,
    required this.streakDays,
    required this.totalCompletedDays,
    required this.premiumWeekPasses,
  });

  final int coins;
  final bool dailyQuestCompleted;
  final int streakDays;
  final int totalCompletedDays;
  // Legacy field name preserved for compatibility. This now represents
  // community-only routine boost passes, not app premium entitlement.
  final int premiumWeekPasses;

  int get routineBoostPasses => premiumWeekPasses;

  UserEngagementState copyWith({
    int? coins,
    bool? dailyQuestCompleted,
    int? streakDays,
    int? totalCompletedDays,
    int? premiumWeekPasses,
  }) {
    return UserEngagementState(
      coins: coins ?? this.coins,
      dailyQuestCompleted: dailyQuestCompleted ?? this.dailyQuestCompleted,
      streakDays: streakDays ?? this.streakDays,
      totalCompletedDays: totalCompletedDays ?? this.totalCompletedDays,
      premiumWeekPasses: premiumWeekPasses ?? this.premiumWeekPasses,
    );
  }
}

enum _RewardExecutionMode { remote, local, blocked }

class EngagementStore extends AsyncNotifier<UserEngagementState> {
  static const int _dailyQuestCoinReward = 15;
  static const int _routineBoostPassEveryDays = 45;
  static const int _musicPackPrice = 200;
  static const String _musicPackRewardId = 'music_pack';
  static const String _routineBoostWeekRewardId = 'routine_boost_7d';
  static const _keyCoins = 'engagement_coins';
  static const _keyQuestDate = 'engagement_daily_date';
  static const _keyStreak = 'engagement_streak_days';
  static const _keyTotalDays = 'engagement_total_days';
  // Legacy key is preserved to keep existing user data.
  static const _keyPremiumPasses = 'engagement_premium_passes';

  late SharedPreferences _prefs;

  @override
  Future<UserEngagementState> build() async {
    _prefs = await SharedPreferences.getInstance();
    final localState = _readState();
    final remoteState = await _safeLoadRemoteState();
    if (remoteState == null || !remoteState.initialized) {
      return localState;
    }
    final synced = _mapRemoteToLocal(remoteState);
    await _persistLocalState(synced);
    return synced;
  }

  Future<void> completeDailyQuest() async {
    final executionMode = _resolveRewardExecutionMode();
    final source = _eventSourceForMode(executionMode);
    final useRemoteRewards = executionMode == _RewardExecutionMode.remote;
    if (executionMode == _RewardExecutionMode.blocked) {
      await CommunityRewardAnalytics.logDailyClaimFailed(
        source: source,
        error: 'unavailable',
      );
      throw _rolloutUnavailableException();
    }

    final before = state.asData?.value ?? await future;
    if (!useRemoteRewards && before.dailyQuestCompleted) {
      await CommunityRewardAnalytics.logDailyClaimFailed(
        source: source,
        error: 'failed-precondition',
      );
      return;
    }

    if (!useRemoteRewards) {
      await _completeDailyQuestLocally();
      final after = state.asData?.value ?? await future;
      await CommunityRewardAnalytics.logDailyClaimSuccess(
        source: source,
        coinsBalance: after.coins,
        streakDays: after.streakDays,
        totalDays: after.totalCompletedDays,
        routineBoostPasses: after.routineBoostPasses,
        passGranted: after.routineBoostPasses > before.routineBoostPasses,
      );
      return;
    }

    final service = ref.read(communityRewardRemoteServiceProvider);
    try {
      final remoteState = await service.claimDailyQuest(
        idempotencyKey: service.createIdempotencyKey('community_claim_daily'),
      );
      await _applyRemoteState(remoteState);
      final after = state.asData?.value ?? await future;
      await CommunityRewardAnalytics.logDailyClaimSuccess(
        source: source,
        coinsBalance: after.coins,
        streakDays: after.streakDays,
        totalDays: after.totalCompletedDays,
        routineBoostPasses: after.routineBoostPasses,
        passGranted: after.routineBoostPasses > before.routineBoostPasses,
      );
    } on FirebaseFunctionsException catch (error) {
      await CommunityRewardAnalytics.logDailyClaimFailed(
        source: source,
        error: error,
      );
      if (_isPreconditionError(error)) {
        final remoteState = await _safeLoadRemoteState();
        if (remoteState != null && remoteState.initialized) {
          await _applyRemoteState(remoteState);
        }
        return;
      }
      rethrow;
    } catch (error) {
      await CommunityRewardAnalytics.logDailyClaimFailed(
        source: source,
        error: error,
      );
      rethrow;
    }
  }

  Future<bool> spendCoins(int amount) async {
    return _spendCoinsWithExecutionMode(
      amount: amount,
      executionMode: _resolveRewardExecutionMode(),
    );
  }

  Future<bool> _spendCoinsWithExecutionMode({
    required int amount,
    required _RewardExecutionMode executionMode,
  }) async {
    final resolvedMode = executionMode;
    if (resolvedMode == _RewardExecutionMode.blocked) {
      throw _rolloutUnavailableException();
    }

    if (resolvedMode == _RewardExecutionMode.remote) {
      if (amount != _musicPackPrice) {
        return false;
      }
      final service = ref.read(communityRewardRemoteServiceProvider);
      try {
        final remoteState = await service.redeemReward(
          idempotencyKey:
              service.createIdempotencyKey('community_redeem_music'),
          rewardId: _musicPackRewardId,
        );
        await _applyRemoteState(remoteState);
        ref.invalidate(rewardStoreProvider);
        return true;
      } on FirebaseFunctionsException catch (error) {
        if (_isPreconditionError(error)) {
          return false;
        }
        rethrow;
      }
    }

    final current = state.asData?.value ?? await future;
    if (current.coins < amount) {
      return false;
    }
    final updated = current.coins - amount;
    await _prefs.setInt(_keyCoins, updated);
    state = AsyncData(current.copyWith(coins: updated));
    return true;
  }

  Future<void> setCoins(int coins) async {
    final current = state.asData?.value ?? await future;
    await _prefs.setInt(_keyCoins, coins);
    state = AsyncData(current.copyWith(coins: coins));
  }

  Future<void> consumeRoutineBoostPass() async {
    await _consumeRoutineBoostPassWithExecutionMode(
      executionMode: _resolveRewardExecutionMode(),
    );
  }

  Future<void> _consumeRoutineBoostPassWithExecutionMode({
    required _RewardExecutionMode executionMode,
  }) async {
    final resolvedMode = executionMode;
    if (resolvedMode == _RewardExecutionMode.blocked) {
      throw _rolloutUnavailableException();
    }

    if (resolvedMode == _RewardExecutionMode.remote) {
      final service = ref.read(communityRewardRemoteServiceProvider);
      try {
        final remoteState = await service.redeemReward(
          idempotencyKey: service.createIdempotencyKey(
            'community_redeem_routine_boost',
          ),
          rewardId: _routineBoostWeekRewardId,
        );
        await _applyRemoteState(remoteState);
        ref.invalidate(rewardStoreProvider);
      } on FirebaseFunctionsException catch (error) {
        if (_isPreconditionError(error)) {
          return;
        }
        rethrow;
      }
      return;
    }

    final current = state.asData?.value ?? await future;
    if (current.premiumWeekPasses <= 0) return;
    final passes = current.premiumWeekPasses - 1;
    await _prefs.setInt(_keyPremiumPasses, passes);
    state = AsyncData(current.copyWith(premiumWeekPasses: passes));
  }

  Future<bool> redeemMusicPack() async {
    final executionMode = _resolveRewardExecutionMode();
    final source = _eventSourceForMode(executionMode);
    final useRemoteRewards = executionMode == _RewardExecutionMode.remote;
    if (executionMode == _RewardExecutionMode.blocked) {
      await CommunityRewardAnalytics.logRedeemFailed(
        rewardId: CommunityRewardEventRewardId.musicPack,
        source: source,
        error: 'unavailable',
      );
      throw _rolloutUnavailableException();
    }

    try {
      final spent = await _spendCoinsWithExecutionMode(
        amount: _musicPackPrice,
        executionMode: executionMode,
      );
      if (!spent) {
        await CommunityRewardAnalytics.logRedeemFailed(
          rewardId: CommunityRewardEventRewardId.musicPack,
          source: source,
          error: 'failed-precondition',
        );
        return false;
      }
      if (!useRemoteRewards) {
        await ref.read(rewardStoreProvider.notifier).unlockMusicPack();
      }
      final engagement = state.asData?.value ?? await future;
      final rewardState = ref.read(rewardStoreProvider).asData?.value;
      await CommunityRewardAnalytics.logRedeemSuccess(
        rewardId: CommunityRewardEventRewardId.musicPack,
        source: source,
        coinsBalance: engagement.coins,
        routineBoostPasses: engagement.routineBoostPasses,
        musicUnlocked: true,
        routineBoostActive: rewardState?.routineBoostActive ?? false,
      );
      return true;
    } on FirebaseFunctionsException catch (error) {
      await CommunityRewardAnalytics.logRedeemFailed(
        rewardId: CommunityRewardEventRewardId.musicPack,
        source: source,
        error: error,
      );
      rethrow;
    } catch (error) {
      await CommunityRewardAnalytics.logRedeemFailed(
        rewardId: CommunityRewardEventRewardId.musicPack,
        source: source,
        error: error,
      );
      rethrow;
    }
  }

  Future<bool> redeemRoutineBoostWeek() async {
    final executionMode = _resolveRewardExecutionMode();
    final source = _eventSourceForMode(executionMode);
    final useRemoteRewards = executionMode == _RewardExecutionMode.remote;
    if (executionMode == _RewardExecutionMode.blocked) {
      await CommunityRewardAnalytics.logRedeemFailed(
        rewardId: CommunityRewardEventRewardId.routineBoost7d,
        source: source,
        error: 'unavailable',
      );
      throw _rolloutUnavailableException();
    }

    final before = state.asData?.value ?? await future;
    if (before.routineBoostPasses <= 0) {
      await CommunityRewardAnalytics.logRedeemFailed(
        rewardId: CommunityRewardEventRewardId.routineBoost7d,
        source: source,
        error: 'failed-precondition',
      );
      return false;
    }
    try {
      await _consumeRoutineBoostPassWithExecutionMode(
        executionMode: executionMode,
      );
      final after = state.asData?.value ?? await future;
      if (after.routineBoostPasses >= before.routineBoostPasses) {
        await CommunityRewardAnalytics.logRedeemFailed(
          rewardId: CommunityRewardEventRewardId.routineBoost7d,
          source: source,
          error: 'failed-precondition',
        );
        return false;
      }
      if (!useRemoteRewards) {
        await ref
            .read(rewardStoreProvider.notifier)
            .activateRoutineBoostForDays(7);
      }
      final rewardState = ref.read(rewardStoreProvider).asData?.value;
      await CommunityRewardAnalytics.logRedeemSuccess(
        rewardId: CommunityRewardEventRewardId.routineBoost7d,
        source: source,
        coinsBalance: after.coins,
        routineBoostPasses: after.routineBoostPasses,
        musicUnlocked: rewardState?.musicUnlocked ?? false,
        routineBoostActive: true,
      );
      return true;
    } on FirebaseFunctionsException catch (error) {
      await CommunityRewardAnalytics.logRedeemFailed(
        rewardId: CommunityRewardEventRewardId.routineBoost7d,
        source: source,
        error: error,
      );
      rethrow;
    } catch (error) {
      await CommunityRewardAnalytics.logRedeemFailed(
        rewardId: CommunityRewardEventRewardId.routineBoost7d,
        source: source,
        error: error,
      );
      rethrow;
    }
  }

  @Deprecated('Use consumeRoutineBoostPass for community-only boost rewards.')
  Future<void> consumePremiumPass() => consumeRoutineBoostPass();

  Future<void> _completeDailyQuestLocally() async {
    final current = state.asData?.value ?? await future;
    if (current.dailyQuestCompleted) return;

    final updatedCoins = current.coins + _dailyQuestCoinReward;
    final updatedStreak = current.streakDays + 1;
    final updatedTotalDays = current.totalCompletedDays + 1;
    final earnedPass = updatedTotalDays % _routineBoostPassEveryDays == 0;
    final passes =
        earnedPass ? current.premiumWeekPasses + 1 : current.premiumWeekPasses;

    final next = current.copyWith(
      coins: updatedCoins,
      dailyQuestCompleted: true,
      streakDays: updatedStreak,
      totalCompletedDays: updatedTotalDays,
      premiumWeekPasses: passes,
    );
    await _persistLocalState(next);
    state = AsyncData(next);
  }

  Future<CommunityRewardRemoteState?> _safeLoadRemoteState() async {
    if (_resolveRewardExecutionMode() != _RewardExecutionMode.remote) {
      return null;
    }
    try {
      return await ref
          .read(communityRewardRemoteServiceProvider)
          .getRewardState();
    } catch (_) {
      return null;
    }
  }

  Future<void> _applyRemoteState(CommunityRewardRemoteState remoteState) async {
    final next = _mapRemoteToLocal(remoteState);
    await _persistLocalState(next);
    state = AsyncData(next);
  }

  UserEngagementState _mapRemoteToLocal(
      CommunityRewardRemoteState remoteState) {
    return UserEngagementState(
      coins: remoteState.coins,
      dailyQuestCompleted: remoteState.dailyQuestCompleted,
      streakDays: remoteState.streakDays,
      totalCompletedDays: remoteState.totalCompletedDays,
      premiumWeekPasses: remoteState.routineBoostPasses,
    );
  }

  Future<void> _persistLocalState(UserEngagementState stateValue) async {
    await _prefs.setInt(_keyCoins, stateValue.coins);
    await _prefs.setInt(
      _keyQuestDate,
      stateValue.dailyQuestCompleted ? _todayKey() : -1,
    );
    await _prefs.setInt(_keyStreak, stateValue.streakDays);
    await _prefs.setInt(_keyTotalDays, stateValue.totalCompletedDays);
    await _prefs.setInt(_keyPremiumPasses, stateValue.premiumWeekPasses);
  }

  _RewardExecutionMode _resolveRewardExecutionMode() {
    final auth = ref.read(firebaseAuthProvider);
    if (auth?.currentUser == null) {
      return _RewardExecutionMode.local;
    }

    final rolloutFlags = ref.read(communityRewardRolloutFlagsProvider);
    if (rolloutFlags.remoteEnabled) {
      return _RewardExecutionMode.remote;
    }
    final nowUtc = DateTime.now().toUtc();
    if (rolloutFlags.isLocalFallbackAllowedAt(nowUtc)) {
      return _RewardExecutionMode.local;
    }
    return _RewardExecutionMode.blocked;
  }

  CommunityRewardEventSource _eventSourceForMode(
    _RewardExecutionMode executionMode,
  ) {
    switch (executionMode) {
      case _RewardExecutionMode.remote:
        return CommunityRewardEventSource.remote;
      case _RewardExecutionMode.local:
        return CommunityRewardEventSource.local;
      case _RewardExecutionMode.blocked:
        return CommunityRewardEventSource.remote;
    }
  }

  FirebaseFunctionsException _rolloutUnavailableException() {
    return FirebaseFunctionsException(
      code: 'unavailable',
      message: 'Community rewards are temporarily unavailable.',
    );
  }

  bool _isPreconditionError(FirebaseFunctionsException error) {
    final code = error.code.toLowerCase();
    return code == 'failed-precondition' ||
        code == 'already-exists' ||
        code == 'resource-exhausted';
  }

  UserEngagementState _readState() {
    final todayKey = _todayKey();
    final lastQuestDay = _prefs.getInt(_keyQuestDate) ?? -1;
    final dailyCompleted = lastQuestDay == todayKey;
    return UserEngagementState(
      coins: _prefs.getInt(_keyCoins) ?? 0,
      dailyQuestCompleted: dailyCompleted,
      streakDays: _prefs.getInt(_keyStreak) ?? 0,
      totalCompletedDays: _prefs.getInt(_keyTotalDays) ?? 0,
      premiumWeekPasses: _prefs.getInt(_keyPremiumPasses) ?? 0,
    );
  }

  int _todayKey() {
    final now = DateTime.now();
    return now.year * 10000 + now.month * 100 + now.day;
  }
}

final engagementStoreProvider =
    AsyncNotifierProvider<EngagementStore, UserEngagementState>(
  EngagementStore.new,
);
