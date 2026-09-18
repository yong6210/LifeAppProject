part of 'life_buddy_page.dart';

class _MoodHeader extends StatelessWidget {
  const _MoodHeader({required this.state});

  final LifeBuddyState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final details = describeMood(state.mood, theme, l10n);
    final color = details.color;
    return ScaleInAnimation(
      child: GlassCard(
        padding: const EdgeInsets.all(24),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _AnimatedMoodAvatar(color: color, emoji: details.emoji),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    details.title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    details.description,
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedMoodAvatar extends StatelessWidget {
  const _AnimatedMoodAvatar({required this.color, required this.emoji});

  final Color color;
  final String emoji;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutBack,
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.15),
      ),
      alignment: Alignment.center,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: Tween<double>(begin: 0.5, end: 1.0).animate(
            CurvedAnimation(parent: animation, curve: Curves.elasticOut),
          ),
          child: child,
        ),
        child: Text(
          emoji,
          key: ValueKey(emoji),
          style: const TextStyle(fontSize: 44),
        ),
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.level,
    required this.experience,
    required this.xpNeeded,
    required this.progress,
  });

  final int level;
  final double experience;
  final double xpNeeded;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final xpRemaining = (xpNeeded - experience).clamp(0, xpNeeded).toInt();
    final xpLabel = xpNeeded <= 0
        ? l10n.tr('lifebuddy_level_max')
        : l10n.tr('lifebuddy_next_level_xp', {'xp': '$xpRemaining'});

    return SlideInAnimation(
      delay: const Duration(milliseconds: 100),
      child: GlassCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AppStatusBadge(
                  label: l10n.tr('lifebuddy_level_badge', {'level': '$level'}),
                  icon: Icons.auto_awesome,
                  tone: AppStatusBadgeTone.secondary,
                ),
                const Spacer(),
                Text(
                  '${experience.toStringAsFixed(0)} / ${xpNeeded.toStringAsFixed(0)} XP',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: LinearProgressIndicator(
                minHeight: 14,
                value: progress,
                backgroundColor: AppTheme.brandSecondary.withValues(
                  alpha: 0.18,
                ),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppTheme.brandPrimary,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(xpLabel, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _BuffSummary extends ConsumerWidget {
  const _BuffSummary({required this.buffs});

  final Map<LifeBuffType, double> buffs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final onlineRewards =
        ref.watch(onlineServicesPolicyProvider).buddyRewardsEnabled;
    if (buffs.isEmpty) {
      return GlassCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSectionHeader(
              title: l10n.tr('lifebuddy_buffs_title'),
              subtitle: l10n.tr(onlineRewards
                  ? 'lifebuddy_buffs_subtitle'
                  : 'lifebuddy_local_buffs_subtitle'),
            ),
            const SizedBox(height: 12),
            AppInfoBanner(
              icon: Icons.auto_awesome_outlined,
              message: l10n.tr('lifebuddy_buffs_empty'),
              backgroundColor: AppTheme.brandSecondary.withValues(alpha: 0.16),
              foregroundColor: theme.colorScheme.onSurface,
            ),
          ],
        ),
      );
    }

    final service = ref.watch(lifeBuddyServiceProvider);
    final ownedIds = onlineRewards
        ? ref.watch(lifeBuddyInventoryProvider).maybeWhen(
              data: (inventory) => inventory.ownedDecorIds,
              orElse: () => const <String>{},
            )
        : ref.watch(lifeBuddyStateProvider).maybeWhen(
              data: (state) => state.room.equipped.values.toSet(),
              orElse: () => const <String>{},
            );
    final contributions = <LifeBuffType, List<String>>{};
    for (final id in ownedIds) {
      final item = service.lookupDecor(id);
      if (item == null || item.buffs.isEmpty) continue;
      for (final buff in item.buffs) {
        contributions.putIfAbsent(buff.type, () => <String>[]).add(
              decorItemName(item, l10n),
            );
      }
    }

    final entries = buffs.entries.map((entry) {
      final details = describeBuff(entry.key, entry.value, l10n);
      final sources = (contributions[entry.key] ?? const <String>[])
          .toSet()
          .toList()
        ..sort();
      return _BuffChip(
        label: details.label,
        description: details.description,
        sources: sources,
      );
    }).toList();

    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('lifebuddy_buffs_title'),
            subtitle: l10n.tr(onlineRewards
                ? 'lifebuddy_buffs_subtitle'
                : 'lifebuddy_local_buffs_subtitle'),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 12, children: entries),
        ],
      ),
    );
  }
}

class _QuestActionCard extends ConsumerWidget {
  const _QuestActionCard({required this.level});

  final int level;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final questStatusAsync = ref.watch(lifeBuddyQuestStatusProvider);
    final questStatus = describeQuestStatus(questStatusAsync, l10n);
    final isClaiming = ref.watch(lifeBuddyQuestClaimingProvider).value;
    final canClaim = questStatusAsync.maybeWhen(
      data: (value) => value,
      orElse: () => false,
    );
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('lifebuddy_quest_title'),
            subtitle: l10n.tr('lifebuddy_quest_subtitle_with_level', {
              'level': '$level',
            }),
          ),
          if (questStatus.message != null) ...[
            const SizedBox(height: 6),
            QuestStatusMessage(
              message: questStatus.message!,
              showSpinner: questStatus.showSpinner,
              onRetry: questStatus.showRetry
                  ? () => ref.invalidate(lifeBuddyQuestStatusProvider)
                  : null,
            ),
          ],
          const SizedBox(height: 12),
          QuestClaimButton(
            isClaiming: isClaiming,
            isLoadingStatus: questStatusAsync.isLoading,
            canClaim: canClaim,
            onClaim: () => _claimDailyQuest(ref, context),
          ),
        ],
      ),
    );
  }
}

class _CoinBalanceBanner extends ConsumerWidget {
  const _CoinBalanceBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final inventoryAsync = ref.watch(lifeBuddyInventoryProvider);
    return inventoryAsync.when(
      data: (inventory) {
        return GlassCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSectionHeader(
                title: l10n.tr('lifebuddy_coins_title'),
                action: AppStatusBadge(
                  label: inventory.isPremiumUser
                      ? l10n.tr('lifebuddy_premium_active')
                      : l10n.tr('lifebuddy_premium_inactive'),
                  tone: inventory.isPremiumUser
                      ? AppStatusBadgeTone.secondary
                      : AppStatusBadgeTone.neutral,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.tr('lifebuddy_coins_amount', {
                  'coins': '${inventory.coins}',
                }),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (!inventory.isPremiumUser) ...[
                const SizedBox(height: 12),
                AppInfoBanner(
                  icon: Icons.workspace_premium_outlined,
                  message: l10n.tr('lifebuddy_premium_notice'),
                  backgroundColor: AppTheme.brandSecondary.withValues(
                    alpha: 0.18,
                  ),
                  foregroundColor: theme.colorScheme.onSurface,
                ),
              ],
            ],
          ),
        );
      },
      loading: () => GlassCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSectionHeader(title: l10n.tr('lifebuddy_coins_title')),
            const SizedBox(height: 16),
            const SizedBox(
              height: 24,
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
        ),
      ),
      error: (error, stackTrace) => GlassCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSectionHeader(title: l10n.tr('lifebuddy_coins_title')),
            const SizedBox(height: 12),
            AppInfoBanner(
              icon: Icons.error_outline_rounded,
              message: l10n.tr('lifebuddy_inventory_error'),
              backgroundColor: theme.colorScheme.errorContainer.withValues(
                alpha: 0.38,
              ),
              foregroundColor: theme.colorScheme.onErrorContainer,
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () =>
                  ref.read(lifeBuddyInventoryProvider.notifier).refresh(),
              child: Text(l10n.tr('lifebuddy_reload')),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpcomingDecorCard extends StatelessWidget {
  const _UpcomingDecorCard({required this.items, required this.currentLevel});

  final List<DecorItem> items;
  final int currentLevel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final description = items.isEmpty
        ? l10n.tr('lifebuddy_upcoming_done')
        : l10n.tr('lifebuddy_upcoming_preview');

    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('lifebuddy_upcoming_title'),
            subtitle: description,
          ),
          if (items.isNotEmpty) const SizedBox(height: 16),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                l10n.tr('lifebuddy_upcoming_empty', {
                  'level': '$currentLevel',
                }),
                style: theme.textTheme.bodyMedium,
              ),
            )
          else
            ..._buildEntries(theme, l10n),
        ],
      ),
    );
  }

  List<Widget> _buildEntries(ThemeData theme, AppLocalizations l10n) {
    final widgets = <Widget>[];
    for (var index = 0; index < items.length; index += 1) {
      final item = items[index];
      widgets.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    decorItemName(item, l10n),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (item.requiresPremium) const _PremiumBadge(),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              l10n.tr('lifebuddy_upcoming_item_meta', {
                'level': '${item.unlockLevel}',
                'coins': '${item.costCoins}',
              }),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              decorItemDescription(item, l10n),
              style: theme.textTheme.bodySmall,
            ),
            if (index != items.length - 1) ...[
              const SizedBox(height: 12),
              Divider(
                height: 16,
                color: theme.dividerColor.withValues(alpha: 0.12),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      );
    }
    return widgets;
  }
}

class _PremiumBadge extends StatelessWidget {
  const _PremiumBadge();

  @override
  Widget build(BuildContext context) {
    return AppStatusBadge(
      label: context.l10n.tr('lifebuddy_premium_badge'),
      tone: AppStatusBadgeTone.secondary,
    );
  }
}

Future<void> _claimDailyQuest(WidgetRef ref, BuildContext context) async {
  final l10n = context.l10n;
  final notifier = ref.read(lifeBuddyQuestClaimingProvider);
  if (notifier.value) return;
  notifier.value = true;
  try {
    final service = ref.read(lifeBuddyRemoteServiceProvider);
    final result = await service.claimDailyQuest(
      LifeBuddyQuestStore.defaultQuestId,
    );
    await ref.read(lifeBuddyQuestStoreProvider).markClaimed(
          DateTime.now(),
          questId: LifeBuddyQuestStore.defaultQuestId,
        );
    ref.invalidate(lifeBuddyQuestStatusProvider);
    await ref
        .read(lifeBuddyInventoryProvider.notifier)
        .applyQuestReward(result.coinsRewarded);
    final inventoryCoins = ref
        .read(lifeBuddyInventoryProvider)
        .maybeWhen(data: (value) => value.coins, orElse: () => null);
    if (inventoryCoins != null) {
      await ref.read(engagementStoreProvider.notifier).setCoins(inventoryCoins);
    }
    await LifeBuddyAnalytics.logQuestClaimSuccess(
      questId: result.questId,
      coinsRewarded: result.coinsRewarded,
      source: 'life_buddy_page',
    );
    if (!context.mounted) return;
    final message = result.coinsRewarded > 0
        ? l10n.tr('lifebuddy_quest_claim_success', {
            'coins': '${result.coinsRewarded}',
          })
        : l10n.tr('lifebuddy_quest_claim_done');
    _showLifeBuddySnackBar(context, message);
  } on FirebaseFunctionsException catch (error) {
    await LifeBuddyAnalytics.logQuestClaimFailure(
      questId: LifeBuddyQuestStore.defaultQuestId,
      source: 'life_buddy_page',
      errorCode: error.code,
    );
    await AnalyticsService.recordError(
      error,
      StackTrace.current,
      reason: 'life_buddy_quest_claim_failed (code: ${error.code})',
    );
    if (context.mounted) {
      _showLifeBuddySnackBar(
        context,
        l10n.tr('lifebuddy_reward_unavailable', {
          'error': error.message ?? l10n.tr('lifebuddy_unknown_error'),
        }),
      );
    }
  } catch (error) {
    await LifeBuddyAnalytics.logQuestClaimFailure(
      questId: LifeBuddyQuestStore.defaultQuestId,
      source: 'life_buddy_page',
      errorCode: 'unknown',
    );
    await AnalyticsService.recordError(
      error,
      StackTrace.current,
      reason: 'life_buddy_quest_claim_unknown_error',
    );
    if (context.mounted) {
      _showLifeBuddySnackBar(
        context,
        l10n.tr('lifebuddy_error_with_message', {'error': '$error'}),
      );
    }
  } finally {
    notifier.value = false;
  }
}

class _BuffChip extends StatelessWidget {
  const _BuffChip({
    required this.label,
    required this.description,
    this.sources = const <String>[],
  });

  final String label;
  final String description;
  final List<String> sources;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.brandSecondary.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.42),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
            ),
          ),
          if (sources.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              context.l10n.tr('lifebuddy_buff_sources', {
                'sources': sources.join(', '),
              }),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.6),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DecorSlotCard extends ConsumerWidget {
  const _DecorSlotCard({
    required this.slot,
    required this.state,
    required this.isPremiumUser,
    required this.service,
  });

  final DecorSlot slot;
  final LifeBuddyState state;
  final bool isPremiumUser;
  final LifeBuddyService service;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final controller = ref.read(lifeBuddyStateProvider.notifier);
    final onlineRewards =
        ref.watch(onlineServicesPolicyProvider).buddyRewardsEnabled;
    final equippedId = state.room.equipped[slot];
    final items = service.catalogForSlot(slot).toList()
      ..sort((a, b) => a.unlockLevel.compareTo(b.unlockLevel));
    final slotName = slotLabel(slot, l10n);
    final inventoryAsync = ref.watch(lifeBuddyInventoryProvider);
    final unlockingId = ref.watch(lifeBuddyUnlockingDecorProvider);

    return inventoryAsync.when(
      loading: () => _DecorSlotLoadingCard(slotName: slotName),
      error: (error, stackTrace) => _DecorSlotErrorCard(
        slotName: slotName,
        onRetry: () => ref.read(lifeBuddyInventoryProvider.notifier).refresh(),
      ),
      data: (inventory) {
        final effectivePremium = isPremiumUser || inventory.isPremiumUser;
        final ownedItemTiles = <Widget>[];
        final lockedItemTiles = <Widget>[];
        DecorItem? equippedItem;
        for (final item in items) {
          if (item.id == equippedId) {
            equippedItem = item;
          }
          // Preserve the equipped preview without inventing cloud ownership.
          if (!onlineRewards && (item.costCoins > 0 || item.requiresPremium)) {
            continue;
          }
          final meetsLevel = state.level >= item.unlockLevel;
          final isPremiumLocked = item.requiresPremium && !effectivePremium;
          final isOwned =
              item.costCoins == 0 || inventory.ownedDecorIds.contains(item.id);
          final coinsEnough = inventory.coins >= item.costCoins;
          final isUnlocking = unlockingId == item.id;

          if (isOwned) {
            final subtitle = _unlockedSubtitle(item, l10n);
            ownedItemTiles.add(
              _OwnedDecorTile(
                value: item.id,
                title: decorItemName(item, l10n),
                subtitle: subtitle,
                selected: equippedId == item.id,
              ),
            );
            continue;
          }

          final canAttemptUnlock = !isPremiumLocked && meetsLevel;
          final subtitle = _lockedSubtitle(
            item,
            meetsLevel: meetsLevel,
            coinsEnough: coinsEnough,
            inventoryCoins: inventory.coins,
            isPremiumLocked: isPremiumLocked,
            l10n: l10n,
          );

          lockedItemTiles.add(
            _LockedDecorTile(
              title: decorItemName(item, l10n),
              subtitle: subtitle,
              trailing: isPremiumLocked
                  ? const _PremiumBadge()
                  : canAttemptUnlock
                      ? FilledButton(
                          onPressed: !coinsEnough || isUnlocking
                              ? null
                              : () => _unlockDecor(
                                    ref,
                                    context,
                                    item: item,
                                    inventory: inventory,
                                  ),
                          child: isUnlocking
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Text(
                                  l10n.tr('lifebuddy_unlock_button', {
                                    'coins': '${item.costCoins}',
                                  }),
                                ),
                        )
                      : null,
            ),
          );
        }

        Future<void> equipById(String value) async {
          DecorItem? selected;
          for (final decor in items) {
            if (decor.id == value) {
              selected = decor;
              break;
            }
          }
          if (selected == null) return;
          await controller.equipItem(selected, isPremiumUser: effectivePremium);
        }

        return GlassCard(
          margin: const EdgeInsets.only(bottom: 20),
          padding: const EdgeInsets.all(20),
          child: Padding(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSectionHeader(
                  title: slotName,
                  subtitle: equippedItem != null
                      ? decorItemName(equippedItem, l10n)
                      : null,
                  action: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (onlineRewards)
                        AppStatusBadge(
                          label: '${ownedItemTiles.length}/${items.length}',
                          tone: AppStatusBadgeTone.secondary,
                        ),
                      if (equippedId != null)
                        TextButton(
                          onPressed: () async {
                            await controller.unequipSlot(slot);
                          },
                          child: Text(l10n.tr('lifebuddy_unequip')),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (ownedItemTiles.isNotEmpty)
                  RadioGroup<String>(
                    groupValue: equippedId,
                    onChanged: (value) async {
                      if (value == null) return;
                      await equipById(value);
                    },
                    child: Column(children: ownedItemTiles),
                  ),
                if (lockedItemTiles.isNotEmpty) ...[
                  if (ownedItemTiles.isNotEmpty) const SizedBox(height: 12),
                  ...lockedItemTiles,
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OwnedDecorTile extends StatelessWidget {
  const _OwnedDecorTile({
    required this.value,
    required this.title,
    required this.subtitle,
    required this.selected,
  });

  final String value;
  final String title;
  final String? subtitle;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = selected
        ? AppTheme.brandPrimary.withValues(alpha: 0.28)
        : theme.colorScheme.outlineVariant.withValues(alpha: 0.5);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: RadioListTile<String>(
        value: value,
        selected: selected,
        activeColor: AppTheme.brandPrimary,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: borderColor),
        ),
        tileColor: selected
            ? AppTheme.brandSecondary.withValues(alpha: 0.18)
            : theme.colorScheme.surface.withValues(alpha: 0.78),
        title: Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: subtitle != null
            ? Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

class _LockedDecorTile extends StatelessWidget {
  const _LockedDecorTile({
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(
            alpha: 0.42,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 12),
                  trailing!,
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String? _unlockedSubtitle(DecorItem item, AppLocalizations l10n) {
  final description = decorItemDescription(item, l10n);
  if (description.isEmpty) return null;
  return description;
}

String _lockedSubtitle(
  DecorItem item, {
  required bool meetsLevel,
  required bool coinsEnough,
  required int inventoryCoins,
  required bool isPremiumLocked,
  required AppLocalizations l10n,
}) {
  final parts = <String>[];
  if (isPremiumLocked) {
    parts.add(l10n.tr('lifebuddy_locked_premium_only'));
  }
  if (!meetsLevel) {
    parts.add(
      l10n.tr('lifebuddy_locked_unlock_level', {
        'level': '${item.unlockLevel}',
      }),
    );
  }
  if (meetsLevel && !isPremiumLocked) {
    if (coinsEnough) {
      parts.add(
        l10n.tr('lifebuddy_locked_unlock_affordable', {
          'coins': '${item.costCoins}',
        }),
      );
    } else {
      parts.add(
        l10n.tr('lifebuddy_locked_unlock_need_more', {
          'coins': '${item.costCoins}',
          'current': '$inventoryCoins',
        }),
      );
    }
  }
  final description = decorItemDescription(item, l10n);
  if (description.isNotEmpty) {
    parts.add(description);
  }
  return parts.join('\n');
}

class _DecorSlotLoadingCard extends StatelessWidget {
  const _DecorSlotLoadingCard({required this.slotName});

  final String slotName;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(title: slotName),
          const SizedBox(height: 16),
          const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}

class _DecorSlotErrorCard extends StatelessWidget {
  const _DecorSlotErrorCard({required this.slotName, required this.onRetry});

  final String slotName;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(title: slotName),
          const SizedBox(height: 12),
          AppInfoBanner(
            icon: Icons.error_outline_rounded,
            message: l10n.tr('lifebuddy_decor_error'),
            backgroundColor: Theme.of(context)
                .colorScheme
                .errorContainer
                .withValues(alpha: 0.38),
            foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onRetry,
            child: Text(l10n.tr('lifebuddy_retry')),
          ),
        ],
      ),
    );
  }
}

Future<void> _unlockDecor(
  WidgetRef ref,
  BuildContext context, {
  required DecorItem item,
  required LifeBuddyInventory inventory,
}) async {
  final l10n = context.l10n;
  final unlockingNotifier = ref.read(lifeBuddyUnlockingDecorProvider.notifier);
  if (unlockingNotifier.state != null) {
    return;
  }
  unlockingNotifier.state = item.id;
  try {
    final service = ref.read(lifeBuddyRemoteServiceProvider);
    final result = await service.unlockDecor(item.id);
    if (!result.ok) {
      throw Exception('unlock_failed');
    }

    await ref.read(lifeBuddyInventoryProvider.notifier).applyUnlock(
          decorId: result.decorId,
          remainingCoins: result.remainingCoins,
        );
    if (result.remainingCoins != null) {
      await ref
          .read(engagementStoreProvider.notifier)
          .setCoins(result.remainingCoins!);
    }
    await LifeBuddyAnalytics.logDecorUnlockSuccess(
      decorId: result.decorId,
      costCoins: item.costCoins,
      requiresPremium: item.requiresPremium,
    );
    if (context.mounted) {
      _showLifeBuddySnackBar(
        context,
        l10n.tr('lifebuddy_unlock_success', {
          'name': decorItemName(item, l10n),
        }),
      );
    }
  } on FirebaseFunctionsException catch (error) {
    await LifeBuddyAnalytics.logDecorUnlockFailure(
      decorId: item.id,
      errorCode: error.code,
      costCoins: item.costCoins,
    );
    if (context.mounted) {
      _showLifeBuddySnackBar(
        context,
        l10n.tr('lifebuddy_unlock_failed', {
          'error': error.message ?? l10n.tr('lifebuddy_unknown_error'),
        }),
      );
    }
  } catch (error) {
    await LifeBuddyAnalytics.logDecorUnlockFailure(
      decorId: item.id,
      errorCode: 'unknown',
      costCoins: item.costCoins,
    );
    if (context.mounted) {
      _showLifeBuddySnackBar(
        context,
        l10n.tr('lifebuddy_unlock_error_with_message', {
          'error': '$error',
        }),
      );
    }
  } finally {
    unlockingNotifier.state = null;
  }
}

void _showLifeBuddySnackBar(BuildContext context, String message) {
  showAppMessageSnackBar(context, message);
}
