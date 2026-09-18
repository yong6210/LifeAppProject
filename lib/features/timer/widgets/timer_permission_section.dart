import 'package:flutter/material.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/product_primitives.dart';

class TimerPermissionActionItem {
  const TimerPermissionActionItem({
    required this.icon,
    required this.title,
    required this.message,
    required this.onPressed,
    required this.actionLabel,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onPressed;
  final String actionLabel;
}

class TimerPermissionSection extends StatelessWidget {
  const TimerPermissionSection({super.key, required this.items});

  final List<TimerPermissionActionItem> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: items
          .map(
            (item) => _TimerPermissionTile(
              icon: item.icon,
              title: item.title,
              message: item.message,
              onPressed: item.onPressed,
              actionLabel: item.actionLabel,
            ),
          )
          .toList(),
    );
  }
}

class _TimerPermissionTile extends StatelessWidget {
  const _TimerPermissionTile({
    required this.icon,
    required this.title,
    required this.message,
    required this.onPressed,
    required this.actionLabel,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onPressed;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIconBadge(
                icon: icon,
                size: 32,
                iconSize: 16,
                borderRadius: 999,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(message, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onPressed,
              icon: const Icon(Icons.settings),
              label: Text(actionLabel),
            ),
          ),
        ],
      ),
    );
  }
}
