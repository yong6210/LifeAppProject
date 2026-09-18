import 'package:flutter/material.dart';
import 'package:life_app/features/life_buddy/life_buddy_models.dart';
import 'package:life_app/features/life_buddy/life_buddy_ui_helpers.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/l10n/app_localizations.dart';

/// Uses the existing companion's neutral face. A report never changes mood,
/// experience, or rewards, and no animation is required to read the response.
class FocusBuddyReply extends StatelessWidget {
  const FocusBuddyReply({super.key, required this.outcome});
  final StudyOutcome? outcome;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final details = describeMood(LifeBuddyMood.steady, Theme.of(context), l10n);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ExcludeSemantics(
          child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: details.color.withValues(alpha: 0.15)),
        child: Text(details.emoji, style: const TextStyle(fontSize: 28)),
      )),
      const SizedBox(width: 12),
      Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l10n.tr('focus_result_buddy_name'),
            style: Theme.of(context).textTheme.labelLarge),
        Text(l10n.tr('focus_result_buddy_${outcome?.name ?? 'pending'}')),
      ])),
    ]);
  }
}
