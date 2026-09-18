import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/timer_plan.dart';
import 'package:life_app/features/timer/timer_state.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/backup_providers.dart';
import 'package:life_app/providers/online_services_policy.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/services/backup/backup_service.dart';
import 'package:life_app/services/backup/backup_recovery_code.dart';
import 'package:life_app/services/backup/encryption_key_manager.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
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

class _FakePathProviderPlatform extends PathProviderPlatform {
  _FakePathProviderPlatform(this.tempPath);

  final String tempPath;

  @override
  Future<String?> getTemporaryPath() async => tempPath;

  @override
  Future<String?> getApplicationDocumentsPath() async => tempPath;
}

class _Picker extends FilePicker {
  File? file;
  String? saveDestination;
  Uint8List? exportedBytes;
  Object? saveError;
  Object? pickError;
  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async {
    expect(type, FileType.any);
    expect(allowedExtensions, isNull);
    expect(fileName, endsWith('.lifeappbackup'));
    exportedBytes = bytes;
    if (saveError != null) throw saveError!;
    return saveDestination;
  }

  int calls = 0;
  FileType? selectedType;
  List<String>? selectedExtensions;
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    calls++;
    if (pickError != null) throw pickError!;
    selectedType = type;
    selectedExtensions = allowedExtensions;
    return file == null
        ? null
        : FilePickerResult([
            PlatformFile(
                path: file!.path,
                name: 'backup.lifeappbackup',
                size: file!.lengthSync()),
          ]);
  }
}

class _Timer extends TimerController {
  _Timer(this.started);
  final bool started;
  @override
  TimerState build() => TimerState.idle(
        plan: TimerPlanFactory.createPlan('focus', Settings()),
        soundEnabled: false,
      ).copyWith(sessionStartedAt: started ? DateTime(2026, 9, 19) : null);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FilePicker.platform = _Picker();
  late Uint8List databaseBytes;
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
    dataSource = _FakeSettingsDataSource(Settings()..schemaVersion = 1);
    secureStorage = _FakeSecureStorage();
    service = BackupService(
      keyManager: EncryptionKeyManager(storage: secureStorage),
      settingsDataSource: dataSource,
      readDatabaseBytes: () async => Uint8List.fromList(databaseBytes),
      restoreDatabaseBytes: (bytes) async {
        databaseBytes = Uint8List.fromList(bytes);
      },
    );
  });

  tearDown(() {
    PathProviderPlatform.instance = originalPathProvider;
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test(
      'portable backup opens without original device key and never stores code',
      () async {
    final code = BackupRecoveryCode.generate();
    final file = await service.createEncryptedBackup(recoveryCode: code);
    expect(secureStorage._storage, isEmpty);
    expect((await service.readMetadata(file)).requiresRecoveryCode, isTrue);
    expect(await file.readAsString(), isNot(contains(code)));
    expect(await file.readAsString(), isNot(contains('initial-db')));
    final otherStorage = _FakeSecureStorage();
    final other = BackupService(
      keyManager: EncryptionKeyManager(storage: otherStorage),
      settingsDataSource: _FakeSettingsDataSource(Settings()),
      restoreDatabaseBytes: (bytes) async => databaseBytes = bytes,
    );
    databaseBytes = Uint8List.fromList('new-device'.codeUnits);
    await other.restoreFromFile(file,
        recoveryCode: code.toLowerCase().replaceAll('-', ' '));
    expect(String.fromCharCodes(databaseBytes), 'initial-db');
    expect(otherStorage._storage, isEmpty);
  });

  test('wrong or missing recovery code never changes records or leaks input',
      () async {
    final file = await service.createEncryptedBackup(
        recoveryCode: BackupRecoveryCode.generate());
    databaseBytes = Uint8List.fromList('keep'.codeUnits);
    for (final code in [
      null,
      'private-invalid-input',
      BackupRecoveryCode.generate()
    ]) {
      await expectLater(
          service.restoreFromFile(file, recoveryCode: code),
          throwsA(isA<BackupRestoreException>().having((e) => e.toString(),
              'safe error', isNot(contains('private-invalid-input')))));
      expect(String.fromCharCodes(databaseBytes), 'keep');
    }
  });

  test('portable metadata is authenticated and open archive is immutable',
      () async {
    final code = BackupRecoveryCode.generate();
    final file = await service.createEncryptedBackup(recoveryCode: code);
    final archive = await service.openBackup(file);
    final original =
        jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    databaseBytes = Uint8List.fromList('keep'.codeUnits);
    for (final field in [
      'createdAt',
      'schemaVersion',
      'nonce',
      'mac',
      'ciphertext'
    ]) {
      final changed = Map<String, dynamic>.from(original);
      if (field == 'createdAt') {
        changed[field] = DateTime.utc(2000).toIso8601String();
      } else if (field == 'schemaVersion') {
        changed[field] = 2;
      } else {
        final bytes = base64Decode(changed[field] as String);
        bytes[0] ^= 1;
        changed[field] = base64Encode(bytes);
      }
      await file.writeAsString(jsonEncode(changed));
      await expectLater(service.restoreFromFile(file, recoveryCode: code),
          throwsA(isA<BackupRestoreException>()));
      expect(String.fromCharCodes(databaseBytes), 'keep');
    }
    await file.writeAsString('changed while entering code');
    await service.restorePrepared(
        await service.prepareArchive(archive, recoveryCode: code));
    expect(String.fromCharCodes(databaseBytes), 'initial-db');
  });

  test('unsupported portable fields and oversized files are rejected',
      () async {
    final code = BackupRecoveryCode.generate();
    final file = await service.createEncryptedBackup(recoveryCode: code);
    final original =
        jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    for (final field in ['keyMode', 'cipher', 'scope', 'version']) {
      final changed = Map<String, dynamic>.from(original)
        ..[field] = 'unsupported';
      await file.writeAsString(jsonEncode(changed));
      await expectLater(
          service.openBackup(file), throwsA(isA<BackupRestoreException>()));
    }
    final handle = await file.open(mode: FileMode.write);
    await handle.truncate(BackupService.maxBackupFileBytes + 1);
    await handle.close();
    await expectLater(
        service.openBackup(file), throwsA(isA<BackupRestoreException>()));
    expect(String.fromCharCodes(databaseBytes), 'initial-db');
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
      completion(isNull),
    );

    await service.recordConfirmedBackup(backupFile);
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
  test('backup accepts a fixed-length history read from storage', () async {
    final original = List<BackupLogEntry>.empty(growable: false);
    await dataSource.update((settings) => settings.backupHistory = original);
    final file = await service.createEncryptedBackup();
    expect((await dataSource.ensure()).backupHistory, isEmpty);
    await service.recordConfirmedBackup(file);
    final saved = await dataSource.ensure();
    expect(file.existsSync(), isTrue);
    expect(saved.backupHistory.single.status, 'success');
    expect(saved.backupHistory.single.action, 'backup');
    expect(saved.lastBackupAt, isNotNull);
    expect(original, isEmpty);
  });

  test('failure logs preserve newest history and trim a fixed-length list',
      () async {
    final original = List.generate(
        20,
        (index) => BackupLogEntry()
          ..timestamp =
              DateTime.utc(2026, 9, 19).subtract(Duration(days: index))
          ..action = 'backup'
          ..status = 'success',
        growable: false);
    await dataSource.update((settings) => settings.backupHistory = original);
    await service.logFailure(action: 'restore', error: StateError('example'));
    final history = (await dataSource.ensure()).backupHistory;
    expect(history, hasLength(20));
    expect(history.first.status, 'failure');
    expect(history.first.action, 'restore');
    expect(history[1], same(original[0]));
    expect(history.last, same(original[18]));
    expect(original, hasLength(20));
    expect(original.first.status, 'success');
  });
  test('missing key never creates a new key or overwrites records', () async {
    final file = await service.createEncryptedBackup();
    final otherStorage = _FakeSecureStorage();
    var writes = 0;
    final other = BackupService(
      keyManager: EncryptionKeyManager(storage: otherStorage),
      settingsDataSource: dataSource,
      restoreDatabaseBytes: (_) async {
        writes++;
      },
    );
    await expectLater(
        other.restoreFromFile(file),
        throwsA(isA<BackupRestoreException>().having(
            (e) => e.messageKey, 'message', 'backup_restore_missing_key')));
    expect(otherStorage._storage, isEmpty);
    expect(writes, 0);
  });

  test('damaged ciphertext and unknown versions preserve current records',
      () async {
    final file = await service.createEncryptedBackup();
    final manifest =
        jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    databaseBytes = Uint8List.fromList('keep-current'.codeUnits);
    final cipher = base64Decode(manifest['ciphertext'] as String);
    cipher[0] ^= 1;
    manifest['ciphertext'] = base64Encode(cipher);
    await file.writeAsString(jsonEncode(manifest));
    await expectLater(
        service.restoreFromFile(file),
        throwsA(isA<BackupRestoreException>().having(
            (e) => e.messageKey, 'message', 'backup_restore_wrong_key')));
    expect(String.fromCharCodes(databaseBytes), 'keep-current');
    manifest['version'] = 999;
    await file.writeAsString(jsonEncode(manifest));
    await expectLater(
        service.restoreFromFile(file),
        throwsA(isA<BackupRestoreException>().having(
            (e) => e.messageKey, 'message', 'backup_restore_invalid_file')));
    expect(String.fromCharCodes(databaseBytes), 'keep-current');
  });

  test(
      'prepared restore uses the selected bytes even if the file later changes',
      () async {
    final file = await service.createEncryptedBackup();
    final prepared = await service.prepareRestore(file);
    databaseBytes = Uint8List.fromList('current'.codeUnits);
    await file.writeAsString('changed after confirmation preview');
    await service.restorePrepared(prepared);
    expect(String.fromCharCodes(databaseBytes), 'initial-db');
  });
  Future<ProviderContainer> controllerContainer(
      {bool started = false,
      bool sync = false,
      Future<ShareResult> Function(ShareParams)? share}) async {
    final container = ProviderContainer(overrides: [
      backupServiceProvider.overrideWith((ref) async => service),
      if (share != null) backupShareProvider.overrideWithValue(share),
      // Restore invalidates this provider. Keep the fake service's settings
      // boundary consistent instead of starting a native DB during teardown.
      settingsFutureProvider.overrideWith((ref) => dataSource.ensure()),
      timerControllerProvider.overrideWith(() => _Timer(started)),
      onlineServicesPolicyProvider
          .overrideWithValue(OnlineServicesPolicy(accounts: sync, sync: sync)),
    ]);
    addTearDown(container.dispose);
    await container.read(backupControllerProvider.future);
    return container;
  }

  test('picker cancellation and declined replacement never report success',
      () async {
    final originalPicker = FilePicker.platform;
    final picker = _Picker();
    FilePicker.platform = picker;
    addTearDown(() => FilePicker.platform = originalPicker);
    final container = await controllerContainer();
    final controller = container.read(backupControllerProvider.notifier);
    await controller.performRestore(
        confirm: (_) async => throw StateError('No file selected'));
    expect(container.read(backupControllerProvider).requireValue, isNull);
    expect(picker.selectedType, FileType.any);
    expect(picker.selectedExtensions, isNull);
    picker.file = await service.createEncryptedBackup();
    databaseBytes = Uint8List.fromList('keep-current'.codeUnits);
    await controller.performRestore(confirm: (_) async => false);
    expect(container.read(backupControllerProvider).requireValue, isNull);
    expect(String.fromCharCodes(databaseBytes), 'keep-current');
  });

  test(
      'confirmation blocks duplicate restore and uses only the selected snapshot',
      () async {
    final originalPicker = FilePicker.platform;
    final picker = _Picker()..file = await service.createEncryptedBackup();
    FilePicker.platform = picker;
    addTearDown(() => FilePicker.platform = originalPicker);
    final container = await controllerContainer();
    final controller = container.read(backupControllerProvider.notifier);
    final entered = Completer<void>();
    final answer = Completer<bool>();
    databaseBytes = Uint8List.fromList('current'.codeUnits);
    final restore = controller.performRestore(confirm: (_) {
      entered.complete();
      return answer.future;
    });
    await entered.future;
    await controller.performRestore(confirm: (_) async => true);
    expect(picker.calls, 1);
    expect(String.fromCharCodes(databaseBytes), 'current');
    answer.complete(true);
    await restore;
    expect(container.read(backupControllerProvider).requireValue,
        BackupOutcome.restored);
    expect(String.fromCharCodes(databaseBytes), 'initial-db');
  });

  test(
      'portable restore cancellation preserves records, correct code restores selected archive',
      () async {
    final code = BackupRecoveryCode.generate();
    final originalPicker = FilePicker.platform;
    final picker = _Picker()
      ..file = await service.createEncryptedBackup(recoveryCode: code);
    FilePicker.platform = picker;
    addTearDown(() => FilePicker.platform = originalPicker);
    final container = await controllerContainer();
    final controller = container.read(backupControllerProvider.notifier);
    databaseBytes = Uint8List.fromList('keep'.codeUnits);
    await controller.performRestore(
        requestRecoveryCode: () async => null,
        confirm: (_) async => throw StateError('Cancelled code prompt'));
    expect(container.read(backupControllerProvider).requireValue, isNull);
    expect(String.fromCharCodes(databaseBytes), 'keep');
    await controller.performRestore(
        requestRecoveryCode: () async {
          await picker.file!.writeAsString('replaced while entering code');
          return code;
        },
        confirm: (metadata) async => metadata.requiresRecoveryCode);
    expect(container.read(backupControllerProvider).requireValue,
        BackupOutcome.restored);
    expect(String.fromCharCodes(databaseBytes), 'initial-db');
  });

  test('cancelled recovery-code setup creates no backup and reports no success',
      () async {
    final container = await controllerContainer();
    await container.read(backupControllerProvider.notifier).performBackup(
          share: true,
          requestRecoveryCode: () async => null,
          sharePositionOrigin: () => const Rect.fromLTWH(10, 20, 100, 50),
          confirmSaved: (_) async => throw StateError('Cancelled setup'),
        );
    expect(container.read(backupControllerProvider).requireValue, isNull);
    expect(tempDir.listSync(), isEmpty);
    expect(secureStorage._storage, isEmpty);
  });

  for (final save in [false, true]) {
    test('local file save / destination selected $save', () async {
      final originalPicker = FilePicker.platform;
      final destination =
          File(p.join(tempDir.path, '공부 백업 100%.lifeappbackup'));
      final picker = _Picker()
        ..saveDestination = save ? destination.path : null;
      FilePicker.platform = picker;
      addTearDown(() => FilePicker.platform = originalPicker);
      final container = await controllerContainer(
          share: (_) async => throw StateError('Local save must not share'));
      final code = BackupRecoveryCode.generate();
      var confirmations = 0;
      await container.read(backupControllerProvider.notifier).performBackup(
            requestRecoveryCode: () async => code,
            sharePositionOrigin: () => const Rect.fromLTWH(1, 1, 10, 10),
            confirmSaved: (fileName) async {
              confirmations++;
              expect(fileName, '공부 백업 100%.lifeappbackup');
              expect(fileName, isNot(contains(tempDir.path)));
              return true;
            },
          );
      expect(picker.exportedBytes, isNotEmpty);
      expect(confirmations, save ? 1 : 0);
      expect(
          (await dataSource.ensure()).lastBackupAt, save ? isNotNull : isNull);
      expect(container.read(backupControllerProvider).requireValue,
          save ? BackupOutcome.saved : null);
      if (save) {
        expect(await destination.readAsBytes(), picker.exportedBytes);
        databaseBytes = Uint8List.fromList('changed'.codeUnits);
        await service.restoreFromFile(destination, recoveryCode: code);
        expect(String.fromCharCodes(databaseBytes), 'initial-db');
      }
    });
  }

  test('native save error preserves previous backup and allows a fresh retry',
      () async {
    final originalPicker = FilePicker.platform;
    final picker = _Picker()
      ..saveError = const FileSystemException('No space left');
    FilePicker.platform = picker;
    addTearDown(() => FilePicker.platform = originalPicker);
    final previous = DateTime.utc(2026, 1, 1);
    await dataSource.update((s) => s.lastBackupAt = previous);
    final container = await controllerContainer();
    final controller = container.read(backupControllerProvider.notifier);
    var confirmations = 0;
    Future<void> attempt() => controller.performBackup(
          requestRecoveryCode: () async => BackupRecoveryCode.generate(),
          sharePositionOrigin: () => const Rect.fromLTWH(1, 1, 10, 10),
          confirmSaved: (_) async {
            confirmations++;
            return true;
          },
        );
    await attempt();
    expect(container.read(backupControllerProvider).hasError, isTrue);
    expect(confirmations, 0);
    expect((await dataSource.ensure()).lastBackupAt, previous);
    expect((await dataSource.ensure()).backupHistory.single.status, 'failure');
    picker.saveError = null;
    picker.saveDestination = p.join(tempDir.path, 'retry.lifeappbackup');
    await attempt();
    expect(container.read(backupControllerProvider).requireValue,
        BackupOutcome.saved);
    expect(confirmations, 1);
    expect(
        (await dataSource.ensure()).backupHistory.map((entry) => entry.status),
        ['success', 'failure']);
  });

  test(
      'picker failure and unrelated file leave records intact; retry can restore',
      () async {
    final originalPicker = FilePicker.platform;
    final picker = _Picker()
      ..pickError = const FileSystemException('Provider unavailable');
    FilePicker.platform = picker;
    addTearDown(() => FilePicker.platform = originalPicker);
    final container = await controllerContainer();
    final controller = container.read(backupControllerProvider.notifier);
    var confirmations = 0;
    final code = BackupRecoveryCode.generate();
    final valid = await service.createEncryptedBackup(recoveryCode: code);
    databaseBytes = Uint8List.fromList('keep current records'.codeUnits);
    Future<void> attempt() => controller.performRestore(
          requestRecoveryCode: () async => code,
          confirm: (_) async {
            confirmations++;
            return true;
          },
        );
    await attempt();
    expect(container.read(backupControllerProvider).hasError, isTrue);
    expect(String.fromCharCodes(databaseBytes), 'keep current records');
    picker.pickError = null;
    picker.file = await File(p.join(tempDir.path, 'ordinary.txt'))
        .writeAsString('not a backup');
    await attempt();
    expect(container.read(backupControllerProvider).error,
        isA<BackupRestoreException>());
    expect(String.fromCharCodes(databaseBytes), 'keep current records');
    expect(confirmations, 0);
    picker.file = valid;
    await attempt();
    expect(container.read(backupControllerProvider).requireValue,
        BackupOutcome.restored);
    expect(String.fromCharCodes(databaseBytes), 'initial-db');
    expect(confirmations, 1);
  });

  for (final status in ShareResultStatus.values) {
    for (final confirmed in [false, true]) {
      test('share $status / saved $confirmed records only verified storage',
          () async {
        ShareParams? received;
        var confirmationCalls = 0;
        final container = await controllerContainer(share: (params) async {
          received = params;
          return ShareResult('test', status);
        });
        await container.read(backupControllerProvider.notifier).performBackup(
              share: true,
              requestRecoveryCode: () async => BackupRecoveryCode.generate(),
              sharePositionOrigin: () => const Rect.fromLTWH(10, 20, 100, 50),
              confirmSaved: (fileName) async {
                confirmationCalls++;
                expect(fileName, endsWith('.lifeappbackup'));
                return confirmed;
              },
            );
        expect(received!.sharePositionOrigin,
            const Rect.fromLTWH(10, 20, 100, 50));
        expect(received!.files, hasLength(1));
        final dismissed = status == ShareResultStatus.dismissed;
        final saved = !dismissed && confirmed;
        expect(confirmationCalls, dismissed ? 0 : 1);
        final settings = await dataSource.ensure();
        expect(settings.lastBackupAt, saved ? isNotNull : isNull);
        expect(settings.backupHistory, hasLength(saved ? 1 : 0));
        expect(
            container.read(backupControllerProvider).requireValue,
            dismissed
                ? null
                : saved
                    ? BackupOutcome.saved
                    : BackupOutcome.exportUnconfirmed);
      });
    }
  }

  test('share failure does not advance backup date or success history',
      () async {
    final previous = DateTime.utc(2026, 1, 1);
    await dataSource.update((s) => s.lastBackupAt = previous);
    final container = await controllerContainer(
        share: (_) async => throw StateError('Share unavailable'));
    await container.read(backupControllerProvider.notifier).performBackup(
          share: true,
          requestRecoveryCode: () async => BackupRecoveryCode.generate(),
          sharePositionOrigin: () => const Rect.fromLTWH(10, 20, 100, 50),
          confirmSaved: (_) async => throw StateError('Should not confirm'),
        );
    expect(container.read(backupControllerProvider).hasError, isTrue);
    final settings = await dataSource.ensure();
    expect(settings.lastBackupAt, previous);
    expect(settings.backupHistory.single.status, 'failure');
  });

  test('departed backup screen never opens share sheet or marks success',
      () async {
    final container = await controllerContainer(
        share: (_) async => throw StateError('Do not share'));
    await container.read(backupControllerProvider.notifier).performBackup(
          share: true,
          requestRecoveryCode: () async => BackupRecoveryCode.generate(),
          sharePositionOrigin: () => null,
          confirmSaved: (_) async => throw StateError('Do not confirm'),
        );
    expect(container.read(backupControllerProvider).requireValue, isNull);
    expect((await dataSource.ensure()).lastBackupAt, isNull);
  });

  test('paused timer and cloud sync block restore before picking a file',
      () async {
    final originalPicker = FilePicker.platform;
    final picker = _Picker();
    FilePicker.platform = picker;
    addTearDown(() => FilePicker.platform = originalPicker);
    for (final started in [true, false]) {
      final container =
          await controllerContainer(started: started, sync: !started);
      await container
          .read(backupControllerProvider.notifier)
          .performRestore(confirm: (_) async => true);
      expect(container.read(backupControllerProvider).error,
          isA<BackupRestoreException>());
    }
    expect(picker.calls, 0);
  });
}
