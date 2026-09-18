import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/design/design_tokens.dart';
import 'package:life_app/features/life_buddy/life_buddy_models.dart';
import 'package:life_app/features/life_buddy/life_buddy_service.dart';
import 'package:life_app/features/life_buddy/life_buddy_state_controller.dart';
import 'package:life_app/features/life_buddy/life_buddy_ui_helpers.dart';
import 'package:life_app/features/life_buddy/life_buddy_quest_ui.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/life_buddy_providers.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/services/analytics/life_buddy_analytics.dart';
import 'package:life_app/services/engagement/engagement_store.dart';
import 'package:life_app/services/life_buddy/life_buddy_quest_store.dart';
import 'package:life_app/services/subscription/revenuecat_service.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/modern_animations.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';
import 'package:life_app/providers/online_services_policy.dart';

part 'life_buddy_sections.dart';

class LifeBuddyPage extends ConsumerWidget {
  const LifeBuddyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final onlineRewards =
        ref.watch(onlineServicesPolicyProvider).buddyRewardsEnabled;
    final stateAsync = ref.watch(lifeBuddyStateProvider);
    final buffs = ref.watch(lifeBuddyBuffsProvider);
    final service = ref.watch(lifeBuddyServiceProvider);
    final isPremium = ref.watch(
      premiumStatusProvider.select((value) => value.isPremium),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('lifebuddy_page_title'))),
      body: stateAsync.when(
        loading: () => const AppPageFrame(
          maxWidth: 960,
          safeArea: false,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (error, stackTrace) {
          return AppPageFrame(
            maxWidth: 960,
            safeArea: false,
            child: Center(
              child: GlassCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l10n.tr('lifebuddy_state_error')),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => ref.invalidate(lifeBuddyStateProvider),
                      child: Text(l10n.tr('lifebuddy_retry')),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
        data: (state) {
          final xpNeeded = service.experienceForNextLevel(state.level);
          final xpProgress = xpNeeded <= 0
              ? 0.0
              : (state.experience / xpNeeded).clamp(0.0, 1.0);
          final slotWidgets = [
            for (final slot in DecorSlot.values)
              _DecorSlotCard(
                slot: slot,
                state: state,
                isPremiumUser: isPremium,
                service: service,
              ),
          ];
          final upcomingDecor = service.upcomingDecor(
            currentLevel: state.level,
            limit: 3,
          );

          return AppPageFrame(
            maxWidth: 960,
            safeArea: false,
            child: SingleChildScrollView(
              padding: DesignSpacing.screenPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _MoodHeader(state: state),
                  const SizedBox(height: 24),
                  _ProgressCard(
                    level: state.level,
                    experience: state.experience,
                    xpNeeded: xpNeeded,
                    progress: xpProgress,
                  ),
                  const SizedBox(height: 24),
                  _BuffSummary(buffs: buffs),
                  const SizedBox(height: 24),
                  if (onlineRewards)
                    _QuestActionCard(level: state.level)
                  else
                    AppInfoBanner(
                      icon: Icons.info_outline,
                      message: l10n.tr('lifebuddy_local_description'),
                    ),
                  const SizedBox(height: 24),
                  if (onlineRewards) ...[
                    const _CoinBalanceBanner(),
                    const SizedBox(height: 24),
                    _UpcomingDecorCard(
                      items: upcomingDecor,
                      currentLevel: state.level,
                    ),
                    const SizedBox(height: 24),
                  ],
                  ...slotWidgets,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
