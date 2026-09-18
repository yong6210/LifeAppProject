import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/community/community_challenge_actions.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/community_challenges_provider.dart';
import 'package:life_app/widgets/glass_card.dart';

Future<void> showCommunityJoinSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const CommunityJoinSheet(),
  );
}

class CommunityJoinSheet extends ConsumerStatefulWidget {
  const CommunityJoinSheet({super.key});

  @override
  ConsumerState<CommunityJoinSheet> createState() => _CommunityJoinSheetState();
}

class _CommunityJoinSheetState extends ConsumerState<CommunityJoinSheet> {
  final TextEditingController _codeController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final insets = MediaQuery.of(context).viewInsets;
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 24, 16, insets.bottom + 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: GlassCard(
              borderRadius: 28,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.outline.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.group_add_rounded,
                      color: AppTheme.brandPrimary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.tr('community_join_title'),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.tr('community_join_description'),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: l10n.tr('community_join_placeholder'),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _isLoading ? null : _joinByInviteCode,
                      child: _isLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(l10n.tr('community_join_submit')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _joinByInviteCode() async {
    setState(() => _isLoading = true);

    final success = await runCommunityAction<bool>(
      context: context,
      action: () {
        return ref
            .read(communityChallengesProvider.notifier)
            .joinByInviteCode(_codeController.text);
      },
    );

    if (!mounted) {
      return;
    }
    setState(() => _isLoading = false);

    if (success == null) {
      return;
    }

    final l10n = context.l10n;
    if (success) {
      Navigator.of(context).pop();
      showCommunityMessageSnackbar(
        context,
        l10n.tr('community_join_success'),
      );
      return;
    }

    showCommunityMessageSnackbar(
      context,
      l10n.tr('community_join_error'),
    );
  }
}
