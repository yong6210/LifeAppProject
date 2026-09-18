import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'package:life_app/l10n/l10n_loader.dart';
import 'package:life_app/services/account/local_deletion_marker.dart';
import 'package:life_app/services/notification_service.dart';

const _timerWorkUniqueName = 'life_app_timer_guard';
const _timerWorkTaskName = 'timer_guard_task';
const _prefsTimerStateKey = 'timer_state_v2';

/// Background guard that re-asserts timer notifications when the app has been
/// in the background for an extended period. Only used on Android.
class TimerWorkmanagerGuard {
  TimerWorkmanagerGuard._();

  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized || !Platform.isAndroid) return;
    await Workmanager().initialize(_callbackDispatcher);
    _initialized = true;
  }

  /// Schedules a periodic single-shot work request that re-queues itself until
  /// the timer completes. Min delay follows WorkManager constraints (15 min).
  static Future<void> scheduleGuard() async {
    if (!Platform.isAndroid || !_initialized) return;
    await Workmanager().cancelByUniqueName(_timerWorkUniqueName);
    if (await LocalDeletionMarker().isPending()) return;
    await Workmanager().registerOneOffTask(
      _timerWorkUniqueName,
      _timerWorkTaskName,
      initialDelay: const Duration(minutes: 15),
      backoffPolicy: BackoffPolicy.linear,
      backoffPolicyDelay: const Duration(minutes: 15),
    );
  }

  static Future<void> cancelGuard() async {
    if (!Platform.isAndroid || !_initialized) return;
    await Workmanager().cancelByUniqueName(_timerWorkUniqueName);
  }
}

// Legacy snapshots do not have a trustworthy deadline. The foreground restores
// them paused; the background guard must not invent a notification time either.
DateTime? timerGuardDeadline(Map<String, dynamic> state) {
  if (state['isRunning'] != true) return null;
  final value = state['segmentEndAt'];
  return value is String ? DateTime.tryParse(value) : null;
}

// Only repair IDs explicitly persisted by the new scheduler. Old snapshots
// cannot distinguish a gentle prompt from the final notification.
int? timerGuardNotificationId(Map<String, dynamic> state) {
  final id = state['notificationRepairId'];
  final index = state['currentIndex'];
  final segments = state['segments'];
  if (id is! int ||
      index is! int ||
      segments is! List ||
      index < 0 ||
      index >= segments.length) {
    return null;
  }
  final base = 4200 + index * 10;
  return id == base || id == base + 3 ? id : null;
}

@pragma('vm:entry-point')
void _callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    if (await LocalDeletionMarker().isPending()) return true;
    await NotificationService.init();
    final l10n = await loadAppLocalizations();

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsTimerStateKey);
    if (raw == null) {
      return Future.value(true);
    }
    Map<String, dynamic>? state;
    try {
      state = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      state = null;
    }
    if (state == null) {
      await Workmanager().cancelByUniqueName(_timerWorkUniqueName);
      return Future.value(true);
    }
    final isRunning = state['isRunning'] as bool? ?? false;
    if (!isRunning) {
      await Workmanager().cancelByUniqueName(_timerWorkUniqueName);
      return Future.value(true);
    }

    String segmentLabel = l10n.tr('foreground_notification_default_segment');
    final segmentsRaw = state['segments'];
    if (segmentsRaw is List) {
      final idx = (state['currentIndex'] as num?)?.toInt() ?? 0;
      if (idx >= 0 && idx < segmentsRaw.length) {
        final entry = segmentsRaw[idx];
        if (entry is Map) {
          segmentLabel = (entry['label'] ?? segmentLabel).toString();
        }
      }
    }
    final now = DateTime.now();
    final segmentEnd = timerGuardDeadline(state);

    final notificationId = timerGuardNotificationId(state);
    if (segmentEnd != null &&
        segmentEnd.isAfter(now) &&
        notificationId != null) {
      try {
        if (await LocalDeletionMarker().isPending()) return true;
        await NotificationService.repairTimerNotification(
          id: notificationId,
          title: l10n.tr('notification_timer_generic_title'),
          body: l10n.tr('notification_timer_segment_body', {
            'segment': segmentLabel,
          }),
          scheduledAt: segmentEnd,
        );
      } catch (_) {
        // Permission can be revoked while away. Foreground rechecks and shows
        // the failure; background work never requests permission or retries forever.
        await Workmanager().cancelByUniqueName(_timerWorkUniqueName);
        return true;
      }
      // Re-schedule guard to check again after the minimum window.
      await Workmanager().cancelByUniqueName(_timerWorkUniqueName);
      if (await LocalDeletionMarker().isPending()) return true;
      await Workmanager().registerOneOffTask(
        _timerWorkUniqueName,
        _timerWorkTaskName,
        initialDelay: const Duration(minutes: 15),
        backoffPolicy: BackoffPolicy.linear,
        backoffPolicyDelay: const Duration(minutes: 15),
      );
    } else {
      await Workmanager().cancelByUniqueName(_timerWorkUniqueName);
    }

    return Future.value(true);
  });
}
