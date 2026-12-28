import 'package:flutter/material.dart';

import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/services/backup/backup_service.dart';

/// Asks for an optional passphrase before a backup.
///
/// Returns null when the person cancels, an empty string to back up without
/// a passphrase (this phone only), or the passphrase.
Future<String?> askBackupPassphrase(BuildContext context) {
  final l10n = context.l10n;
  final controller = TextEditingController();
  final confirmController = TextEditingController();
  String? error;
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) => AlertDialog(
        title: Text(l10n.tr('backup_passphrase_title')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.tr('backup_passphrase_message')),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              obscureText: true,
              decoration: InputDecoration(
                labelText: l10n.tr('backup_passphrase_hint'),
              ),
            ),
            TextField(
              controller: confirmController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: l10n.tr('backup_passphrase_confirm_hint'),
                errorText: error,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, ''),
            child: Text(l10n.tr('backup_passphrase_skip')),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text;
              if (value.length < 8) {
                setState(() => error = l10n.tr('backup_passphrase_too_short'));
                return;
              }
              if (value != confirmController.text) {
                setState(() => error = l10n.tr('backup_passphrase_mismatch'));
                return;
              }
              Navigator.pop(dialogContext, value);
            },
            child: Text(l10n.tr('backup_passphrase_use')),
          ),
        ],
      ),
    ),
  );
}

/// Asks for the passphrase of a protected backup. Returns null on cancel.
Future<String?> askRestorePassphrase(BuildContext context) {
  final l10n = context.l10n;
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.tr('backup_restore_passphrase_title')),
      content: TextField(
        controller: controller,
        obscureText: true,
        autofocus: true,
        decoration: InputDecoration(
          labelText: l10n.tr('backup_passphrase_hint'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(
            MaterialLocalizations.of(dialogContext).cancelButtonLabel,
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, controller.text),
          child: Text(l10n.tr('backup_action_restore')),
        ),
      ],
    ),
  );
}

/// Message for a failed backup or restore.
String backupErrorText(AppLocalizations l10n, Object error) {
  if (error is BackupKeyMismatch) {
    return error.usedPassphrase
        ? l10n.tr('backup_error_wrong_passphrase')
        : l10n.tr('backup_error_other_device');
  }
  return l10n.tr('backup_error_message', {'error': error.toString()});
}
