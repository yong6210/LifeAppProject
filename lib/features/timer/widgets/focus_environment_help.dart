import 'package:flutter/material.dart';
import 'package:life_app/l10n/app_localizations.dart';

/// Read-only, bundled help. Opening or closing it never requests permission,
/// changes a timer, or claims that the device's interruption filter is active.
class FocusEnvironmentHelpButton extends StatelessWidget {
  const FocusEnvironmentHelpButton({super.key, this.enabled = true});

  final bool enabled;

  @override
  Widget build(BuildContext context) => TextButton.icon(
        key: const Key('focus-environment-help'),
        icon: const Icon(Icons.do_not_disturb_on_outlined),
        label: Text(context.l10n.tr('focus_environment_open')),
        onPressed: !enabled
            ? null
            : () {
                FocusScope.of(context).unfocus();
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => const _FocusEnvironmentHelp(),
                );
              },
      );
}

class _FocusEnvironmentHelp extends StatelessWidget {
  const _FocusEnvironmentHelp();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final platform = Theme.of(context).platform;
    final sections = switch (platform) {
      TargetPlatform.android => ['android'],
      TargetPlatform.iOS => ['ios'],
      _ => ['android', 'ios'],
    };
    return ConstrainedBox(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      child: SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
            child: Row(children: [
              Expanded(
                child: Text(l10n.tr('focus_environment_title'),
                    style: Theme.of(context).textTheme.titleLarge),
              ),
              IconButton(
                key: const Key('focus-environment-close'),
                tooltip: l10n.tr('focus_environment_close'),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.tr('focus_environment_scope')),
                  for (final section in sections) ...[
                    const SizedBox(height: 16),
                    Text(l10n.tr('focus_environment_${section}_title'),
                        style: Theme.of(context).textTheme.titleMedium),
                    for (var step = 1; step <= 3; step++)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                            '$step. ${l10n.tr('focus_environment_${section}_$step')}'),
                      ),
                  ],
                  const SizedBox(height: 16),
                  Text(l10n.tr('focus_environment_timer_alerts')),
                  const SizedBox(height: 12),
                  Text(l10n.tr('focus_environment_return')),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
