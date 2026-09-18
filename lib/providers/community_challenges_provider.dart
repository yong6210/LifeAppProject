import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/account/profile_repository.dart';
import 'package:life_app/features/community/community_repository.dart';
import 'package:life_app/models/community_challenge.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/remote_config_providers.dart';
import 'package:life_app/providers/online_services_policy.dart';

final communityChallengesProvider = AsyncNotifierProvider<
    CommunityChallengesNotifier, List<CommunityChallenge>>(
  CommunityChallengesNotifier.new,
);

class ChallengeTemplateInfo {
  const ChallengeTemplateInfo({
    required this.title,
    required this.description,
    required this.defaultDurationDays,
    required this.defaultGoalMinutes,
  });

  final String title;
  final String description;
  final int defaultDurationDays;
  final int defaultGoalMinutes;

  factory ChallengeTemplateInfo.fromJson(Map<String, dynamic> json) {
    final title = json['title'] is String ? json['title'] as String : '';
    final description =
        json['description'] is String ? json['description'] as String : '';
    final defaultDurationDays = _parsePositiveInt(
      json['defaultDurationDays'],
      fallback: 7,
    );
    final defaultGoalMinutes = _parsePositiveInt(
      json['defaultGoalMinutes'],
      fallback: 15,
    );

    return ChallengeTemplateInfo(
      title: title.trim().isEmpty ? 'Untitled Template' : title,
      description: description,
      defaultDurationDays: defaultDurationDays,
      defaultGoalMinutes: defaultGoalMinutes,
    );
  }
}

final defaultTemplateCatalog = <ChallengeTemplate, ChallengeTemplateInfo>{
  ChallengeTemplate.focusSprint: const ChallengeTemplateInfo(
    title: 'Focus Sprint',
    description: 'Stay accountable with daily 25-minute focus sessions.',
    defaultDurationDays: 5,
    defaultGoalMinutes: 25,
  ),
  ChallengeTemplate.restReset: const ChallengeTemplateInfo(
    title: 'Rest Reset',
    description: 'Take a restorative break to reset energy.',
    defaultDurationDays: 7,
    defaultGoalMinutes: 10,
  ),
  ChallengeTemplate.sleepWindDown: const ChallengeTemplateInfo(
    title: 'Sleep Wind-down',
    description: 'Wind down each night with a calming routine.',
    defaultDurationDays: 10,
    defaultGoalMinutes: 15,
  ),
};

final challengeTemplatesProvider =
    FutureProvider<Map<ChallengeTemplate, ChallengeTemplateInfo>>((ref) async {
  final remoteConfig = await ref.watch(remoteConfigProvider.future);
  final jsonString = remoteConfig.challengeTemplatesJson;

  if (jsonString != null && jsonString.isNotEmpty) {
    try {
      final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
      final templates = <ChallengeTemplate, ChallengeTemplateInfo>{};
      for (final entry in decoded.entries) {
        final templateKey = _templateFromName(entry.key);
        if (templateKey == null) {
          continue;
        }
        if (entry.value is! Map) {
          continue;
        }
        final templateInfo = ChallengeTemplateInfo.fromJson(
          Map<String, dynamic>.from(entry.value as Map),
        );
        templates[templateKey] = templateInfo;
      }
      if (templates.isNotEmpty) {
        return templates;
      }
      return defaultTemplateCatalog;
    } catch (_) {
      // Fallback to default if parsing fails
      return defaultTemplateCatalog;
    }
  }

  return defaultTemplateCatalog;
});

class CommunityChallengesNotifier
    extends AsyncNotifier<List<CommunityChallenge>> {
  void _requireEnabled() {
    if (!ref.read(onlineServicesPolicyProvider).communityEnabled) {
      throw UnsupportedError('Online community is disabled in this build.');
    }
  }

  @override
  Future<List<CommunityChallenge>> build() async {
    if (!ref.watch(onlineServicesPolicyProvider).communityEnabled) return [];
    final user = ref.watch(authControllerProvider).value;
    if (user == null) return [];

    final repo = ref.watch(communityRepositoryProvider);
    final challenges = await repo.getChallenges(user.uid).first;
    return challenges;
  }

  Future<CommunityChallenge> createChallenge({
    required ChallengeTemplate template,
    required String title,
    required String description,
    required int durationDays,
    required int goalMinutes,
    required ChallengePrivacy privacy,
  }) async {
    _requireEnabled();
    final user = ref.read(authControllerProvider).value;
    if (user == null) throw Exception('User not authenticated');

    final userProfile = await ref.read(userProfileProvider.future);
    final displayName = userProfile?.displayName ?? 'You';
    final avatarUrl = userProfile?.avatarUrl;
    final premiumTier = _normalizePremiumTier(userProfile?.premiumTier);

    final repo = ref.read(communityRepositoryProvider);
    final now = DateTime.now();
    final start = now;
    final end = start.add(Duration(days: durationDays));
    final inviteCode =
        privacy == ChallengePrivacy.codeInvite ? _generateInviteCode() : null;

    final challenge = CommunityChallenge(
      id: 'challenge_${now.millisecondsSinceEpoch}',
      title: title,
      description: description,
      template: template,
      startDate: start,
      endDate: end,
      goalMinutesPerDay: goalMinutes,
      privacy: privacy,
      status: ChallengeStatus.active,
      ownerId: user.uid,
      members: [
        ChallengeMember(
          id: user.uid,
          displayName: displayName,
          focusMinutes: 0,
          joinedAt: start,
          avatarUrl: avatarUrl,
          premiumTier: premiumTier,
        ),
      ],
      inviteCode: inviteCode,
    );

    await repo.createChallenge(challenge);
    ref.invalidateSelf();
    return challenge;
  }

  Future<void> join(String challengeId, ChallengeMember member) async {
    _requireEnabled();
    final repo = ref.read(communityRepositoryProvider);
    await repo.joinChallenge(challengeId, member);
    ref.invalidateSelf();
  }

  Future<void> leave(String challengeId) async {
    _requireEnabled();
    final user = ref.read(authControllerProvider).value;
    if (user == null) throw Exception('User not authenticated');

    final repo = ref.read(communityRepositoryProvider);
    await repo.leaveChallenge(challengeId, user.uid);
    ref.invalidateSelf();
  }

  Future<void> updateProgress({
    required String challengeId,
    required int focusMinutes,
  }) async {
    _requireEnabled();
    final user = ref.read(authControllerProvider).value;
    if (user == null) throw Exception('User not authenticated');

    final repo = ref.read(communityRepositoryProvider);
    await repo.updateProgress(
      challengeId: challengeId,
      memberId: user.uid,
      focusMinutes: focusMinutes,
    );
    ref.invalidateSelf();
  }

  Future<bool> joinByInviteCode(String code) async {
    _requireEnabled();
    final user = ref.read(authControllerProvider).value;
    if (user == null) throw Exception('User not authenticated');

    final normalizedCode = code.trim().toUpperCase();
    if (normalizedCode.isEmpty) {
      return false;
    }

    final repo = ref.read(communityRepositoryProvider);
    final targetChallenge = await repo.getChallengeByInviteCode(normalizedCode);

    if (targetChallenge == null) {
      return false;
    }

    final userProfile = await ref.read(userProfileProvider.future);
    final displayName = userProfile?.displayName ?? 'You';
    final avatarUrl = userProfile?.avatarUrl;
    final premiumTier = _normalizePremiumTier(userProfile?.premiumTier);

    final member = ChallengeMember(
      id: user.uid,
      displayName: displayName,
      joinedAt: DateTime.now(),
      avatarUrl: avatarUrl,
      premiumTier: premiumTier,
    );

    await join(targetChallenge.id, member);
    return true;
  }
}

String _generateInviteCode() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final random = Random();
  return List.generate(6, (_) => chars[random.nextInt(chars.length)]).join();
}

ChallengeTemplate? _templateFromName(String raw) {
  for (final template in ChallengeTemplate.values) {
    if (template.name == raw) {
      return template;
    }
  }
  return null;
}

int _parsePositiveInt(dynamic raw, {required int fallback}) {
  final int value;
  if (raw is int) {
    value = raw;
  } else if (raw is num) {
    value = raw.toInt();
  } else if (raw is String) {
    value = int.tryParse(raw) ?? fallback;
  } else {
    value = fallback;
  }
  return value <= 0 ? fallback : value;
}

String _normalizePremiumTier(String? raw) {
  final normalized = raw?.trim().toLowerCase() ?? '';
  if (normalized == 'premium' || normalized == 'pro' || normalized == 'plus') {
    return 'premium';
  }
  return 'free';
}
