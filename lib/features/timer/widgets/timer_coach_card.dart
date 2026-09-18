import 'package:flutter/material.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/product_primitives.dart';

enum CoachAction { backup, startFocus, openWorkoutNavigator, viewStats, none }

class CoachNudge {
  CoachNudge({
    required this.title,
    required this.message,
    required this.icon,
    required this.action,
    this.actionLabel,
  });

  final String title;
  final String message;
  final IconData icon;
  final CoachAction action;
  final String? actionLabel;

  bool get hasAction => action != CoachAction.none;
}

class TimerCoachCard extends StatelessWidget {
  const TimerCoachCard(
      {super.key, required this.nudge, required this.onAction});

  final CoachNudge nudge;
  final ValueChanged<CoachAction> onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIconBadge(
                icon: nudge.icon,
                size: 40,
                iconSize: 20,
                borderRadius: 999,
                backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                foregroundColor: theme.colorScheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nudge.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(nudge.message, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
          if (nudge.hasAction && nudge.actionLabel != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: () => onAction(nudge.action),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: Text(nudge.actionLabel!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
