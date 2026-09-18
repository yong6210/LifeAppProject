part of 'home_dashboard.dart';

Widget? _buildSyncBanner({
  required BuildContext context,
  required AsyncValue<void> syncState,
  required AsyncValue<User?> authState,
  required AppLocalizations l10n,
}) {
  final colorScheme = Theme.of(context).colorScheme;

  Widget buildBanner({
    required IconData icon,
    required String text,
    required Color backgroundColor,
    required Color textColor,
  }) {
    return AppInfoBanner(
      icon: icon,
      message: text,
      backgroundColor: backgroundColor.withValues(alpha: 0.5),
      foregroundColor: textColor,
    );
  }

  if (syncState.hasError) {
    return buildBanner(
      icon: Icons.warning_amber_rounded,
      text: l10n.tr('home_sync_error'),
      backgroundColor: colorScheme.errorContainer,
      textColor: colorScheme.onErrorContainer,
    );
  }
  if (authState.value == null) {
    return buildBanner(
      icon: Icons.cloud_sync_outlined,
      text: l10n.tr('home_sync_signed_out'),
      backgroundColor: colorScheme.primaryContainer,
      textColor: colorScheme.onPrimaryContainer,
    );
  }
  if (syncState.isLoading) {
    return buildBanner(
      icon: Icons.sync_rounded,
      text: l10n.tr('home_sync_in_progress'),
      backgroundColor: colorScheme.secondaryContainer,
      textColor: colorScheme.onSecondaryContainer,
    );
  }
  return null;
}

class _DashboardAppBar extends StatelessWidget {
  const _DashboardAppBar({
    required this.appName,
    required this.dateLabel,
    required this.onOpenStats,
    required this.onOpenSettings,
  });

  final String appName;
  final String dateLabel;
  final VoidCallback onOpenStats;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme;
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Center(
            child: Text(
              'L',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 20,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                appName,
                style: textStyle.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(dateLabel, style: textStyle.bodySmall),
            ],
          ),
        ),
        _IconCircleButton(icon: Icons.bar_chart_rounded, onTap: onOpenStats),
        const SizedBox(width: 8),
        _IconCircleButton(icon: Icons.settings_outlined, onTap: onOpenSettings),
      ],
    );
  }
}

class _IconCircleButton extends StatelessWidget {
  const _IconCircleButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: theme.colorScheme.onSurface, size: 22),
          ),
        ),
      ),
    );
  }
}

class _GreetingSection extends StatelessWidget {
  const _GreetingSection({required this.greeting, required this.subtitle});

  final String greeting;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return FadeInAnimation(
      duration: const Duration(milliseconds: 500),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            greeting,
            style: textTheme.headlineLarge?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(subtitle, style: textTheme.bodyLarge),
        ],
      ),
    );
  }
}

class _NextActionData {
  const _NextActionData({
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.accent,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String ctaLabel;
  final Color accent;
  final IconData icon;
  final VoidCallback onTap;
}

class _NextActionCard extends StatelessWidget {
  const _NextActionCard({
    required this.title,
    required this.data,
  });

  final String title;
  final _NextActionData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(20),
      borderRadius: DesignRadius.large,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppTheme.brandSecondary.withValues(alpha: 0.22),
          Colors.white,
        ],
      ),
      shadowColor: AppTheme.brandPrimary,
      shadowOpacity: 0.1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DashboardAccentIcon(
                icon: data.icon,
                color: data.accent,
                size: 48,
                iconSize: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      data.subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: _DashboardActionButton(
              onPressed: data.onTap,
              label: data.ctaLabel,
              tone: _DashboardActionButtonTone.primary,
              accent: data.accent,
              icon: Icons.arrow_forward_rounded,
            ),
          ),
        ],
      ),
    );
  }
}

class _RoutineCarousel extends StatelessWidget {
  const _RoutineCarousel({
    required this.cards,
    required this.l10n,
    required this.streakDays,
  });

  final List<_RoutineCardData> cards;
  final AppLocalizations l10n;
  final int streakDays;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 372,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        itemBuilder: (context, index) => _RoutineCard(
          data: cards[index],
          l10n: l10n,
          streakDays: streakDays,
        ),
        separatorBuilder: (context, index) => const SizedBox(width: 16),
        itemCount: cards.length,
      ),
    );
  }
}

class _RoutineCardData {
  const _RoutineCardData({
    required this.title,
    required this.description,
    required this.minutes,
    required this.accent,
    required this.icon,
    required this.primaryLabel,
    required this.secondaryLabel,
    required this.onPrimary,
    required this.onSecondary,
  });

  final String title;
  final String description;
  final int minutes;
  final Color accent;
  final IconData icon;
  final String primaryLabel;
  final String secondaryLabel;
  final VoidCallback onPrimary;
  final VoidCallback onSecondary;
}

class _RoutineCard extends StatelessWidget {
  const _RoutineCard({
    required this.data,
    required this.l10n,
    required this.streakDays,
  });

  final _RoutineCardData data;
  final AppLocalizations l10n;
  final int streakDays;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final todayLabel = l10n.tr('home_dashboard_routine_stat_today', {
      'value': _formatMinutesLabel(data.minutes, l10n: l10n),
    });
    final streakLabel = l10n.tr('home_dashboard_routine_stat_streak', {
      'days': '$streakDays',
    });
    return SlideInAnimation(
      delay: const Duration(milliseconds: 100),
      child: SizedBox(
        width: 300,
        child: GlassCard(
          padding: const EdgeInsets.all(26),
          borderRadius: DesignRadius.large,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              AppTheme.brandSecondary.withValues(alpha: 0.14),
            ],
          ),
          shadowColor: Colors.black,
          shadowOpacity: 0.08,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _DashboardAccentIcon(
                    icon: data.icon,
                    color: data.accent,
                    size: 64,
                    iconSize: 30,
                    borderRadius: 18,
                  ),
                  const Spacer(),
                  AppStatusBadge(
                    icon: Icons.check_circle_rounded,
                    label: l10n.tr('home_dashboard_routine_duration_label', {
                      'minutes': '${data.minutes}',
                    }),
                    tone: AppStatusBadgeTone.secondary,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                data.title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.onSurface,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                data.description,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                  height: 1.6,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const Spacer(),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  AppStatusBadge(
                    icon: Icons.schedule_rounded,
                    label: todayLabel,
                    tone: AppStatusBadgeTone.secondary,
                  ),
                  const SizedBox(width: 8),
                  AppStatusBadge(
                    icon: Icons.local_fire_department_outlined,
                    label: streakLabel,
                    tone: AppStatusBadgeTone.secondary,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _DashboardActionButton(
                      onPressed: data.onSecondary,
                      label: data.secondaryLabel,
                      tone: _DashboardActionButtonTone.secondary,
                      accent: data.accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _DashboardActionButton(
                      onPressed: data.onPrimary,
                      label: data.primaryLabel,
                      tone: _DashboardActionButtonTone.primary,
                      accent: data.accent,
                      icon: Icons.arrow_forward_rounded,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _DashboardActionButtonTone { primary, secondary }

class _DashboardActionButton extends StatelessWidget {
  const _DashboardActionButton({
    required this.onPressed,
    required this.label,
    required this.tone,
    required this.accent,
    this.icon,
  });

  final VoidCallback onPressed;
  final String label;
  final _DashboardActionButtonTone tone;
  final Color accent;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textStyle = theme.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w700,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );

    if (tone == _DashboardActionButtonTone.primary) {
      return FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          backgroundColor: accent,
          foregroundColor: Colors.white,
          shape: shape,
          textStyle: textStyle,
        ),
        icon: Icon(icon ?? Icons.arrow_forward_rounded, size: 18),
        label: Text(label),
      );
    }

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
        foregroundColor: theme.colorScheme.onSurface,
        shape: shape,
        textStyle: textStyle,
      ),
      child: Text(label),
    );
  }
}

class _DashboardAccentIcon extends StatelessWidget {
  const _DashboardAccentIcon({
    required this.icon,
    required this.color,
    required this.size,
    required this.iconSize,
    this.borderRadius = 16,
  });

  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        color: color,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: iconSize),
    );
  }
}

class _DailyProgressCard extends StatelessWidget {
  const _DailyProgressCard({
    required this.l10n,
    required this.focusMinutes,
    required this.workoutMinutes,
    required this.sleepMinutes,
    required this.focusTarget,
  });

  final AppLocalizations l10n;
  final int focusMinutes;
  final int workoutMinutes;
  final int sleepMinutes;
  final int focusTarget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = focusMinutes + workoutMinutes + sleepMinutes;
    final focusProgress =
        focusTarget <= 0 ? 0.0 : (focusMinutes / focusTarget).clamp(0.0, 1.0);
    final workoutProgress = (workoutMinutes / 60).clamp(0.0, 1.0);
    final sleepProgress = (sleepMinutes / 480).clamp(0.0, 1.0);
    final overallProgress =
        ((focusProgress + workoutProgress + sleepProgress) / 3 * 100).round();
    final focusTargetLabel = l10n.tr('home_dashboard_target_minutes', {
      'minutes': '$focusTarget',
    });
    final workoutTargetLabel = l10n.tr('home_dashboard_target_minutes', {
      'minutes': '60',
    });
    final sleepTargetLabel = l10n.tr('home_dashboard_target_hours', {
      'hours': '8',
    });

    return GlassCard(
      padding: const EdgeInsets.all(28),
      borderRadius: DesignRadius.xLarge,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white,
          AppTheme.brandSecondary.withValues(alpha: 0.12),
        ],
      ),
      shadowColor: Colors.black,
      shadowOpacity: 0.08,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.tr('home_dashboard_progress_title'),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.tr('home_dashboard_today_activity'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              AppStatusBadge(
                icon: Icons.timer_outlined,
                label: l10n.tr('duration_minutes_only', {'minutes': '$total'}),
                backgroundColor: AppTheme.brandPrimary,
                foregroundColor: Colors.white,
              ),
            ],
          ),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _CircularProgressMetric(
                label: l10n.tr('timer_mode_focus'),
                value: focusMinutes,
                targetLabel: focusTargetLabel,
                progress: focusProgress,
                color: AppTheme.brandPrimary,
                icon: Icons.psychology_rounded,
              ),
              _CircularProgressMetric(
                label: l10n.tr('timer_mode_workout'),
                value: workoutMinutes,
                targetLabel: workoutTargetLabel,
                progress: workoutProgress,
                color: AppTheme.brandPrimary,
                icon: Icons.fitness_center_rounded,
              ),
              _CircularProgressMetric(
                label: l10n.tr('timer_mode_sleep'),
                value: (sleepMinutes / 60).round(),
                targetLabel: sleepTargetLabel,
                progress: sleepProgress,
                color: AppTheme.brandPrimary,
                icon: Icons.nights_stay_rounded,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppTheme.brandSecondary.withValues(alpha: 0.2),
                  Colors.white,
                ],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.trending_up_rounded,
                    color: overallProgress >= 70
                        ? AppTheme.brandPrimary
                        : overallProgress >= 40
                            ? AppTheme.brandSecondary
                            : Colors.grey,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.tr('home_dashboard_overall_progress_title'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      l10n.tr('home_dashboard_overall_progress_complete', {
                        'percent': '$overallProgress',
                      }),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CircularProgressMetric extends StatelessWidget {
  const _CircularProgressMetric({
    required this.label,
    required this.value,
    required this.targetLabel,
    required this.progress,
    required this.color,
    required this.icon,
  });

  final String label;
  final int value;
  final String targetLabel;
  final double progress;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 80,
              height: 80,
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 8,
                backgroundColor: color.withValues(alpha: 0.15),
                valueColor: AlwaysStoppedAnimation<Color>(color),
                strokeCap: StrokeCap.round,
              ),
            ),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    color.withValues(alpha: 0.2),
                    color.withValues(alpha: 0.1),
                  ],
                ),
              ),
              child: Icon(
                icon,
                color: color,
                size: 28,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '$value',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
          textAlign: TextAlign.center,
        ),
        Text(
          targetLabel,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _IntegrationsRow extends StatelessWidget {
  const _IntegrationsRow({
    required this.wearablesTitle,
    required this.wearablesSubtitle,
    required this.backupTitle,
    required this.backupSubtitle,
    required this.actionLabel,
    required this.onOpenWearables,
    required this.onOpenBackup,
  });

  final String wearablesTitle;
  final String wearablesSubtitle;
  final String backupTitle;
  final String backupSubtitle;
  final String actionLabel;
  final VoidCallback onOpenWearables;
  final VoidCallback onOpenBackup;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _IntegrationCard(
            icon: Icons.wifi_tethering_rounded,
            title: wearablesTitle,
            subtitle: wearablesSubtitle,
            actionLabel: actionLabel,
            onTap: onOpenWearables,
            gradientColors: const [
              AppTheme.brandSecondary,
              AppTheme.brandPrimary,
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _IntegrationCard(
            icon: Icons.cloud_upload_rounded,
            title: backupTitle,
            subtitle: backupSubtitle,
            actionLabel: actionLabel,
            onTap: onOpenBackup,
            gradientColors: const [
              AppTheme.brandSecondary,
              AppTheme.brandPrimary,
            ],
          ),
        ),
      ],
    );
  }
}

class _IntegrationCard extends StatelessWidget {
  const _IntegrationCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onTap,
    required this.gradientColors,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onTap;
  final List<Color> gradientColors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(24),
      borderRadius: 24,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradientColors,
      ),
      shadowColor: gradientColors.first,
      shadowOpacity: 0.25,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: Colors.white.withValues(alpha: 0.3),
              boxShadow: [
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 28),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.9),
              fontWeight: FontWeight.w500,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text(
                actionLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white.withValues(alpha: 0.9),
                size: 18,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PremiumUpsellCard extends StatelessWidget {
  const _PremiumUpsellCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.badgeLabel,
    required this.ctaLabel,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String badgeLabel;
  final String ctaLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(28),
      borderRadius: DesignRadius.xLarge,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppTheme.brandSecondary,
          AppTheme.brandPrimary,
        ],
      ),
      shadowColor: AppTheme.brandPrimary,
      shadowOpacity: 0.15,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: Colors.white.withValues(alpha: 0.3),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.white.withValues(alpha: 0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const Spacer(),
              AppStatusBadge(
                icon: Icons.stars,
                label: badgeLabel,
                backgroundColor: Colors.white.withValues(alpha: 0.3),
                foregroundColor: Colors.white,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: Colors.white,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            subtitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.95),
              fontWeight: FontWeight.w500,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 24),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [
                            AppTheme.brandPrimary,
                            AppTheme.brandPrimary,
                          ],
                        ).createShader(bounds),
                        child: Text(
                          ctaLabel,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [
                            AppTheme.brandPrimary,
                            AppTheme.brandPrimary,
                          ],
                        ).createShader(bounds),
                        child: const Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatMinutesLabel(int minutes, {required AppLocalizations l10n}) {
  if (minutes <= 0) {
    return l10n.tr('duration_minutes_only', {'minutes': '0'});
  }
  final hours = minutes ~/ 60;
  final mins = minutes % 60;
  if (hours > 0 && mins > 0) {
    return l10n.tr('duration_hours_minutes', {
      'hours': '$hours',
      'minutes': '$mins',
    });
  }
  if (hours > 0) {
    return l10n.tr('duration_hours_only', {'hours': '$hours'});
  }
  return l10n.tr('duration_minutes_only', {'minutes': '$mins'});
}
