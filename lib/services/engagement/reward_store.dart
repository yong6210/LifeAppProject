import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/remote_config_providers.dart';
import 'package:life_app/services/engagement/community_reward_remote_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RewardState {
  const RewardState({
    required this.musicUnlocked,
    required this.routineBoostActiveUntil,
  });

  final bool musicUnlocked;
  final DateTime? routineBoostActiveUntil;

  bool get routineBoostActive =>
      routineBoostActiveUntil != null &&
      routineBoostActiveUntil!.isAfter(DateTime.now());

  @Deprecated('Use routineBoostActiveUntil instead.')
  DateTime? get premiumActiveUntil => routineBoostActiveUntil;

  @Deprecated('Use routineBoostActive instead.')
  bool get premiumActive => routineBoostActive;
}

enum _RewardExecutionMode { remote, local, blocked }

class RewardStore extends AsyncNotifier<RewardState> {
  static const _keyMusicUnlocked = 'reward_music_unlocked';
  static const _keyRoutineBoostUntil = 'reward_routine_boost_until';
  static const _legacyKeyPremiumUntil = 'reward_premium_until';

  late SharedPreferences _prefs;

  @override
  Future<RewardState> build() async {
    _prefs = await SharedPreferences.getInstance();
    await _migrateLegacyPremiumRewardKey();
    final localState = _readState();
    final remoteState = await _safeLoadRemoteState();
    if (remoteState == null || !remoteState.initialized) {
      return localState;
    }
    final synced = RewardState(
      musicUnlocked: remoteState.musicUnlocked,
      routineBoostActiveUntil: remoteState.routineBoostActiveUntil,
    );
    await _persistLocalState(synced);
    return synced;
  }

  Future<void> unlockMusicPack() async {
    await _prefs.setBool(_keyMusicUnlocked, true);
    state = AsyncData(
      RewardState(
        musicUnlocked: true,
        routineBoostActiveUntil: state.asData?.value.routineBoostActiveUntil,
      ),
    );
  }

  Future<void> activateRoutineBoostForDays(int days) async {
    final until = DateTime.now().add(Duration(days: days));
    await _prefs.setString(_keyRoutineBoostUntil, until.toIso8601String());
    state = AsyncData(
      RewardState(
        musicUnlocked: state.asData?.value.musicUnlocked ?? false,
        routineBoostActiveUntil: until,
      ),
    );
  }

  @Deprecated(
    'Use activateRoutineBoostForDays for community-only boost rewards.',
  )
  Future<void> activatePremiumForDays(int days) =>
      activateRoutineBoostForDays(days);

  RewardState _readState() {
    final musicUnlocked = _prefs.getBool(_keyMusicUnlocked) ?? false;
    final untilRaw = _prefs.getString(_keyRoutineBoostUntil) ??
        _prefs.getString(_legacyKeyPremiumUntil);
    final boostUntil = untilRaw == null ? null : DateTime.tryParse(untilRaw);
    return RewardState(
      musicUnlocked: musicUnlocked,
      routineBoostActiveUntil: boostUntil,
    );
  }

  Future<void> _migrateLegacyPremiumRewardKey() async {
    final newValue = _prefs.getString(_keyRoutineBoostUntil);
    if (newValue != null && newValue.isNotEmpty) {
      return;
    }
    final legacyValue = _prefs.getString(_legacyKeyPremiumUntil);
    if (legacyValue == null || legacyValue.isEmpty) {
      return;
    }
    await _prefs.setString(_keyRoutineBoostUntil, legacyValue);
    await _prefs.remove(_legacyKeyPremiumUntil);
  }

  Future<void> refreshFromServer() async {
    final remoteState = await _safeLoadRemoteState();
    if (remoteState == null || !remoteState.initialized) {
      return;
    }
    final next = RewardState(
      musicUnlocked: remoteState.musicUnlocked,
      routineBoostActiveUntil: remoteState.routineBoostActiveUntil,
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

  Future<void> _persistLocalState(RewardState value) async {
    await _prefs.setBool(_keyMusicUnlocked, value.musicUnlocked);
    if (value.routineBoostActiveUntil == null) {
      await _prefs.remove(_keyRoutineBoostUntil);
      return;
    }
    await _prefs.setString(
      _keyRoutineBoostUntil,
      value.routineBoostActiveUntil!.toIso8601String(),
    );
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
}

final rewardStoreProvider = AsyncNotifierProvider<RewardStore, RewardState>(
  RewardStore.new,
);
