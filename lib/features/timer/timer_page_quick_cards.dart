part of 'timer_page.dart';

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: AppTheme.brandPrimary),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class _FocusQuickCard extends ConsumerWidget {
  const _FocusQuickCard({required this.settings});

  final Settings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final controller = ref.read(timerControllerProvider.notifier);
    final state = ref.watch(timerControllerProvider);
    final isActive = state.mode == 'focus';
    final isRunning = isActive && state.isRunning;
    final hasProgress = isActive && state.completedSeconds > 0;

    final primaryLabel = isRunning
        ? l10n.tr('timer_focus_card_view')
        : hasProgress
            ? l10n.tr('timer_focus_card_resume')
            : l10n.tr('timer_focus_card_start');

    Future<void> startOrResume() async {
      await controller.selectMode('focus');
      final current = ref.read(timerControllerProvider);
      if (!current.isRunning) {
        await controller.toggleStartStop();
      }
    }

    Future<void> openFocus() async {
      await controller.selectMode('focus');
    }

    final subtitle = l10n.tr('timer_focus_card_subtitle', {
      'minutes': '${settings.focusMinutes}',
    });
    final breakHint = l10n.tr('timer_focus_card_break_hint', {
      'minutes': '${settings.restMinutes}',
    });

    return _QuickActionCard(
      icon: Icons.center_focus_strong_outlined,
      title: l10n.tr('timer_focus_card_title'),
      children: [
        Text(subtitle, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 4),
        Text(
          breakHint,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant.withValues(
              alpha: 0.7,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: openFocus,
              child: Text(l10n.tr('timer_focus_card_open')),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: FilledButton(
                onPressed: isRunning ? openFocus : startOrResume,
                child: Text(primaryLabel),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SleepQuickCard extends ConsumerWidget {
  const _SleepQuickCard({required this.settings});

  final Settings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final controller = ref.read(timerControllerProvider.notifier);
    final state = ref.watch(timerControllerProvider);
    final isActive = state.mode == 'sleep';
    final windowMinutes = settings.sleepSmartAlarmWindowMinutes;
    final subtitle = l10n.tr('timer_sleep_card_subtitle', {
      'minutes': '${settings.sleepMinutes}',
    });
    final windowLabel = windowMinutes > 0
        ? l10n.tr('timer_sleep_card_window', {'minutes': '$windowMinutes'})
        : l10n.tr('timer_sleep_card_window_off');

    Future<void> openSleep() async {
      await controller.selectMode('sleep');
    }

    Future<void> startSleep() async {
      await controller.selectMode('sleep');
      final current = ref.read(timerControllerProvider);
      if (!current.isRunning) {
        await controller.toggleStartStop();
      }
    }

    final primaryLabel = isActive
        ? l10n.tr('timer_sleep_card_view')
        : l10n.tr('timer_sleep_card_cta');
    final canStartSleep = !(isActive && state.isRunning);

    return _QuickActionCard(
      icon: Icons.bedtime_outlined,
      title: l10n.tr('timer_sleep_card_title'),
      children: [
        Text(subtitle, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 4),
        Text(
          windowLabel,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant.withValues(
              alpha: 0.7,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: canStartSleep ? startSleep : null,
              child: Text(l10n.tr('timer_sleep_card_start')),
            ),
            const SizedBox(width: 12),
            FilledButton(onPressed: openSleep, child: Text(primaryLabel)),
          ],
        ),
      ],
    );
  }
}

class _WorkoutQuickCard extends StatelessWidget {
  const _WorkoutQuickCard({required this.route, required this.onOpen});

  final WorkoutNavigatorRoute route;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final distanceLabel = l10n.tr('timer_workout_card_distance', {
      'distance': route.distanceKm.toStringAsFixed(1),
    });
    final durationLabel = l10n.tr('timer_workout_card_duration', {
      'minutes': route.estimatedMinutes.round().toString(),
    });

    return _QuickActionCard(
      icon: Icons.fitness_center_outlined,
      title: l10n.tr('timer_workout_card_title'),
      children: [
        Text(
          l10n.tr('timer_workout_card_subtitle'),
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        Text(
          l10n.tr('timer_workout_card_featured'),
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          route.title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          route.description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _InfoBadge(
              icon: Icons.social_distance_outlined,
              label: distanceLabel,
            ),
            _InfoBadge(icon: Icons.schedule_outlined, label: durationLabel),
          ],
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: onOpen,
            icon: const Icon(Icons.arrow_forward_rounded),
            label: Text(l10n.tr('timer_workout_card_cta')),
          ),
        ),
      ],
    );
  }
}

class _ModeMascot extends StatefulWidget {
  const _ModeMascot({required this.mode});

  final String mode;

  @override
  State<_ModeMascot> createState() => _ModeMascotState();
}

class _ModeMascotState extends State<_ModeMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final icon = _iconFor(widget.mode);
    final baseColor = _colorFor(widget.mode);
    final title = _titleFor(widget.mode, l10n);
    final subtitle = _subtitleFor(widget.mode, l10n);
    final gradient = LinearGradient(
      colors: [
        baseColor.withValues(alpha: 0.2),
        baseColor.withValues(alpha: 0.08),
      ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    return SizedBox(
      height: 160,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final angle = _controller.value * 2 * math.pi;
          final dy = math.sin(angle) * 6;
          final scale = 0.96 + (math.cos(angle) * 0.04);
          return Transform.translate(
            offset: Offset(0, dy),
            child: Transform.scale(scale: scale, child: child),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(28),
          ),
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  height: 72,
                  width: 72,
                  decoration: BoxDecoration(
                    color: baseColor.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 36, color: baseColor),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant.withValues(
                      alpha: 0.8,
                    ),
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _iconFor(String mode) {
    switch (mode) {
      case 'focus':
        return Icons.center_focus_strong_rounded;
      case 'sleep':
        return Icons.bedtime_rounded;
      case 'workout':
        return Icons.directions_run_rounded;
      default:
        return Icons.timer_rounded;
    }
  }

  Color _colorFor(String mode) {
    switch (mode) {
      case 'focus':
        return AppTheme.brandPrimary;
      case 'sleep':
        return AppTheme.brandSecondary;
      case 'workout':
        return AppTheme.brandPrimary;
      default:
        return AppTheme.brandPrimary;
    }
  }

  String _titleFor(String mode, AppLocalizations l10n) {
    switch (mode) {
      case 'focus':
        return l10n.tr('timer_mascot_title_focus');
      case 'sleep':
        return l10n.tr('timer_mascot_title_sleep');
      case 'workout':
        return l10n.tr('timer_mascot_title_workout');
      default:
        return l10n.tr('timer_mascot_title_default');
    }
  }

  String _subtitleFor(String mode, AppLocalizations l10n) {
    switch (mode) {
      case 'focus':
        return l10n.tr('timer_mascot_subtitle_focus');
      case 'sleep':
        return l10n.tr('timer_mascot_subtitle_sleep');
      case 'workout':
        return l10n.tr('timer_mascot_subtitle_workout');
      default:
        return l10n.tr('timer_mascot_subtitle_default');
    }
  }
}
