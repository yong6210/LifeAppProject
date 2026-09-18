import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:life_app/design/app_theme.dart';
import 'package:life_app/design/design_tokens.dart';
import 'package:life_app/features/account/account_page.dart';
import 'package:life_app/features/backup/backup_page.dart';
import 'package:life_app/features/stats/stats_page.dart';
import 'package:life_app/features/subscription/paywall_page.dart';
import 'package:life_app/features/timer/timer_page.dart';
import 'package:life_app/features/workout/workout_navigator_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/session_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/providers/sleep_analysis_providers.dart';
import 'package:life_app/providers/stats_providers.dart';
import 'package:life_app/providers/sync_providers.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/modern_animations.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';

part 'home_dashboard_sections.dart';

class HomeDashboardTab extends ConsumerWidget {
  const HomeDashboardTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context);
    final theme = Theme.of(context);

    final now = DateTime.now();
    final greeting = l10n.tr('home_lb_hero');
    final greetingSubtitle = l10n.tr('home_lb_subhero');
    final dateLabel = DateFormat(
      'EEE, MMM d',
      locale.toLanguageTag(),
    ).format(now);

    final authState = ref.watch(authControllerProvider);
    final settingsAsync = ref.watch(settingsFutureProvider);
    final settings = settingsAsync.asData?.value;
    final todaySummary = ref
        .watch(todaySummaryProvider)
        .maybeWhen(data: (value) => value, orElse: () => const TodaySummary());
    final syncState = ref.watch(syncControllerProvider);
    final streakDays = ref
        .watch(streakCountProvider)
        .maybeWhen(data: (value) => value, orElse: () => 0);

    final focusGoalMinutes =
        ((settings?.focusMinutes ?? 25) * 4).clamp(0, 600).toInt();
    final workoutGoalMinutes =
        (settings?.workoutMinutes ?? 20).clamp(0, 180).toInt();
    final sleepGoalMinutes =
        (settings?.sleepMinutes ?? 30).clamp(0, 600).toInt();
    final focusRemaining = (focusGoalMinutes - todaySummary.focus)
        .clamp(0, focusGoalMinutes)
        .toInt();
    final workoutRemaining = (workoutGoalMinutes - todaySummary.workout)
        .clamp(0, workoutGoalMinutes)
        .toInt();
    final sleepRemaining = (sleepGoalMinutes - todaySummary.sleep)
        .clamp(0, sleepGoalMinutes)
        .toInt();

    final banner = _buildSyncBanner(
      context: context,
      syncState: syncState,
      authState: authState,
      l10n: l10n,
    );

    void openFocus() {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const TimerPage(initialMode: 'focus'),
        ),
      );
    }

    void openWorkout() {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const WorkoutNavigatorPage(),
        ),
      );
    }

    void openSleep() {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const TimerPage(initialMode: 'sleep'),
        ),
      );
    }

    void openStats() {
      Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const StatsPage()),
      );
    }

    void openAccount() {
      Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const AccountPage()),
      );
    }

    void openBackup() {
      Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const BackupPage()),
      );
    }

    void openPremium() {
      Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const PaywallPage()),
      );
    }

    final routineCards = [
      _RoutineCardData(
        title: l10n.tr('timer_mode_focus'),
        description: l10n.tr('home_dashboard_card_focus_description'),
        minutes: todaySummary.focus,
        accent: AppTheme.brandPrimary,
        icon: Icons.timer_rounded,
        primaryLabel: l10n.tr('home_dashboard_action_start'),
        secondaryLabel: l10n.tr('home_dashboard_action_customize'),
        onPrimary: openFocus,
        onSecondary: openFocus,
      ),
      _RoutineCardData(
        title: l10n.tr('timer_mode_workout'),
        description: l10n.tr('home_dashboard_card_workout_description'),
        minutes: todaySummary.workout,
        accent: AppTheme.brandPrimary,
        icon: Icons.fitness_center_rounded,
        primaryLabel: l10n.tr('home_dashboard_action_start'),
        secondaryLabel: l10n.tr('home_dashboard_action_customize'),
        onPrimary: openWorkout,
        onSecondary: openWorkout,
      ),
      _RoutineCardData(
        title: l10n.tr('timer_mode_sleep'),
        description: l10n.tr('home_dashboard_card_sleep_description'),
        minutes: todaySummary.sleep,
        accent: AppTheme.brandPrimary,
        icon: Icons.nights_stay_rounded,
        primaryLabel: l10n.tr('home_dashboard_action_start'),
        secondaryLabel: l10n.tr('home_dashboard_action_customize'),
        onPrimary: openSleep,
        onSecondary: openSleep,
      ),
    ];

    final nextAction = () {
      if (focusRemaining > 0) {
        return _NextActionData(
          title: l10n.tr('home_lb_reco_success'),
          subtitle: l10n.tr('home_dashboard_next_action_focus_subtitle', {
            'minutes': '$focusRemaining',
          }),
          ctaLabel: l10n.tr('home_lb_cta'),
          accent: AppTheme.brandPrimary,
          icon: Icons.psychology_rounded,
          onTap: openFocus,
        );
      }
      if (workoutRemaining > 0) {
        return _NextActionData(
          title: l10n.tr('home_lb_reco_challenge'),
          subtitle: l10n.tr('home_dashboard_next_action_workout_subtitle', {
            'minutes': '$workoutRemaining',
          }),
          ctaLabel: l10n.tr('home_lb_cta'),
          accent: AppTheme.brandPrimary,
          icon: Icons.fitness_center_rounded,
          onTap: openWorkout,
        );
      }
      if (sleepRemaining > 0) {
        return _NextActionData(
          title: l10n.tr('home_lb_reco_recovery'),
          subtitle: l10n.tr('home_dashboard_next_action_sleep_subtitle', {
            'minutes': '$sleepRemaining',
          }),
          ctaLabel: l10n.tr('home_lb_cta'),
          accent: AppTheme.brandPrimary,
          icon: Icons.nights_stay_rounded,
          onTap: openSleep,
        );
      }
      return _NextActionData(
        title: l10n.tr('lifebuddy_quest_done'),
        subtitle: l10n.tr('home_dashboard_next_action_complete_subtitle'),
        ctaLabel: l10n.tr('home_dashboard_next_action_cta_complete'),
        accent: AppTheme.brandPrimary,
        icon: Icons.emoji_events_rounded,
        onTap: openStats,
      );
    }();

    return Scaffold(
      body: AppPageFrame(
        child: RefreshIndicator(
          color: theme.colorScheme.primary,
          onRefresh: () async {
            ref.invalidate(settingsFutureProvider);
            ref.invalidate(todaySummaryProvider);
            ref.invalidate(latestSleepSoundSummaryProvider);
            ref.invalidate(streakCountProvider);
          },
          child: ListView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: DesignSpacing.screenPadding,
            children: [
              _DashboardAppBar(
                appName: l10n.tr('app_title'),
                dateLabel: dateLabel,
                onOpenStats: openStats,
                onOpenSettings: openAccount,
              ),
              const SizedBox(height: 20),
              _GreetingSection(
                greeting: greeting,
                subtitle: greetingSubtitle,
              ),
              if (banner != null) ...[const SizedBox(height: 20), banner],
              const SizedBox(height: 24),
              _NextActionCard(
                title: l10n.tr('lifebuddy_header'),
                data: nextAction,
              ),
              const SizedBox(height: 28),
              AppSectionHeader(
                key: const Key('home_section_progress'),
                title: l10n.tr('home_dashboard_progress_title'),
              ),
              const SizedBox(height: 16),
              _DailyProgressCard(
                l10n: l10n,
                focusMinutes: todaySummary.focus,
                workoutMinutes: todaySummary.workout,
                sleepMinutes: todaySummary.sleep,
                focusTarget: focusGoalMinutes,
              ),
              const SizedBox(height: 28),
              AppSectionHeader(
                key: const Key('home_section_routines'),
                title: l10n.tr('home_dashboard_routines_title'),
              ),
              const SizedBox(height: 16),
              _RoutineCarousel(
                cards: routineCards,
                l10n: l10n,
                streakDays: streakDays,
              ),
              const SizedBox(height: 28),
              AppSectionHeader(
                key: const Key('home_section_integrations'),
                title: l10n.tr('home_dashboard_integrations_title'),
              ),
              const SizedBox(height: 16),
              _IntegrationsRow(
                wearablesTitle: l10n.tr(
                  'home_dashboard_integrations_wearables_title',
                ),
                wearablesSubtitle: l10n.tr(
                  'home_dashboard_integrations_wearables_subtitle',
                ),
                backupTitle: l10n.tr(
                  'home_dashboard_integrations_backup_title',
                ),
                backupSubtitle: l10n.tr(
                  'home_dashboard_integrations_backup_subtitle',
                ),
                actionLabel: l10n.tr('home_dashboard_open_action'),
                onOpenWearables: openAccount,
                onOpenBackup: openBackup,
              ),
              const SizedBox(height: 36),
              _PremiumUpsellCard(
                key: const Key('home_section_premium'),
                title: l10n.tr('home_dashboard_premium_title'),
                subtitle: l10n.tr('home_dashboard_premium_subtitle'),
                badgeLabel: l10n.tr('home_dashboard_premium_badge'),
                ctaLabel: l10n.tr('home_dashboard_premium_cta'),
                onTap: openPremium,
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
