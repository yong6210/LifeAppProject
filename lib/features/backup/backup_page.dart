import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/backup/backup_recovery_dialog.dart';
import 'package:life_app/services/backup/backup_recovery_code.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/backup_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/services/backup/backup_provider_catalog.dart';
import 'package:life_app/services/backup/backup_service.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';

class BackupPage extends ConsumerWidget {
  const BackupPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    ref.listen<AsyncValue<BackupOutcome?>>(backupControllerProvider,
        (previous, next) {
      next.whenOrNull(
        error: (error, _) {
          showAppMessageSnackBar(
            context,
            l10n.tr('backup_error_message', {
              'error': error is BackupRestoreException
                  ? l10n.tr(error.messageKey)
                  : error.toString()
            }),
            backgroundColor: Theme.of(context).colorScheme.errorContainer,
            foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
          );
        },
        data: (outcome) {
          if (previous?.isLoading == true && outcome != null) {
            showAppMessageSnackBar(
                context,
                l10n.tr(switch (outcome) {
                  BackupOutcome.restored => 'backup_restore_success',
                  BackupOutcome.saved => 'backup_save_confirmed',
                  BackupOutcome.exportUnconfirmed => 'backup_save_unconfirmed',
                }));
          }
        },
      );
    });

    final backupState = ref.watch(backupControllerProvider);
    final isLoading = backupState.isLoading;
    final errorMessage = backupState.whenOrNull(
      error: (error, _) => error is BackupRestoreException
          ? l10n.tr(error.messageKey)
          : error.toString(),
    );

    final settingsAsync = ref.watch(settingsFutureProvider);
    final backupProviderOptions = ref.watch(backupProviderOptionsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: AppPageFrame(
        child: settingsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: AppFeedbackCard(
                icon: Icons.error_outline_rounded,
                message: l10n.tr('backup_settings_error', {
                  'error': error.toString(),
                }),
                backgroundColor:
                    theme.colorScheme.errorContainer.withValues(alpha: 0.38),
                foregroundColor: theme.colorScheme.onErrorContainer,
              ),
            ),
          ),
          data: (settings) {
            final lastBackupText = settings.lastBackupAt == null
                ? l10n.tr('backup_last_backup_never')
                : l10n.tr('backup_last_backup', {
                    'timestamp': DateFormat.yMd(
                      Localizations.localeOf(context).toLanguageTag(),
                    ).add_Hm().format(settings.lastBackupAt!.toLocal()),
                  });
            return Stack(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              l10n.tr('backup_title'),
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      AppInfoBanner(
                        icon: Icons.info_outline,
                        message: l10n.tr('backup_scope_notice'),
                      ),
                      const SizedBox(height: 16),
                      // Last backup info
                      GlassCard(
                        padding: const EdgeInsets.all(20),
                        borderRadius: 20,
                        child: AppSectionHeader(
                          title: l10n.tr('backup_title'),
                          subtitle: lastBackupText,
                          action: const Icon(
                            Icons.schedule_rounded,
                            color: AppTheme.brandPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (errorMessage != null)
                        GlassCard(
                          padding: const EdgeInsets.all(16),
                          borderRadius: 16,
                          child: AppInfoBanner(
                            icon: Icons.error_outline_rounded,
                            message: errorMessage,
                            backgroundColor: theme.colorScheme.errorContainer
                                .withValues(alpha: 0.38),
                            foregroundColor: theme.colorScheme.onErrorContainer,
                          ),
                        ),
                      if (errorMessage != null) const SizedBox(height: 16),
                      _BackupActions(isLoading: isLoading),
                      const SizedBox(height: 24),
                      _PreferredProviderSection(
                        settings: settings,
                        providerOptions: backupProviderOptions,
                      ),
                      const SizedBox(height: 16),
                      const _BackupHelpCard(),
                      const SizedBox(height: 16),
                      _BackupHistoryList(
                        entries: settings.backupHistory,
                        providerOptions: backupProviderOptions,
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
                if (isLoading)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(
                      backgroundColor: Colors.transparent,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        theme.colorScheme.primary,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BackupActions extends ConsumerWidget {
  const _BackupActions({required this.isLoading});

  final bool isLoading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    Future<void> backup({bool share = false}) async {
      await ref.read(backupControllerProvider.notifier).performBackup(
            share: share,
            sharePositionOrigin: () {
              if (!context.mounted) return null;
              final box = context.findRenderObject();
              if (box is! RenderBox || !box.attached || !box.hasSize) {
                return null;
              }
              final bounds = box.localToGlobal(Offset.zero) & box.size;
              return bounds.intersect(Offset.zero & MediaQuery.sizeOf(context));
            },
            confirmSaved: (fileName) async {
              if (!context.mounted) return false;
              return await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text(l10n.tr('backup_save_check_title')),
                      content: SingleChildScrollView(
                        child: Text(l10n.tr('backup_save_check_body', {
                          'file': fileName,
                        })),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          child: Text(l10n.tr('backup_save_check_later')),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          child: Text(l10n.tr('backup_save_check_confirm')),
                        ),
                      ],
                    ),
                  ) ??
                  false;
            },
            requestRecoveryCode: () async {
              final code = BackupRecoveryCode.generate();
              if (!context.mounted) return null;
              return showDialog<String>(
                context: context,
                builder: (_) => BackupRecoveryDialog(generatedCode: code),
              );
            },
          );
    }

    final backupCard = _BackupActionCard(
      icon: Icons.save_alt,
      label: l10n.tr('backup_action_backup'),
      emphasized: true,
      onTap: isLoading ? null : () => backup(),
    );
    final restoreCard = _BackupActionCard(
      icon: Icons.cloud_download_outlined,
      label: l10n.tr('backup_action_restore'),
      onTap: isLoading
          ? null
          : () async {
              await ref.read(backupControllerProvider.notifier).performRestore(
                  requestRecoveryCode: () async {
                if (!context.mounted) return null;
                return showDialog<String>(
                  context: context,
                  builder: (_) => const BackupRecoveryDialog(),
                );
              }, confirm: (metadata) async {
                if (!context.mounted) return false;
                return await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: Text(l10n.tr('backup_restore_confirm_title')),
                        content: Text(l10n.tr('backup_restore_confirm_body', {
                          'date': DateFormat.yMd()
                              .add_Hm()
                              .format(metadata.createdAt.toLocal()),
                        })),
                        actions: [
                          TextButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, false),
                              child: Text(l10n.tr('backup_restore_cancel'))),
                          FilledButton(
                              onPressed: () =>
                                  Navigator.pop(dialogContext, true),
                              child: Text(l10n.tr('backup_action_restore'))),
                        ],
                      ),
                    ) ??
                    false;
              });
            },
    );
    return Column(children: [
      LayoutBuilder(
        builder: (context, constraints) {
          final stackCards = constraints.maxWidth < 460;
          if (stackCards) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                backupCard,
                const SizedBox(height: 12),
                restoreCard,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: backupCard),
              const SizedBox(width: 12),
              Expanded(child: restoreCard),
            ],
          );
        },
      ),
      TextButton.icon(
        onPressed: isLoading ? null : () => backup(share: true),
        icon: const Icon(Icons.share_outlined),
        label: Text(l10n.tr('backup_action_share')),
      ),
    ]);
  }
}

class _BackupActionCard extends StatelessWidget {
  const _BackupActionCard({
    required this.icon,
    required this.label,
    required this.onTap,
    this.emphasized = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foregroundColor =
        emphasized ? Colors.white : theme.colorScheme.onSurface;

    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(20),
      borderRadius: 20,
      gradient: emphasized
          ? const LinearGradient(
              colors: [
                AppTheme.brandPrimary,
                AppTheme.brandSecondary,
              ],
            )
          : null,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: emphasized ? Colors.white : AppTheme.brandPrimary,
            size: 20,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: foregroundColor,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreferredProviderSection extends ConsumerWidget {
  const _PreferredProviderSection({
    required this.settings,
    required this.providerOptions,
  });

  final Settings settings;
  final List<BackupProviderOption> providerOptions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return GlassCard(
      padding: const EdgeInsets.all(20),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('backup_preferred_storage_title'),
            subtitle: l10n.tr('backup_preferred_storage_help'),
          ),
          const SizedBox(height: 16),
          RadioGroup<String>(
            groupValue: resolveBackupProviderSelection(
              settings.backupPreferredProvider,
              options: providerOptions,
            ),
            onChanged: (value) async {
              if (value == null) return;
              try {
                await ref
                    .read(settingsMutationControllerProvider.notifier)
                    .updateBackupPreferredProvider(value);
                if (context.mounted) {
                  showAppMessageSnackBar(
                    context,
                    l10n.tr('backup_preferred_updated', {
                      'provider': displayBackupProviderLabel(
                        l10n,
                        value,
                        options: providerOptions,
                      ),
                    }),
                  );
                }
              } catch (error) {
                if (context.mounted) {
                  showAppMessageSnackBar(
                    context,
                    l10n.tr('backup_preferred_update_error', {
                      'error': error.toString(),
                    }),
                    backgroundColor:
                        Theme.of(context).colorScheme.errorContainer,
                    foregroundColor:
                        Theme.of(context).colorScheme.onErrorContainer,
                  );
                }
              }
            },
            child: Column(
              children: providerOptions.map((option) {
                return RadioListTile<String>(
                  activeColor: AppTheme.brandPrimary,
                  title: Text(option.label(l10n)),
                  subtitle: option.description(l10n) != null
                      ? Text(option.description(l10n)!)
                      : null,
                  value: option.value,
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _BackupHelpCard extends StatelessWidget {
  const _BackupHelpCard();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return GlassCard(
      padding: const EdgeInsets.all(20),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(
            title: l10n.tr('backup_help_title'),
            action: const Icon(
              Icons.info_outline_rounded,
              color: AppTheme.brandPrimary,
              size: 24,
            ),
          ),
          const SizedBox(height: 16),
          _buildHelpItem(context, '🔒', l10n.tr('backup_help_encrypted')),
          const SizedBox(height: 8),
          _buildHelpItem(context, '☁️', l10n.tr('backup_help_choose_storage')),
          const SizedBox(height: 8),
          _buildHelpItem(context, '⚠️', l10n.tr('backup_help_restore_notice')),
        ],
      ),
    );
  }

  Widget _buildHelpItem(BuildContext context, String emoji, String text) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 16)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
            ),
          ),
        ),
      ],
    );
  }
}

class _BackupHistoryList extends StatelessWidget {
  const _BackupHistoryList({
    required this.entries,
    required this.providerOptions,
  });

  final List<BackupLogEntry> entries;
  final List<BackupProviderOption> providerOptions;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);

    if (entries.isEmpty) {
      return AppFeedbackCard(
        icon: Icons.history_toggle_off_rounded,
        message: l10n.tr('backup_history_empty'),
        padding: const EdgeInsets.all(40),
        backgroundColor: AppTheme.brandSecondary.withValues(alpha: 0.16),
        foregroundColor: theme.colorScheme.onSurface,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(title: l10n.tr('backup_history_title')),
        const SizedBox(height: 12),
        ...entries.map((entry) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _BackupHistoryTile(
              entry: entry,
              l10n: l10n,
              providerOptions: providerOptions,
            ),
          );
        }),
      ],
    );
  }
}

class _BackupHistoryTile extends StatelessWidget {
  const _BackupHistoryTile({
    required this.entry,
    required this.l10n,
    required this.providerOptions,
  });

  final BackupLogEntry entry;
  final AppLocalizations l10n;
  final List<BackupProviderOption> providerOptions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final success = entry.status == 'success';
    final icon = entry.action == 'backup'
        ? Icons.cloud_upload_outlined
        : Icons.cloud_download_outlined;
    final color = success ? AppTheme.brandSecondary : theme.colorScheme.error;
    final locale = Localizations.localeOf(context);
    final formatter = DateFormat.yMd(locale.toLanguageTag()).add_Hm();
    final timestamp = formatter.format(entry.timestamp.toLocal());
    final actionLabel = entry.action == 'backup'
        ? l10n.tr('backup_history_action_backup')
        : l10n.tr('backup_history_action_restore');
    final subtitle = <String?>[
      l10n.tr('backup_history_entry_header', {
        'action': actionLabel,
        'timestamp': timestamp,
      }),
      if (entry.bytes > 0)
        l10n.tr('backup_history_entry_size', {
          'size': _formatBytes(entry.bytes),
        }),
      l10n.tr('backup_history_entry_destination', {
        'provider': displayBackupProviderLabel(
          l10n,
          entry.provider,
          options: providerOptions,
        ),
      }),
      if (!success && entry.errorMessage != null)
        l10n.tr('backup_history_entry_error', {'error': entry.errorMessage!}),
    ].whereType<String>().join('\n');

    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 16,
      child: Row(
        children: [
          AppIconBadge(
            icon: icon,
            size: 44,
            iconSize: 20,
            borderRadius: 12,
            backgroundColor: color.withValues(alpha: 0.18),
            foregroundColor: color,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  success
                      ? l10n.tr('backup_history_status_success')
                      : l10n.tr('backup_history_status_failure'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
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

String _formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB'];
  final exponent = min((log(bytes) / log(1024)).floor(), units.length - 1);
  final size = bytes / pow(1024, exponent);
  return '${size.toStringAsFixed(size >= 10 ? 0 : 1)} ${units[exponent]}';
}
