import 'package:flutter/material.dart';
import 'package:life_app/features/next_action/study_action_page.dart';
import 'package:life_app/l10n/app_localizations.dart';

class StudyFlowEntry extends StatelessWidget {
  const StudyFlowEntry({super.key, this.filled = false});
  final bool filled;
  @override
  Widget build(BuildContext context) {
    void open() => Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => const StudyActionPage()));
    if (filled) {
      return FilledButton.icon(
        key: const Key('home-next-study-action'),
        icon: const Icon(Icons.edit_calendar_outlined),
        label: Text(context.l10n.tr('next_action_home_entry')),
        onPressed: open,
      );
    }
    return OutlinedButton.icon(
      key: const Key('home-next-study-action'),
      icon: const Icon(Icons.edit_calendar_outlined),
      label: Text(context.l10n.tr('next_action_home_entry')),
      onPressed: open,
    );
  }
}
