import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/services/remote_config/remote_config_service.dart';
import 'package:life_app/providers/online_services_policy.dart';

final remoteConfigLoaderProvider =
    Provider<Future<RemoteConfigSnapshot> Function()>((ref) {
  return RemoteConfigService.fetch;
});

final remoteConfigProvider = FutureProvider<RemoteConfigSnapshot>((ref) async {
  if (!ref.watch(onlineServicesPolicyProvider).remoteConfig) {
    return RemoteConfigSnapshot.localDefaults;
  }
  return ref.watch(remoteConfigLoaderProvider)();
});

class CommunityRewardRolloutFlags {
  const CommunityRewardRolloutFlags({
    required this.remoteEnabled,
    required this.localFallbackEnabled,
    required this.fallbackUntilUtc,
    required this.fallbackUntilParseFailed,
  });

  final bool remoteEnabled;
  final bool localFallbackEnabled;
  final DateTime? fallbackUntilUtc;
  final bool fallbackUntilParseFailed;

  bool isLocalFallbackAllowedAt(DateTime nowUtc) {
    if (!localFallbackEnabled || fallbackUntilParseFailed) {
      return false;
    }
    final fallbackUntil = fallbackUntilUtc;
    if (fallbackUntil == null) {
      return true;
    }
    return nowUtc.isBefore(fallbackUntil);
  }
}

final communityRewardRolloutFlagsProvider =
    Provider<CommunityRewardRolloutFlags>((ref) {
  if (!ref.watch(onlineServicesPolicyProvider).communityEnabled) {
    return const CommunityRewardRolloutFlags(
      remoteEnabled: false,
      localFallbackEnabled: false,
      fallbackUntilUtc: null,
      fallbackUntilParseFailed: false,
    );
  }
  final remoteConfig = ref.watch(remoteConfigProvider);
  return remoteConfig.maybeWhen(
    data: (snapshot) {
      final parsedFallbackUntil = _parseFallbackUntil(
        snapshot.communityRewardsFallbackUntil,
      );
      return CommunityRewardRolloutFlags(
        remoteEnabled: snapshot.communityRewardsRemoteEnabled ?? true,
        localFallbackEnabled:
            snapshot.communityRewardsLocalFallbackEnabled ?? false,
        fallbackUntilUtc: parsedFallbackUntil.value,
        fallbackUntilParseFailed: parsedFallbackUntil.parseFailed,
      );
    },
    orElse: () => const CommunityRewardRolloutFlags(
      remoteEnabled: false,
      localFallbackEnabled: false,
      fallbackUntilUtc: null,
      fallbackUntilParseFailed: false,
    ),
  );
});

_FallbackUntilParseResult _parseFallbackUntil(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return const _FallbackUntilParseResult(value: null, parseFailed: false);
  }
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    return const _FallbackUntilParseResult(value: null, parseFailed: true);
  }
  return _FallbackUntilParseResult(value: parsed.toUtc(), parseFailed: false);
}

class _FallbackUntilParseResult {
  const _FallbackUntilParseResult({
    required this.value,
    required this.parseFailed,
  });

  final DateTime? value;
  final bool parseFailed;
}
