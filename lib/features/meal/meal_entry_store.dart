import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/features/meal/meal_entry.dart';

class MealEntryConflict implements Exception {}

class MealEntryStore {
  MealEntryStore(
      {Future<SharedPreferences> Function()? preferences,
      DateTime Function()? now})
      : _preferences = preferences ?? SharedPreferences.getInstance,
        _now = now ?? DateTime.now;
  static const storageKey = 'meal_entries_v1';
  final Future<SharedPreferences> Function() _preferences;
  final DateTime Function() _now;
  Future<void> _writes = Future.value();

  Future<List<MealEntry>> load() async => (await _read()).entries;

  Future<({int revision, List<MealEntry> entries})> _read() async {
    final prefs = await _preferences();
    // Legacy prefs updates its cache before native persistence succeeds.
    // Read persisted state so a failed write remains retryable.
    await prefs.reload();
    final raw = prefs.getString(storageKey);
    if (raw == null) return (revision: 0, entries: <MealEntry>[]);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    if (json['version'] != 1) {
      throw const FormatException('Unknown meal entries');
    }
    final entries = (json['entries'] as List)
        .map((value) => MealEntry.fromJson(value as Map<String, dynamic>))
        .toList();
    if (entries.map((entry) => entry.id).toSet().length != entries.length) {
      throw const FormatException('Duplicate meal IDs');
    }
    final revision = json['revision'] as int;
    if (revision < 0 || entries.any((entry) => entry.revision > revision)) {
      throw const FormatException('Invalid entry revision');
    }
    entries.sort((a, b) => b.eatenAt.compareTo(a.eatenAt));
    return (revision: revision, entries: entries);
  }

  Future<T> _write<T>(Future<T> Function() action) {
    final result = _writes.then((_) => action());
    _writes = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  Future<MealEntry> save(MealEntry entry, {required int expectedRevision}) =>
      _write(() async {
        final error = entry.validateAt(_now());
        if (error != null) throw FormatException(error);
        final document = await _read(); // Never replace unreadable history.
        final entries = document.entries;
        final index = entries.indexWhere((value) => value.id == entry.id);
        final revision = index < 0 ? 0 : entries[index].revision;
        if (revision != expectedRevision) throw MealEntryConflict();
        final saved = entry.withRevision(document.revision + 1);
        if (index < 0) {
          entries.add(saved);
        } else {
          entries[index] = saved;
        }
        await _persist(entries, document.revision + 1);
        return saved;
      });

  Future<void> delete(MealEntry entry) => _write(() async {
        final document = await _read();
        final entries = document.entries;
        final index = entries.indexWhere((value) => value.id == entry.id);
        if (index < 0) return;
        if (entries[index].revision != entry.revision) {
          throw MealEntryConflict();
        }
        entries.removeAt(index);
        await _persist(entries, document.revision + 1);
      });

  Future<void> _persist(List<MealEntry> entries, int revision) async {
    if (!await (await _preferences()).setString(
        storageKey,
        jsonEncode({
          'version': 1,
          'revision': revision,
          'entries': entries.map((value) => value.toJson()).toList(),
        }))) {
      throw StateError('Could not save meal entries');
    }
  }
}

final mealEntryStoreProvider = Provider((ref) => MealEntryStore());
final mealEntriesProvider =
    FutureProvider((ref) => ref.watch(mealEntryStoreProvider).load());
