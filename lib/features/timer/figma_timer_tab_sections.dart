part of 'figma_timer_tab.dart';

extension _FigmaTimerTabSections on _FigmaTimerTabState {
  Widget _buildTimerScaffold({
    required BuildContext context,
    required ThemeData theme,
    required bool isDark,
    required AppLocalizations l10n,
    required String customTimeLabel,
    required int timeRemaining,
    required bool isRunning,
    required double progress,
  }) {
    return Scaffold(
      body: AppPageFrame(
        maxWidth: 920,
        child: Stack(
          children: [
            Positioned(
              top: 32,
              left: 24,
              child: AnimatedBuilder(
                animation: _glowController,
                builder: (context, child) {
                  return Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppTheme.brandPrimary.withValues(
                            alpha: 0.05 + _glowController.value * 0.04,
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
              top: 180,
              right: 24,
              child: AnimatedBuilder(
                animation: _glowController,
                builder: (context, child) {
                  return Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppTheme.brandSecondary.withValues(
                            alpha: 0.04 + (1 - _glowController.value) * 0.04,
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    margin: const EdgeInsets.only(bottom: 16),
                    borderRadius: 20,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.psychology_rounded,
                          size: 18,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _badgeLabel(l10n),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.auto_awesome_rounded,
                          size: 14,
                          color: AppTheme.brandSecondary,
                        ),
                      ],
                    ),
                  ),
                  // Preset name
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [
                        AppTheme.brandPrimary,
                        AppTheme.brandSecondary,
                      ],
                    ).createShader(bounds),
                    child: Text(
                      _selectedPreset.label(l10n),
                      style: theme.textTheme.headlineLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.tr('figma_timer_session_duration', {
                      'minutes': '${_selectedPreset.duration}',
                    }),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: isDark
                          ? AppTheme.brandPrimary.withValues(alpha: 0.8)
                          : AppTheme.brandPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 40),
                  // Circular timer with glow
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      // Outer glow
                      AnimatedBuilder(
                        animation: _glowController,
                        builder: (context, child) {
                          return Container(
                            width: 280,
                            height: 280,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.brandPrimary.withValues(
                                    alpha: 0.16 + _glowController.value * 0.12,
                                  ),
                                  blurRadius: 36,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      // Circular progress ring
                      CircularProgressRing(
                        progress: progress,
                        size: 260,
                        strokeWidth: 14,
                        color: AppTheme.brandPrimary,
                        centerText: '',
                      ),
                      // Timer content
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _selectedPreset.emoji,
                            style: const TextStyle(fontSize: 48),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _formatTime(timeRemaining),
                            style: theme.textTheme.displayLarge?.copyWith(
                              fontSize: 56,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? Colors.white
                                  : theme.colorScheme.onSurface,
                              height: 1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isRunning
                                ? l10n.tr('figma_timer_status_active', {
                                    'mode': _modeLabel(l10n),
                                  })
                                : l10n.tr('figma_timer_status_ready', {
                                    'mode': _modeLabel(l10n),
                                  }),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: isDark
                                  ? AppTheme.brandPrimary.withValues(alpha: 0.8)
                                  : AppTheme.brandPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                  // Primary action
                  Container(
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isRunning
                            ? [
                                Colors.grey.shade600,
                                Colors.grey.shade700,
                              ]
                            : [
                                AppTheme.brandPrimary,
                                AppTheme.brandSecondary,
                              ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color:
                              (isRunning ? Colors.grey : AppTheme.brandPrimary)
                                  .withValues(alpha: 0.35),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _handlePlayPause,
                        borderRadius: BorderRadius.circular(16),
                        child: Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                isRunning
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isRunning
                                    ? l10n.tr('figma_timer_action_pause')
                                    : l10n.tr('figma_timer_action_start'),
                                style: theme.textTheme.titleMedium?.copyWith(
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
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GlassCard(
                        onTap: _handleReset,
                        padding: const EdgeInsets.all(12),
                        borderRadius: 14,
                        child: Icon(
                          Icons.refresh_rounded,
                          size: 22,
                          color: isDark ? Colors.white : AppTheme.brandPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      GlassCard(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => const StatsPage(),
                            ),
                          );
                        },
                        padding: const EdgeInsets.all(12),
                        borderRadius: 14,
                        child: Icon(
                          Icons.bolt,
                          size: 22,
                          color: isDark ? Colors.white : AppTheme.brandPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  // Custom time picker
                  GlassCard(
                    padding: const EdgeInsets.all(20),
                    borderRadius: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.schedule_rounded,
                              size: 18,
                              color:
                                  isDark ? Colors.white : AppTheme.brandPrimary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              l10n.tr('figma_timer_custom_title'),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? Colors.white
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        // iOS-style time picker
                        Container(
                          height: 180,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              // Hour picker
                              Expanded(
                                child: Column(
                                  children: [
                                    GestureDetector(
                                      onTap: () => _showDirectInputDialog(
                                        context: context,
                                        title: l10n.tr(
                                          'figma_timer_input_hours_title',
                                        ),
                                        hintText: l10n.tr(
                                          'figma_timer_input_hours_hint',
                                        ),
                                        maxValue: 24,
                                        currentValue: _customHours,
                                        onSubmit: (value) {
                                          _updateTimerView(() {
                                            _customHours = value;
                                            _hourController.jumpToItem(value);
                                          });
                                        },
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            l10n.tr(
                                              'figma_timer_picker_hours',
                                            ),
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: isDark
                                                  ? Colors.white
                                                      .withValues(alpha: 0.5)
                                                  : AppTheme.brandPrimary
                                                      .withValues(alpha: 0.5),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(
                                            Icons.edit_rounded,
                                            size: 12,
                                            color: isDark
                                                ? Colors.white
                                                    .withValues(alpha: 0.3)
                                                : AppTheme.brandPrimary
                                                    .withValues(alpha: 0.3),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Expanded(
                                      child: CupertinoPicker(
                                        scrollController: _hourController,
                                        itemExtent: 50,
                                        onSelectedItemChanged: (index) {
                                          _updateTimerView(() {
                                            _customHours = index;
                                          });
                                        },
                                        selectionOverlay: Container(
                                          decoration: BoxDecoration(
                                            border: Border.symmetric(
                                              horizontal: BorderSide(
                                                color: AppTheme.brandPrimary
                                                    .withValues(alpha: 0.3),
                                                width: 2,
                                              ),
                                            ),
                                          ),
                                        ),
                                        children: List.generate(25, (index) {
                                          return Center(
                                            child: Text(
                                              '$index',
                                              style: theme
                                                  .textTheme.headlineSmall
                                                  ?.copyWith(
                                                color: isDark
                                                    ? Colors.white
                                                    : AppTheme.brandPrimary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          );
                                        }),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 20),
                              // Minute picker
                              Expanded(
                                child: Column(
                                  children: [
                                    GestureDetector(
                                      onTap: () => _showDirectInputDialog(
                                        context: context,
                                        title: l10n.tr(
                                          'figma_timer_input_minutes_title',
                                        ),
                                        hintText: l10n.tr(
                                          'figma_timer_input_minutes_hint',
                                        ),
                                        maxValue: 55,
                                        currentValue: _customMinutes,
                                        onSubmit: (value) {
                                          // Round to nearest 5
                                          final roundedValue =
                                              (value / 5).round() * 5;
                                          _updateTimerView(() {
                                            _customMinutes = roundedValue;
                                            _minuteController
                                                .jumpToItem(roundedValue ~/ 5);
                                          });
                                        },
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            l10n.tr(
                                              'figma_timer_picker_minutes',
                                            ),
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: isDark
                                                  ? Colors.white
                                                      .withValues(alpha: 0.5)
                                                  : AppTheme.brandPrimary
                                                      .withValues(alpha: 0.5),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(
                                            Icons.edit_rounded,
                                            size: 12,
                                            color: isDark
                                                ? Colors.white
                                                    .withValues(alpha: 0.3)
                                                : AppTheme.brandPrimary
                                                    .withValues(alpha: 0.3),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Expanded(
                                      child: CupertinoPicker(
                                        scrollController: _minuteController,
                                        itemExtent: 50,
                                        onSelectedItemChanged: (index) {
                                          _updateTimerView(() {
                                            _customMinutes = index * 5;
                                          });
                                        },
                                        selectionOverlay: Container(
                                          decoration: BoxDecoration(
                                            border: Border.symmetric(
                                              horizontal: BorderSide(
                                                color: AppTheme.brandPrimary
                                                    .withValues(alpha: 0.3),
                                                width: 2,
                                              ),
                                            ),
                                          ),
                                        ),
                                        children: List.generate(12, (index) {
                                          final minute = index * 5;
                                          return Center(
                                            child: Text(
                                              '$minute',
                                              style: theme
                                                  .textTheme.headlineSmall
                                                  ?.copyWith(
                                                color: isDark
                                                    ? Colors.white
                                                    : AppTheme.brandPrimary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          );
                                        }),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        // Set button
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: isRunning ? null : _handleCustomTimeSet,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.brandPrimary,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              l10n.tr('figma_timer_set_button', {
                                'label': customTimeLabel,
                              }),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Preset grid
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.4,
                    ),
                    itemCount: _currentPresets.length,
                    itemBuilder: (context, index) {
                      final preset = _currentPresets[index];
                      final isSelected = preset.id == _selectedPreset.id;
                      return GlassCard(
                        onTap: isRunning
                            ? null
                            : () => _handlePresetSelect(preset),
                        padding: const EdgeInsets.all(16),
                        borderRadius: 20,
                        gradient: isSelected
                            ? LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: isDark
                                    ? [
                                        AppTheme.brandPrimary
                                            .withValues(alpha: 0.3),
                                        AppTheme.brandSecondary
                                            .withValues(alpha: 0.2),
                                      ]
                                    : [
                                        AppTheme.brandPrimary
                                            .withValues(alpha: 0.15),
                                        AppTheme.brandSecondary
                                            .withValues(alpha: 0.1),
                                      ],
                              )
                            : null,
                        shadowColor: isSelected ? AppTheme.brandPrimary : null,
                        shadowOpacity: isSelected ? 0.3 : 0.2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              preset.emoji,
                              style: const TextStyle(fontSize: 28),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              preset.label(l10n),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? Colors.white
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.tr('figma_timer_preset_duration', {
                                'minutes': '${preset.duration}',
                              }),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: isDark
                                    ? AppTheme.brandPrimary
                                        .withValues(alpha: 0.8)
                                    : AppTheme.brandPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  // Focus tips
                  GlassCard(
                    padding: const EdgeInsets.all(20),
                    borderRadius: 20,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '🧠',
                          style: TextStyle(fontSize: 28),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.tr('figma_timer_focus_tip_title'),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? Colors.white
                                      : theme.colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.tr('figma_timer_focus_tip_body'),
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
}
