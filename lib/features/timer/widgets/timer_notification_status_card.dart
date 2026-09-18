import 'package:flutter/material.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/services/notification_schedule_status.dart';

class TimerNotificationStatusCard extends StatelessWidget {
  const TimerNotificationStatusCard(
      {super.key, required this.status, required this.isSleep});
  final TimerNotificationStatus status;
  final bool isSleep;

  @override
  Widget build(BuildContext context) {
    if (status == TimerNotificationStatus.notScheduled && !isSleep) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final message = l10n.tr('timer_notification_${status.name}');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(message),
          if (isSleep) ...[
            const SizedBox(height: 8),
            Text(l10n.tr('timer_notification_sleep_limit')),
          ],
        ]),
      ),
    );
  }
}
