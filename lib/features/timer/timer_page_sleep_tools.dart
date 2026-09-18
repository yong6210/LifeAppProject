part of 'timer_page.dart';

class _NoiseSlider extends StatelessWidget {
  const _NoiseSlider({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.color,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
            Text(
              '${(value * 100).round()}%',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        Slider(
          min: 0,
          max: 1,
          divisions: 10,
          value: value,
          activeColor: color,
          label: '${(value * 100).round()}%',
          onChanged: onChanged,
          semanticFormatterCallback: (sliderValue) =>
              '${(sliderValue * 100).round()}%',
        ),
      ],
    );
  }
}

class SleepPresetSummary extends StatelessWidget {
  const SleepPresetSummary({super.key, required this.settings, this.catalog});

  final Settings settings;
  final SleepSoundCatalog? catalog;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final presetId = settings.sleepMixerPresetId;
    final presetName = _sleepPresetLabel(l10n, presetId);
    final totalLevel = settings.sleepMixerWhiteLevel +
        settings.sleepMixerPinkLevel +
        settings.sleepMixerBrownLevel;

    if (catalog == null || presetId == SleepSoundCatalog.defaultPresetId) {
      if (totalLevel == 0) {
        return Text(
          l10n.tr('timer_sleep_sound_mix_off'),
          style: theme.textTheme.bodySmall,
        );
      }
      return Text(
        l10n.tr('timer_sleep_sound_mix_ratio', {
          'white': '${(settings.sleepMixerWhiteLevel * 100).round()}',
          'pink': '${(settings.sleepMixerPinkLevel * 100).round()}',
          'brown': '${(settings.sleepMixerBrownLevel * 100).round()}',
        }),
        style: theme.textTheme.bodySmall,
      );
    }

    final preset = catalog!.presetById(presetId);
    final description = _sleepPresetDescription(l10n, presetId);
    final layers = preset.layers.entries
        .where((entry) => entry.value > 0)
        .map(
          (entry) =>
              '${_sleepLayerLabel(l10n, entry.key)} ${(entry.value * 100).round()}%',
        )
        .join(' • ');

    if (layers.isEmpty && totalLevel == 0) {
      return Text(
        l10n.tr('timer_sleep_sound_mix_off'),
        style: theme.textTheme.bodySmall,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.tr('timer_sleep_sound_preset_label', {'preset': presetName}),
          style: theme.textTheme.bodySmall,
        ),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(description, style: theme.textTheme.bodySmall),
        ],
        if (layers.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            l10n.tr('timer_sleep_sound_layers_label', {'layers': layers}),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

class _SleepSmartAlarmCard extends ConsumerWidget {
  const _SleepSmartAlarmCard({
    required this.onUpdated,
    required this.isPremium,
    required this.onRequestPremium,
  });

  final Future<void> Function() onUpdated;
  final bool isPremium;
  final VoidCallback onRequestPremium;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settingsAsync = ref.watch(settingsFutureProvider);
    final reducedMotion = ref.watch(reducedMotionProvider);
    final catalogAsync = ref.watch(sleepSoundCatalogProvider);
    return settingsAsync.when(
      data: (settings) => GlassCard(
        padding: const EdgeInsets.all(20),
        child: Padding(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.bedtime),
                  const SizedBox(width: 8),
                  Text(
                    l10n.tr('timer_sleep_title'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () async {
                      SleepSoundCatalog? catalog;
                      try {
                        catalog = await ref.read(
                          sleepSoundCatalogProvider.future,
                        );
                      } catch (error) {
                        if (context.mounted) {
                          showAppMessageSnackBar(
                            context,
                            l10n.tr('generic_settings_error', {
                              'error': '$error',
                            }),
                            backgroundColor:
                                Theme.of(context).colorScheme.errorContainer,
                            foregroundColor:
                                Theme.of(context).colorScheme.onErrorContainer,
                          );
                        }
                      }
                      if (catalog == null) return;
                      if (!context.mounted) return;
                      final updated = await _showEditor(
                        context,
                        ref,
                        settings,
                        reducedMotion,
                        catalog,
                      );
                      if (!context.mounted) return;
                      if (updated == true) {
                        await onUpdated();
                        if (context.mounted) {
                          showAppMessageSnackBar(
                            context,
                            l10n.tr('timer_sleep_update_success'),
                          );
                        }
                      }
                    },
                    child: Text(l10n.tr('timer_sleep_edit_button')),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (settings.sleepSmartAlarmWindowMinutes <= 0)
                Text(l10n.tr('timer_sleep_window_disabled'))
              else ...[
                Text(
                  l10n.tr('timer_sleep_window_length', {
                    'minutes': settings.sleepSmartAlarmWindowMinutes.toString(),
                  }),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.tr('timer_sleep_interval', {
                    'minutes':
                        settings.sleepSmartAlarmIntervalMinutes.toString(),
                  }),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  settings.sleepSmartAlarmExactFallback
                      ? l10n.tr('timer_sleep_fallback_on')
                      : l10n.tr('timer_sleep_fallback_off'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 12),
              if (!isPremium)
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ListTile(
                    title: Text(l10n.tr('timer_sleep_premium_title')),
                    subtitle: Text(l10n.tr('timer_sleep_premium_message')),
                    trailing: FilledButton.tonal(
                      onPressed: onRequestPremium,
                      child: Text(l10n.tr('timer_sleep_premium_button')),
                    ),
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.tr('timer_sleep_sound_mix_label'),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 4),
                    SleepPresetSummary(
                      settings: settings,
                      catalog: catalogAsync.asData?.value,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
      loading: () => const GlassCard(
        padding: EdgeInsets.all(16),
        child: Padding(
          padding: EdgeInsets.zero,
          child: LinearProgressIndicator(),
        ),
      ),
      error: (error, stack) => GlassCard(
        padding: const EdgeInsets.all(16),
        child: Padding(
          padding: EdgeInsets.zero,
          child: Text(
            context.l10n.tr('generic_settings_error', {'error': '$error'}),
          ),
        ),
      ),
    );
  }

  Future<bool?> _showEditor(
    BuildContext context,
    WidgetRef ref,
    Settings settings,
    bool reducedMotion,
    SleepSoundCatalog catalog,
  ) async {
    var windowMinutes = settings.sleepSmartAlarmWindowMinutes.clamp(0, 120);
    var intervalMinutes = settings.sleepSmartAlarmIntervalMinutes.clamp(1, 15);
    var fallbackExact = settings.sleepSmartAlarmExactFallback;
    var whiteLevel = settings.sleepMixerWhiteLevel.clamp(0.0, 1.0);
    var pinkLevel = settings.sleepMixerPinkLevel.clamp(0.0, 1.0);
    var brownLevel = settings.sleepMixerBrownLevel.clamp(0.0, 1.0);
    var presetId = settings.sleepMixerPresetId.isEmpty
        ? SleepSoundCatalog.defaultPresetId
        : settings.sleepMixerPresetId;

    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          builder: (context, controller) {
            final sheetL10n = context.l10n;
            return StatefulBuilder(
              builder: (context, setState) {
                final availablePresetIds = _sleepPresetOrder
                    .where((id) => catalog.presets.containsKey(id))
                    .toList();
                final selectedPreset = catalog.presetById(presetId);
                final isCustomPreset = selectedPreset.custom;
                final presetDescription = _sleepPresetDescription(
                  sheetL10n,
                  presetId,
                );
                final presetLayers = _describePresetLayers(
                  sheetL10n,
                  selectedPreset,
                );
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  child: GlassCard(
                    padding: const EdgeInsets.all(24),
                    borderRadius: 24,
                    child: ListView(
                      controller: controller,
                      children: [
                        Center(
                          child: Container(
                            width: 44,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.outline.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        AppSectionHeader(
                          title: sheetL10n.tr('timer_sleep_edit_sheet_title'),
                          action: const AppIconBadge(
                            icon: Icons.bedtime_outlined,
                            size: 44,
                            iconSize: 20,
                            borderRadius: 14,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildSwitchTile(
                          reducedMotion: reducedMotion,
                          value: windowMinutes > 0,
                          title: sheetL10n.tr('timer_sleep_edit_enable'),
                          subtitle: sheetL10n.tr(
                            'timer_sleep_edit_enable_subtitle',
                          ),
                          onChanged: (value) {
                            setState(() {
                              windowMinutes = value ? 10 : 0;
                            });
                          },
                        ),
                        if (windowMinutes > 0) ...[
                          const SizedBox(height: 12),
                          AppInfoBanner(
                            icon: Icons.timer_outlined,
                            message: sheetL10n.tr(
                              'timer_sleep_edit_window_length',
                              {
                                'minutes': '$windowMinutes',
                              },
                            ),
                          ),
                          Slider(
                            min: 5,
                            max: 60,
                            divisions: 11,
                            label: sheetL10n.tr('session_duration_minutes', {
                              'minutes': '$windowMinutes',
                            }),
                            value: windowMinutes.toDouble(),
                            onChanged: (v) {
                              setState(() {
                                windowMinutes = v.round();
                                if (windowMinutes < intervalMinutes) {
                                  intervalMinutes = windowMinutes.clamp(1, 15);
                                }
                              });
                            },
                            semanticFormatterCallback: (sliderValue) =>
                                sheetL10n.tr('session_duration_minutes', {
                              'minutes': '${sliderValue.round()}',
                            }),
                          ),
                          const SizedBox(height: 12),
                          AppInfoBanner(
                            icon: Icons.tune_rounded,
                            message: sheetL10n.tr('timer_sleep_edit_interval', {
                              'minutes': '$intervalMinutes',
                            }),
                          ),
                          Slider(
                            min: 1,
                            max: 10,
                            divisions: 9,
                            value: intervalMinutes.toDouble(),
                            label: sheetL10n.tr('session_duration_minutes', {
                              'minutes': '$intervalMinutes',
                            }),
                            onChanged: (v) {
                              setState(() {
                                intervalMinutes = v.round().clamp(
                                      1,
                                      windowMinutes,
                                    );
                              });
                            },
                            semanticFormatterCallback: (sliderValue) =>
                                sheetL10n.tr('session_duration_minutes', {
                              'minutes': '${sliderValue.round()}',
                            }),
                          ),
                          _buildSwitchTile(
                            reducedMotion: reducedMotion,
                            value: fallbackExact,
                            title: sheetL10n.tr('timer_sleep_edit_fallback'),
                            subtitle: sheetL10n.tr(
                              'timer_sleep_edit_fallback_subtitle',
                            ),
                            onChanged: (value) => setState(() {
                              fallbackExact = value;
                            }),
                          ),
                        ],
                        const SizedBox(height: 24),
                        AppSectionHeader(
                          title: sheetL10n.tr('timer_sleep_edit_mix_title'),
                          subtitle: sheetL10n.tr('timer_sleep_edit_mix_body'),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final id in availablePresetIds)
                              ChoiceChip(
                                label: Text(_sleepPresetLabel(sheetL10n, id)),
                                selected: presetId == id,
                                onSelected: (selected) {
                                  if (!selected) return;
                                  setState(() {
                                    presetId = id;
                                  });
                                },
                              ),
                          ],
                        ),
                        if (!isCustomPreset && presetDescription.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: AppInfoBanner(
                              icon: Icons.info_outline,
                              message: presetDescription,
                            ),
                          ),
                        if (!isCustomPreset && presetLayers.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: AppInfoBanner(
                              icon: Icons.graphic_eq_outlined,
                              message: sheetL10n.tr(
                                'timer_sleep_edit_preset_layers',
                                {
                                  'layers': presetLayers,
                                },
                              ),
                            ),
                          ),
                        if (!isCustomPreset)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: AppInfoBanner(
                              icon: Icons.lock_outline,
                              message: sheetL10n.tr(
                                'timer_sleep_edit_mix_locked',
                              ),
                              backgroundColor: Theme.of(
                                context,
                              ).colorScheme.surfaceContainerHighest,
                              foregroundColor: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        const SizedBox(height: 16),
                        AnimatedOpacity(
                          opacity: isCustomPreset ? 1.0 : 0.4,
                          duration: const Duration(milliseconds: 200),
                          child: IgnorePointer(
                            ignoring: !isCustomPreset,
                            child: Column(
                              children: [
                                _NoiseSlider(
                                  label: sheetL10n.tr(
                                    'timer_sleep_noise_white',
                                  ),
                                  value: whiteLevel,
                                  color: AppTheme.brandPrimary,
                                  onChanged: (v) => setState(() {
                                    whiteLevel = v;
                                  }),
                                ),
                                _NoiseSlider(
                                  label: sheetL10n.tr(
                                    'timer_sleep_noise_pink',
                                  ),
                                  value: pinkLevel,
                                  color: AppTheme.brandSecondary,
                                  onChanged: (v) => setState(() {
                                    pinkLevel = v;
                                  }),
                                ),
                                _NoiseSlider(
                                  label: sheetL10n.tr(
                                    'timer_sleep_noise_brown',
                                  ),
                                  value: brownLevel,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  onChanged: (v) => setState(() {
                                    brownLevel = v;
                                  }),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (isCustomPreset)
                          AppInfoBanner(
                            icon: Icons.multitrack_audio_outlined,
                            message: (whiteLevel + pinkLevel + brownLevel) == 0
                                ? sheetL10n.tr('timer_sleep_mix_off_status')
                                : sheetL10n.tr(
                                    'timer_sleep_mix_status_format',
                                    {
                                      'white': '${(whiteLevel * 100).round()}',
                                      'pink': '${(pinkLevel * 100).round()}',
                                      'brown': '${(brownLevel * 100).round()}',
                                    },
                                  ),
                          ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: Text(sheetL10n.tr('dialog_cancel')),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton(
                                onPressed: () async {
                                  final input = SleepSmartAlarmInput(
                                    windowMinutes: windowMinutes.clamp(0, 120),
                                    intervalMinutes: windowMinutes > 0
                                        ? intervalMinutes.clamp(
                                            1,
                                            windowMinutes,
                                          )
                                        : 1,
                                    fallbackExact: fallbackExact,
                                    whiteLevel: whiteLevel,
                                    pinkLevel: pinkLevel,
                                    brownLevel: brownLevel,
                                    presetId: presetId,
                                  );
                                  try {
                                    await ref
                                        .read(
                                          settingsMutationControllerProvider
                                              .notifier,
                                        )
                                        .updateSleepSmartAlarm(input);
                                    if (context.mounted) {
                                      Navigator.pop(context, true);
                                    }
                                  } catch (error) {
                                    if (context.mounted) {
                                      showAppMessageSnackBar(
                                        context,
                                        sheetL10n.tr('generic_save_error', {
                                          'error': '$error',
                                        }),
                                        backgroundColor: Theme.of(
                                          context,
                                        ).colorScheme.errorContainer,
                                        foregroundColor: Theme.of(
                                          context,
                                        ).colorScheme.onErrorContainer,
                                      );
                                    }
                                  }
                                },
                                child: Text(
                                  sheetL10n.tr('dialog_confirm_save'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildSwitchTile({
    required bool reducedMotion,
    required bool value,
    required ValueChanged<bool> onChanged,
    required String title,
    String? subtitle,
  }) {
    final subtitleWidget = subtitle != null ? Text(subtitle) : null;
    if (reducedMotion) {
      return SwitchListTile(
        value: value,
        onChanged: onChanged,
        title: Text(title),
        subtitle: subtitleWidget,
      );
    }
    return SwitchListTile.adaptive(
      value: value,
      onChanged: onChanged,
      title: Text(title),
      subtitle: subtitleWidget,
    );
  }
}
