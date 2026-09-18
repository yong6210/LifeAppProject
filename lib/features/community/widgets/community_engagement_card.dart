import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:intl/intl.dart';
import 'package:life_app/features/community/community_challenge_actions.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/services/engagement/engagement_store.dart';
import 'package:life_app/services/engagement/reward_store.dart';
import 'package:life_app/services/subscription/revenuecat_service.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/product_primitives.dart';

class CommunityEngagementCard extends ConsumerWidget {
  const CommunityEngagementCard({required this.state, super.key});

  final UserEngagementState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('community_balance_title'),
            subtitle: l10n.tr('community_coin_balance', {
              'coins': '${state.coins}',
            }),
            action: const Icon(
              Icons.emoji_events_outlined,
              color: AppTheme.brandPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              AppStatusBadge(
                icon: Icons.calendar_today_outlined,
                label: l10n.tr('community_streak_days', {
                  'days': '${state.streakDays}',
                }),
                tone: AppStatusBadgeTone.secondary,
              ),
              AppStatusBadge(
                icon: Icons.card_giftcard_outlined,
                label: l10n.tr('community_routine_boost_passes', {
                  'count': '${state.routineBoostPasses}',
                }),
                tone: AppStatusBadgeTone.secondary,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (state.dailyQuestCompleted)
            AppInfoBanner(
              icon: Icons.check_circle_outline_rounded,
              message: l10n.tr('community_daily_completed'),
              backgroundColor: AppTheme.brandSecondary.withValues(alpha: 0.16),
              foregroundColor: theme.colorScheme.onSurface,
            ),
          if (state.dailyQuestCompleted) const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackButtons = constraints.maxWidth < 420;
              final completeButton = FilledButton.icon(
                onPressed: state.dailyQuestCompleted
                    ? null
                    : () async {
                        final done = await runCommunityAction<bool>(
                          context: context,
                          action: () async {
                            await ref
                                .read(engagementStoreProvider.notifier)
                                .completeDailyQuest();
                            return true;
                          },
                        );
                        if (done != true || !context.mounted) {
                          return;
                        }
                        await ref
                            .read(rewardStoreProvider.notifier)
                            .refreshFromServer();
                        if (!context.mounted) {
                          return;
                        }
                        showCommunityMessageSnackbar(
                          context,
                          l10n.tr('community_daily_reward'),
                        );
                      },
                icon: const Icon(Icons.check_circle_outline),
                label: Text(
                  state.dailyQuestCompleted
                      ? l10n.tr('community_daily_completed')
                      : l10n.tr('community_daily_complete'),
                ),
              );
              final spendButton = _SpendCoinsButton(state: state);
              if (stackButtons) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    completeButton,
                    const SizedBox(height: 12),
                    spendButton,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: completeButton),
                  const SizedBox(width: 12),
                  Expanded(child: spendButton),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SpendCoinsButton extends ConsumerWidget {
  const _SpendCoinsButton({required this.state});

  final UserEngagementState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final isPremiumBySubscription = ref.watch(isPremiumProvider);
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
      ),
      onPressed: () =>
          _showStoreSheet(context, ref, l10n, isPremiumBySubscription),
      icon: const Icon(Icons.shopping_bag_outlined),
      label: Text(l10n.tr('community_store_button')),
    );
  }

  Future<void> _showStoreSheet(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    bool isPremiumBySubscription,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return Consumer(
          builder: (context, sheetRef, _) {
            final rewardState =
                sheetRef.watch(rewardStoreProvider).asData?.value;
            final engagementState =
                sheetRef.watch(engagementStoreProvider).asData?.value ?? state;
            final routineBoostUntil = rewardState?.routineBoostActiveUntil;

            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
              ),
              child: GlassCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppSectionHeader(
                      title: l10n.tr('community_store_button'),
                      subtitle: l10n.tr('community_coin_balance', {
                        'coins': '${engagementState.coins}',
                      }),
                    ),
                    const SizedBox(height: 12),
                    AppInfoBanner(
                      icon: Icons.info_outline_rounded,
                      message: isPremiumBySubscription
                          ? l10n.tr('community_store_premium_active_notice')
                          : l10n.tr('community_store_premium_notice'),
                      backgroundColor: AppTheme.brandSecondary.withValues(
                        alpha: 0.16,
                      ),
                      foregroundColor:
                          Theme.of(sheetContext).colorScheme.onSurface,
                    ),
                    const SizedBox(height: 16),
                    _RewardTile(
                      icon: Icons.music_note,
                      title: l10n.tr('community_store_music_pack'),
                      price: 200,
                      coinLabel: l10n.tr('community_coin_label'),
                      unlockedLabel: l10n.tr('community_item_unlocked'),
                      isUnlocked: rewardState?.musicUnlocked ?? false,
                      onPurchase: () async {
                        final success = await sheetRef
                            .read(engagementStoreProvider.notifier)
                            .redeemMusicPack();
                        if (success) {
                          await sheetRef
                              .read(rewardStoreProvider.notifier)
                              .refreshFromServer();
                        }
                        return success;
                      },
                      successMessage: l10n.tr('community_purchase_music'),
                      failureMessage:
                          l10n.tr('community_purchase_insufficient'),
                    ),
                    const SizedBox(height: 12),
                    _RewardTile(
                      icon: Icons.local_fire_department_outlined,
                      title: l10n.tr('community_store_routine_boost_week'),
                      price: 0,
                      coinLabel: l10n.tr('community_coin_label'),
                      subtitle: routineBoostUntil == null
                          ? l10n.tr('community_routine_boost_passes', {
                              'count': '${engagementState.routineBoostPasses}',
                            })
                          : l10n.tr('community_routine_boost_active_until', {
                              'date': DateFormat.yMd().add_Hm().format(
                                    routineBoostUntil.toLocal(),
                                  ),
                            }),
                      isUnlocked: rewardState?.routineBoostActive ?? false,
                      onPurchase: () async {
                        final success = await sheetRef
                            .read(engagementStoreProvider.notifier)
                            .redeemRoutineBoostWeek();
                        if (success) {
                          await sheetRef
                              .read(rewardStoreProvider.notifier)
                              .refreshFromServer();
                        }
                        return success;
                      },
                      successMessage:
                          l10n.tr('community_purchase_routine_boost'),
                      failureMessage:
                          l10n.tr('community_purchase_insufficient'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _RewardTile extends StatefulWidget {
  const _RewardTile({
    required this.icon,
    required this.title,
    required this.price,
    required this.coinLabel,
    required this.successMessage,
    required this.failureMessage,
    required this.onPurchase,
    this.isUnlocked = false,
    this.unlockedLabel,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final int price;
  final String coinLabel;
  final String successMessage;
  final String failureMessage;
  final Future<bool> Function() onPurchase;
  final bool isUnlocked;
  final String? unlockedLabel;
  final String? subtitle;

  @override
  State<_RewardTile> createState() => _RewardTileState();
}

class _RewardTileState extends State<_RewardTile> {
  bool _isProcessing = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final subtitle = widget.subtitle ??
        (widget.isUnlocked
            ? (widget.unlockedLabel ?? l10n.tr('community_item_unlocked'))
            : '${widget.price} ${widget.coinLabel}');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.42),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Icon(widget.icon, color: AppTheme.brandPrimary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          widget.isUnlocked
              ? AppStatusBadge(
                  label: widget.unlockedLabel ??
                      l10n.tr('community_item_unlocked'),
                  tone: AppStatusBadgeTone.secondary,
                )
              : FilledButton(
                  onPressed: _isProcessing ? null : _handlePurchase,
                  child: _isProcessing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.tr('community_buy')),
                ),
        ],
      ),
    );
  }

  Future<void> _handlePurchase() async {
    setState(() => _isProcessing = true);
    final success = await runCommunityAction<bool>(
      context: context,
      action: widget.onPurchase,
    );

    if (!mounted) {
      return;
    }
    setState(() => _isProcessing = false);

    if (success == null) {
      return;
    }

    showCommunityMessageSnackbar(
      context,
      success ? widget.successMessage : widget.failureMessage,
    );
  }
}

class CommunityEngagementShimmer extends StatelessWidget {
  const CommunityEngagementShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return const GlassCard(
      padding: EdgeInsets.all(20),
      child: SizedBox(height: 120),
    );
  }
}

class CommunityEngagementError extends StatelessWidget {
  const CommunityEngagementError({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(title: l10n.tr('community_balance_title')),
          const SizedBox(height: 12),
          AppInfoBanner(
            icon: Icons.error_outline_rounded,
            message: message,
            backgroundColor: Theme.of(context)
                .colorScheme
                .errorContainer
                .withValues(alpha: 0.38),
            foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
          ),
        ],
      ),
    );
  }
}
