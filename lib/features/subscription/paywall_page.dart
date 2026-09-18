import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import 'package:life_app/core/subscriptions/revenuecat_keys.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/design/design_tokens.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/providers/online_services_policy.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/services/subscription/revenuecat_service.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';

class PaywallPage extends ConsumerWidget {
  const PaywallPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final revenueCatAsync = ref.watch(revenueCatControllerProvider);
    final variantAsync = ref.watch(paywallVariantProvider);
    final hasConfiguredKey = _hasPlatformKey();
    final supportsPurchases = isRevenueCatSupportedPlatform();
    final purchasesEnabled = ref.watch(onlineServicesPolicyProvider).purchases;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tr('paywall_title')),
        actions: [
          IconButton(
            tooltip: l10n.tr('paywall_restore_tooltip'),
            icon: const Icon(Icons.restore),
            onPressed: purchasesEnabled && supportsPurchases && hasConfiguredKey
                ? () async {
                    try {
                      await ref
                          .read(revenueCatControllerProvider.notifier)
                          .restorePurchases();
                      if (!context.mounted) {
                        return;
                      }
                      showAppMessageSnackBar(
                        context,
                        l10n.tr('paywall_restore_success'),
                      );
                    } catch (error) {
                      if (!context.mounted) {
                        return;
                      }
                      showAppMessageSnackBar(
                        context,
                        l10n.tr('paywall_restore_error', {
                          'error': '$error',
                        }),
                        backgroundColor:
                            Theme.of(context).colorScheme.errorContainer,
                        foregroundColor:
                            Theme.of(context).colorScheme.onErrorContainer,
                      );
                    }
                  }
                : null,
          ),
        ],
      ),
      body: AppPageFrame(
        maxWidth: 840,
        safeArea: false,
        child: !purchasesEnabled
            ? _PlaceholderMessage(message: l10n.tr('paywall_not_enabled'))
            : !supportsPurchases
                ? _PlaceholderMessage(
                    message: l10n.tr('paywall_unsupported_platform'),
                  )
                : !hasConfiguredKey
                    ? _PlaceholderMessage(
                        message: l10n.tr('paywall_missing_key_message'),
                      )
                    : revenueCatAsync.when(
                        data: (state) => variantAsync.when(
                          data: (variant) {
                            AnalyticsService.logEvent('paywall_view', {
                              'variant': variant.name,
                              'hasOfferings': state?.offerings.current != null,
                            });
                            if (state == null) {
                              return _PlaceholderMessage(
                                message: l10n.tr('paywall_info_unavailable'),
                              );
                            }
                            final packages =
                                state.offerings.current?.availablePackages ??
                                    [];
                            if (packages.isEmpty) {
                              return _PlaceholderMessage(
                                message: l10n.tr('paywall_no_products'),
                              );
                            }
                            return ListView(
                              padding: DesignSpacing.screenPadding,
                              children: [
                                _PaywallHeader(variant: variant),
                                const SizedBox(height: 16),
                                if (state.isPro) ...[
                                  GlassCard(
                                    padding: const EdgeInsets.all(20),
                                    child: Builder(
                                      builder: (context) {
                                        final theme = Theme.of(context);
                                        return Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            AppSectionHeader(
                                              title: l10n
                                                  .tr('paywall_active_title'),
                                              action: AppStatusBadge(
                                                label: _activeStatusLabel(l10n),
                                                icon: Icons.verified_rounded,
                                                backgroundColor: theme
                                                    .colorScheme
                                                    .primaryContainer,
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            AppInfoBanner(
                                              icon: Icons.shield_rounded,
                                              message: l10n.tr(
                                                'paywall_active_body',
                                              ),
                                              backgroundColor: theme
                                                  .colorScheme.primaryContainer,
                                              foregroundColor:
                                                  AppTheme.brandPrimary,
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                ...packages.map(
                                  (pkg) => Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: _PackageTile(
                                      package: pkg,
                                      variant: variant,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                          error: (error, _) => _PlaceholderMessage(
                            message: l10n.tr('paywall_error_message', {
                              'error': '$error',
                            }),
                          ),
                        ),
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (error, _) => _PlaceholderMessage(
                          message: l10n
                              .tr('paywall_fetch_error', {'error': '$error'}),
                        ),
                      ),
      ),
    );
  }
}

bool _hasPlatformKey() {
  if (kIsWeb) {
    return true;
  }
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
      return !RevenueCatKeys.androidKey.startsWith('REPLACE_WITH');
    case TargetPlatform.iOS:
      return !RevenueCatKeys.iosKey.startsWith('REPLACE_WITH');
    default:
      // Allow desktop previews without enforcing mobile keys.
      return true;
  }
}

class _PackageTile extends ConsumerWidget {
  const _PackageTile({required this.package, required this.variant});

  final Package package;
  final PaywallVariant variant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final loading = ref.watch(revenueCatControllerProvider).isLoading;
    final product = package.storeProduct;
    final benefits = _benefitsForVariant(variant, l10n);
    final theme = Theme.of(context);
    final textScaler = MediaQuery.textScalerOf(
      context,
    ).clamp(minScaleFactor: 1.0, maxScaleFactor: 1.6);
    final iconSize = math.min(20.0, textScaler.scale(16));
    final packageSemanticLabel = l10n.tr('paywall_package_semantics_label', {
      'product': product.title,
      'price': product.priceString,
    });
    final packageSemanticHint = l10n.tr('paywall_package_semantics_hint');

    return Semantics(
      container: true,
      label: packageSemanticLabel,
      hint: packageSemanticHint,
      child: GlassCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSectionHeader(
              title: product.title,
              subtitle: product.description,
              action: AppStatusBadge(
                label: product.priceString,
                icon: Icons.sell_outlined,
                backgroundColor: theme.colorScheme.primaryContainer,
              ),
            ),
            const SizedBox(height: 12),
            ListBody(
              children: benefits
                  .map(
                    (benefit) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.check_circle_rounded,
                              size: iconSize,
                              color: AppTheme.brandPrimary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(child: Text(benefit, softWrap: true)),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            Semantics(
              button: true,
              label: l10n.tr('paywall_purchase_semantics_label', {
                'product': product.title,
              }),
              hint: l10n.tr('paywall_purchase_semantics_hint', {
                'price': product.priceString,
              }),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: loading
                    ? null
                    : () async {
                        try {
                          await ref
                              .read(revenueCatControllerProvider.notifier)
                              .purchasePackage(package);
                          if (!context.mounted) {
                            return;
                          }
                          showAppMessageSnackBar(
                            context,
                            l10n.tr('paywall_purchase_success', {
                              'product': product.title,
                            }),
                          );
                          AnalyticsService.logEvent('paywall_purchase', {
                            'variant': variant.name,
                            'product': product.identifier,
                          });
                        } catch (error) {
                          if (!context.mounted) {
                            return;
                          }
                          showAppMessageSnackBar(
                            context,
                            l10n.tr('paywall_purchase_error', {
                              'error': '$error',
                            }),
                            backgroundColor:
                                Theme.of(context).colorScheme.errorContainer,
                            foregroundColor:
                                Theme.of(context).colorScheme.onErrorContainer,
                          );
                          AnalyticsService.logEvent(
                            'paywall_purchase_error',
                            {
                              'variant': variant.name,
                              'product': product.identifier,
                              'error': error.toString(),
                            },
                          );
                        }
                      },
                child: Text(
                  loading
                      ? l10n.tr('paywall_purchase_processing')
                      : l10n.tr('paywall_purchase_button'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaceholderMessage extends StatelessWidget {
  const _PlaceholderMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: DesignSpacing.screenPadding,
        child: GlassCard(
          padding: const EdgeInsets.all(24),
          child: AppInfoBanner(
            icon: Icons.info_outline_rounded,
            message: message,
          ),
        ),
      ),
    );
  }
}

class _PaywallHeader extends StatelessWidget {
  const _PaywallHeader({required this.variant});

  final PaywallVariant variant;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final benefits = _benefitsForVariant(variant, l10n);
    final title = switch (variant) {
      PaywallVariant.focusValue => l10n.tr('paywall_focus_title'),
      PaywallVariant.backupSecurity => l10n.tr('paywall_backup_title'),
    };
    final body = switch (variant) {
      PaywallVariant.focusValue => l10n.tr('paywall_focus_body'),
      PaywallVariant.backupSecurity => l10n.tr('paywall_backup_body'),
    };
    final heroIcon = switch (variant) {
      PaywallVariant.focusValue => Icons.psychology_rounded,
      PaywallVariant.backupSecurity => Icons.cloud_done_rounded,
    };

    return GlassCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIconBadge(
            icon: heroIcon,
            size: 52,
            iconSize: 24,
            borderRadius: 18,
          ),
          const SizedBox(height: 16),
          AppSectionHeader(
            title: title,
            subtitle: body,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: benefits
                .map(
                  (benefit) => AppStatusBadge(
                    label: benefit,
                    tone: AppStatusBadgeTone.neutral,
                  ),
                )
                .toList(growable: false),
          ),
        ],
      ),
    );
  }
}

String _activeStatusLabel(AppLocalizations l10n) {
  return l10n.tr('tooltip_premium_active');
}

List<String> _benefitsForVariant(
  PaywallVariant variant,
  AppLocalizations l10n,
) {
  switch (variant) {
    case PaywallVariant.focusValue:
      return [
        l10n.tr('paywall_focus_benefit_1'),
        l10n.tr('paywall_focus_benefit_2'),
        l10n.tr('paywall_focus_benefit_3'),
      ];
    case PaywallVariant.backupSecurity:
      return [
        l10n.tr('paywall_backup_benefit_1'),
        l10n.tr('paywall_backup_benefit_2'),
        l10n.tr('paywall_backup_benefit_3'),
      ];
  }
}
