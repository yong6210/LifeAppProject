import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/design/design_tokens.dart';
import 'package:life_app/features/community/community_challenge_actions.dart';
import 'package:life_app/features/community/widgets/community_challenge_card.dart';
import 'package:life_app/features/community/widgets/community_create_challenge_sheet.dart';
import 'package:life_app/features/community/widgets/community_engagement_card.dart';
import 'package:life_app/features/community/widgets/community_join_challenge_sheet.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/community_challenges_provider.dart';
import 'package:life_app/services/engagement/engagement_store.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';
import 'package:life_app/providers/online_services_policy.dart';

class CommunityChallengesPage extends ConsumerWidget {
  const CommunityChallengesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(onlineServicesPolicyProvider).communityEnabled) {
      return Scaffold(
        appBar: AppBar(title: Text(context.l10n.tr('community_title'))),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: AppInfoBanner(
            icon: Icons.info_outline,
            message: context.l10n.tr('community_local_unavailable'),
          ),
        ),
      );
    }
    final challengesAsync = ref.watch(communityChallengesProvider);
    final engagementState = ref.watch(engagementStoreProvider);
    final isSignedIn = ref.watch(authControllerProvider).value != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.tr('community_title')),
        actions: [
          IconButton(
            tooltip: context.l10n.tr('community_join_button'),
            icon: const Icon(Icons.group_add_outlined),
            onPressed: () {
              if (!isSignedIn) {
                showCommunityAuthRequiredSnackbar(context);
                return;
              }
              showCommunityJoinSheet(context);
            },
          ),
        ],
      ),
      body: AppPageFrame(
        maxWidth: 920,
        safeArea: false,
        child: challengesAsync.when(
          data: (challenges) => ListView(
            padding: DesignSpacing.screenPadding.copyWith(bottom: 88),
            children: [
              GlassCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AppIconBadge(
                      icon: Icons.groups_rounded,
                      size: 52,
                      iconSize: 28,
                      borderRadius: 18,
                    ),
                    const SizedBox(height: 16),
                    AppSectionHeader(
                      title: context.l10n.tr('community_title'),
                      subtitle: context.l10n.tr('community_my_challenges'),
                      action: isSignedIn
                          ? AppStatusBadge(
                              label: context.l10n.tr('community_join_button'),
                              tone: AppStatusBadgeTone.secondary,
                            )
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              engagementState.when(
                data: (state) => CommunityEngagementCard(state: state),
                loading: () => const CommunityEngagementShimmer(),
                error: (error, _) =>
                    CommunityEngagementError(message: '$error'),
              ),
              const SizedBox(height: 16),
              AppSectionHeader(
                title: context.l10n.tr('community_my_challenges'),
              ),
              const SizedBox(height: 12),
              ...challenges.map(
                (challenge) => CommunityChallengeCard(challenge: challenge),
              ),
              if (challenges.isEmpty)
                AppFeedbackCard(
                  icon: Icons.inbox_outlined,
                  message: context.l10n.tr('community_empty_state'),
                  backgroundColor:
                      AppTheme.brandSecondary.withValues(alpha: 0.16),
                  foregroundColor: Theme.of(context).colorScheme.onSurface,
                ),
            ],
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: AppFeedbackCard(
              icon: Icons.error_outline_rounded,
              message: context.l10n.tr('generic_error_short', {
                'error': '$error',
              }),
              backgroundColor: Theme.of(context)
                  .colorScheme
                  .errorContainer
                  .withValues(alpha: 0.38),
              foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () {
          if (!isSignedIn) {
            showCommunityAuthRequiredSnackbar(context);
            return;
          }
          showCommunityCreateSheet(context);
        },
        icon: const Icon(Icons.add),
        label: Text(context.l10n.tr('community_new_challenge')),
      ),
    );
  }
}
