import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/services/backup/backup_service.dart';
import 'package:life_app/services/backup/encryption_key_manager.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _FakeSecureStorage implements SecureStorage {
  final Map<String, String?> _storage = {};

  @override
  Future<String?> read({required String key}) async => _storage[key];

  @override
  Future<void> write({required String key, required String? value}) async {
    _storage[key] = value;
  }
}

class _FakeSettingsDataSource implements BackupSettingsDataSource {
  _FakeSettingsDataSource(this._settings);

  final Settings _settings;

  @override
  Future<Settings> ensure() async => _settings;

  @override
  Future<void> update(void Function(Settings settings) mutate) async {
    mutate(_settings);
  }
}

class _FakeExtrasSource implements BackupExtrasSource {
  Map<String, String> current = {};
  Map<String, String>? imported;

  @override
  Future<Map<String, String>> exportExtras() async => Map.of(current);

  @override
  Future<void> importExtras(Map<String, String> extras) async {
    imported = Map.of(extras);
  }
}

class _FakePathProviderPlatform extends PathProviderPlatform {
  _FakePathProviderPlatform(this.tempPath);

  final String tempPath;

  @override
  Future<String?> getTemporaryPath() async => tempPath;

  @override
  Future<String?> getApplicationDocumentsPath() async => tempPath;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List databaseBytes;
  Uint8List? legacyBytes;
  late _FakeSettingsDataSource dataSource;
  late BackupService service;
  late _FakeSecureStorage secureStorage;
  late Directory tempDir;
  late PathProviderPlatform originalPathProvider;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('backup_service_test');
    originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);

    databaseBytes = Uint8List.fromList('initial-db'.codeUnits);
    legacyBytes = null;
    dataSource = _FakeSettingsDataSource(Settings()..schemaVersion = 1);
    secureStorage = _FakeSecureStorage();
    service = BackupService(
      keyManager: EncryptionKeyManager(storage: secureStorage),
      settingsDataSource: dataSource,
      readDatabaseBytes: () async => Uint8List.fromList(databaseBytes),
      restoreDatabaseBytes: (bytes) async {
        databaseBytes = Uint8List.fromList(bytes);
      },
      restoreLegacyDatabaseBytes: (bytes) async {
        legacyBytes = Uint8List.fromList(bytes);
      },
    );
  });

  tearDown(() {
    PathProviderPlatform.instance = originalPathProvider;
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('creates encrypted backup and restores successfully', () async {
    dataSource.update((settings) {
      settings.theme = 'dark';
      settings.focusMinutes = 35;
    });

    final backupFile = await service.createEncryptedBackup();
    expect(backupFile.existsSync(), isTrue);
    expect(p.extension(backupFile.path), '.${service.backupFileExtension}');
    expect(
      dataSource.ensure().then((s) => s.lastBackupAt),
      completion(isNotNull),
    );

    // mutate local state after backup
    dataSource.update((settings) {
      settings.theme = 'light';
      settings.focusMinutes = 20;
    });
    databaseBytes = Uint8List.fromList('mutated-db'.codeUnits);

    await service.restoreFromFile(backupFile);

    final restoredSettings = await dataSource.ensure();
    expect(
      restoredSettings.theme,
      'light',
    ); // restore flow does not overwrite theme
    expect(restoredSettings.lastBackupAt, isNotNull);
    expect(String.fromCharCodes(databaseBytes), 'initial-db');

    final metadata = await service.readMetadata(backupFile);
    expect(metadata.schemaVersion, restoredSettings.schemaVersion);
  });

  test('backs up and restores data stored outside the database', () async {
    final extras = _FakeExtrasSource()
      ..current = {
        'schedule/schedule_entries.json': '[{"id":"wake"}]',
        'journal/entries': '[{"id":"j1"}]',
      };
    final withExtras = BackupService(
      keyManager: EncryptionKeyManager(storage: secureStorage),
      settingsDataSource: dataSource,
      readDatabaseBytes: () async => Uint8List.fromList(databaseBytes),
      restoreDatabaseBytes: (bytes) async {
        databaseBytes = Uint8List.fromList(bytes);
      },
      extrasSource: extras,
    );

    final backupFile = await withExtras.createEncryptedBackup();
    final manifest =
        jsonDecode(await backupFile.readAsString()) as Map<String, dynamic>;
    expect(manifest['version'], BackupService.currentFormatVersion);

    extras.current = {};
    databaseBytes = Uint8List.fromList('mutated-db'.codeUnits);
    await withExtras.restoreFromFile(backupFile);

    expect(String.fromCharCodes(databaseBytes), 'initial-db');
    expect(extras.imported, {
      'schedule/schedule_entries.json': '[{"id":"wake"}]',
      'journal/entries': '[{"id":"j1"}]',
    });
  });

  test('still restores version 1 backups', () async {
    final key = await EncryptionKeyManager(storage: secureStorage).obtainKey();
    final algorithm = AesGcm.with256bits();
    final nonce = algorithm.newNonce();
    final box = await algorithm.encrypt(
      'legacy-db'.codeUnits,
      secretKey: key,
      nonce: nonce,
    );
    final legacyFile = File(p.join(tempDir.path, 'legacy.lifeappbackup'))
      ..writeAsStringSync(
        jsonEncode({
          'version': 1,
          'createdAt': DateTime.utc(2026).toIso8601String(),
          'schemaVersion': 1,
          'nonce': base64Encode(nonce),
          'ciphertext': base64Encode(box.cipherText),
          'mac': base64Encode(box.mac.bytes),
        }),
      );

    await service.restoreFromFile(legacyFile);

    // Version 1 held a raw Isar file, so it goes to the old-Isar reader.
    expect(String.fromCharCodes(legacyBytes!), 'legacy-db');
    expect(String.fromCharCodes(databaseBytes), 'initial-db');
  });

  test('restores version 2 backups through the old-Isar reader', () async {
    final key = await EncryptionKeyManager(storage: secureStorage).obtainKey();
    final algorithm = AesGcm.with256bits();
    final nonce = algorithm.newNonce();
    final payload = utf8.encode(
      jsonEncode({
        'db': base64Encode('isar-file'.codeUnits),
        'extras': <String, String>{},
      }),
    );
    final box = await algorithm.encrypt(payload, secretKey: key, nonce: nonce);
    final v2File = File(p.join(tempDir.path, 'v2.lifeappbackup'))
      ..writeAsStringSync(
        jsonEncode({
          'version': 2,
          'createdAt': DateTime.utc(2026).toIso8601String(),
          'schemaVersion': 2,
          'nonce': base64Encode(nonce),
          'ciphertext': base64Encode(box.cipherText),
          'mac': base64Encode(box.mac.bytes),
        }),
      );

    await service.restoreFromFile(v2File);

    expect(String.fromCharCodes(legacyBytes!), 'isar-file');
    expect(String.fromCharCodes(databaseBytes), 'initial-db');
  });

  test('new backups mark their database bytes as SQLite JSON', () async {
    final backupFile = await service.createEncryptedBackup();
    databaseBytes = Uint8List.fromList('mutated-db'.codeUnits);

    await service.restoreFromFile(backupFile);

    expect(String.fromCharCodes(databaseBytes), 'initial-db');
    expect(legacyBytes, isNull);
  });

  group('passphrase backups', () {
    late BackupService cheap;

    setUp(() {
      cheap = BackupService(
        keyManager: EncryptionKeyManager(storage: secureStorage),
        settingsDataSource: dataSource,
        readDatabaseBytes: () async => Uint8List.fromList(databaseBytes),
        restoreDatabaseBytes: (bytes) async {
          databaseBytes = Uint8List.fromList(bytes);
        },
        // Cheap settings keep the test fast; the app uses the defaults.
        passphraseKdf: const BackupPassphraseKdf(memoryKiB: 64, iterations: 1),
      );
    });

    test('restores on another device with the passphrase', () async {
      final backupFile = await cheap.createEncryptedBackup(
        passphrase: 'correct horse',
      );
      expect(await cheap.requiresPassphrase(backupFile), isTrue);

      // A new phone: empty secure storage, so a different device key.
      final otherDevice = BackupService(
        keyManager: EncryptionKeyManager(storage: _FakeSecureStorage()),
        settingsDataSource: dataSource,
        readDatabaseBytes: () async => Uint8List(0),
        restoreDatabaseBytes: (bytes) async {
          databaseBytes = Uint8List.fromList(bytes);
        },
      );
      databaseBytes = Uint8List.fromList('mutated-db'.codeUnits);

      await otherDevice.restoreFromFile(
        backupFile,
        passphrase: 'correct horse',
      );

      expect(String.fromCharCodes(databaseBytes), 'initial-db');
    });

    test('asks for the passphrase and rejects a wrong one', () async {
      final backupFile = await cheap.createEncryptedBackup(
        passphrase: 'correct horse',
      );

      expect(
        () => cheap.restoreFromFile(backupFile),
        throwsA(isA<BackupPassphraseRequired>()),
      );
      expect(
        () => cheap.restoreFromFile(backupFile, passphrase: 'wrong'),
        throwsA(
          isA<BackupKeyMismatch>().having(
            (e) => e.usedPassphrase,
            'usedPassphrase',
            isTrue,
          ),
        ),
      );
    });

    test(
      'a device-key backup on another device reports the mismatch',
      () async {
        final backupFile = await service.createEncryptedBackup();
        expect(await service.requiresPassphrase(backupFile), isFalse);

        final otherDevice = BackupService(
          keyManager: EncryptionKeyManager(storage: _FakeSecureStorage()),
          settingsDataSource: dataSource,
          readDatabaseBytes: () async => Uint8List(0),
          restoreDatabaseBytes: (_) async {},
        );

        expect(
          () => otherDevice.restoreFromFile(backupFile),
          throwsA(
            isA<BackupKeyMismatch>().having(
              (e) => e.usedPassphrase,
              'usedPassphrase',
              isFalse,
            ),
          ),
        );
      },
    );
  });

  test('restore replaces data outside Isar even when the backup has none',
      () async {
    final extras = _FakeExtrasSource();
    final withExtras = BackupService(
      keyManager: EncryptionKeyManager(storage: secureStorage),
      settingsDataSource: dataSource,
      readDatabaseBytes: () async => Uint8List.fromList(databaseBytes),
      restoreDatabaseBytes: (bytes) async {
        databaseBytes = Uint8List.fromList(bytes);
      },
      extrasSource: extras,
    );

    final backupFile = await withExtras.createEncryptedBackup();
    await withExtras.restoreFromFile(backupFile);

    // Called with an empty map, so the source clears what is on the device.
    expect(extras.imported, isEmpty);
    expect(extras.imported, isNotNull);
  });

  test('rejects a backup whose key settings are out of bounds', () async {
    final cheap = BackupService(
      keyManager: EncryptionKeyManager(storage: secureStorage),
      settingsDataSource: dataSource,
      readDatabaseBytes: () async => Uint8List.fromList(databaseBytes),
      restoreDatabaseBytes: (_) async {},
      passphraseKdf: const BackupPassphraseKdf(memoryKiB: 64, iterations: 1),
    );
    final backupFile = await cheap.createEncryptedBackup(passphrase: 'pass1234');
    final manifest =
        jsonDecode(await backupFile.readAsString()) as Map<String, dynamic>;
    (manifest['kdf'] as Map<String, dynamic>)['memoryKiB'] = 1 << 30;
    await backupFile.writeAsString(jsonEncode(manifest));

    expect(
      () => cheap.restoreFromFile(backupFile, passphrase: 'pass1234'),
      throwsA(isA<FormatException>()),
    );
  });
}
