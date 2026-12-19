import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:life_app/models/settings.dart';
import 'package:life_app/repositories/settings_repository.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/services/backup/encryption_key_manager.dart';
import 'package:life_app/services/backup/backup_metrics.dart';
import 'package:life_app/services/db.dart';
import 'package:life_app/services/db/app_database.dart';
import 'package:life_app/services/db/legacy_isar/legacy_isar_migration.dart';
import 'package:life_app/services/journal/journal_store.dart';
import 'package:life_app/services/schedule/life_preferences.dart';
import 'package:life_app/services/schedule/schedule_store.dart';

class BackupMetadata {
  BackupMetadata({required this.createdAt, required this.schemaVersion});

  final DateTime createdAt;
  final int schemaVersion;
}

abstract class BackupSettingsDataSource {
  Future<Settings> ensure();
  Future<void> update(void Function(Settings settings) mutate);
}

class RepositoryBackupSettingsDataSource implements BackupSettingsDataSource {
  RepositoryBackupSettingsDataSource(this._repository);

  final SettingsRepository _repository;

  @override
  Future<Settings> ensure() => _repository.ensure();

  @override
  Future<void> update(void Function(Settings settings) mutate) async {
    await _repository.update(mutate);
  }
}

/// User data kept outside the database (to-dos, routines, journal) that must
/// travel with the encrypted backup.
abstract class BackupExtrasSource {
  /// Named text payloads, for example raw JSON files.
  Future<Map<String, String>> exportExtras();

  Future<void> importExtras(Map<String, String> extras);
}

/// Backs up the Tasks tab files and the journal, which live in their own files.
class UserContentBackupExtras implements BackupExtrasSource {
  UserContentBackupExtras({ScheduleStore? scheduleStore})
    : _scheduleStore = scheduleStore ?? ScheduleStore();

  final ScheduleStore _scheduleStore;
  static const _schedulePrefix = 'schedule/';
  static const _journalKey = 'journal/entries';
  static const _lifePreferencesKey = 'prefs/life';

  @override
  Future<Map<String, String>> exportExtras() async {
    final result = <String, String>{};
    final scheduleFiles = await _scheduleStore.exportRaw();
    scheduleFiles.forEach((name, raw) {
      result['$_schedulePrefix$name'] = raw;
    });
    final journal = await JournalStore.exportRaw();
    if (journal != null) {
      result[_journalKey] = journal;
    }
    final lifePreferences = await LifePreferences.exportRaw();
    if (lifePreferences != null) {
      result[_lifePreferencesKey] = lifePreferences;
    }
    return result;
  }

  @override
  Future<void> importExtras(Map<String, String> extras) async {
    final scheduleFiles = <String, String>{
      for (final entry in extras.entries)
        if (entry.key.startsWith(_schedulePrefix))
          entry.key.substring(_schedulePrefix.length): entry.value,
    };
    await _scheduleStore.importRaw(scheduleFiles);
    // A restore replaces the journal too: no journal in the backup means an
    // empty journal, not "keep what this device has".
    final journal = extras[_journalKey];
    if (journal != null) {
      await JournalStore.importRaw(journal);
    } else {
      await JournalStore.clear();
    }
    final lifePreferences = extras[_lifePreferencesKey];
    if (lifePreferences != null) {
      await LifePreferences.importRaw(lifePreferences);
    }
  }
}

/// Thrown when a backup was protected with a passphrase and none was given.
class BackupPassphraseRequired implements Exception {
  const BackupPassphraseRequired();
}

/// Thrown when a backup cannot be decrypted: a wrong passphrase, or a
/// backup made without one on another device or before a reinstall.
class BackupKeyMismatch implements Exception {
  const BackupKeyMismatch({required this.usedPassphrase});

  final bool usedPassphrase;
}

/// Argon2id settings for passphrase backups. The defaults follow OWASP's
/// minimum recommendation; tests pass cheaper ones.
class BackupPassphraseKdf {
  const BackupPassphraseKdf({
    this.memoryKiB = 19456,
    this.iterations = 2,
    this.parallelism = 1,
  });

  final int memoryKiB;
  final int iterations;
  final int parallelism;
}

class BackupService {
  BackupService({
    required this.keyManager,
    required BackupSettingsDataSource settingsDataSource,
    Future<Uint8List> Function()? readDatabaseBytes,
    Future<void> Function(Uint8List bytes)? restoreDatabaseBytes,
    Future<void> Function(Uint8List bytes)? restoreLegacyDatabaseBytes,
    BackupExtrasSource? extrasSource,
    this.passphraseKdf = const BackupPassphraseKdf(),
  }) : _settingsDataSource = settingsDataSource,
       _readDatabaseBytes = readDatabaseBytes ?? _defaultReadDatabaseBytes,
       _restoreDatabaseBytes =
           restoreDatabaseBytes ?? _defaultRestoreDatabaseBytes,
       _restoreLegacyDatabaseBytes =
           restoreLegacyDatabaseBytes ?? _defaultRestoreLegacyDatabaseBytes,
       _extrasSource = extrasSource;

  final EncryptionKeyManager keyManager;
  final BackupSettingsDataSource _settingsDataSource;
  final Future<Uint8List> Function() _readDatabaseBytes;
  final Future<void> Function(Uint8List bytes) _restoreDatabaseBytes;
  final Future<void> Function(Uint8List bytes) _restoreLegacyDatabaseBytes;
  final BackupExtrasSource? _extrasSource;
  final BackupPassphraseKdf passphraseKdf;
  static const _fileExtension = 'lifeappbackup';

  /// Upper bounds for Argon2 settings read from a backup file.
  static const int maxKdfMemoryKiB = 65536;
  static const int maxKdfIterations = 10;
  static const int maxKdfParallelism = 4;

  /// Version 1 encrypted the raw Isar file. Version 2 encrypts a JSON
  /// payload holding the Isar file plus [BackupExtrasSource] data. Version 3
  /// keeps that payload but `db` holds the SQLite tables as JSON, marked by
  /// `dbFormat`. Versions 1 and 2 still restore through the old-Isar reader.
  static const int currentFormatVersion = 3;

  /// `dbFormat` value for database bytes made by [exportDatabaseJson].
  static const String sqliteJsonFormat = 'sqlite-json-1';

  String get backupFileExtension => _fileExtension;

  Future<SecretKey> _deriveKey({
    required String passphrase,
    required List<int> salt,
    required int memoryKiB,
    required int iterations,
    required int parallelism,
  }) {
    final argon2 = Argon2id(
      memory: memoryKiB,
      iterations: iterations,
      parallelism: parallelism,
      hashLength: 32,
    );
    return argon2.deriveKeyFromPassword(password: passphrase, nonce: salt);
  }

  /// Whether restoring [backupFile] needs the passphrase chosen at backup.
  Future<bool> requiresPassphrase(File backupFile) async {
    final manifestMap =
        jsonDecode(await backupFile.readAsString()) as Map<String, dynamic>;
    return manifestMap['kdf'] is Map;
  }

  /// Creates an encrypted backup file.
  ///
  /// Without [passphrase] the key stays in this device's secure storage, so
  /// the file can only be restored on this install. With a passphrase the
  /// key is derived from it (Argon2id), so the file can be restored on a new
  /// phone.
  Future<File> createEncryptedBackup({String? passphrase}) async {
    return AnalyticsService.traceAsync<File>('backup_create', () async {
      File? backupFile;
      try {
        final dbFileBytes = await _readDatabaseBytes();
        if (dbFileBytes.isEmpty) {
          throw Exception('Database is empty - nothing to backup');
        }

        final settings = await _settingsDataSource.ensure();
        final now = DateTime.now().toUtc();
        final algorithm = AesGcm.with256bits();
        final usePassphrase = passphrase != null && passphrase.isNotEmpty;
        final salt = usePassphrase ? _randomBytes(16) : const <int>[];
        final key = usePassphrase
            ? await _deriveKey(
                passphrase: passphrase,
                salt: salt,
                memoryKiB: passphraseKdf.memoryKiB,
                iterations: passphraseKdf.iterations,
                parallelism: passphraseKdf.parallelism,
              )
            : await keyManager.obtainKey();
        final nonce = algorithm.newNonce();
        final extras = await _extrasSource?.exportExtras() ?? const {};
        final payload = utf8.encode(
          jsonEncode({
            'db': base64Encode(dbFileBytes),
            'dbFormat': sqliteJsonFormat,
            'extras': extras,
          }),
        );
        final secretBox = await algorithm.encrypt(
          payload,
          secretKey: key,
          nonce: nonce,
        );

        final manifest = {
          'version': currentFormatVersion,
          'createdAt': now.toIso8601String(),
          'schemaVersion': settings.schemaVersion,
          'nonce': base64Encode(nonce),
          'ciphertext': base64Encode(secretBox.cipherText),
          'mac': base64Encode(secretBox.mac.bytes),
          if (usePassphrase)
            'kdf': {
              'name': 'argon2id',
              'memoryKiB': passphraseKdf.memoryKiB,
              'iterations': passphraseKdf.iterations,
              'parallelism': passphraseKdf.parallelism,
              'salt': base64Encode(salt),
            },
        };

        final sanitizedTimestamp = now.toIso8601String().replaceAll(':', '-');
        final fileName = 'life_app_backup_$sanitizedTimestamp.$_fileExtension';
        final tempDir = await getTemporaryDirectory();
        final backupFilePath = p.join(tempDir.path, fileName);
        backupFile = File(backupFilePath);

        await backupFile.writeAsString(jsonEncode(manifest));

        final fileSize = backupFile.lengthSync();
        final provider = settings.backupPreferredProvider;
        int? updatedStreak;
        await _settingsDataSource.update((value) {
          final previousStreak = calculateBackupStreak(value.backupHistory);
          value.lastBackupAt = now;
          _appendLog(
            settings: value,
            entry: BackupLogEntry()
              ..timestamp = now
              ..action = 'backup'
              ..status = 'success'
              ..provider = value.backupPreferredProvider
              ..bytes = fileSize,
          );
          final newStreak = calculateBackupStreak(value.backupHistory);
          if (newStreak > previousStreak) {
            updatedStreak = newStreak;
          }
        });

        await AnalyticsService.logEvent('backup_trigger', {
          'action': 'backup',
          'provider': provider,
          'bytes': fileSize,
        });

        if (updatedStreak != null) {
          await AnalyticsService.logEvent('backup_streak_progress', {
            'streak_weeks': updatedStreak,
          });
        }

        return backupFile;
      } catch (e) {
        // Clean up temporary file on error
        if (backupFile != null && await backupFile.exists()) {
          try {
            await backupFile.delete();
          } catch (_) {
            // Ignore cleanup errors
          }
        }

        // Log specific error types for better debugging
        String errorType = 'unknown';
        String errorMessage = e.toString();

        if (e is FileSystemException) {
          errorType = 'file_system';
          errorMessage = 'File system error: ${e.message}';
        } else if (e.toString().contains('empty')) {
          errorType = 'empty_database';
        } else if (e.toString().contains('encryption')) {
          errorType = 'encryption_failed';
        }

        await AnalyticsService.logEvent('backup_error', {
          'error_type': errorType,
          'error_message': errorMessage,
        });

        rethrow;
      }
    });
  }

  Future<void> restoreFromFile(File backupFile, {String? passphrase}) async {
    await AnalyticsService.traceAsync<void>('backup_restore', () async {
      final manifestMap =
          jsonDecode(await backupFile.readAsString()) as Map<String, dynamic>;

      final cipherText = base64Decode(manifestMap['ciphertext'] as String);
      final nonce = base64Decode(manifestMap['nonce'] as String);
      final macBytes = base64Decode(manifestMap['mac'] as String);
      final secretBox = SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes));

      final algorithm = AesGcm.with256bits();
      final kdf = manifestMap['kdf'];
      final SecretKey key;
      if (kdf is Map) {
        if (passphrase == null || passphrase.isEmpty) {
          throw const BackupPassphraseRequired();
        }
        // The manifest is read before AES-GCM can authenticate the file, so
        // bound the Argon2 settings: a tampered file must not be able to
        // make the phone allocate gigabytes or spin for minutes.
        final memoryKiB = (kdf['memoryKiB'] as num?)?.toInt() ?? -1;
        final iterations = (kdf['iterations'] as num?)?.toInt() ?? -1;
        final parallelism = (kdf['parallelism'] as num?)?.toInt() ?? -1;
        final salt = base64Decode(kdf['salt'] as String? ?? '');
        if (kdf['name'] != 'argon2id' ||
            memoryKiB < 8 ||
            memoryKiB > maxKdfMemoryKiB ||
            iterations < 1 ||
            iterations > maxKdfIterations ||
            parallelism < 1 ||
            parallelism > maxKdfParallelism ||
            salt.length < 8 ||
            salt.length > 64) {
          throw const FormatException('Unsupported backup key settings');
        }
        key = await _deriveKey(
          passphrase: passphrase,
          salt: salt,
          memoryKiB: memoryKiB,
          iterations: iterations,
          parallelism: parallelism,
        );
      } else {
        key = await keyManager.obtainKey();
      }
      final List<int> plainBytes;
      try {
        plainBytes = await algorithm.decrypt(secretBox, secretKey: key);
      } on SecretBoxAuthenticationError {
        throw BackupKeyMismatch(usedPassphrase: kdf is Map);
      }
      final version = (manifestMap['version'] as num?)?.toInt() ?? 1;

      if (version >= 2) {
        final payload =
            jsonDecode(utf8.decode(plainBytes)) as Map<String, dynamic>;
        final dbBytes = Uint8List.fromList(
          base64Decode(payload['db'] as String),
        );
        if (payload['dbFormat'] == sqliteJsonFormat) {
          await _restoreDatabaseBytes(dbBytes);
        } else {
          // Made before the switch to SQLite: `db` is an Isar file.
          await _restoreLegacyDatabaseBytes(dbBytes);
        }
        final extras =
            (payload['extras'] as Map?)?.map(
              (key, value) => MapEntry(key.toString(), value.toString()),
            ) ??
            const <String, String>{};
        // Always import, even when empty, so data that was not in the
        // backup does not survive the restore.
        await _extrasSource?.importExtras(extras);
      } else {
        await _restoreLegacyDatabaseBytes(Uint8List.fromList(plainBytes));
      }

      String provider = 'unknown';
      await _settingsDataSource.update((settings) {
        final now = DateTime.now().toUtc();
        settings.lastBackupAt = now;
        provider = settings.backupPreferredProvider;
        _appendLog(
          settings: settings,
          entry: BackupLogEntry()
            ..timestamp = now
            ..action = 'restore'
            ..status = 'success'
            ..provider = settings.backupPreferredProvider
            ..bytes = plainBytes.length,
        );
      });

      await AnalyticsService.logEvent('backup_trigger', {
        'action': 'restore',
        'provider': provider,
        'bytes': plainBytes.length,
      });
    });
  }

  Future<BackupMetadata> readMetadata(File backupFile) async {
    final manifestMap =
        jsonDecode(await backupFile.readAsString()) as Map<String, dynamic>;
    return BackupMetadata(
      createdAt: DateTime.parse(manifestMap['createdAt'] as String),
      schemaVersion: (manifestMap['schemaVersion'] as num).toInt(),
    );
  }

  Future<void> logFailure({
    required String action,
    required Object error,
  }) async {
    await _settingsDataSource.update((settings) {
      _appendLog(
        settings: settings,
        entry: BackupLogEntry()
          ..timestamp = DateTime.now().toUtc()
          ..action = action
          ..status = 'failure'
          ..provider = settings.backupPreferredProvider
          ..errorMessage = error.toString(),
      );
    });
    await AnalyticsService.logEvent('backup_failure', {
      'action': action,
      'error': error.toString(),
    });
  }

  void _appendLog({
    required Settings settings,
    required BackupLogEntry entry,
    int maxEntries = 20,
  }) {
    settings.backupHistory.insert(0, entry);
    while (settings.backupHistory.length > maxEntries) {
      settings.backupHistory.removeLast();
    }
  }
}

List<int> _randomBytes(int length) {
  final random = Random.secure();
  return List<int>.generate(length, (_) => random.nextInt(256));
}

/// The database's tables as UTF-8 JSON, the `db` part of a version 3 backup.
Future<Uint8List> exportDatabaseJson(AppDatabase db) async {
  final tables = await db.exportTables();
  return Uint8List.fromList(
    utf8.encode(
      jsonEncode({
        'schemaVersion': AppDatabase.schemaVersion,
        'tables': tables,
      }),
    ),
  );
}

/// Replaces the database's tables with bytes made by [exportDatabaseJson].
Future<void> importDatabaseJson(AppDatabase db, Uint8List bytes) async {
  final decoded = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final version = (decoded['schemaVersion'] as num?)?.toInt() ?? 1;
  if (version > AppDatabase.schemaVersion) {
    throw const FormatException(
      'This backup was made by a newer version of the app.',
    );
  }
  final tables = <String, List<Map<String, Object?>>>{
    for (final entry in (decoded['tables'] as Map).entries)
      entry.key.toString(): [
        for (final row in entry.value as List)
          Map<String, Object?>.from(row as Map),
      ],
  };
  await db.replaceAllTables(tables);
}

/// Replaces the database's tables with the data in an Isar file from a
/// backup made before the switch to SQLite.
Future<void> importLegacyIsarBytes(
  AppDatabase db,
  Uint8List bytes, {
  required Directory scratchDirectory,
}) async {
  final snapshot = await LegacyIsarMigration.readBytes(
    bytes,
    scratchDirectory: scratchDirectory,
  );
  await db.replaceAllTables(snapshot.toTables());
}

Future<Uint8List> _defaultReadDatabaseBytes() async {
  return exportDatabaseJson(await DB.instance());
}

Future<void> _defaultRestoreDatabaseBytes(Uint8List bytes) async {
  await importDatabaseJson(await DB.instance(), bytes);
}

Future<void> _defaultRestoreLegacyDatabaseBytes(Uint8List bytes) async {
  await importLegacyIsarBytes(
    await DB.instance(),
    bytes,
    scratchDirectory: await getTemporaryDirectory(),
  );
}
