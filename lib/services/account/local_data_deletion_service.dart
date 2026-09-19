import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/services/account/local_deletion_marker.dart';
import 'package:life_app/services/backup/encryption_key_manager.dart';
import 'package:life_app/services/background/foreground_timer_service.dart';
import 'package:life_app/services/background/workmanager_scheduler.dart';
import 'package:life_app/services/db.dart';
import 'package:life_app/services/notification_service.dart';
import 'package:life_app/services/widget/widget_update_service.dart';

typedef DeletionStep = Future<void> Function();

class LocalDeletionResult {
  const LocalDeletionResult(this.failedSteps);
  final List<String> failedSteps;
  bool get complete => failedSteps.isEmpty;
}

/// Only run before starting the app's ProviderScope, in a fresh process.
/// A persisted request stays present until every step and verification succeeds.
class LocalDataDeletionService {
  LocalDataDeletionService({
    LocalDeletionMarker? marker,
    Map<String, DeletionStep>? stopSteps,
    Map<String, DeletionStep>? eraseSteps,
  })  : marker = marker ?? LocalDeletionMarker(),
        _stopSteps = stopSteps ??
            {
              'background': () async {
                await TimerWorkmanagerGuard.initialize();
                await TimerWorkmanagerGuard.cancelGuard();
              },
              'foreground': ForegroundTimerService.stopForDeletion,
              'notifications': NotificationService.cancelAllForDeletion,
            },
        _eraseSteps = eraseSteps ??
            {
              'database': _eraseDatabase,
              'preferences': _erasePreferences,
              'backup_key': _eraseBackupKey,
              'files': () => deleteOwnedLocalFiles(),
              'widget': WidgetUpdateService.clearForDeletion,
            };

  final LocalDeletionMarker marker;
  final Map<String, DeletionStep> _stopSteps;
  final Map<String, DeletionStep> _eraseSteps;
  Future<LocalDeletionResult>? _running;

  Future<LocalDeletionResult> deleteAtStartup() =>
      _running ??= _delete().whenComplete(() => _running = null);

  Future<LocalDeletionResult> _delete() async {
    if (!await marker.isPending()) {
      throw StateError('No local deletion request.');
    }
    final failed = <String>[];
    Future<void> run(Map<String, DeletionStep> steps) async {
      for (final step in steps.entries) {
        try {
          await step.value();
        } catch (_) {
          // No user data, paths or credentials in the completion screen/logs.
          failed.add(step.key);
        }
      }
    }

    await run(_stopSteps);
    if (failed.isNotEmpty) {
      return LocalDeletionResult(List.unmodifiable(failed));
    }
    await run(_eraseSteps);
    if (failed.isEmpty) {
      try {
        await marker.complete();
      } catch (_) {
        failed.add('request');
      }
    }
    return LocalDeletionResult(List.unmodifiable(failed));
  }

  static Future<void> _eraseDatabase() => DB.deleteAtStartup();

  static Future<void> _erasePreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.clear()) throw StateError('Preferences deletion failed');
    await prefs.reload();
    if (prefs.getKeys().isNotEmpty) throw StateError('Preferences remain');
  }

  static Future<void> _eraseBackupKey() async {
    final keys = EncryptionKeyManager();
    await keys.reset();
    if (await keys.readExistingKey() != null) {
      throw StateError('Backup key remains');
    }
  }
}

/// Explicit app-owned names only; never traverse links or user-picked locations.
Future<void> deleteOwnedLocalFiles({
  List<Directory>? roots,
  Directory? cacheDirectory,
  Directory? importCacheDirectory,
}) async {
  // Plugin copies live only in the app cache, never in external source folders.
  final cache =
      cacheDirectory ?? (roots == null ? await getTemporaryDirectory() : null);
  // iOS file_picker imports into NSTemporaryDirectory, whereas
  // path_provider's temporary directory is Library/Caches.
  final importCache = importCacheDirectory ??
      (roots == null && Platform.isIOS ? Directory.systemTemp : null);
  final directories = roots ??
      [
        await getApplicationDocumentsDirectory(),
        cache!,
        if (importCache != null) importCache,
      ];
  final visited = <String>{};
  var failed = false;
  for (final directory in directories) {
    if (!visited.add(directory.absolute.path) || !await directory.exists()) {
      continue;
    }
    await for (final entry in directory.list(followLinks: false)) {
      final name = p.basename(entry.path);
      final isCache = directory.absolute.path == cache?.absolute.path ||
          directory.absolute.path == importCache?.absolute.path;
      final pluginCopy = isCache &&
          (const {'share_plus', 'file_picker', 'timer_audio_cache'}
                  .contains(name) ||
              name.endsWith('.lifeappbackup'));
      final owned = pluginCopy ||
          const {
            'schedule_entries.json',
            'schedule_entries.json.tmp',
            'custom_routines.json',
            'wearable_summary.json',
            'sleep_summaries',
            'life_app_backup_temp.isar',
          }.contains(name) ||
          RegExp(r'^sleep_sound_.+\.m4a$').hasMatch(name) ||
          RegExp(r'^life_app_backup_.+\.lifeappbackup$').hasMatch(name) ||
          RegExp(r'^life_app_timer_accuracy_.+\.csv$').hasMatch(name) ||
          RegExp(r'^cross_domain_.+\.pdf$').hasMatch(name) ||
          RegExp(r'^restore_[A-Za-z0-9]+$').hasMatch(name);
      if (!owned) continue;
      try {
        await _deleteWithoutFollowingLinks(entry);
        if (await FileSystemEntity.type(entry.path, followLinks: false) !=
            FileSystemEntityType.notFound) {
          throw StateError('File remains');
        }
      } catch (_) {
        failed = true;
      }
    }
  }
  if (failed) throw StateError('Some owned local files could not be deleted');
}

Future<void> _deleteWithoutFollowingLinks(FileSystemEntity entry) async {
  if (entry is Directory) {
    await for (final child in entry.list(followLinks: false)) {
      await _deleteWithoutFollowingLinks(child);
    }
  }
  await entry.delete();
}
