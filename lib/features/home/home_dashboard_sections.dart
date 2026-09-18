part of 'home_dashboard.dart';

Widget? _buildSyncBanner({
  required BuildContext context,
  required bool syncEnabled,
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

  if (!syncEnabled) {
    return buildBanner(
      icon: Icons.phone_android_outlined,
      text: l10n.tr('local_storage_home'),
      backgroundColor: colorScheme.surfaceContainerHighest,
      textColor: colorScheme.onSurfaceVariant,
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

class _StudyPreparationCard extends StatelessWidget {
  const _StudyPreparationCard();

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
            context.l10n.tr('lifebuddy_header'),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _DashboardAccentIcon(
                icon: Icons.edit_calendar_outlined,
                color: AppTheme.brandPrimary,
                size: 48,
                iconSize: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.tr('home_study_prepare_title'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.l10n.tr('home_study_prepare_description'),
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
          const SizedBox(
            width: double.infinity,
            child: StudyFlowEntry(filled: true),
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
      height: 400 * MediaQuery.textScalerOf(context).scale(14) / 14,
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
    required this.onPrimary,
  });

  final String title;
  final String description;
  final int? minutes;
  final Color accent;
  final IconData icon;
  final String primaryLabel;
  final VoidCallback onPrimary;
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
    final todayLabel = data.minutes == null
        ? l10n.tr('home_records_unknown')
        : l10n.tr('home_dashboard_routine_stat_today', {
            'value': _formatMinutesLabel(data.minutes!, l10n: l10n),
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
                    label: data.minutes == null
                        ? '—'
                        : l10n.tr('home_dashboard_routine_duration_label', {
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
              _DashboardActionButton(
                onPressed: data.onPrimary,
                label: data.primaryLabel,
                accent: data.accent,
                icon: Icons.arrow_forward_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardActionButton extends StatelessWidget {
  const _DashboardActionButton({
    required this.onPressed,
    required this.label,
    required this.accent,
    this.icon,
  });

  final VoidCallback onPressed;
  final String label;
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

class _DailyRecordCard extends StatelessWidget {
  const _DailyRecordCard({
    required this.l10n,
    required this.focusMinutes,
    required this.workoutMinutes,
    required this.sleepMinutes,
  });

  final AppLocalizations l10n;
  final int focusMinutes;
  final int workoutMinutes;
  final int sleepMinutes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
          Text(
            l10n.tr('home_dashboard_today_activity'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Expanded(
                child: _RecordedTimeMetric(
                  label: l10n.tr('timer_mode_focus'),
                  value: l10n.tr(
                      'duration_minutes_only', {'minutes': '$focusMinutes'}),
                  color: AppTheme.brandPrimary,
                  icon: Icons.psychology_rounded,
                ),
              ),
              Expanded(
                child: _RecordedTimeMetric(
                  label: l10n.tr('timer_mode_workout'),
                  value: l10n.tr(
                      'duration_minutes_only', {'minutes': '$workoutMinutes'}),
                  color: AppTheme.brandPrimary,
                  icon: Icons.fitness_center_rounded,
                ),
              ),
              Expanded(
                child: _RecordedTimeMetric(
                  label: l10n.tr('home_sleep_timer_title'),
                  value: l10n.tr(
                      'duration_minutes_only', {'minutes': '$sleepMinutes'}),
                  color: AppTheme.brandPrimary,
                  icon: Icons.nights_stay_rounded,
                ),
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
                  child: const Icon(
                    Icons.trending_up_rounded,
                    color: AppTheme.brandPrimary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.tr('home_timer_records_title'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        l10n.tr('home_sleep_timer_not_sleep'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordedTimeMetric extends StatelessWidget {
  const _RecordedTimeMetric({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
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
          value,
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
    final cards = [
      _IntegrationCard(
        icon: Icons.wifi_tethering_rounded,
        title: wearablesTitle,
        subtitle: wearablesSubtitle,
        actionLabel: actionLabel,
        onTap: onOpenWearables,
        gradientColors: const [AppTheme.brandSecondary, AppTheme.brandPrimary],
      ),
      _IntegrationCard(
        icon: Icons.cloud_upload_rounded,
        title: backupTitle,
        subtitle: backupSubtitle,
        actionLabel: actionLabel,
        onTap: onOpenBackup,
        gradientColors: const [AppTheme.brandSecondary, AppTheme.brandPrimary],
      ),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
      if (constraints.maxWidth < 400 * textScale) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cards[0],
              const SizedBox(height: 12),
              cards[1],
            ]);
      }
      return Row(children: [
        Expanded(child: cards[0]),
        const SizedBox(width: 12),
        Expanded(child: cards[1]),
      ]);
    });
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
                      Flexible(
                        child: Text(
                          ctaLabel,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.brandPrimary,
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
