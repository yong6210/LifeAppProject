import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/features/journal/journal_entry.dart';

class JournalStore {
  JournalStore._();

  static const _keyLatestEntry = 'journal_latest_entry_v1';
  static const _keyEntries = 'journal_entries_v1';

  // Entries are never deleted because of their age. A retention window only
  // limits what [loadEntries] returns (for example the free plan's 30 days),
  // so older entries come back if the window grows, such as after upgrading.

  static Future<void> saveLatest(JournalEntry entry) async {
    await saveEntry(entry);
  }

  static Future<void> saveEntry(
    JournalEntry entry, {
    Duration? retention,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final entries = await _loadRawEntries(prefs);
    final serialized = entry.toJson();

    entries.removeWhere((raw) => raw['id'] == entry.id);
    entries.insert(0, serialized);

    await _persistEntries(prefs, _normalize(entries));
  }

  static Future<JournalEntry?> loadLatest() async {
    final prefs = await SharedPreferences.getInstance();
    final entries = await loadEntries(limit: 1);
    if (entries.isNotEmpty) {
      return entries.first;
    }

    final raw = prefs.getString(_keyLatestEntry);
    if (raw == null || raw.isEmpty) {
      return null;
    }

    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return JournalEntry.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  static Future<List<JournalEntry>> loadEntries({
    int? limit,
    Duration? retention,
    DateTime? now,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final rawEntries = _withinRetention(
        _normalize(await _loadRawEntries(prefs)),
        retention,
        now ?? DateTime.now(),
      );
      final entries = rawEntries
          .map((raw) => JournalEntry.fromJson(Map<String, dynamic>.from(raw)))
          .toList(growable: false);
      if (limit != null && entries.length > limit) {
        return entries.sublist(0, limit);
      }
      return entries;
    } catch (_) {
      return const [];
    }
  }

  static Future<void> deleteEntry(String id, {Duration? retention}) async {
    final prefs = await SharedPreferences.getInstance();
    final rawEntries = await _loadRawEntries(prefs)
      ..removeWhere((raw) => raw['id'] == id);
    await _persistEntries(prefs, _normalize(rawEntries));
  }

  /// Raw stored JSON, for the encrypted backup.
  static Future<String?> exportRaw() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyEntries);
  }

  /// Restores JSON produced by [exportRaw].
  static Future<void> importRaw(String raw) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyEntries, raw);
    final entries = _normalize(await _loadRawEntries(prefs));
    await _persistEntries(prefs, entries);
  }

  /// Removes every journal entry, for account deletion.
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyEntries);
    await prefs.remove(_keyLatestEntry);
  }

  static Future<List<Map<String, dynamic>>> _loadRawEntries(
    SharedPreferences prefs,
  ) async {
    final raw = prefs.getString(_keyEntries);
    if (raw == null || raw.isEmpty) {
      return <Map<String, dynamic>>[];
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map<dynamic, dynamic>>()
            .map(
              (rawEntry) =>
                  rawEntry.map((key, value) => MapEntry(key.toString(), value)),
            )
            .toList();
      }
    } catch (_) {
      // Ignore corrupted payloads and fall back to empty list.
    }
    return <Map<String, dynamic>>[];
  }

  /// Drops entries without a readable date and keeps the stored order
  /// (newest first). Nothing is removed because of its age.
  static List<Map<String, dynamic>> _normalize(
    List<Map<String, dynamic>> entries,
  ) {
    return entries
        .where(
          (raw) => DateTime.tryParse(raw['date']?.toString() ?? '') != null,
        )
        .toList();
  }

  static List<Map<String, dynamic>> _withinRetention(
    List<Map<String, dynamic>> entries,
    Duration? retention,
    DateTime now,
  ) {
    if (retention == null) return entries;
    final cutoff = now.subtract(retention);
    final cutoffDate = DateTime(cutoff.year, cutoff.month, cutoff.day);
    return entries.where((raw) {
      final parsed = DateTime.parse(raw['date'].toString());
      final entryDate = DateTime(parsed.year, parsed.month, parsed.day);
      return !entryDate.isBefore(cutoffDate);
    }).toList();
  }

  static Future<void> _persistEntries(
    SharedPreferences prefs,
    List<Map<String, dynamic>> entries,
  ) async {
    if (entries.isEmpty) {
      prefs
        ..remove(_keyEntries)
        ..remove(_keyLatestEntry);
      return;
    }

    await prefs.setString(_keyEntries, jsonEncode(entries));
    await prefs.setString(_keyLatestEntry, jsonEncode(entries.first));
  }
}
