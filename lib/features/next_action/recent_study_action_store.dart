import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/features/next_action/study_action.dart';

class RecentStudyActionStore {
  RecentStudyActionStore({Future<SharedPreferences> Function()? preferences})
      : _preferences = preferences ?? SharedPreferences.getInstance;

  static const storageKey = 'next_action_recent_study_v1';
  final Future<SharedPreferences> Function() _preferences;

  Future<RecentStudyAction?> load() async {
    final raw = (await _preferences()).getString(storageKey);
    if (raw == null) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid recent study data');
    }
    return RecentStudyAction.fromJson(decoded);
  }

  Future<void> save(RecentStudyAction action) async {
    final json = action.toJson();
    RecentStudyAction.fromJson(
        json); // Validate before replacing existing data.
    if (!await (await _preferences()).setString(storageKey, jsonEncode(json))) {
      throw StateError('Could not save recent study action');
    }
  }

  Future<void> clear() async {
    if (!await (await _preferences()).remove(storageKey)) {
      throw StateError('Could not clear recent study action');
    }
  }
}

final recentStudyActionStoreProvider = Provider<RecentStudyActionStore>(
  (ref) => RecentStudyActionStore(),
);
final recentStudyActionProvider = FutureProvider<RecentStudyAction?>(
  (ref) => ref.watch(recentStudyActionStoreProvider).load(),
);
