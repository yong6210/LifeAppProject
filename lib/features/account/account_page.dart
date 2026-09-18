import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:life_app/features/subscription/paywall_page.dart';
import 'package:life_app/features/account/local_data_lifecycle.dart';
import 'package:life_app/features/account/local_deletion_card.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/features/backup/backup_page.dart';
import 'package:life_app/providers/account_providers.dart';
import 'package:life_app/providers/accessibility_providers.dart';
import 'package:life_app/providers/auth_providers.dart';
import 'package:life_app/providers/diagnostics_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/providers/backup_providers.dart';
import 'package:life_app/services/account/account_deletion_service.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/services/backup/backup_metrics.dart';
import 'package:life_app/services/backup/backup_provider_catalog.dart';
import 'package:life_app/services/diagnostics/timer_diagnostics_service.dart';
import 'package:life_app/services/subscription/revenuecat_service.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:life_app/providers/online_services_policy.dart';

part 'account_page_sections.dart';

class AccountPage extends ConsumerWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authAsync = ref.watch(authControllerProvider);
    final premiumStatus = ref.watch(premiumStatusProvider);
    final isPremium = premiumStatus.isPremium;
    final settingsAsync = ref.watch(settingsFutureProvider);
    final backupProviderOptions = ref.watch(backupProviderOptionsProvider);
    final accessibilityAsync = ref.watch(accessibilityControllerProvider);
    final timerDiagnosticsAsync = ref.watch(timerAccuracySamplesProvider);
    final deletionState = ref.watch(accountDeletionControllerProvider);
    final deletionResult = deletionState.asData?.value;
    final isAuthLoading = authAsync.isLoading;
    final user = authAsync.value;
    final l10n = context.l10n;

    final Widget languageSection = settingsAsync.when<Widget>(
      data: (settings) {
        final selected =
            (settings.locale.isEmpty || settings.locale == 'system')
                ? 'system'
                : settings.locale;
        final AppLocaleController localeController = ref.read(
          appLocaleControllerProvider.notifier,
        );
        return _LanguagePreferenceCard(
          l10n: l10n,
          selected: selected,
          onChanged: (code, label) async {
            await localeController.setLocale(code);
            if (!context.mounted) return;
            final message = l10n.tr('account_language_updated', {
              'language': label,
            });
            _showAccountMessageSnackbar(context, message);
          },
        );
      },
      loading: () => _LoadingCard(title: l10n.tr('account_language_title')),
      error: (error, _) => _ErrorCard(
        title: l10n.tr('account_language_title'),
        message: '$error',
      ),
    );

    final Widget themeSection = settingsAsync.when<Widget>(
      data: (settings) {
        final selected = switch (settings.theme) {
          'dark' => 'dark',
          'system' => 'system',
          _ => 'light',
        };
        final AppLocaleController localeController = ref.read(
          appLocaleControllerProvider.notifier,
        );
        return _ThemePreferenceCard(
          l10n: l10n,
          selected: selected,
          onChanged: (code, label) async {
            await localeController.setTheme(code);
            if (!context.mounted) return;
            final message = l10n.tr('account_theme_updated', {
              'theme': label,
            });
            _showAccountMessageSnackbar(context, message);
          },
        );
      },
      loading: () => _LoadingCard(title: l10n.tr('account_theme_title')),
      error: (error, _) => _ErrorCard(
        title: l10n.tr('account_theme_title'),
        message: '$error',
      ),
    );

    ref.listen<AsyncValue<AccountDeletionResult?>>(
      accountDeletionControllerProvider,
      (previous, next) {
        next.whenOrNull(
          data: (result) {
            if (result == null || !context.mounted) return;
            final message = result.requiresReauthentication
                ? l10n.tr('account_delete_requires_reauth_snackbar')
                : l10n.tr('account_delete_success');
            _showAccountMessageSnackbar(context, message);
          },
          error: (error, _) {
            if (!context.mounted) return;
            _showAccountMessageSnackbar(
              context,
              l10n.tr('account_delete_error', {'error': '$error'}),
            );
          },
        );
      },
    );

    final theme = Theme.of(context);

    return Scaffold(
      body: AppPageFrame(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppIconBadge(
                    icon: Icons.person_outline,
                    size: 40,
                    iconSize: 20,
                    borderRadius: 14,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.tr('account_title'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  await ref
                      .read(revenueCatControllerProvider.notifier)
                      .refreshCustomerInfo();
                  ref.invalidate(settingsFutureProvider);
                  await ref.read(settingsFutureProvider.future);
                },
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    _AccountStatusCard(
                      accountsEnabled:
                          ref.watch(onlineServicesPolicyProvider).accounts,
                      l10n: l10n,
                      user: user,
                      isLoading: isAuthLoading,
                      onSignIn: () async {
                        try {
                          await ref
                              .read(authControllerProvider.notifier)
                              .signInAnonymously();
                        } catch (error) {
                          if (context.mounted) {
                            _showAccountMessageSnackbar(
                              context,
                              l10n.tr('error_login_failed', {
                                'error': '$error',
                              }),
                            );
                          }
                        }
                      },
                      onSignOut: () async {
                        try {
                          await ref
                              .read(authControllerProvider.notifier)
                              .signOut();
                        } catch (error) {
                          if (context.mounted) {
                            _showAccountMessageSnackbar(
                              context,
                              l10n.tr('error_logout_failed', {
                                'error': '$error',
                              }),
                            );
                          }
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    _SubscriptionStatusCard(
                      l10n: l10n,
                      status: premiumStatus,
                      onManageSubscription: () {
                        Navigator.push<void>(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const PaywallPage(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    languageSection,
                    const SizedBox(height: 16),
                    themeSection,
                    const SizedBox(height: 16),
                    _DataDisclosureCard(
                      l10n: l10n,
                      onViewDetails: () =>
                          _showDataRetentionDisclosure(context),
                    ),
                    const SizedBox(height: 16),
                    settingsAsync.when(
                      loading: () => const _LoadingCard(),
                      error: (error, _) => _ErrorCard(
                        title: l10n.tr('account_personalization_title'),
                        message: l10n.tr('generic_settings_error', {
                          'error': '$error',
                        }),
                      ),
                      data: (settings) => _PersonalizationSettingsCard(
                        l10n: l10n,
                        settings: settings,
                      ),
                    ),
                    const SizedBox(height: 16),
                    accessibilityAsync.when(
                      loading: () => const _LoadingCard(),
                      error: (error, _) => _ErrorCard(
                        title: l10n.tr('account_accessibility_title'),
                        message: '$error',
                      ),
                      data: (state) => _AccessibilitySettingsCard(
                        l10n: l10n,
                        reducedMotion: state.reducedMotion,
                        onChanged: (value) async {
                          await ref
                              .read(accessibilityControllerProvider.notifier)
                              .setReducedMotion(value);
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    _PrivacyPolicyCard(
                      l10n: l10n,
                      onOpen: () => _showPrivacyPolicy(context),
                    ),
                    const SizedBox(height: 16),
                    _OpenSourceLicensesCard(
                      l10n: l10n,
                      onOpen: () => _showLicenses(context),
                    ),
                    const SizedBox(height: 16),
                    settingsAsync.when(
                      loading: () => _LoadingCard(
                        title: l10n.tr('backup_loading_title'),
                      ),
                      error: (error, _) => _ErrorCard(
                        title: l10n.tr('backup_error_title'),
                        message: error.toString(),
                      ),
                      data: (settings) => FutureBuilder<bool>(
                        future: ref
                            .read(backupBannerServiceProvider.future)
                            .then((service) => service.shouldShow(settings)),
                        builder: (context, snapshot) {
                          final showBanner = snapshot.data ?? false;
                          return _BackupHistoryCard(
                            l10n: l10n,
                            settings: settings,
                            backupProviderOptions: backupProviderOptions,
                            isPremium: isPremium,
                            showReminderBanner: showBanner,
                            onDismissReminder: () async {
                              final service = await ref.read(
                                backupBannerServiceProvider.future,
                              );
                              await service.snooze();
                              if (context.mounted) {
                                AnalyticsService.logEvent(
                                  'backup_banner_dismiss',
                                );
                                _showAccountMessageSnackbar(
                                  context,
                                  l10n.tr('backup_banner_dismissed'),
                                );
                              }
                            },
                            onRequestPremium: () async {
                              AnalyticsService.logEvent('premium_gate', {
                                'feature': 'backup_history',
                              });
                              await Navigator.push<void>(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => const PaywallPage(),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    timerDiagnosticsAsync.when(
                      loading: () => const _LoadingCard(),
                      error: (error, _) => _ErrorCard(
                        title: l10n.tr('account_diagnostics_title'),
                        message: error.toString(),
                      ),
                      data: (samples) => _TimerDiagnosticsCard(
                        l10n: l10n,
                        samples: samples,
                        locale: Localizations.localeOf(context),
                        onClear: () async {
                          final service = await ref.read(
                            timerDiagnosticsServiceProvider.future,
                          );
                          await service.clearAccuracySamples();
                          ref.invalidate(timerAccuracySamplesProvider);
                        },
                        onShare: () async {
                          final service = await ref.read(
                            timerDiagnosticsServiceProvider.future,
                          );
                          final csv =
                              await service.exportAccuracySamplesAsCsv();
                          if (csv.trim().isEmpty ||
                              csv.trim() ==
                                  'recorded_at_utc,mode,segment_id,segment_label,skew_ms') {
                            if (!context.mounted) return;
                            _showAccountMessageSnackbar(
                              context,
                              l10n.tr('account_diagnostics_share_empty'),
                            );
                            return;
                          }
                          final dir = await getTemporaryDirectory();
                          final filename =
                              'life_app_timer_accuracy_${DateTime.now().millisecondsSinceEpoch}.csv';
                          final file = File(p.join(dir.path, filename));
                          await file.writeAsString(csv, flush: true);
                          await SharePlus.instance.share(
                            ShareParams(
                              files: [
                                XFile(
                                  file.path,
                                  mimeType: 'text/csv',
                                  name: 'timer_accuracy.csv',
                                ),
                              ],
                              subject: l10n.tr(
                                'account_diagnostics_share_subject',
                              ),
                              text: l10n.tr(
                                'account_diagnostics_share_body',
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    LocalDeletionCard(onConfirm: () async {
                      final policy = ref.read(onlineServicesPolicyProvider);
                      if (policy.requiresFirebase || policy.purchases) {
                        throw LocalDeletionUnavailable(
                            l10n.tr('local_delete_online_blocked'));
                      }
                      final lifecycle = LocalDataLifecycle.maybeOf(context);
                      if (lifecycle == null) {
                        throw LocalDeletionUnavailable(
                            l10n.tr('local_delete_restart_required'));
                      }
                      final container =
                          ProviderScope.containerOf(context, listen: false);
                      await lifecycle.requestDeletion(() async {
                        if (container.exists(timerControllerProvider)) {
                          await container
                              .read(timerControllerProvider.notifier)
                              .stopForLocalDeletion();
                        }
                      });
                    }),
                    const SizedBox(height: 16),
                    if (ref.watch(onlineServicesPolicyProvider).accounts)
                      _AccountDeletionSection(
                        l10n: l10n,
                        isProcessing: deletionState.isLoading,
                        requiresReauth:
                            deletionResult?.requiresReauthentication ?? false,
                        errorMessage: deletionState.maybeWhen(
                          error: (error, _) => error.toString(),
                          orElse: () => null,
                        ),
                        onDelete: () => _confirmAccountDeletion(context, ref),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmAccountDeletion(
    BuildContext context,
    WidgetRef ref,
  ) async {
    if (ref.read(accountDeletionControllerProvider).isLoading) {
      return;
    }
    final l10n = context.l10n;
    var acknowledged = false;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            final theme = Theme.of(context);
            return Dialog(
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
                      title: l10n.tr('dialog_delete_title'),
                      action: AppIconBadge(
                        icon: Icons.delete_outline,
                        size: 44,
                        iconSize: 20,
                        borderRadius: 14,
                        backgroundColor:
                            theme.colorScheme.errorContainer.withValues(
                          alpha: 0.7,
                        ),
                        foregroundColor: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppInfoBanner(
                      icon: Icons.warning_amber_rounded,
                      message: l10n.tr('dialog_delete_body'),
                      backgroundColor:
                          theme.colorScheme.errorContainer.withValues(
                        alpha: 0.55,
                      ),
                      foregroundColor: theme.colorScheme.onErrorContainer,
                    ),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: acknowledged,
                      onChanged: (value) => setState(() {
                        acknowledged = value ?? false;
                      }),
                      title: Text(l10n.tr('dialog_delete_checkbox')),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(false),
                            child: Text(l10n.tr('dialog_cancel')),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: acknowledged
                                ? () => Navigator.of(context).pop(true)
                                : null,
                            style: FilledButton.styleFrom(
                              backgroundColor:
                                  theme.colorScheme.error.withValues(
                                alpha: 0.9,
                              ),
                              foregroundColor: theme.colorScheme.onError,
                            ),
                            child: Text(l10n.tr('dialog_confirm_delete')),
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

    if (confirmed == true) {
      await ref
          .read(accountDeletionControllerProvider.notifier)
          .deleteAccount();
    }
  }

  Future<void> _showDataRetentionDisclosure(BuildContext context) async {
    AnalyticsService.logEvent('data_retention_view');
    final l10n = context.l10n;
    await _showAccountInfoSheet(
      context,
      title: l10n.tr('data_retention_heading'),
      icon: Icons.privacy_tip_outlined,
      sections: [
        l10n.tr('data_retention_local'),
        l10n.tr('data_retention_light_sync'),
        l10n.tr('data_retention_backup'),
        l10n.tr('data_retention_telemetry'),
      ],
      footer: l10n.tr('data_retention_footer'),
    );
  }

  Future<void> _showPrivacyPolicy(BuildContext context) async {
    AnalyticsService.logEvent('privacy_policy_view');
    final l10n = context.l10n;
    await _showAccountInfoSheet(
      context,
      title: l10n.tr('privacy_summary_heading'),
      icon: Icons.description_outlined,
      sections: [
        l10n.tr('privacy_summary_data'),
        l10n.tr('privacy_summary_telemetry'),
        l10n.tr('privacy_summary_backup'),
      ],
      footer: l10n.tr('privacy_summary_more'),
    );
  }

  void _showLicenses(BuildContext context) {
    AnalyticsService.logEvent('licenses_view');
    showLicensePage(
      context: context,
      applicationName: context.l10n.tr('app_title'),
      applicationVersion: '0.1.0',
      applicationLegalese: 'Third-party components © respective owners',
    );
  }
}

void _showAccountMessageSnackbar(BuildContext context, String message) {
  showAppMessageSnackBar(context, message);
}

Future<void> _showAccountInfoSheet(
  BuildContext context, {
  required String title,
  required IconData icon,
  required List<String> sections,
  required String footer,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.5,
        maxChildSize: 0.9,
        builder: (context, controller) {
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
                        color: theme.colorScheme.outline.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  AppSectionHeader(
                    title: title,
                    action: AppIconBadge(
                      icon: icon,
                      size: 44,
                      iconSize: 20,
                      borderRadius: 14,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...sections.map(
                    (section) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AppInfoBanner(
                        icon: Icons.check_circle_outline,
                        message: section,
                      ),
                    ),
                  ),
                  AppInfoBanner(
                    icon: Icons.info_outline,
                    message: footer,
                    backgroundColor:
                        theme.colorScheme.secondaryContainer.withValues(
                      alpha: 0.5,
                    ),
                    foregroundColor: theme.colorScheme.onSecondaryContainer,
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
