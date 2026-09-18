import 'package:flutter/material.dart';
import 'package:life_app/l10n/app_localizations.dart';

class LocalDeletionUnavailable implements Exception {
  const LocalDeletionUnavailable(this.message);
  final String message;
}

class LocalDeletionCard extends StatefulWidget {
  const LocalDeletionCard({super.key, required this.onConfirm});
  final Future<void> Function() onConfirm;
  @override
  State<LocalDeletionCard> createState() => _LocalDeletionCardState();
}

class _LocalDeletionCardState extends State<LocalDeletionCard> {
  bool _busy = false;
  String? _error;

  Future<void> _confirm() async {
    if (_busy) return;
    final l10n = context.l10n;
    var accepted = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, update) {
        return AlertDialog(
          title: Text(l10n.tr('local_delete_title')),
          content: SingleChildScrollView(
              child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.tr('local_delete_scope')),
              const SizedBox(height: 12),
              Text(l10n.tr('local_delete_exclusions')),
              CheckboxListTile(
                value: accepted,
                onChanged: (value) => update(() => accepted = value ?? false),
                title: Text(l10n.tr('local_delete_acknowledge')),
              ),
            ],
          )),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l10n.tr('backup_restore_cancel'))),
            FilledButton(
              key: const Key('confirm-local-deletion'),
              onPressed: accepted ? () => Navigator.pop(context, true) : null,
              child: Text(l10n.tr('local_delete_request')),
            ),
          ],
        );
      }),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onConfirm();
    } catch (error) {
      if (mounted) {
        setState(() => _error = error is LocalDeletionUnavailable
            ? error.message
            : l10n.tr('local_delete_request_failed'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.tr('local_delete_title'),
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(l10n.tr('local_delete_summary')),
                if (_error != null)
                  Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                const SizedBox(height: 12),
                OutlinedButton(
                  key: const Key('open-local-deletion'),
                  onPressed: _busy ? null : _confirm,
                  child: Text(l10n.tr(
                      _busy ? 'local_delete_working' : 'local_delete_review')),
                ),
              ],
            )));
  }
}
