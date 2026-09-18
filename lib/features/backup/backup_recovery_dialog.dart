import 'package:flutter/material.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/services/backup/backup_recovery_code.dart';

/// Passing a generated code creates a backup; null requests an existing code.
class BackupRecoveryDialog extends StatefulWidget {
  const BackupRecoveryDialog({super.key, this.generatedCode});
  final String? generatedCode;

  @override
  State<BackupRecoveryDialog> createState() => _BackupRecoveryDialogState();
}

class _BackupRecoveryDialogState extends State<BackupRecoveryDialog> {
  final _input = TextEditingController();
  bool _saved = false;
  bool _invalid = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _submit() {
    final code = _input.text;
    try {
      BackupRecoveryCode.parse(code);
      if (widget.generatedCode != null &&
          (!_saved ||
              BackupRecoveryCode.normalize(code) !=
                  BackupRecoveryCode.normalize(widget.generatedCode!))) {
        throw const FormatException();
      }
      Navigator.pop(context, widget.generatedCode ?? code);
    } on FormatException {
      setState(() => _invalid = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final creating = widget.generatedCode != null;
    return AlertDialog(
      title: Text(l10n.tr(creating
          ? 'backup_recovery_create_title'
          : 'backup_recovery_enter_title')),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.tr(creating
                  ? 'backup_recovery_save_help'
                  : 'backup_recovery_enter_help')),
              if (creating) ...[
                const SizedBox(height: 16),
                SelectableText(widget.generatedCode!,
                    key: const Key('backup-generated-code'),
                    style: const TextStyle(fontFamily: 'monospace')),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.tr('backup_recovery_saved')),
                  value: _saved,
                  onChanged: (value) => setState(() => _saved = value ?? false),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                key: const Key('backup-recovery-input'),
                controller: _input,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.visiblePassword,
                decoration: InputDecoration(
                  labelText: l10n.tr(creating
                      ? 'backup_recovery_confirm_label'
                      : 'backup_recovery_input_label'),
                  errorText: _invalid
                      ? l10n.tr(creating
                          ? 'backup_recovery_confirm_error'
                          : 'backup_recovery_invalid')
                      : null,
                ),
                onSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.tr('backup_restore_cancel')),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(l10n.tr(creating
              ? 'backup_recovery_create_button'
              : 'backup_recovery_open_button')),
        ),
      ],
    );
  }
}
