import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/features/workout/workout_report.dart';

class WorkoutReportConflict implements Exception {}

class WorkoutReportStore {
  WorkoutReportStore(
      {Future<SharedPreferences> Function()? preferences,
      DateTime Function()? now})
      : _preferences = preferences ?? SharedPreferences.getInstance,
        _now = now ?? DateTime.now;
  static const storageKey = 'workout_reports_v1';
  final Future<SharedPreferences> Function() _preferences;
  final DateTime Function() _now;
  Future<void> _writes = Future.value();

  Future<List<WorkoutReport>> load() async => (await _read()).entries;

  Future<({int revision, List<WorkoutReport> entries})> _read() async {
    final prefs = await _preferences();
    // Legacy prefs updates its cache before native persistence succeeds.
    // Read persisted state so a failed write remains retryable.
    await prefs.reload();
    final raw = prefs.getString(storageKey);
    if (raw == null) return (revision: 0, entries: <WorkoutReport>[]);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    if (json['version'] != 1) {
      throw const FormatException('Unknown workout reports');
    }
    final entries = (json['entries'] as List)
        .map((value) => WorkoutReport.fromJson(value as Map<String, dynamic>))
        .toList();
    if (entries.map((entry) => entry.id).toSet().length != entries.length) {
      throw const FormatException('Duplicate workout report IDs');
    }
    final revision = json['revision'] as int;
    if (revision < 0 || entries.any((entry) => entry.revision > revision)) {
      throw const FormatException('Invalid entry revision');
    }
    entries.sort((a, b) => b.activityAt.compareTo(a.activityAt));
    return (revision: revision, entries: entries);
  }

  Future<T> _write<T>(Future<T> Function() action) {
    final result = _writes.then((_) => action());
    _writes = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  Future<WorkoutReport> save(WorkoutReport entry,
          {required int expectedRevision}) =>
      _write(() async {
        final error = entry.validateAt(_now());
        if (error != null) throw FormatException(error);
        final document = await _read(); // Never replace unreadable history.
        final entries = document.entries;
        final index = entries.indexWhere((value) => value.id == entry.id);
        final revision = index < 0 ? 0 : entries[index].revision;
        if (revision != expectedRevision) throw WorkoutReportConflict();
        final saved = entry.withRevision(document.revision + 1);
        if (index < 0) {
          entries.add(saved);
        } else {
          entries[index] = saved;
        }
        await _persist(entries, document.revision + 1);
        return saved;
      });

  Future<void> delete(WorkoutReport entry) => _write(() async {
        final document = await _read();
        final entries = document.entries;
        final index = entries.indexWhere((value) => value.id == entry.id);
        if (index < 0) return;
        if (entries[index].revision != entry.revision) {
          throw WorkoutReportConflict();
        }
        entries.removeAt(index);
        await _persist(entries, document.revision + 1);
      });

  Future<void> _persist(List<WorkoutReport> entries, int revision) async {
    if (!await (await _preferences()).setString(
        storageKey,
        jsonEncode({
          'version': 1,
          'revision': revision,
          'entries': entries.map((value) => value.toJson()).toList(),
        }))) {
      throw StateError('Could not save workout reports');
    }
  }
}

final workoutReportStoreProvider = Provider((ref) => WorkoutReportStore());
final workoutReportsProvider =
    FutureProvider((ref) => ref.watch(workoutReportStoreProvider).load());
