part of 'figma_sleep_tab.dart';

extension _FigmaSleepTabSections on _FigmaSleepTabState {
  Widget _buildSleepScaffold({
    required BuildContext context,
    required ThemeData theme,
    required bool isDark,
    required AppLocalizations l10n,
    required int sleepHours,
    required int sleepMins,
    required double sleepPercent,
  }) {
    final random = math.Random(42);
    return Scaffold(
      body: AppPageFrame(
        maxWidth: 920,
        child: Stack(
          children: [
            Positioned(
              top: 48,
              left: 24,
              child: AnimatedBuilder(
                animation: _glowController,
                builder: (context, child) {
                  return Container(
                    width: 250,
                    height: 250,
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
              top: 220,
              right: 24,
              child: AnimatedBuilder(
                animation: _glowController,
                builder: (context, child) {
                  return Container(
                    width: 250,
                    height: 250,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppTheme.brandSecondary.withValues(
                            alpha: 0.05 + (1 - _glowController.value) * 0.04,
                          ),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            ...List.generate(8, (index) {
              final top = random.nextDouble() * 720;
              final left = random.nextDouble() * 840;
              return Positioned(
                top: top,
                left: left,
                child: AnimatedBuilder(
                  animation: _starAnimations[index],
                  builder: (context, child) {
                    return Container(
                      width: 2,
                      height: 2,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(
                          alpha: _starAnimations[index].value * 0.18,
                        ),
                        shape: BoxShape.circle,
                      ),
                    );
                  },
                ),
              );
            }),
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
                        const Icon(
                          Icons.nightlight_round,
                          size: 18,
                          color: AppTheme.brandPrimary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l10n.tr('figma_sleep_badge_label'),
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
                  // Title
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [
                        AppTheme.brandPrimary,
                        AppTheme.brandSecondary,
                      ],
                    ).createShader(bounds),
                    child: Text(
                      l10n.tr('figma_sleep_title'),
                      style: theme.textTheme.headlineLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.tr('figma_sleep_subtitle'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: isDark
                          ? AppTheme.brandPrimary.withValues(alpha: 0.8)
                          : AppTheme.brandPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 32),
                  // Dream Bank card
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
                              sleepPercent >= 100 ? '🌟' : '🌙',
                              style: const TextStyle(fontSize: 40),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.tr('figma_sleep_dream_bank_title'),
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? Colors.white
                                          : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    l10n.tr('figma_sleep_dream_bank_progress', {
                                      'hours': '$sleepHours',
                                      'minutes': '$sleepMins',
                                      'target': '8',
                                    }),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: isDark
                                          ? AppTheme.brandPrimary
                                              .withValues(alpha: 0.8)
                                          : AppTheme.brandPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              l10n.tr('figma_sleep_dream_bank_percent', {
                                'percent': '${sleepPercent.round()}',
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
                                      : AppTheme.brandPrimary
                                          .withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              FractionallySizedBox(
                                widthFactor: sleepPercent / 100,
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
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Duration selector with dial
                  GlassCard(
                    padding: const EdgeInsets.all(20),
                    borderRadius: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.nightlight_round,
                              size: 18,
                              color:
                                  isDark ? Colors.white : AppTheme.brandPrimary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              l10n.tr('figma_sleep_duration_title'),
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
                        // Mode toggle (Duration vs Target Time)
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _updateSleepState(
                                    () => _useTargetTime = false),
                                child: Container(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  decoration: BoxDecoration(
                                    gradient: !_useTargetTime
                                        ? const LinearGradient(
                                            colors: [
                                              AppTheme.brandPrimary,
                                              AppTheme.brandSecondary,
                                            ],
                                          )
                                        : null,
                                    color: _useTargetTime
                                        ? isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.1)
                                            : Colors.white
                                                .withValues(alpha: 0.5)
                                        : null,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    l10n.tr('figma_sleep_mode_duration'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: !_useTargetTime
                                          ? Colors.white
                                          : AppTheme.brandPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _updateSleepState(
                                    () => _useTargetTime = true),
                                child: Container(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  decoration: BoxDecoration(
                                    gradient: _useTargetTime
                                        ? const LinearGradient(
                                            colors: [
                                              AppTheme.brandPrimary,
                                              AppTheme.brandSecondary,
                                            ],
                                          )
                                        : null,
                                    color: !_useTargetTime
                                        ? isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.1)
                                            : Colors.white
                                                .withValues(alpha: 0.5)
                                        : null,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    l10n.tr('figma_sleep_mode_target'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: _useTargetTime
                                          ? Colors.white
                                          : AppTheme.brandPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        // Duration dial or target time picker
                        if (!_useTargetTime) ...[
                          // iOS-style scrollable picker for duration
                          Container(
                            height: 200,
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
                                            'figma_sleep_input_hours_title',
                                          ),
                                          hintText: l10n.tr(
                                            'figma_sleep_input_hours_hint',
                                          ),
                                          maxValue: 24,
                                          currentValue: _duration ~/ 60,
                                          onSubmit: (value) {
                                            _updateSleepState(() {
                                              final minutes = _duration % 60;
                                              _duration =
                                                  (value * 60) + minutes;
                                              _durationHourController
                                                  .jumpToItem(value);
                                            });
                                          },
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              l10n.tr(
                                                'figma_sleep_picker_hours',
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
                                          scrollController:
                                              _durationHourController,
                                          itemExtent: 50,
                                          onSelectedItemChanged: (index) {
                                            _updateSleepState(() {
                                              final minutes = (_duration % 60);
                                              _duration =
                                                  (index * 60) + minutes;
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
                                            'figma_sleep_input_minutes_title',
                                          ),
                                          hintText: l10n.tr(
                                            'figma_sleep_input_minutes_hint',
                                          ),
                                          maxValue: 55,
                                          currentValue: _duration % 60,
                                          onSubmit: (value) {
                                            // Round to nearest 5
                                            final roundedValue =
                                                (value / 5).round() * 5;
                                            _updateSleepState(() {
                                              final hours = _duration ~/ 60;
                                              _duration =
                                                  (hours * 60) + roundedValue;
                                              _durationMinuteController
                                                  .jumpToItem(
                                                      roundedValue ~/ 5);
                                            });
                                          },
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              l10n.tr(
                                                'figma_sleep_picker_minutes',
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
                                          scrollController:
                                              _durationMinuteController,
                                          itemExtent: 50,
                                          onSelectedItemChanged: (index) {
                                            _updateSleepState(() {
                                              final hours = (_duration ~/ 60);
                                              _duration =
                                                  (hours * 60) + (index * 5);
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
                        ] else ...[
                          // iOS-style scrollable picker for target time (12-hour format)
                          Column(
                            children: [
                              Container(
                                height: 200,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    // AM/PM picker (왼쪽으로 이동)
                                    Expanded(
                                      flex: 1,
                                      child: Column(
                                        children: [
                                          Text(
                                            '',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: isDark
                                                  ? Colors.white
                                                      .withValues(alpha: 0.5)
                                                  : AppTheme.brandPrimary
                                                      .withValues(alpha: 0.5),
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Expanded(
                                            child: CupertinoPicker(
                                              scrollController: _amPmController,
                                              itemExtent: 50,
                                              onSelectedItemChanged: (index) {
                                                _updateSleepState(() {
                                                  _isAM = index == 0;
                                                  // 시간 다이얼의 현재 위치를 읽어옴
                                                  final hour12 =
                                                      _targetHourController
                                                              .selectedItem +
                                                          1;

                                                  // 12시간 → 24시간 변환
                                                  final hour24 = _isAM
                                                      ? (hour12 == 12
                                                          ? 0
                                                          : hour12)
                                                      : (hour12 == 12
                                                          ? 12
                                                          : hour12 + 12);

                                                  _targetTime = TimeOfDay(
                                                    hour: hour24,
                                                    minute:
                                                        _targetTime?.minute ??
                                                            0,
                                                  );
                                                });
                                              },
                                              selectionOverlay: Container(
                                                decoration: BoxDecoration(
                                                  border: Border.symmetric(
                                                    horizontal: BorderSide(
                                                      color: AppTheme
                                                          .brandPrimary
                                                          .withValues(
                                                              alpha: 0.3),
                                                      width: 2,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              children: [
                                                Center(
                                                  child: Text(
                                                    l10n.tr(
                                                      'figma_sleep_picker_am',
                                                    ),
                                                    style: theme
                                                        .textTheme.titleMedium
                                                        ?.copyWith(
                                                      color: isDark
                                                          ? Colors.white
                                                          : AppTheme
                                                              .brandPrimary,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                                Center(
                                                  child: Text(
                                                    l10n.tr(
                                                      'figma_sleep_picker_pm',
                                                    ),
                                                    style: theme
                                                        .textTheme.titleMedium
                                                        ?.copyWith(
                                                      color: isDark
                                                          ? Colors.white
                                                          : AppTheme
                                                              .brandPrimary,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    // Hour picker (1-12)
                                    Expanded(
                                      child: Column(
                                        children: [
                                          GestureDetector(
                                            onTap: () => _showDirectInputDialog(
                                              context: context,
                                              title: l10n.tr(
                                                'figma_sleep_input_target_hour_title',
                                              ),
                                              hintText: l10n.tr(
                                                'figma_sleep_input_target_hour_hint',
                                              ),
                                              maxValue: 12,
                                              currentValue:
                                                  (_targetTime?.hour ?? 0) %
                                                              12 ==
                                                          0
                                                      ? 12
                                                      : (_targetTime?.hour ??
                                                              0) %
                                                          12,
                                              onSubmit: (value) {
                                                if (value >= 1 && value <= 12) {
                                                  _updateSleepState(() {
                                                    // 12시간 → 24시간 변환
                                                    int hour24;
                                                    if (_isAM) {
                                                      // 오전: 12시 = 0, 1-11시 = 1-11
                                                      hour24 = value == 12
                                                          ? 0
                                                          : value;
                                                    } else {
                                                      // 오후: 12시 = 12, 1-11시 = 13-23
                                                      hour24 = value == 12
                                                          ? 12
                                                          : value + 12;
                                                    }
                                                    _targetTime = TimeOfDay(
                                                      hour: hour24,
                                                      minute:
                                                          _targetTime?.minute ??
                                                              0,
                                                    );
                                                    _targetHourController
                                                        .jumpToItem(value - 1);
                                                  });
                                                }
                                              },
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                  l10n.tr(
                                                    'figma_sleep_picker_hour_unit',
                                                  ),
                                                  style: theme
                                                      .textTheme.bodySmall
                                                      ?.copyWith(
                                                    color: isDark
                                                        ? Colors.white
                                                            .withValues(
                                                                alpha: 0.5)
                                                        : AppTheme.brandPrimary
                                                            .withValues(
                                                                alpha: 0.5),
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                Icon(
                                                  Icons.edit_rounded,
                                                  size: 12,
                                                  color: isDark
                                                      ? Colors.white.withValues(
                                                          alpha: 0.3)
                                                      : AppTheme.brandPrimary
                                                          .withValues(
                                                              alpha: 0.3),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Expanded(
                                            child: CupertinoPicker(
                                              scrollController:
                                                  _targetHourController,
                                              itemExtent: 50,
                                              looping: true,
                                              onSelectedItemChanged: (index) {
                                                _updateSleepState(() {
                                                  final hour12 =
                                                      index + 1; // 0-11 → 1-12

                                                  // 이전 시간 값 구하기
                                                  final currentHour12 =
                                                      ((_targetTime?.hour ??
                                                                      0) %
                                                                  12) ==
                                                              0
                                                          ? 12
                                                          : ((_targetTime
                                                                      ?.hour ??
                                                                  0) %
                                                              12);

                                                  // 11↔12 경계를 넘을 때 AM/PM 전환
                                                  if (currentHour12 == 11 &&
                                                      hour12 == 12) {
                                                    // 11→12: AM↔PM 전환
                                                    _isAM = !_isAM;
                                                    _amPmController.jumpToItem(
                                                        _isAM ? 0 : 1);
                                                  } else if (currentHour12 ==
                                                          12 &&
                                                      hour12 == 11) {
                                                    // 12→11 (역방향): AM↔PM 전환
                                                    _isAM = !_isAM;
                                                    _amPmController.jumpToItem(
                                                        _isAM ? 0 : 1);
                                                  }

                                                  // 12시간 → 24시간 변환
                                                  final hour24 = _isAM
                                                      // 오전: 12시 = 0, 1-11시 = 1-11
                                                      ? (hour12 == 12
                                                          ? 0
                                                          : hour12)
                                                      // 오후: 12시 = 12, 1-11시 = 13-23
                                                      : (hour12 == 12
                                                          ? 12
                                                          : hour12 + 12);
                                                  _targetTime = TimeOfDay(
                                                    hour: hour24,
                                                    minute:
                                                        _targetTime?.minute ??
                                                            0,
                                                  );
                                                });
                                              },
                                              selectionOverlay: Container(
                                                decoration: BoxDecoration(
                                                  border: Border.symmetric(
                                                    horizontal: BorderSide(
                                                      color: AppTheme
                                                          .brandPrimary
                                                          .withValues(
                                                              alpha: 0.3),
                                                      width: 2,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              children:
                                                  List.generate(12, (index) {
                                                return Center(
                                                  child: Text(
                                                    '${index + 1}', // 1-12
                                                    style: theme
                                                        .textTheme.headlineSmall
                                                        ?.copyWith(
                                                      color: isDark
                                                          ? Colors.white
                                                          : AppTheme
                                                              .brandPrimary,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                );
                                              }),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    // Minute picker
                                    Expanded(
                                      child: Column(
                                        children: [
                                          GestureDetector(
                                            onTap: () => _showDirectInputDialog(
                                              context: context,
                                              title: l10n.tr(
                                                  'figma_sleep_input_minutes_title'),
                                              hintText: '0-59',
                                              maxValue: 59,
                                              currentValue:
                                                  _targetTime?.minute ?? 0,
                                              onSubmit: (value) {
                                                _updateSleepState(() {
                                                  _targetTime = TimeOfDay(
                                                    hour:
                                                        _targetTime?.hour ?? 0,
                                                    minute: value,
                                                  );
                                                  _targetMinuteController
                                                      .jumpToItem(value);
                                                  _previousMinute =
                                                      value; // Update previous minute
                                                });
                                              },
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                  l10n.tr(
                                                      'figma_sleep_picker_minutes'),
                                                  style: theme
                                                      .textTheme.bodySmall
                                                      ?.copyWith(
                                                    color: isDark
                                                        ? Colors.white
                                                            .withValues(
                                                                alpha: 0.5)
                                                        : AppTheme.brandPrimary
                                                            .withValues(
                                                                alpha: 0.5),
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                Icon(
                                                  Icons.edit,
                                                  size: 12,
                                                  color: isDark
                                                      ? Colors.white.withValues(
                                                          alpha: 0.3)
                                                      : AppTheme.brandPrimary
                                                          .withValues(
                                                              alpha: 0.3),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Expanded(
                                            child: CupertinoPicker(
                                              scrollController:
                                                  _targetMinuteController,
                                              itemExtent: 50,
                                              looping: true,
                                              onSelectedItemChanged: (index) {
                                                _updateSleepState(() {
                                                  final newMinute = index;
                                                  var hourAdjustment = 0;

                                                  // Detect minute boundary crossing
                                                  if (_previousMinute == 59 &&
                                                      newMinute == 0) {
                                                    // 59 → 0: increment hour
                                                    hourAdjustment = 1;
                                                  } else if (_previousMinute ==
                                                          0 &&
                                                      newMinute == 59) {
                                                    // 0 → 59: decrement hour
                                                    hourAdjustment = -1;
                                                  }

                                                  _previousMinute = newMinute;

                                                  // Calculate new hour if needed
                                                  if (hourAdjustment != 0) {
                                                    final currentHour24 =
                                                        _targetTime?.hour ?? 0;
                                                    final currentHour12 =
                                                        (currentHour24 % 12) ==
                                                                0
                                                            ? 12
                                                            : (currentHour24 %
                                                                12);
                                                    final newHour12Raw =
                                                        currentHour12 +
                                                            hourAdjustment;

                                                    // 먼저 AM/PM 전환 체크 (11↔12 경계)
                                                    final shouldToggleAmPm =
                                                        (currentHour12 == 11 &&
                                                                newHour12Raw ==
                                                                    12) ||
                                                            (currentHour12 ==
                                                                    12 &&
                                                                newHour12Raw ==
                                                                    11);
                                                    if (shouldToggleAmPm) {
                                                      _isAM = !_isAM;
                                                    }

                                                    // Handle hour boundary wrapping
                                                    final newHour12 =
                                                        newHour12Raw == 0
                                                            ? 12
                                                            : (newHour12Raw ==
                                                                    13
                                                                ? 1
                                                                : newHour12Raw);

                                                    // 12시간 → 24시간 변환
                                                    final hour24 = _isAM
                                                        ? (newHour12 == 12
                                                            ? 0
                                                            : newHour12)
                                                        : (newHour12 == 12
                                                            ? 12
                                                            : newHour12 + 12);

                                                    _targetTime = TimeOfDay(
                                                      hour: hour24,
                                                      minute: newMinute,
                                                    );

                                                    // Update pickers (이게 onSelectedItemChanged를 트리거함)
                                                    // 하지만 이미 _targetTime을 설정했으므로 괜찮음
                                                    _targetHourController
                                                        .jumpToItem(
                                                            newHour12 - 1);
                                                    if (shouldToggleAmPm) {
                                                      _amPmController
                                                          .jumpToItem(
                                                              _isAM ? 0 : 1);
                                                    }
                                                  } else {
                                                    _targetTime = TimeOfDay(
                                                      hour: _targetTime?.hour ??
                                                          0,
                                                      minute: newMinute,
                                                    );
                                                  }
                                                });
                                              },
                                              selectionOverlay: Container(
                                                decoration: BoxDecoration(
                                                  border: Border.symmetric(
                                                    horizontal: BorderSide(
                                                      color: AppTheme
                                                          .brandPrimary
                                                          .withValues(
                                                              alpha: 0.3),
                                                      width: 2,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              children:
                                                  List.generate(60, (index) {
                                                return Center(
                                                  child: Text(
                                                    '$index',
                                                    style: theme
                                                        .textTheme.headlineSmall
                                                        ?.copyWith(
                                                      color: isDark
                                                          ? Colors.white
                                                          : AppTheme
                                                              .brandPrimary,
                                                      fontWeight:
                                                          FontWeight.w700,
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
                              // Show remaining time
                              Text(
                                _getTimeUntilTarget(),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? AppTheme.brandPrimary
                                          .withValues(alpha: 0.8)
                                      : AppTheme.brandPrimary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Sound selection button
                  GlassCard(
                    onTap: () =>
                        _showSoundSelectionModal(context, theme, isDark),
                    padding: const EdgeInsets.all(20),
                    borderRadius: 20,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                AppTheme.brandPrimary.withValues(alpha: 0.3),
                                AppTheme.brandSecondary.withValues(alpha: 0.3),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.volume_up_rounded,
                            color:
                                isDark ? Colors.white : AppTheme.brandPrimary,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.tr('figma_sleep_sound_button_label'),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.7)
                                      : theme.colorScheme.onSurface
                                          .withValues(alpha: 0.7),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${_selectedSound.emoji} ${_selectedSound.label(l10n)}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? Colors.white
                                      : theme.colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios,
                          size: 16,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.5)
                              : theme.colorScheme.onSurface
                                  .withValues(alpha: 0.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Volume control
                  GlassCard(
                    padding: const EdgeInsets.all(20),
                    borderRadius: 20,
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.volume_up_rounded,
                                  size: 18,
                                  color: isDark
                                      ? Colors.white
                                      : AppTheme.brandPrimary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  l10n.tr('figma_sleep_volume_title'),
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? Colors.white
                                        : theme.colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '${_volume.round()}%',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppTheme.brandPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SliderTheme(
                          data: SliderThemeData(
                            activeTrackColor: AppTheme.brandPrimary,
                            inactiveTrackColor: isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : AppTheme.brandPrimary.withValues(alpha: 0.2),
                            thumbColor: AppTheme.brandPrimary,
                            overlayColor:
                                AppTheme.brandPrimary.withValues(alpha: 0.2),
                            trackHeight: 6,
                          ),
                          child: Slider(
                            value: _volume,
                            onChanged: (value) =>
                                _updateSleepState(() => _volume = value),
                            min: 0,
                            max: 100,
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l10n.tr('figma_sleep_volume_min'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: isDark
                                    ? AppTheme.brandPrimary
                                        .withValues(alpha: 0.6)
                                    : AppTheme.brandPrimary,
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              l10n.tr('figma_sleep_volume_max'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: isDark
                                    ? AppTheme.brandPrimary
                                        .withValues(alpha: 0.6)
                                    : AppTheme.brandPrimary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Action buttons
                  Container(
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: _isPlaying
                          ? LinearGradient(
                              colors: [
                                Colors.grey.shade600,
                                Colors.grey.shade700,
                              ],
                            )
                          : const LinearGradient(
                              colors: [
                                AppTheme.brandPrimary,
                                AppTheme.brandSecondary,
                              ],
                            ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color:
                              (_isPlaying ? Colors.grey : AppTheme.brandPrimary)
                                  .withValues(alpha: 0.4),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _handleStartSleep,
                        borderRadius: BorderRadius.circular(16),
                        child: Center(
                          child: Text(
                            _isPlaying
                                ? l10n.tr('figma_sleep_action_stop')
                                : l10n.tr('figma_sleep_action_start'),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_isPlaying) ...[
                    const SizedBox(height: 12),
                    GlassCard(
                      onTap: _handleLogSleep,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      borderRadius: 12,
                      child: Center(
                        child: Text(
                          l10n.tr('figma_sleep_action_log'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: AppTheme.brandPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  // Sleep wisdom
                  GlassCard(
                    padding: const EdgeInsets.all(20),
                    borderRadius: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '🌟',
                              style: TextStyle(fontSize: 32),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.tr('figma_sleep_science_title'),
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? Colors.white
                                          : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    l10n.tr('figma_sleep_science_body'),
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
                        const SizedBox(height: 12),
                        ...[
                          '🌙 Cool, dark room = better sleep',
                          '✨ No screens 1 hour before bed',
                          '🌟 Consistent sleep schedule helps'
                        ].map((tip) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              tip,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: isDark
                                    ? AppTheme.brandPrimary
                                        .withValues(alpha: 0.8)
                                    : AppTheme.brandPrimary,
                                fontSize: 11,
                              ),
                            ),
                          );
                        }),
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

  void _showSleepSnackbar(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    final theme = Theme.of(context);
    showAppMessageSnackBar(
      context,
      message,
      backgroundColor:
          isError ? theme.colorScheme.error : AppTheme.brandPrimary,
      foregroundColor: isError ? theme.colorScheme.onError : Colors.white,
      behavior: SnackBarBehavior.floating,
    );
  }
}
