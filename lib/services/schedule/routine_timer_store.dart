import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/services/schedule/schedule_models.dart';

/// A routine timer that was started and not yet finished or closed. Saved
/// so it survives the app being closed or killed.
class SavedRoutineTimer {
  const SavedRoutineTimer({
    required this.routineId,
    required this.day,
    this.endAt,
    this.remaining,
  }) : assert(endAt != null || remaining != null);

  const SavedRoutineTimer.running({
    required this.routineId,
    required this.day,
    required DateTime this.endAt,
  }) : remaining = null;

  const SavedRoutineTimer.paused({
    required this.routineId,
    required this.day,
    required Duration this.remaining,
  }) : endAt = null;

  final String routineId;

  /// The day the routine is checked for when the timer ends.
  final DateTime day;

  /// When a running timer ends. Null while paused.
  final DateTime? endAt;

  /// Time left on a paused timer. Null while running.
  final Duration? remaining;

  bool get isRunning => endAt != null;

  /// Time left at [now], never below zero.
  Duration leftAt(DateTime now) {
    final end = endAt;
    if (end == null) return remaining ?? Duration.zero;
    final left = end.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  /// A running timer whose end time has passed.
  bool isFinishedAt(DateTime now) => isRunning && !endAt!.isAfter(now);

  bool isFor(String id, DateTime forDay) =>
      routineId == id &&
      day.year == forDay.year &&
      day.month == forDay.month &&
      day.day == forDay.day;

  Map<String, Object?> toJson() => {
    'routineId': routineId,
    'day': scheduleDateKey(day),
    if (endAt != null) 'endAt': endAt!.toUtc().toIso8601String(),
    if (remaining != null) 'remainingMs': remaining!.inMilliseconds,
  };

  /// Null when [json] is not a complete saved timer.
  static SavedRoutineTimer? fromJson(Map<String, Object?> json) {
    final id = json['routineId'];
    final dayRaw = json['day'];
    if (id is! String || id.isEmpty || dayRaw is! String) return null;
    final day = DateTime.tryParse(dayRaw);
    if (day == null) return null;
    final endRaw = json['endAt'];
    final endAt = endRaw is String
        ? DateTime.tryParse(endRaw)?.toLocal()
        : null;
    final ms = json['remainingMs'];
    final remaining = ms is int && ms >= 0 ? Duration(milliseconds: ms) : null;
    if (endAt == null && remaining == null) return null;
    return SavedRoutineTimer(
      routineId: id,
      day: DateTime(day.year, day.month, day.day),
      endAt: endAt,
      remaining: endAt == null ? remaining : null,
    );
  }
}

/// Keeps at most one [SavedRoutineTimer] in shared preferences.
class RoutineTimerStore {
  const RoutineTimerStore();

  static const key = 'routine_timer_active_v1';

  Future<SavedRoutineTimer?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return SavedRoutineTimer.fromJson(Map<String, Object?>.from(decoded));
    } catch (_) {
      return null;
    }
  }

  Future<void> save(SavedRoutineTimer timer) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(timer.toJson()));
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }
}
