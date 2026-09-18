import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/community/community_challenge_actions.dart';
import 'package:life_app/features/community/community_ui_helpers.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/community_challenge.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/community_challenges_provider.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/product_primitives.dart';

class CommunityChallengeCard extends ConsumerStatefulWidget {
  const CommunityChallengeCard({required this.challenge, super.key});

  final CommunityChallenge challenge;

  @override
  ConsumerState<CommunityChallengeCard> createState() =>
      _CommunityChallengeCardState();
}

class _CommunityChallengeCardState
    extends ConsumerState<CommunityChallengeCard> {
  bool _isLeaving = false;
  bool _isLogging = false;

  CommunityChallenge get _challenge => widget.challenge;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final members = _challenge.members;
    final focusAverage = members.isEmpty
        ? 0
        : (members.map((m) => m.focusMinutes).reduce((a, b) => a + b) /
                members.length)
            .round();
    final remainingDays = _challenge.endDate.difference(DateTime.now()).inDays;
    final statusLabel = switch (_challenge.status) {
      ChallengeStatus.active => l10n.tr('community_status_active'),
      ChallengeStatus.upcoming => l10n.tr('community_status_upcoming'),
      ChallengeStatus.completed => l10n.tr('community_status_completed'),
    };

    return GlassCard(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: _challenge.title,
            subtitle: _challenge.description,
            action: AppStatusBadge(
              label: statusLabel,
              tone: _challenge.status == ChallengeStatus.completed
                  ? AppStatusBadgeTone.neutral
                  : AppStatusBadgeTone.primary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              AppStatusBadge(
                label: l10n.tr('community_goal_minutes', {
                  'minutes': '${_challenge.goalMinutesPerDay}',
                }),
                icon: Icons.flag_outlined,
                tone: AppStatusBadgeTone.neutral,
              ),
              AppStatusBadge(
                label: l10n.tr('community_days_remaining', {
                  'days': '${remainingDays.clamp(0, 99)}',
                }),
                icon: Icons.schedule_outlined,
                tone: AppStatusBadgeTone.neutral,
              ),
              AppStatusBadge(
                label: l10n.tr(communityPrivacyLabelKey(_challenge.privacy)),
                icon: Icons.lock_outline_rounded,
                tone: AppStatusBadgeTone.neutral,
              ),
              AppStatusBadge(
                label: l10n.tr('community_member_count', {
                  'count': '${members.length}',
                }),
                icon: Icons.group_outlined,
                tone: AppStatusBadgeTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            l10n.tr('community_focus_average', {'minutes': '$focusAverage'}),
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          _MemberAvatars(members: members),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _isLeaving || _isLogging ? null : _leaveChallenge,
                  child: _isLeaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.tr('community_leave')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _isLeaving || _isLogging ? null : _updateProgress,
                  child: _isLogging
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.tr('community_log_focus_action')),
                ),
              ),
            ],
          ),
          if (_challenge.inviteCode != null) ...[
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: _copyInviteCode,
              icon: const Icon(Icons.share),
              label: Text(
                l10n.tr('community_invite_code', {
                  'code': _challenge.inviteCode!,
                }),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _leaveChallenge() async {
    final user = ref.read(authControllerProvider).value;
    if (user == null) {
      showCommunityAuthRequiredSnackbar(context);
      return;
    }

    setState(() => _isLeaving = true);
    await runCommunityAction<bool>(
      context: context,
      action: () async {
        await ref
            .read(communityChallengesProvider.notifier)
            .leave(_challenge.id);
        return true;
      },
    );
    if (!mounted) {
      return;
    }
    setState(() => _isLeaving = false);
  }

  Future<void> _updateProgress() async {
    final user = ref.read(authControllerProvider).value;
    if (user == null) {
      showCommunityAuthRequiredSnackbar(context);
      return;
    }

    final currentMember = _challenge.members.firstWhere(
      (member) => member.id == user.uid,
      orElse: () => const ChallengeMember(id: '', displayName: ''),
    );
    if (currentMember.id.isEmpty) {
      return;
    }

    setState(() => _isLogging = true);
    await runCommunityAction<bool>(
      context: context,
      action: () async {
        await ref.read(communityChallengesProvider.notifier).updateProgress(
              challengeId: _challenge.id,
              focusMinutes: currentMember.focusMinutes + 15,
            );
        return true;
      },
    );
    if (!mounted) {
      return;
    }
    setState(() => _isLogging = false);
  }

  void _copyInviteCode() {
    final inviteCode = _challenge.inviteCode;
    if (inviteCode == null) {
      return;
    }
    Clipboard.setData(ClipboardData(text: inviteCode));
    showCommunityMessageSnackbar(
      context,
      context.l10n.tr('community_copy_invite_success'),
    );
  }
}

class _MemberAvatars extends StatelessWidget {
  const _MemberAvatars({required this.members});

  final List<ChallengeMember> members;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: members.map(
        (member) {
          final safeName = safeCommunityDisplayName(member.displayName);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor:
                    theme.colorScheme.primary.withValues(alpha: 0.1),
                child: Text(
                  safeName.characters.first.toUpperCase(),
                  style: TextStyle(color: theme.colorScheme.primary),
                ),
              ),
              const SizedBox(height: 4),
              Text(safeName, style: theme.textTheme.bodySmall),
            ],
          );
        },
      ).toList(),
    );
  }
}
