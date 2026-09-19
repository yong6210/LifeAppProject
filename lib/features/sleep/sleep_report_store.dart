import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/features/sleep/sleep_report.dart';

class SleepReportConflict implements Exception {}

class SleepReportStore {
  SleepReportStore(
      {Future<SharedPreferences> Function()? preferences,
      DateTime Function()? now})
      : _preferences = preferences ?? SharedPreferences.getInstance,
        _now = now ?? DateTime.now;
  static const storageKey = 'sleep_self_reports_v1';
  final Future<SharedPreferences> Function() _preferences;
  final DateTime Function() _now;
  Future<void> _writes = Future.value();

  Future<List<SleepReport>> load() async => (await _read()).reports;

  Future<({int revision, List<SleepReport> reports})> _read() async {
    final prefs = await _preferences();
    // Legacy prefs updates its cache before native persistence succeeds.
    // Read persisted state so a failed write remains retryable.
    await prefs.reload();
    final raw = prefs.getString(storageKey);
    if (raw == null) return (revision: 0, reports: <SleepReport>[]);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    if (json['version'] != 1) {
      throw const FormatException('Unknown sleep reports');
    }
    final reports = (json['reports'] as List)
        .map((value) => SleepReport.fromJson(value as Map<String, dynamic>))
        .toList();
    if (reports.map((report) => report.day).toSet().length != reports.length) {
      throw const FormatException('Duplicate report dates');
    }
    final revision = json['revision'] as int;
    if (revision < 0 || reports.any((report) => report.revision > revision)) {
      throw const FormatException('Invalid report revision');
    }
    reports.sort((a, b) => b.day.compareTo(a.day));
    return (revision: revision, reports: reports);
  }

  Future<T> _write<T>(Future<T> Function() action) {
    final result = _writes.then((_) => action());
    _writes = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  Future<SleepReport> save(SleepReport report,
          {required int expectedRevision}) =>
      _write(() async {
        final error = report.validateAt(_now());
        if (error != null) throw FormatException(error);
        final document = await _read(); // Never replace unreadable history.
        final reports = document.reports;
        final index = reports.indexWhere((value) => value.day == report.day);
        final revision = index < 0 ? 0 : reports[index].revision;
        if (revision != expectedRevision) throw SleepReportConflict();
        final saved = report.withRevision(document.revision + 1);
        if (index < 0) {
          reports.add(saved);
        } else {
          reports[index] = saved;
        }
        await _persist(reports, document.revision + 1);
        return saved;
      });

  Future<void> delete(SleepReport report) => _write(() async {
        final document = await _read();
        final reports = document.reports;
        final index = reports.indexWhere((value) => value.day == report.day);
        if (index < 0) return;
        if (reports[index].revision != report.revision) {
          throw SleepReportConflict();
        }
        reports.removeAt(index);
        await _persist(reports, document.revision + 1);
      });

  Future<void> _persist(List<SleepReport> reports, int revision) async {
    if (!await (await _preferences()).setString(
        storageKey,
        jsonEncode({
          'version': 1,
          'revision': revision,
          'reports': reports.map((value) => value.toJson()).toList(),
        }))) {
      throw StateError('Could not save sleep reports');
    }
  }
}

final sleepReportStoreProvider = Provider((ref) => SleepReportStore());
final sleepReportsProvider =
    FutureProvider((ref) => ref.watch(sleepReportStoreProvider).load());
