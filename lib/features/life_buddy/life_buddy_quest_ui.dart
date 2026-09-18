import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/l10n/app_localizations.dart';

class QuestStatusUiState {
  const QuestStatusUiState({
    this.message,
    this.showSpinner = false,
    this.showRetry = false,
  });

  final String? message;
  final bool showSpinner;
  final bool showRetry;
}

QuestStatusUiState describeQuestStatus(
  AsyncValue<bool> questStatus,
  AppLocalizations l10n,
) {
  return questStatus.when<QuestStatusUiState>(
    data: (value) => value
        ? const QuestStatusUiState()
        : QuestStatusUiState(
            message: l10n.tr('lifebuddy_quest_already_claimed')),
    loading: () => QuestStatusUiState(
      message: l10n.tr('lifebuddy_quest_status_checking'),
      showSpinner: true,
    ),
    error: (error, stackTrace) => QuestStatusUiState(
      message: l10n.tr('lifebuddy_quest_status_error'),
      showRetry: true,
    ),
  );
}

class QuestStatusMessage extends StatelessWidget {
  const QuestStatusMessage({
    super.key,
    required this.message,
    this.showSpinner = false,
    this.onRetry,
  });

  final String message;
  final bool showSpinner;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (showSpinner)
              const SizedBox(
                height: 16,
                width: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            if (showSpinner) const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.textTheme.bodySmall?.color?.withValues(
                    alpha: 0.7,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (onRetry != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(l10n.tr('lifebuddy_reload')),
            ),
          ),
      ],
    );
  }
}

class QuestClaimButton extends StatelessWidget {
  const QuestClaimButton({
    super.key,
    required this.isClaiming,
    required this.isLoadingStatus,
    required this.canClaim,
    required this.onClaim,
  });

  final bool isClaiming;
  final bool isLoadingStatus;
  final bool canClaim;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final disabled = isClaiming || isLoadingStatus || !canClaim;
    final l10n = context.l10n;
    Widget child;
    if (isClaiming) {
      child = const SizedBox(
        height: 18,
        width: 18,
        child: CircularProgressIndicator(strokeWidth: 2.2),
      );
    } else if (isLoadingStatus) {
      child = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            height: 16,
            width: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 8),
          Text(l10n.tr('lifebuddy_quest_loading_short')),
        ],
      );
    } else {
      child = Text(l10n.tr('lifebuddy_quest_claim_button'));
    }
    return FilledButton.tonal(
      onPressed: disabled ? null : onClaim,
      child: child,
    );
  }
}
