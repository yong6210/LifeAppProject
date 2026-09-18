part of 'figma_workout_tab.dart';

extension _FigmaWorkoutTabSections on _FigmaWorkoutTabState {
  Widget _buildWorkoutScaffold({
    required BuildContext context,
    required ThemeData theme,
    required bool isDark,
    required AppLocalizations l10n,
    required bool isWorkoutRunning,
    required String? currentSegmentLabel,
    required int remainingSeconds,
    required double workoutProgress,
    required int todayWorkoutMinutes,
    required double progressPercent,
  }) {
    return Scaffold(
      body: AppPageFrame(
        maxWidth: 920,
        child: Stack(
          children: [
            Positioned(
              top: 48,
              left: 16,
              child: AnimatedBuilder(
                animation: _energyController,
                builder: (context, child) {
                  return Container(
                    width: 300,
                    height: 300,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppTheme.brandPrimary.withValues(
                            alpha: 0.05 + _energyController.value * 0.04,
                          ),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned(
              top: 220,
              right: 16,
              child: AnimatedBuilder(
                animation: _energyController,
                builder: (context, child) {
                  return Container(
                    width: 300,
                    height: 300,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppTheme.brandSecondary.withValues(
                            alpha: 0.05 + (1 - _energyController.value) * 0.04,
                          ),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Column(
                children: [
                  // Back button
                  Row(
                    children: [
                      GlassCard(
                        onTap: () => Navigator.of(context).pop(),
                        padding: const EdgeInsets.all(12),
                        borderRadius: 12,
                        child: Icon(
                          Icons.arrow_back_ios_new,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const Spacer(),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Header badge
                  GlassCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    margin: const EdgeInsets.only(bottom: 16),
                    borderRadius: 20,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.local_fire_department_rounded,
                          size: 18,
                          color: AppTheme.brandPrimary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.tr('figma_workout_badge_label'),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.bolt,
                          size: 14,
                          color: AppTheme.brandSecondary,
                        ),
                      ],
                    ),
                  ),
                  // Title
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [AppTheme.brandPrimary, AppTheme.brandSecondary],
                    ).createShader(bounds),
                    child: Text(
                      l10n.tr('figma_workout_title'),
                      style: theme.textTheme.headlineLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.tr('figma_workout_subtitle'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: isDark
                          ? AppTheme.brandPrimary.withValues(alpha: 0.8)
                          : AppTheme.brandPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 32),
                  // Energy Bank card
                  GlassCard(
                    padding: const EdgeInsets.all(24),
                    borderRadius: 24,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? [
                              AppTheme.brandPrimary.withValues(alpha: 0.2),
                              AppTheme.brandSecondary.withValues(alpha: 0.15),
                            ]
                          : [
                              AppTheme.brandPrimary.withValues(alpha: 0.12),
                              AppTheme.brandSecondary.withValues(alpha: 0.08),
                            ],
                    ),
                    shadowColor: AppTheme.brandPrimary,
                    shadowOpacity: 0.25,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Text(
                              progressPercent >= 100 ? '🎉' : '🔥',
                              style: const TextStyle(fontSize: 40),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.tr('figma_workout_energy_bank_title'),
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? Colors.white
                                          : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    l10n.tr(
                                      'figma_workout_energy_bank_progress',
                                      {
                                        'minutes': '$todayWorkoutMinutes',
                                        'target': '30',
                                      },
                                    ),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: isDark
                                          ? AppTheme.brandPrimary.withValues(
                                              alpha: 0.8,
                                            )
                                          : AppTheme.brandPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              l10n.tr('figma_workout_energy_bank_percent', {
                                'percent': '${progressPercent.round()}',
                              }),
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppTheme.brandPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Progress bar
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Stack(
                            children: [
                              Container(
                                height: 16,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.1)
                                      : AppTheme.brandPrimary.withValues(
                                          alpha: 0.15,
                                        ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              FractionallySizedBox(
                                widthFactor: progressPercent / 100,
                                child: Container(
                                  height: 16,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        AppTheme.brandPrimary,
                                        AppTheme.brandSecondary,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: AnimatedBuilder(
                                    animation: _energyController,
                                    builder: (context, child) {
                                      return Container(
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.2 +
                                                _energyController.value * 0.1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Active workout display
                  if (isWorkoutRunning) ...[
                    GlassCard(
                      padding: const EdgeInsets.all(20),
                      borderRadius: 24,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppTheme.brandPrimary.withValues(alpha: 0.3),
                          AppTheme.brandSecondary.withValues(alpha: 0.2),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      AppTheme.brandPrimary,
                                      AppTheme.brandSecondary,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.fitness_center_rounded,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  l10n.tr('figma_workout_in_progress'),
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? Colors.white
                                        : theme.colorScheme.onSurface,
                                  ),
                                ),
                              ),
                              Text(
                                '${(remainingSeconds / 60).floor()}:${(remainingSeconds % 60).toString().padLeft(2, '0')}',
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.brandPrimary,
                                ),
                              ),
                            ],
                          ),
                          if (currentSegmentLabel != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.brandPrimary
                                    .withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.flag_rounded,
                                    color: AppTheme.brandPrimary,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    l10n.tr(
                                      'figma_workout_current_step',
                                      {'step': currentSegmentLabel},
                                    ),
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: AppTheme.brandPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: workoutProgress / 100,
                              minHeight: 8,
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.2,
                              ),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                AppTheme.brandPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              Expanded(
                                child: GlassCard(
                                  onTap: _handlePlayPause,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  borderRadius: 12,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.pause_rounded,
                                        size: 20,
                                        color: isDark
                                            ? Colors.white
                                            : AppTheme.brandPrimary,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        l10n.tr('timer_button_pause'),
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: isDark
                                              ? Colors.white
                                              : AppTheme.brandPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: GlassCard(
                                  onTap: _handleReset,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  borderRadius: 12,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.stop_rounded,
                                        size: 20,
                                        color: isDark
                                            ? Colors.white
                                            : AppTheme.brandPrimary,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        l10n.tr('figma_workout_stop_button'),
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: isDark
                                              ? Colors.white
                                              : AppTheme.brandPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  // Intensity filter
                  Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildFilterChip(
                                label: l10n.tr('figma_workout_filter_all'),
                                isSelected: _selectedIntensity == null,
                                onTap: () => _updateWorkoutView(
                                    () => _selectedIntensity = null),
                                isDark: isDark,
                              ),
                              const SizedBox(width: 8),
                              _buildFilterChip(
                                label: l10n.tr('figma_workout_filter_light'),
                                isSelected: _selectedIntensity ==
                                    WorkoutIntensity.light,
                                onTap: () => _updateWorkoutView(() =>
                                    _selectedIntensity =
                                        WorkoutIntensity.light),
                                isDark: isDark,
                              ),
                              const SizedBox(width: 8),
                              _buildFilterChip(
                                label: l10n.tr('figma_workout_filter_moderate'),
                                isSelected: _selectedIntensity ==
                                    WorkoutIntensity.moderate,
                                onTap: () => _updateWorkoutView(() =>
                                    _selectedIntensity =
                                        WorkoutIntensity.moderate),
                                isDark: isDark,
                              ),
                              const SizedBox(width: 8),
                              _buildFilterChip(
                                label: l10n.tr('figma_workout_filter_vigorous'),
                                isSelected: _selectedIntensity ==
                                    WorkoutIntensity.vigorous,
                                onTap: () => _updateWorkoutView(() =>
                                    _selectedIntensity =
                                        WorkoutIntensity.vigorous),
                                isDark: isDark,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // Workout cards
                  ...workoutLightPresets.where((preset) {
                    // Filter by intensity if selected
                    if (_selectedIntensity == null) return true;
                    return preset.intensity == _selectedIntensity;
                  }).map((preset) {
                    final l10n = context.l10n;
                    final emoji = WorkoutPresetUI.getEmoji(preset);
                    final calories = WorkoutPresetUI.getEstimatedCalories(
                      preset,
                    );
                    final intensityLevel = WorkoutPresetUI.getIntensityLevel(
                      preset.intensity,
                    );
                    final intensityDots = List.generate(
                      intensityLevel,
                      (_) => '🔥',
                    ).join();
                    final name = l10n.tr(preset.labelKey);
                    final description = l10n.tr(preset.descriptionKey);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: GlassCard(
                        padding: const EdgeInsets.all(20),
                        borderRadius: 24,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? [
                                  AppTheme.brandPrimary.withValues(alpha: 0.15),
                                  AppTheme.brandSecondary.withValues(
                                    alpha: 0.1,
                                  ),
                                ]
                              : [
                                  Colors.white.withValues(alpha: 0.95),
                                  Colors.white.withValues(alpha: 0.85),
                                ],
                        ),
                        shadowColor: AppTheme.brandPrimary,
                        shadowOpacity: 0.2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  emoji,
                                  style: const TextStyle(fontSize: 48),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: theme.textTheme.titleLarge
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: isDark
                                              ? Colors.white
                                              : theme.colorScheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        description,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                          color: isDark
                                              ? AppTheme.brandPrimary
                                                  .withValues(
                                                  alpha: 0.8,
                                                )
                                              : AppTheme.brandPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      // Stats badges
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppTheme.brandPrimary
                                                  .withValues(alpha: 0.15),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.favorite_rounded,
                                                  size: 14,
                                                  color: AppTheme.brandPrimary,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  l10n.tr(
                                                    'figma_workout_calories',
                                                    {'calories': '$calories'},
                                                  ),
                                                  style: theme
                                                      .textTheme.labelSmall
                                                      ?.copyWith(
                                                    color:
                                                        AppTheme.brandPrimary,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppTheme.brandPrimary
                                                  .withValues(alpha: 0.15),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              l10n.tr(
                                                'figma_workout_duration',
                                                {
                                                  'minutes':
                                                      '${preset.totalMinutes}',
                                                },
                                              ),
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                color: AppTheme.brandPrimary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            intensityDots,
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      // Intensity bar
                                      Row(
                                        children: List.generate(5, (index) {
                                          return Expanded(
                                            child: Container(
                                              height: 6,
                                              margin: EdgeInsets.only(
                                                right: index < 4 ? 4 : 0,
                                              ),
                                              decoration: BoxDecoration(
                                                gradient: index < intensityLevel
                                                    ? const LinearGradient(
                                                        colors: [
                                                          AppTheme.brandPrimary,
                                                          AppTheme
                                                              .brandSecondary,
                                                        ],
                                                      )
                                                    : null,
                                                color: index >= intensityLevel
                                                    ? isDark
                                                        ? Colors.white
                                                            .withValues(
                                                            alpha: 0.1,
                                                          )
                                                        : AppTheme.brandPrimary
                                                            .withValues(
                                                            alpha: 0.2,
                                                          )
                                                    : null,
                                                borderRadius:
                                                    BorderRadius.circular(3),
                                              ),
                                            ),
                                          );
                                        }),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            // Start button
                            Container(
                              height: 56,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    AppTheme.brandPrimary,
                                    AppTheme.brandSecondary,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.brandPrimary.withValues(
                                      alpha: 0.4,
                                    ),
                                    blurRadius: 16,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () => _handleStartWorkout(preset),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Center(
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.play_arrow_rounded,
                                          color: Colors.white,
                                          size: 24,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          l10n.tr('figma_workout_start_button'),
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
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
                      ),
                    );
                  }),
                  // Energy tip
                  GlassCard(
                    padding: const EdgeInsets.all(20),
                    borderRadius: 20,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('⚡', style: TextStyle(fontSize: 32)),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.tr('figma_workout_tip_title'),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? Colors.white
                                      : theme.colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.tr('figma_workout_tip_body'),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.7)
                                      : theme.colorScheme.onSurfaceVariant,
                                  height: 1.5,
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
            ),
          ],
        ),
      ),
    );
  }

  void _showWorkoutSnackbar(BuildContext context, String message) {
    showAppMessageSnackBar(
      context,
      message,
      backgroundColor: AppTheme.brandPrimary,
      foregroundColor: Colors.white,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 2),
    );
  }
}
