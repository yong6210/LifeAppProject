import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/design/design_tokens.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/automation_providers.dart';
import 'package:life_app/providers/wearable_providers.dart';
import 'package:life_app/services/wearable/wearable_repository.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';

class WearableInsightsPage extends ConsumerWidget {
  const WearableInsightsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(wearableSummaryProvider);
    final repository = ref.watch(wearableRepositoryProvider);
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('wearable_title'))),
      body: summaryAsync.when(
        data: (summary) => _SummaryView(
          summary: summary,
          repository: repository,
        ),
        loading: () => const AppPageFrame(
          maxWidth: 960,
          safeArea: false,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (error, _) => AppPageFrame(
          maxWidth: 960,
          safeArea: false,
          child: Center(
            child: Padding(
              padding: DesignSpacing.screenPadding,
              child: AppFeedbackCard(
                icon: Icons.error_outline_rounded,
                message: l10n.tr('wearable_error', {'error': '$error'}),
                backgroundColor: Theme.of(context)
                    .colorScheme
                    .errorContainer
                    .withValues(alpha: 0.38),
                foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryView extends ConsumerWidget {
  const _SummaryView({
    required this.summary,
    required this.repository,
  });

  final WearableSummary summary;
  final WearableRepository repository;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final lastSyncLabel = summary.lastSync == null
        ? l10n.tr('wearable_never_synced')
        : l10n.tr('wearable_last_sync', {
            'timestamp': DateFormat.yMMMd(locale)
                .add_Hm()
                .format(summary.lastSync!.toLocal()),
          });

    Future<void> handleConnectOrRefresh() async {
      final previouslyConnected = summary.connected;
      try {
        final updated = await repository.requestConnect(
          forceRefresh: previouslyConnected,
        );
        if (!context.mounted) return;
        final message = previouslyConnected
            ? l10n.tr('timer_workout_metrics_refreshed')
            : l10n.tr('wearable_connected_toast', {
                'source': updated.source,
              });
        showAppMessageSnackBar(context, message);
      } on WearableAuthorizationException catch (error) {
        if (!context.mounted) return;
        showAppMessageSnackBar(
          context,
          l10n.tr('wearable_permission_denied', {
            'error': error.message,
          }),
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
          foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
        );
      } catch (error) {
        if (!context.mounted) return;
        showAppMessageSnackBar(
          context,
          l10n.tr('wearable_error', {'error': '$error'}),
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
          foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
        );
      }
    }

    Future<void> handleDisconnect() async {
      try {
        await repository.disconnect();
        if (!context.mounted) return;
        showAppMessageSnackBar(context, l10n.tr('wearable_disconnect_toast'));
      } catch (error) {
        if (!context.mounted) return;
        showAppMessageSnackBar(
          context,
          l10n.tr('wearable_error', {'error': '$error'}),
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
          foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
        );
      }
    }

    return AppPageFrame(
      maxWidth: 960,
      safeArea: false,
      child: ListView(
        padding: DesignSpacing.screenPadding,
        children: [
          GlassCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AppIconBadge(
                      icon: Icons.watch_rounded,
                      size: 56,
                      iconSize: 28,
                      borderRadius: 18,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: AppSectionHeader(
                        title: summary.connected
                            ? l10n.tr('wearable_connected', {
                                'source': summary.source,
                              })
                            : l10n.tr('wearable_disconnected'),
                        subtitle: lastSyncLabel,
                        action: AppStatusBadge(
                          label: summary.connected
                              ? l10n.tr('wearable_refresh')
                              : l10n.tr('wearable_connect'),
                          tone: summary.connected
                              ? AppStatusBadgeTone.secondary
                              : AppStatusBadgeTone.neutral,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stacked = constraints.maxWidth < 640;
                    final primaryButton = FilledButton.icon(
                      onPressed: handleConnectOrRefresh,
                      icon: const Icon(Icons.link_rounded),
                      label: Text(
                        summary.connected
                            ? l10n.tr('wearable_refresh')
                            : l10n.tr('wearable_connect'),
                      ),
                    );
                    final secondaryButton = summary.connected
                        ? OutlinedButton.icon(
                            onPressed: handleDisconnect,
                            icon: const Icon(Icons.link_off_rounded),
                            label: Text(l10n.tr('wearable_disconnect')),
                          )
                        : null;

                    if (stacked) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          primaryButton,
                          if (secondaryButton != null) ...[
                            const SizedBox(height: 12),
                            secondaryButton,
                          ],
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(child: primaryButton),
                        if (secondaryButton != null) ...[
                          const SizedBox(width: 12),
                          Expanded(child: secondaryButton),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 720;
              final tileWidth = isWide
                  ? (constraints.maxWidth - 12) / 2
                  : constraints.maxWidth;
              final tiles = [
                _MetricTile(
                  icon: Icons.bedtime_rounded,
                  label: l10n.tr('wearable_sleep_duration'),
                  value: _formatMinutes(summary.sleepMinutes, l10n),
                ),
                _MetricTile(
                  icon: Icons.favorite_rounded,
                  label: l10n.tr('wearable_resting_hr'),
                  value: l10n.tr('wearable_bpm', {
                    'value': '${summary.restingHeartRate}',
                  }),
                ),
                _MetricTile(
                  icon: Icons.show_chart_rounded,
                  label: l10n.tr('wearable_hrv'),
                  value: l10n.tr('wearable_ms', {
                    'value': '${summary.hrvScore}',
                  }),
                ),
                _MetricTile(
                  icon: Icons.directions_walk_rounded,
                  label: l10n.tr('wearable_steps'),
                  value: summary.steps.toString(),
                ),
              ];

              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: tiles
                    .map((tile) => SizedBox(width: tileWidth, child: tile))
                    .toList(growable: false),
              );
            },
          ),
          const SizedBox(height: 16),
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: AppInfoBanner(
              icon: Icons.info_outline_rounded,
              message: l10n.tr('wearable_disclaimer'),
              backgroundColor: AppTheme.brandSecondary.withValues(alpha: 0.16),
              foregroundColor: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 24),
          const _AutomationSection(),
        ],
      ),
    );
  }

  String _formatMinutes(int minutes, AppLocalizations l10n) {
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    if (minutes <= 0) return l10n.tr('wearable_not_available');
    if (hours == 0) {
      return l10n.tr('wearable_minutes', {'value': '$mins'});
    }
    return l10n.tr('wearable_hours_minutes', {
      'hours': '$hours',
      'minutes': '$mins',
    });
  }
}

class _AutomationSection extends ConsumerWidget {
  const _AutomationSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final nextEventAsync = ref.watch(nextCalendarEventProvider);

    final Widget calendarStatus = nextEventAsync.when(
      data: (event) {
        if (event == null) {
          return Text(l10n.tr('automation_calendar_no_events'));
        }
        final locale = Localizations.localeOf(context).toLanguageTag();
        final formatter = DateFormat.yMMMd(locale).add_Hm();
        final formatted = formatter.format(event.startsAt.toLocal());
        return Text(
          l10n.tr('automation_calendar_next_event', {
            'title': event.title,
            'time': formatted,
          }),
        );
      },
      loading: () => const LinearProgressIndicator(),
      error: (error, _) => Text(l10n.tr('automation_calendar_failed')),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(title: l10n.tr('automation_section_title')),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSectionHeader(
                title: l10n.tr('automation_calendar_title'),
                subtitle: l10n.tr('automation_calendar_description'),
              ),
              const SizedBox(height: 12),
              calendarStatus,
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: const Icon(Icons.event_available_rounded),
                label: Text(l10n.tr('automation_calendar_connect')),
                onPressed: () async {
                  try {
                    final service = ref.read(calendarAutomationServiceProvider);
                    final granted = await service.requestPermissions();
                    if (!granted) {
                      throw Exception('permission_denied');
                    }
                    if (!context.mounted) return;
                    ref.invalidate(upcomingCalendarEventsProvider);
                    showAppMessageSnackBar(
                      context,
                      l10n.tr('automation_calendar_connected'),
                    );
                  } catch (_) {
                    if (!context.mounted) return;
                    showAppMessageSnackBar(
                      context,
                      l10n.tr('automation_calendar_permission_error'),
                      backgroundColor:
                          Theme.of(context).colorScheme.errorContainer,
                      foregroundColor:
                          Theme.of(context).colorScheme.onErrorContainer,
                    );
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSectionHeader(
                title: l10n.tr('automation_shortcuts_title'),
                subtitle: l10n.tr('automation_shortcuts_description'),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: const Icon(Icons.shortcut_rounded),
                label: Text(l10n.tr('automation_shortcuts_register')),
                onPressed: () async {
                  try {
                    final service = ref.read(shortcutAutomationServiceProvider);
                    await service.registerShortcuts(defaultTimerShortcuts);
                    if (!context.mounted) return;
                    showAppMessageSnackBar(
                      context,
                      l10n.tr('automation_shortcuts_registered'),
                    );
                  } catch (_) {
                    if (!context.mounted) return;
                    showAppMessageSnackBar(
                      context,
                      l10n.tr('automation_shortcuts_failed'),
                      backgroundColor:
                          Theme.of(context).colorScheme.errorContainer,
                      foregroundColor:
                          Theme.of(context).colorScheme.onErrorContainer,
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIconBadge(
            icon: icon,
            size: 44,
            iconSize: 22,
            borderRadius: 14,
          ),
          const SizedBox(height: 16),
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          Text(
            value,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
