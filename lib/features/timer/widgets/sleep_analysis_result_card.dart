import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/sleep/sleep_analysis_detail_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/sleep_analysis_providers.dart';
import 'package:life_app/services/audio/sleep_sound_analyzer.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/product_primitives.dart';

class SleepAnalysisResultCard extends ConsumerWidget {
  const SleepAnalysisResultCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(latestSleepSoundSummaryProvider);
    final l10n = context.l10n;
    final theme = Theme.of(context);

    return summaryAsync.when(
      loading: () => const GlassCard(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
      error: (err, stack) => AppFeedbackCard(
        icon: Icons.error_outline_rounded,
        message: l10n.tr('generic_error_short', {'error': '$err'}),
        backgroundColor:
            theme.colorScheme.errorContainer.withValues(alpha: 0.38),
        foregroundColor: theme.colorScheme.onErrorContainer,
      ),
      data: (summary) {
        if (summary == null || summary.sampleCount <= 0) {
          return AppFeedbackCard(
            icon: Icons.nights_stay_outlined,
            message:
                '${l10n.tr('sleep_analysis_no_data_title')}\n${l10n.tr('sleep_analysis_no_data_body')}',
            backgroundColor: AppTheme.brandSecondary.withValues(alpha: 0.16),
            foregroundColor: theme.colorScheme.onSurface,
          );
        }

        final IconData icon;
        final String title;
        final Color color;

        switch (summary.score) {
          case SleepSoundScore.restful:
            icon = Icons.volume_down_outlined;
            title = l10n.tr('sleep_analysis_restful_title');
            color = AppTheme.brandPrimary;
            break;
          case SleepSoundScore.moderate:
            icon = Icons.graphic_eq;
            title = l10n.tr('sleep_analysis_moderate_title');
            color = AppTheme.brandSecondary;
            break;
          case SleepSoundScore.disrupted:
            icon = Icons.volume_up_outlined;
            title = l10n.tr('sleep_analysis_disrupted_title');
            color = theme.colorScheme.onSurfaceVariant;
            break;
        }

        return GlassCard(
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (context) =>
                      SleepAnalysisDetailPage(summary: summary),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AppIconBadge(
                        icon: icon,
                        size: 42,
                        iconSize: 20,
                        borderRadius: 14,
                        backgroundColor: color.withValues(alpha: 0.14),
                        foregroundColor: color,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(title, style: theme.textTheme.titleMedium),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.tr('sleep_analysis_quiet_samples', {
                      'percent':
                          (summary.restfulSampleRatio * 100).toStringAsFixed(0)
                    }),
                  ),
                  const SizedBox(height: 4),
                  Text(l10n.tr('sleep_analysis_sound_only')),
                  const SizedBox(height: 4),
                  Text(
                    l10n.tr('sleep_analysis_loud_events',
                        {'count': '${summary.loudEventCount}'}),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
