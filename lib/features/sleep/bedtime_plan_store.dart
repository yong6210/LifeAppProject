import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/features/sleep/bedtime_plan.dart';

class BedtimePlanStore {
  BedtimePlanStore({Future<SharedPreferences> Function()? preferences})
      : _preferences = preferences ?? SharedPreferences.getInstance;
  static const storageKey = 'bedtime_plan_v1';
  final Future<SharedPreferences> Function() _preferences;

  Future<BedtimePlan?> load() async {
    final raw = (await _preferences()).getString(storageKey);
    if (raw == null) return null;
    return BedtimePlan.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> save(BedtimePlan plan) async {
    if (!await (await _preferences())
        .setString(storageKey, jsonEncode(plan.toJson()))) {
      throw StateError('Bedtime plan was not saved');
    }
  }

  Future<void> clear() async {
    if (!await (await _preferences()).remove(storageKey)) {
      throw StateError('Bedtime plan was not removed');
    }
  }
}

final bedtimePlanStoreProvider = Provider((ref) => BedtimePlanStore());
final bedtimePlanProvider =
    FutureProvider((ref) => ref.watch(bedtimePlanStoreProvider).load());

/// Refresh time-dependent labels while visible and immediately on app resume.
final dayClockProvider = StreamProvider.autoDispose<DateTime>((ref) async* {
  final observer = _DayClockObserver(ref.invalidateSelf);
  WidgetsBinding.instance.addObserver(observer);
  ref.onDispose(() => WidgetsBinding.instance.removeObserver(observer));
  yield DateTime.now();
  yield* Stream.periodic(const Duration(seconds: 30), (_) => DateTime.now());
});

class _DayClockObserver extends WidgetsBindingObserver {
  _DayClockObserver(this.refresh);
  final VoidCallback refresh;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }
}
