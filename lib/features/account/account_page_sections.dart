part of 'account_page.dart';

class _AccountSurface extends StatelessWidget {
  const _AccountSurface({
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: padding,
      borderRadius: 16,
      child: child,
    );
  }
}

class _AccountNavigationCard extends StatelessWidget {
  const _AccountNavigationCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _AccountSurface(
      padding: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: Icon(icon, color: theme.colorScheme.primary),
        title: Text(
          title,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        trailing: Icon(
          Icons.keyboard_arrow_right,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        onTap: onTap,
      ),
    );
  }
}

class _AccountStatusCard extends StatelessWidget {
  const _AccountStatusCard({
    required this.accountsEnabled,
    required this.l10n,
    required this.user,
    required this.isLoading,
    required this.onSignIn,
    required this.onSignOut,
  });

  final bool accountsEnabled;
  final AppLocalizations l10n;
  final User? user;
  final bool isLoading;
  final VoidCallback onSignIn;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    if (!accountsEnabled) {
      return _AccountSurface(
        child: AppSectionHeader(
          title: l10n.tr('local_storage_title'),
          subtitle: l10n.tr('local_storage_description'),
        ),
      );
    }
    final isSignedIn = user != null;
    final isAnonymous = user?.isAnonymous ?? true;
    final displayUid = user?.uid ?? '-';
    final theme = Theme.of(context);
    final statusLabel = isSignedIn
        ? (isAnonymous
            ? l10n.tr('account_status_anonymous')
            : l10n.tr('account_status_logged_in'))
        : l10n.tr('account_status_logged_out');
    return _AccountSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('account_status_title'),
            subtitle: l10n.tr('account_uid_label', {'uid': displayUid}),
            action: AppStatusBadge(
              label: statusLabel,
              icon: isSignedIn ? Icons.check_circle_outline : Icons.login,
              tone: isSignedIn
                  ? AppStatusBadgeTone.secondary
                  : AppStatusBadgeTone.neutral,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: (!isSignedIn)
                    ? FilledButton.icon(
                        onPressed: isLoading ? null : onSignIn,
                        icon: const Icon(Icons.login),
                        label: Text(
                          isLoading
                              ? l10n.tr('account_processing')
                              : l10n.tr('account_login_button'),
                        ),
                      )
                    : FilledButton.icon(
                        onPressed: isLoading ? null : onSignOut,
                        icon: const Icon(Icons.logout),
                        label: Text(
                          isLoading
                              ? l10n.tr('account_processing')
                              : l10n.tr('account_logout_button'),
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.tr('account_upgrade_hint'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SubscriptionStatusCard extends StatelessWidget {
  const _SubscriptionStatusCard({
    required this.l10n,
    required this.status,
    required this.onManageSubscription,
  });

  final AppLocalizations l10n;
  final PremiumStatus status;
  final VoidCallback onManageSubscription;

  @override
  Widget build(BuildContext context) {
    final isPremium = status.isPremium;
    final theme = Theme.of(context);
    return _AccountSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('subscription_title'),
            action: AppStatusBadge(
              label: isPremium
                  ? l10n.tr('subscription_premium')
                  : l10n.tr('subscription_free'),
              icon: isPremium
                  ? Icons.workspace_premium
                  : Icons.workspace_premium_outlined,
              tone: isPremium
                  ? AppStatusBadgeTone.secondary
                  : AppStatusBadgeTone.neutral,
            ),
          ),
          if (status.isLoading) ...[
            const SizedBox(height: 12),
            AppInfoBanner(
              icon: Icons.sync,
              message: l10n.tr('subscription_checking'),
            ),
          ],
          if (!status.revenueCatAvailable && status.hasCachedValue) ...[
            const SizedBox(height: 12),
            AppInfoBanner(
              icon: Icons.wifi_off,
              message: l10n.tr('subscription_offline_notice'),
            ),
          ],
          if (status.isInGracePeriod && status.gracePeriodEndsAt != null) ...[
            const SizedBox(height: 12),
            AppInfoBanner(
              icon: Icons.access_time,
              message: l10n.tr('subscription_grace_notice', {
                'date': _formatDate(status.gracePeriodEndsAt!),
              }),
              backgroundColor: theme.colorScheme.secondaryContainer,
              foregroundColor: theme.colorScheme.onSecondaryContainer,
            ),
          ],
          if (status.isExpired && status.expirationDate != null) ...[
            const SizedBox(height: 12),
            AppInfoBanner(
              icon: Icons.warning_amber_rounded,
              message: l10n.tr('subscription_expired_notice', {
                'date': _formatDate(status.expirationDate!),
              }),
              backgroundColor: theme.colorScheme.errorContainer,
              foregroundColor: theme.colorScheme.onErrorContainer,
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: onManageSubscription,
            child: Text(
              isPremium
                  ? l10n.tr('subscription_manage')
                  : l10n.tr('subscription_explore'),
            ),
          ),
        ],
      ),
    );
  }
}

class _BackupHistoryCard extends StatelessWidget {
  const _BackupHistoryCard({
    required this.l10n,
    required this.settings,
    required this.backupProviderOptions,
    required this.isPremium,
    required this.showReminderBanner,
    required this.onDismissReminder,
    required this.onRequestPremium,
  });

  final AppLocalizations l10n;
  final Settings settings;
  final List<BackupProviderOption> backupProviderOptions;
  final bool isPremium;
  final bool showReminderBanner;
  final VoidCallback onDismissReminder;
  final VoidCallback onRequestPremium;

  @override
  Widget build(BuildContext context) {
    final history = settings.backupHistory;
    final theme = Theme.of(context);
    final summary = _buildSummary(l10n, history);
    return _AccountSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('backup_history_title'),
            action: AppStatusBadge(
              label: displayBackupProviderLabel(
                l10n,
                settings.backupPreferredProvider,
                options: backupProviderOptions,
              ),
              icon: Icons.cloud_done_outlined,
              tone: AppStatusBadgeTone.secondary,
            ),
          ),
          const SizedBox(height: 12),
          summary,
          if (showReminderBanner) ...[
            const SizedBox(height: 12),
            _BackupReminderBanner(l10n: l10n, onDismissed: onDismissReminder),
          ],
          const SizedBox(height: 12),
          Text(
            l10n.tr('backup_preferred_label', {
              'provider': displayBackupProviderLabel(
                l10n,
                settings.backupPreferredProvider,
                options: backupProviderOptions,
              ),
            }),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          if (!isPremium) ...[
            AppInfoBanner(
              icon: Icons.workspace_premium_outlined,
              message:
                  '${l10n.tr('backup_premium_header')}\n${l10n.tr('backup_premium_message')}',
              backgroundColor: theme.colorScheme.secondaryContainer,
              foregroundColor: theme.colorScheme.onSecondaryContainer,
            ),
            const SizedBox(height: 12),
            Semantics(
              button: true,
              label: l10n.tr('backup_upgrade_semantics_label'),
              hint: l10n.tr('backup_upgrade_semantics_hint'),
              child: FilledButton.tonal(
                onPressed: onRequestPremium,
                child: Text(l10n.tr('backup_upgrade_button')),
              ),
            ),
            if (history.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                l10n.tr('backup_history_recent_only'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              _BackupEntryTile(
                entry: history.first,
                backupProviderOptions: backupProviderOptions,
              ),
            ],
          ] else if (history.isEmpty) ...[
            AppInfoBanner(
              icon: Icons.cloud_off_outlined,
              message: l10n.tr('backup_history_empty'),
            ),
          ] else ...[
            ...history.take(10).map(
                  (entry) => _BackupEntryTile(
                    entry: entry,
                    backupProviderOptions: backupProviderOptions,
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

class _TimerDiagnosticsCard extends StatelessWidget {
  const _TimerDiagnosticsCard({
    required this.l10n,
    required this.samples,
    required this.locale,
    required this.onClear,
    required this.onShare,
  });

  final AppLocalizations l10n;
  final List<TimerAccuracySample> samples;
  final Locale locale;
  final Future<void> Function() onClear;
  final Future<void> Function() onShare;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFormatter = DateFormat.yMd(locale.toLanguageTag()).add_Hm();
    final visibleSamples = samples.take(8).toList();

    return _AccountSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('account_diagnostics_title'),
            subtitle: l10n.tr('account_diagnostics_body'),
            action: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: l10n.tr('account_diagnostics_share'),
                  onPressed: samples.isEmpty
                      ? null
                      : () {
                          unawaited(onShare());
                        },
                  icon: const Icon(Icons.ios_share_outlined),
                ),
                IconButton(
                  tooltip: l10n.tr('account_diagnostics_clear'),
                  onPressed: samples.isEmpty
                      ? null
                      : () {
                          unawaited(onClear());
                        },
                  icon: const Icon(Icons.delete_sweep_outlined),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (samples.isNotEmpty)
            _DiagnosticsSummary(l10n: l10n, samples: samples),
          if (samples.isNotEmpty) const SizedBox(height: 12),
          if (samples.isEmpty)
            AppInfoBanner(
              icon: Icons.timer_off_outlined,
              message: l10n.tr('account_diagnostics_no_samples'),
            )
          else
            ListBody(
              children: visibleSamples
                  .map(
                    (sample) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.tr('account_diagnostics_entry', {
                              'timestamp': dateFormatter.format(
                                sample.recordedAt.toLocal(),
                              ),
                              'mode': _diagnosticsModeLabel(
                                sample.mode,
                                l10n,
                              ),
                              'segment': sample.segmentLabel,
                            }),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            _formatSkew(sample.skewMs, l10n),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
          if (samples.length > visibleSamples.length) ...[
            const SizedBox(height: 8),
            Text(
              l10n.tr('account_diagnostics_more_available', {
                'count': (samples.length - visibleSamples.length).toString(),
              }),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatSkew(int skewMs, AppLocalizations l10n) {
    final magnitude = skewMs.abs();
    final value = magnitude >= 1000
        ? l10n.tr('account_diagnostics_value_seconds', {
            'seconds': (magnitude / 1000).toStringAsFixed(
              magnitude >= 10000 ? 0 : 1,
            ),
          })
        : l10n.tr('account_diagnostics_value_millis', {
            'millis': magnitude.toString(),
          });
    return skewMs >= 0
        ? l10n.tr('account_diagnostics_skew_late', {'value': value})
        : l10n.tr('account_diagnostics_skew_early', {'value': value});
  }
}

String _diagnosticsModeLabel(String mode, AppLocalizations l10n) {
  switch (mode) {
    case 'focus':
      return l10n.tr('timer_mode_focus');
    case 'rest':
      return l10n.tr('timer_mode_rest');
    case 'workout':
      return l10n.tr('timer_mode_workout');
    case 'sleep':
      return l10n.tr('timer_mode_sleep');
    default:
      return mode;
  }
}

class _DiagnosticsSummary extends StatelessWidget {
  const _DiagnosticsSummary({required this.l10n, required this.samples});

  final AppLocalizations l10n;
  final List<TimerAccuracySample> samples;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = computeDiagnosticsStats(samples);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.tr('account_diagnostics_summary_heading', {
              'count': '${stats.count}',
            }),
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.tr('account_diagnostics_summary_avg', {
              'value': _formatSignedValue(stats.averageSkewMs, l10n),
            }),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          Text(
            l10n.tr('account_diagnostics_summary_max', {
              'value': _formatUnsignedValue(stats.maxDeviationMs, l10n),
            }),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          Text(
            l10n.tr('account_diagnostics_summary_within_target', {
              'percent': stats.withinTargetPercent.toStringAsFixed(
                stats.withinTargetPercent % 1 == 0 ? 0 : 1,
              ),
            }),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class DiagnosticsStats {
  DiagnosticsStats({
    required this.count,
    required this.averageSkewMs,
    required this.maxDeviationMs,
    required this.withinTargetPercent,
  });

  final int count;
  final double averageSkewMs;
  final double maxDeviationMs;
  final double withinTargetPercent;
}

@visibleForTesting
DiagnosticsStats computeDiagnosticsStats(List<TimerAccuracySample> samples) {
  final count = samples.length;
  if (count == 0) {
    return DiagnosticsStats(
      count: 0,
      averageSkewMs: 0,
      maxDeviationMs: 0,
      withinTargetPercent: 0,
    );
  }
  final sum = samples.fold<int>(0, (acc, sample) => acc + sample.skewMs);
  final avg = sum / count;
  final maxDeviation = samples
      .map((sample) => sample.skewMs.abs())
      .fold<int>(0, (max, value) => math.max(max, value))
      .toDouble();
  final withinTarget =
      samples.where((sample) => sample.skewMs.abs() <= 60000).length;
  final percent = withinTarget == 0
      ? 0.0
      : (withinTarget / count * 100).clamp(0, 100).toDouble();
  return DiagnosticsStats(
    count: count,
    averageSkewMs: avg,
    maxDeviationMs: maxDeviation,
    withinTargetPercent: percent,
  );
}

String _formatSignedValue(double skewMs, AppLocalizations l10n) {
  if (skewMs == 0) {
    return l10n.tr('account_diagnostics_value_zero');
  }
  final sign = skewMs > 0 ? '+' : '−';
  final magnitude = _formatUnsignedValue(skewMs.abs(), l10n);
  return '$sign$magnitude';
}

String _formatUnsignedValue(double skewMs, AppLocalizations l10n) {
  final absMs = skewMs.abs();
  if (absMs >= 1000) {
    final seconds = absMs / 1000;
    final precision = seconds >= 10 ? 0 : 1;
    return l10n.tr('account_diagnostics_value_seconds', {
      'seconds': seconds.toStringAsFixed(precision),
    });
  }
  return l10n.tr('account_diagnostics_value_millis', {
    'millis': absMs.round().toString(),
  });
}

class _BackupEntryTile extends StatelessWidget {
  const _BackupEntryTile({
    required this.entry,
    required this.backupProviderOptions,
  });

  final BackupLogEntry entry;
  final List<BackupProviderOption> backupProviderOptions;

  @override
  Widget build(BuildContext context) {
    final isSuccess = entry.status == 'success';
    final l10n = context.l10n;
    final actionLabel = entry.action == 'backup'
        ? l10n.tr('backup_entry_backup')
        : l10n.tr('backup_entry_restore');
    final timestamp = _formatDate(entry.timestamp);
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color:
            theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isSuccess ? Icons.check_circle : Icons.error_outline,
            color:
                isSuccess ? theme.colorScheme.primary : theme.colorScheme.error,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  actionLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  timestamp,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.tr('backup_entry_storage', {
                    'provider': displayBackupProviderLabel(
                      l10n,
                      entry.provider,
                      options: backupProviderOptions,
                    ),
                  }),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (entry.bytes > 0)
                  Text(
                    l10n.tr('backup_entry_size', {
                      'size': _formatBytes(entry.bytes),
                    }),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (!isSuccess && entry.errorMessage != null)
                  Text(
                    l10n.tr('backup_entry_error', {
                      'message': entry.errorMessage!,
                    }),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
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

Widget _buildSummary(AppLocalizations l10n, List<BackupLogEntry> history) {
  if (history.isEmpty) {
    return Builder(
      builder: (context) => Text(
        l10n.tr('backup_summary_never'),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
  final lastSuccess = history.firstWhere(
    (entry) => entry.action == 'backup' && entry.status == 'success',
    orElse: () => history.first,
  );
  final formattedDate = _formatDate(lastSuccess.timestamp);
  final streak = calculateBackupStreak(history);
  final streakLabel = streak <= 1
      ? l10n.tr('backup_summary_streak_single')
      : l10n.tr('backup_summary_streak', {'count': '$streak'});
  return Builder(
    builder: (context) {
      final theme = Theme.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.tr('backup_summary_last_backup', {'date': formattedDate}),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            streakLabel,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (streak >= 3) ...[
            const SizedBox(height: 8),
            Semantics(
              label: l10n.tr('backup_summary_badge_semantics'),
              child: AppStatusBadge(
                label: l10n.tr('backup_summary_badge', {'count': '$streak'}),
                icon: Icons.emoji_events,
                tone: AppStatusBadgeTone.secondary,
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _BackupReminderBanner extends StatelessWidget {
  const _BackupReminderBanner({required this.l10n, required this.onDismissed});

  final AppLocalizations l10n;
  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _AccountSurface(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('backup_banner_title'),
            subtitle: l10n.tr('backup_banner_body'),
            action: AppStatusBadge(
              label: l10n.tr('backup_banner_button'),
              icon: Icons.cloud_upload_outlined,
              backgroundColor: theme.colorScheme.primaryContainer,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.tonal(
            onPressed: () {
              AnalyticsService.logEvent('backup_banner_tap');
              Navigator.push<void>(
                context,
                MaterialPageRoute<void>(builder: (_) => const BackupPage()),
              );
            },
            child: Text(l10n.tr('backup_banner_button')),
          ),
          TextButton(
            onPressed: () {
              AnalyticsService.logEvent('backup_banner_dismiss_tap');
              onDismissed();
            },
            child: Text(l10n.tr('backup_banner_dismiss')),
          ),
        ],
      ),
    );
  }
}

class _AccountDeletionSection extends StatelessWidget {
  const _AccountDeletionSection({
    required this.l10n,
    required this.isProcessing,
    required this.requiresReauth,
    required this.onDelete,
    this.errorMessage,
  });

  final AppLocalizations l10n;
  final bool isProcessing;
  final bool requiresReauth;
  final String? errorMessage;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _AccountSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('account_delete_card_title'),
            subtitle: l10n.tr('account_delete_card_body'),
          ),
          if (requiresReauth) ...[
            const SizedBox(height: 12),
            AppInfoBanner(
              icon: Icons.info_outline,
              message: l10n.tr('account_delete_requires_reauth'),
            ),
          ],
          if (errorMessage != null) ...[
            const SizedBox(height: 12),
            AppInfoBanner(
              icon: Icons.error_outline,
              message:
                  l10n.tr('account_delete_error', {'error': errorMessage!}),
              backgroundColor: theme.colorScheme.errorContainer,
              foregroundColor: theme.colorScheme.onErrorContainer,
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: isProcessing ? null : onDelete,
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
            ),
            child: Text(
              isProcessing
                  ? l10n.tr('account_delete_processing')
                  : l10n.tr('account_delete_button'),
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguagePreferenceCard extends StatelessWidget {
  const _LanguagePreferenceCard({
    required this.l10n,
    required this.selected,
    required this.onChanged,
  });

  final AppLocalizations l10n;
  final String selected;
  final void Function(String code, String label) onChanged;

  @override
  Widget build(BuildContext context) {
    final options = [
      _LanguageOption('system', l10n.tr('account_language_system')),
      _LanguageOption('en', l10n.tr('account_language_english')),
      _LanguageOption('ko', l10n.tr('account_language_korean')),
    ];
    final normalizedSelected =
        options.any((option) => option.code == selected) ? selected : 'system';

    return _AccountSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('account_language_title'),
            subtitle: l10n.tr('account_language_description'),
          ),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            segments: [
              for (final option in options)
                ButtonSegment<String>(
                  value: option.code,
                  label: Text(option.label),
                ),
            ],
            selected: {normalizedSelected},
            showSelectedIcon: false,
            onSelectionChanged: (values) {
              if (values.isEmpty) return;
              final code = values.first;
              if (code == normalizedSelected) return;
              final option = options.firstWhere(
                (element) => element.code == code,
              );
              onChanged(code, option.label);
            },
          ),
        ],
      ),
    );
  }
}

class _LanguageOption {
  const _LanguageOption(this.code, this.label);

  final String code;
  final String label;
}

class _ThemePreferenceCard extends StatelessWidget {
  const _ThemePreferenceCard({
    required this.l10n,
    required this.selected,
    required this.onChanged,
  });

  final AppLocalizations l10n;
  final String selected;
  final void Function(String code, String label) onChanged;

  @override
  Widget build(BuildContext context) {
    final options = [
      _LanguageOption('light', l10n.tr('account_theme_light')),
      _LanguageOption('dark', l10n.tr('account_theme_dark')),
      _LanguageOption('system', l10n.tr('account_theme_system')),
    ];
    final normalizedSelected =
        options.any((option) => option.code == selected) ? selected : 'light';

    return _AccountSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('account_theme_title'),
            subtitle: l10n.tr('account_theme_description'),
          ),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            segments: [
              for (final option in options)
                ButtonSegment<String>(
                  value: option.code,
                  label: Text(option.label),
                ),
            ],
            selected: {normalizedSelected},
            showSelectedIcon: false,
            onSelectionChanged: (values) {
              if (values.isEmpty) return;
              final code = values.first;
              if (code == normalizedSelected) return;
              final option = options.firstWhere(
                (element) => element.code == code,
              );
              onChanged(code, option.label);
            },
          ),
        ],
      ),
    );
  }
}

class _DataDisclosureCard extends StatelessWidget {
  const _DataDisclosureCard({required this.l10n, required this.onViewDetails});

  final AppLocalizations l10n;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    return _AccountNavigationCard(
      icon: Icons.privacy_tip_outlined,
      title: l10n.tr('data_disclosure_title'),
      subtitle: l10n.tr('data_disclosure_subtitle'),
      onTap: onViewDetails,
    );
  }
}

class _PrivacyPolicyCard extends StatelessWidget {
  const _PrivacyPolicyCard({required this.l10n, required this.onOpen});

  final AppLocalizations l10n;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return _AccountNavigationCard(
      icon: Icons.description_outlined,
      title: l10n.tr('privacy_policy_title'),
      subtitle: l10n.tr('privacy_policy_subtitle'),
      onTap: onOpen,
    );
  }
}

class _OpenSourceLicensesCard extends StatelessWidget {
  const _OpenSourceLicensesCard({required this.l10n, required this.onOpen});

  final AppLocalizations l10n;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return _AccountNavigationCard(
      icon: Icons.code_outlined,
      title: l10n.tr('licenses_title'),
      subtitle: l10n.tr('licenses_subtitle'),
      onTap: onOpen,
    );
  }
}

class _PersonalizationSettingsCard extends ConsumerWidget {
  const _PersonalizationSettingsCard({
    required this.l10n,
    required this.settings,
  });

  final AppLocalizations l10n;
  final Settings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestionsEnabled = settings.routinePersonalizationEnabled;
    final syncEnabled = settings.routinePersonalizationSyncEnabled;
    final tone = settings.lifeBuddyTone;

    Future<void> handleAction(Future<void> Function() run) async {
      try {
        await run();
      } catch (error) {
        if (!context.mounted) return;
        final message = l10n.tr('generic_settings_error', {'error': '$error'});
        _showAccountMessageSnackbar(context, message);
      }
    }

    String syncSubtitle() {
      final base = l10n.tr('account_personalization_sync_subtitle');
      if (suggestionsEnabled) {
        return base;
      }
      final disabled = l10n.tr('account_personalization_sync_disabled');
      return '$base\n$disabled';
    }

    final theme = Theme.of(context);
    return _AccountSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('account_personalization_title'),
            subtitle: l10n.tr('account_personalization_body'),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: suggestionsEnabled,
            title: Text(l10n.tr('account_personalization_enabled_title')),
            subtitle: Text(
              l10n.tr('account_personalization_enabled_subtitle'),
            ),
            onChanged: (value) async {
              await handleAction(() async {
                await ref
                    .read(settingsMutationControllerProvider.notifier)
                    .setRoutinePersonalizationEnabled(value);
                await AnalyticsService.logEvent('personalization_toggle', {
                  'enabled': value,
                });
              });
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: syncEnabled,
            title: Text(l10n.tr('account_personalization_sync_title')),
            subtitle: Text(syncSubtitle()),
            onChanged: suggestionsEnabled
                ? (value) async {
                    await handleAction(() async {
                      await ref
                          .read(settingsMutationControllerProvider.notifier)
                          .setRoutinePersonalizationSync(value);
                      await AnalyticsService.logEvent(
                        'personalization_sync_toggle',
                        {'enabled': value},
                      );
                    });
                  }
                : null,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.tr('account_personalization_tone_title'),
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          RadioGroup<String>(
            groupValue: tone,
            onChanged: (value) async {
              if (value == null) return;
              await handleAction(() async {
                await ref
                    .read(settingsMutationControllerProvider.notifier)
                    .setLifeBuddyTone(value);
                await AnalyticsService.logEvent(
                  'personalization_tone_select',
                  {'tone': value},
                );
              });
            },
            child: Column(
              children: [
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  value: 'friend',
                  title: Text(l10n.tr('account_personalization_tone_friend')),
                  subtitle: Text(
                    l10n.tr(
                      'account_personalization_tone_friend_description',
                    ),
                  ),
                ),
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  value: 'coach',
                  title: Text(l10n.tr('account_personalization_tone_coach')),
                  subtitle: Text(
                    l10n.tr('account_personalization_tone_coach_description'),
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

class _AccessibilitySettingsCard extends StatelessWidget {
  const _AccessibilitySettingsCard({
    required this.l10n,
    required this.reducedMotion,
    required this.onChanged,
  });

  final AppLocalizations l10n;
  final bool reducedMotion;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return _AccountSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('account_accessibility_title'),
            subtitle: l10n.tr('account_accessibility_body'),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            value: reducedMotion,
            onChanged: onChanged,
            title: Text(l10n.tr('account_accessibility_reduced_motion')),
          ),
        ],
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard({this.title});

  final String? title;

  @override
  Widget build(BuildContext context) {
    return _AccountSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            AppSectionHeader(title: title!),
            const SizedBox(height: 12),
          ],
          const LinearProgressIndicator(minHeight: 4),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _AccountSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(title: title),
          const SizedBox(height: 12),
          AppInfoBanner(
            icon: Icons.error_outline,
            message: message,
            backgroundColor: theme.colorScheme.errorContainer,
            foregroundColor: theme.colorScheme.onErrorContainer,
          ),
        ],
      ),
    );
  }
}

String _formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB'];
  var size = bytes.toDouble();
  var unitIndex = 0;
  while (size >= 1024 && unitIndex < units.length - 1) {
    size /= 1024;
    unitIndex++;
  }
  final formatted =
      size >= 10 ? size.toStringAsFixed(0) : size.toStringAsFixed(1);
  return '$formatted ${units[unitIndex]}';
}

String _formatDate(DateTime timestamp) {
  final local = timestamp.toLocal();
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}
