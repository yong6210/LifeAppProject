/// This describes local timer notifications, not an OS wake-up alarm.
enum TimerNotificationStatus {
  notScheduled,
  checking,
  scheduled,
  permissionRequired,
  failed
}

class NotificationScheduleException implements Exception {
  const NotificationScheduleException(this.reason,
      {this.permissionRequired = false});
  final String reason;
  final bool permissionRequired;
  @override
  String toString() => 'NotificationScheduleException: $reason';
}
