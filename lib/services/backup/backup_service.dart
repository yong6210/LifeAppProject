import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:life_app/models/settings.dart';
import 'package:life_app/repositories/settings_repository.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/services/backup/encryption_key_manager.dart';
import 'package:life_app/services/backup/backup_recovery_code.dart';
import 'package:life_app/services/backup/backup_metrics.dart';
import 'package:life_app/services/db.dart';

class BackupMetadata {
  BackupMetadata(
      {required this.createdAt, required this.schemaVersion, this.version = 1});

  final int version;
  bool get requiresRecoveryCode => version == 2;

  final DateTime createdAt;
  final int schemaVersion;
}

class BackupRestoreException implements Exception {
  const BackupRestoreException(this.messageKey);
  final String messageKey;
  @override
  String toString() => messageKey;
}

/// Parsed once so a picker/confirmation delay cannot change the selected file.
class BackupArchive {
  BackupArchive._(this.metadata, Map<String, dynamic> manifest)
      : _manifest = Map.unmodifiable(manifest);
  final BackupMetadata metadata;
  final Map<String, dynamic> _manifest;
}

class PreparedBackupRestore {
  const PreparedBackupRestore._(this.metadata, this._bytes);
  final BackupMetadata metadata;
  final Uint8List _bytes;
}

abstract class BackupSettingsDataSource {
  Future<Settings> ensure();
  Future<void> update(void Function(Settings settings) mutate);
}

class IsarBackupSettingsDataSource implements BackupSettingsDataSource {
  IsarBackupSettingsDataSource(this._repository);

  final SettingsRepository _repository;

  @override
  Future<Settings> ensure() => _repository.ensure();

  @override
  Future<void> update(void Function(Settings settings) mutate) async {
    await _repository.update(mutate);
  }
}

class BackupService {
  BackupService({
    required this.keyManager,
    required BackupSettingsDataSource settingsDataSource,
    Future<Uint8List> Function()? readDatabaseBytes,
    Future<void> Function(Uint8List bytes)? restoreDatabaseBytes,
  })  : _settingsDataSource = settingsDataSource,
        _readDatabaseBytes = readDatabaseBytes ?? _defaultReadDatabaseBytes,
        _restoreDatabaseBytes =
            restoreDatabaseBytes ?? _defaultRestoreDatabaseBytes;

  final EncryptionKeyManager keyManager;
  final BackupSettingsDataSource _settingsDataSource;
  final Future<Uint8List> Function() _readDatabaseBytes;
  final Future<void> Function(Uint8List bytes) _restoreDatabaseBytes;
  static const _fileExtension = 'lifeappbackup';

  String get backupFileExtension => _fileExtension;

  Future<File> createEncryptedBackup({String? recoveryCode}) async {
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
        final portable = recoveryCode != null;
        final key = portable
            ? _recoveryKey(recoveryCode)
            : await keyManager.obtainKey();
        final header = <String, dynamic>{
          'version': portable ? 2 : 1,
          'createdAt': now.toIso8601String(),
          'schemaVersion': settings.schemaVersion,
          if (portable) ...{
            'keyMode': 'recovery-code',
            'cipher': 'AES-256-GCM',
            'scope': 'isar-db',
          },
        };
        final nonce = algorithm.newNonce();
        final secretBox = await algorithm.encrypt(
          dbFileBytes,
          secretKey: key,
          nonce: nonce,
          aad: _aad(header),
        );

        final manifest = {
          ...header,
          'nonce': base64Encode(nonce),
          'ciphertext': base64Encode(secretBox.cipherText),
          'mac': base64Encode(secretBox.mac.bytes),
        };

        final sanitizedTimestamp = now.toIso8601String().replaceAll(':', '-');
        final fileName = 'life_app_backup_$sanitizedTimestamp.$_fileExtension';
        final tempDir = await getTemporaryDirectory();
        final backupFilePath = p.join(tempDir.path, fileName);
        backupFile = File(backupFilePath);

        await backupFile.writeAsString(jsonEncode(manifest));

        final fileSize = backupFile.lengthSync();
        if (fileSize > maxBackupFileBytes) {
          throw const BackupRestoreException('backup_restore_invalid_file');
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

  /// Call only after the user verifies the file at their chosen destination.
  /// Creating a temporary encrypted file or opening a share sheet is not a backup.
  Future<void> recordConfirmedBackup(File file) async {
    final fileSize = await file.length();
    final now = DateTime.now().toUtc();
    final settings = await _settingsDataSource.ensure();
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
  }

  Future<BackupArchive> openBackup(File file) async {
    final manifest = await _readManifest(file);
    return BackupArchive._(_metadata(manifest), manifest);
  }

  Future<PreparedBackupRestore> prepareRestore(File backupFile,
          {String? recoveryCode}) async =>
      prepareArchive(await openBackup(backupFile), recoveryCode: recoveryCode);

  Future<PreparedBackupRestore> prepareArchive(BackupArchive archive,
      {String? recoveryCode}) async {
    final manifest = archive._manifest;
    final portable = archive.metadata.requiresRecoveryCode;
    final key = portable
        ? _recoveryKey(recoveryCode)
        : await keyManager.readExistingKey();
    if (key == null) {
      throw const BackupRestoreException('backup_restore_missing_key');
    }
    try {
      final plain = await AesGcm.with256bits().decrypt(
        SecretBox(base64Decode(manifest['ciphertext'] as String),
            nonce: base64Decode(manifest['nonce'] as String),
            mac: Mac(base64Decode(manifest['mac'] as String))),
        secretKey: key,
        aad: _aad(manifest),
      );
      return PreparedBackupRestore._(
          archive.metadata, Uint8List.fromList(plain).asUnmodifiableView());
    } on SecretBoxAuthenticationError {
      throw BackupRestoreException(portable
          ? 'backup_recovery_auth_failed'
          : 'backup_restore_wrong_key');
    }
  }

  SecretKey _recoveryKey(String? code) {
    if (code == null) {
      throw const BackupRestoreException('backup_recovery_required');
    }
    try {
      return BackupRecoveryCode.parse(code);
    } on FormatException {
      throw const BackupRestoreException('backup_recovery_invalid');
    }
  }

  List<int> _aad(Map<String, dynamic> manifest) => manifest['version'] == 2
      ? utf8.encode(jsonEncode([
          'lifeapp-backup',
          manifest['version'],
          manifest['createdAt'],
          manifest['schemaVersion'],
          manifest['keyMode'],
          manifest['cipher'],
          manifest['scope'],
        ]))
      : const [];

  Future<void> restoreFromFile(File backupFile, {String? recoveryCode}) async {
    await restorePrepared(
        await prepareRestore(backupFile, recoveryCode: recoveryCode));
  }

  Future<void> restorePrepared(PreparedBackupRestore prepared) async {
    await AnalyticsService.traceAsync<void>('backup_restore', () async {
      await _restoreDatabaseBytes(prepared._bytes);
      await AnalyticsService.logEvent('backup_trigger', {'action': 'restore'});
    });
  }

  static const maxBackupFileBytes = 64 * 1024 * 1024;

  Future<Map<String, dynamic>> _readManifest(File file) async {
    if (await file.length() > maxBackupFileBytes) {
      throw const BackupRestoreException('backup_restore_invalid_file');
    }
    try {
      final data = jsonDecode(utf8.decode(await _readBounded(file)))
          as Map<String, dynamic>;
      if (data['version'] is! int ||
          (data['version'] != 1 && data['version'] != 2) ||
          (data['version'] == 2 &&
              (data['keyMode'] != 'recovery-code' ||
                  data['cipher'] != 'AES-256-GCM' ||
                  data['scope'] != 'isar-db')) ||
          data['schemaVersion'] is! int ||
          (data['schemaVersion'] as int) < 1 ||
          (data['schemaVersion'] as int) > Settings().schemaVersion ||
          base64Decode(data['nonce'] as String).length != 12 ||
          base64Decode(data['mac'] as String).length != 16 ||
          base64Decode(data['ciphertext'] as String).isEmpty) {
        throw const FormatException('Unsupported backup envelope.');
      }
      _metadata(data);
      return data;
    } on FormatException {
      throw const BackupRestoreException('backup_restore_invalid_file');
    } on TypeError {
      throw const BackupRestoreException('backup_restore_invalid_file');
    }
  }

  Future<Uint8List> _readBounded(File file) async {
    final handle = await file.open();
    try {
      final length = await handle.length();
      if (length > maxBackupFileBytes) {
        throw const BackupRestoreException('backup_restore_invalid_file');
      }
      final bytes = await handle.read(length);
      if (bytes.length != length || await handle.readByte() != -1) {
        throw const BackupRestoreException('backup_restore_invalid_file');
      }
      return bytes;
    } finally {
      await handle.close();
    }
  }

  BackupMetadata _metadata(Map<String, dynamic> data) => BackupMetadata(
        version: data['version'] as int,
        createdAt: DateTime.parse(data['createdAt'] as String),
        schemaVersion: data['schemaVersion'] as int,
      );

  Future<BackupMetadata> readMetadata(File backupFile) async =>
      _metadata(await _readManifest(backupFile));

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
    // Isar deserializes embedded lists with a fixed length. Replace the list
    // instead of inserting/removing in place, for success and failure logs.
    settings.backupHistory =
        [entry, ...settings.backupHistory].take(maxEntries).toList();
  }
}

Future<Uint8List> _defaultReadDatabaseBytes() async {
  final isar = await DB.instance();
  final tempDir = await getTemporaryDirectory();
  final tempCopyPath = p.join(tempDir.path, 'life_app_backup_temp.isar');
  await isar.copyToFile(tempCopyPath);
  final bytes = await File(tempCopyPath).readAsBytes();
  await File(tempCopyPath).delete();
  return Uint8List.fromList(bytes);
}

Future<void> _defaultRestoreDatabaseBytes(Uint8List bytes) async {
  await DB.replaceWithBytes(bytes);
}
