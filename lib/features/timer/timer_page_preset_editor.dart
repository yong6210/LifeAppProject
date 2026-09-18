part of 'timer_page.dart';

class _QuickPresetEditor extends ConsumerWidget {
  const _QuickPresetEditor();

  Future<int?> _askMinutes(
    BuildContext context,
    String label,
    int current,
  ) async {
    final l10n = context.l10n;
    final ctrl = TextEditingController(text: current.toString());
    try {
      final val = await showDialog<int>(
        context: context,
        builder: (dialogContext) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: GlassCard(
            padding: const EdgeInsets.all(24),
            borderRadius: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSectionHeader(
                  title: l10n.tr('timer_preset_dialog_title', {'label': label}),
                  action: const AppIconBadge(
                    icon: Icons.edit_calendar_outlined,
                    size: 44,
                    iconSize: 20,
                    borderRadius: 14,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: ctrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    hintText: l10n.tr('timer_preset_dialog_hint'),
                  ),
                  autofocus: true,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: Text(l10n.tr('dialog_cancel')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          final n = int.tryParse(ctrl.text.trim());
                          Navigator.pop(dialogContext, n);
                        },
                        child: Text(l10n.tr('dialog_confirm_save')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      return val;
    } finally {
      ctrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(settingsFutureProvider);
    final controller = ref.read(timerControllerProvider.notifier);
    final l10n = context.l10n;

    return settingsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Text(l10n.tr('generic_settings_error', {'error': '$e'})),
      data: (s) {
        Widget buildSection({
          required String title,
          required List<Widget> chips,
        }) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: chips),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildSection(
              title: l10n.tr('timer_preset_section_focus'),
              chips: [
                _EditChip(
                  label: l10n.tr('timer_preset_label', {
                    'label': l10n.tr('timer_mode_focus'),
                    'minutes': '${s.focusMinutes}',
                  }),
                  onTap: () async {
                    final n = await _askMinutes(
                      context,
                      l10n.tr('timer_mode_focus'),
                      s.focusMinutes,
                    );
                    if (n == null || n <= 0) return;
                    await ref
                        .read(settingsMutationControllerProvider.notifier)
                        .savePreset({'focus': n});
                    await controller.setPreset('focus', n);
                  },
                ),
                _EditChip(
                  label: l10n.tr('timer_preset_break_label', {
                    'minutes': '${s.restMinutes}',
                  }),
                  onTap: () async {
                    final n = await _askMinutes(
                      context,
                      l10n.tr('timer_preset_break_title'),
                      s.restMinutes,
                    );
                    if (n == null || n <= 0) return;
                    await ref
                        .read(settingsMutationControllerProvider.notifier)
                        .savePreset({'rest': n});
                    await controller.setPreset('rest', n);
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            buildSection(
              title: l10n.tr('timer_preset_section_workout'),
              chips: [
                _EditChip(
                  label: l10n.tr('timer_preset_label', {
                    'label': l10n.tr('timer_mode_workout'),
                    'minutes': '${s.workoutMinutes}',
                  }),
                  onTap: () async {
                    final n = await _askMinutes(
                      context,
                      l10n.tr('timer_mode_workout'),
                      s.workoutMinutes,
                    );
                    if (n == null || n <= 0) return;
                    await ref
                        .read(settingsMutationControllerProvider.notifier)
                        .savePreset({'workout': n});
                    await controller.setPreset('workout', n);
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            buildSection(
              title: l10n.tr('timer_preset_section_sleep'),
              chips: [
                _EditChip(
                  label: l10n.tr('timer_preset_label', {
                    'label': l10n.tr('timer_mode_sleep'),
                    'minutes': '${s.sleepMinutes}',
                  }),
                  onTap: () async {
                    final n = await _askMinutes(
                      context,
                      l10n.tr('timer_mode_sleep'),
                      s.sleepMinutes,
                    );
                    if (n == null || n <= 0) return;
                    await ref
                        .read(settingsMutationControllerProvider.notifier)
                        .savePreset({'sleep': n});
                    await controller.setPreset('sleep', n);
                  },
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _EditChip extends StatelessWidget {
  const _EditChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(label: Text(label), onPressed: onTap);
  }
}
