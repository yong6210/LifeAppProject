import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/design/life_widgets.dart';
import 'package:life_app/features/backup/backup_passphrase_dialogs.dart';
import 'package:life_app/features/me/me_page.dart';
import 'package:life_app/features/routines/routine_labels.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/backup_providers.dart';
import 'package:life_app/providers/settings_providers.dart';

/// Backup screen in the new design: how the backup password works, what
/// goes into a backup, and the backup and restore buttons.
class LifeBackupPage extends ConsumerWidget {
  const LifeBackupPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final settings = ref.watch(settingsFutureProvider).asData?.value;
    final busy = ref.watch(backupControllerProvider).isLoading;
    final lastBackup = settings?.lastBackupAt;
    final history = [...?settings?.backupHistory]
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        title: Text(l10n.tr('life_tab_me')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          LifeSpace.screen,
          LifeSpace.sm,
          LifeSpace.screen,
          LifeSpace.xxl * 2,
        ),
        children: [
          LifeScreenHeader(
            overline: lastBackup == null
                ? l10n.tr('life_backup_never')
                : l10n.tr('life_backup_last_on', {
                    'date': monthDayText(l10n, lastBackup.toLocal()),
                  }),
            title: l10n.tr('life_backup_title'),
          ),
          LifeList(
            children: [
              LifeSettingsRow(
                label: l10n.tr('life_backup_password'),
                hint: l10n.tr('life_backup_password_hint'),
              ),
              LifeSettingsRow(
                label: l10n.tr('life_backup_where'),
                hint: l10n.tr('life_backup_where_hint'),
              ),
            ],
          ),
          LifeSectionLabel(l10n.tr('life_backup_included')),
          LifeList(
            children: [
              for (final key in const [
                'life_backup_item_routines',
                'life_backup_item_todos',
                'life_backup_item_journal',
                'life_backup_item_settings',
              ])
                LifeSettingsRow(
                  label: l10n.tr(key),
                  trailing: Icon(Icons.check_rounded, color: c.primary),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              l10n.tr('life_backup_not_included'),
              style: TextStyle(fontSize: LifeText.caption, color: c.mute),
            ),
          ),
          const SizedBox(height: LifeSpace.xl),
          LifeButtonRow(
            children: [
              LifeSecondaryButton(
                label: l10n.tr('life_backup_restore'),
                onPressed: busy ? null : () => _restore(context, ref),
              ),
              FilledButton(
                onPressed: busy ? null : () => backUpNow(context, ref),
                child: Text(l10n.tr('life_backup_now')),
              ),
            ],
          ),
          if (busy)
            const Padding(
              padding: EdgeInsets.only(top: LifeSpace.lg),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (history.isNotEmpty) ...[
            LifeSectionLabel(l10n.tr('life_backup_history')),
            LifeList(
              children: [
                for (final item in history.take(5))
                  LifeSettingsRow(
                    label: monthDayText(l10n, item.timestamp.toLocal()),
                    hint: item.action == 'restore'
                        ? l10n.tr('life_backup_history_restore')
                        : l10n.tr('life_backup_history_backup'),
                    value: item.status == 'success'
                        ? l10n.tr('life_backup_history_ok')
                        : l10n.tr('life_backup_history_failed'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    await ref
        .read(backupControllerProvider.notifier)
        .performRestore(askPassphrase: () => askRestorePassphrase(context));
    if (!context.mounted) return;
    final state = ref.read(backupControllerProvider);
    if (state.hasError) {
      showLifeToast(context, backupErrorText(l10n, state.error!));
    }
  }
}
