import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:isar/isar.dart';
import 'package:life_app/models/life_buddy_state_local.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/repositories/session_repository.dart';
import 'package:life_app/repositories/settings_repository.dart';
import 'package:life_app/services/backup/backup_service.dart';
import 'package:life_app/services/backup/encryption_key_manager.dart';
import 'package:life_app/services/db.dart';
import 'package:path_provider/path_provider.dart';

// Public fixture key for synthetic QA records only. Never use for real backups.
const _fixtureCode =
    '01234567-89ABCDEF-01234567-89ABCDEF-01234567-89ABCDEF-01234567-89ABCDEF';

/// Run on disposable installations. The host copies the synthetic export to
/// the separate receiving installation. Neither path clears pre-existing data.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('portable database moves between separate native installations',
      (tester) async {
    const exporting = bool.fromEnvironment('LIFEAPP_EXPORT_BACKUP_FIXTURE');
    final directory = await getApplicationDocumentsDirectory();
    final db = await DB.instance();
    expect(await db.sessions.count(), 0,
        reason: 'Use a fresh QA installation; never clear user records.');
    final settings = SettingsRepository(db);
    await settings.ensure();
    final keys = EncryptionKeyManager();
    final service = BackupService(
        keyManager: keys,
        settingsDataSource: IsarBackupSettingsDataSource(settings));
    Future<void> waitForFile(File file) async {
      final clock = Stopwatch()..start();
      while (
          !await file.exists() && clock.elapsed < const Duration(seconds: 90)) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      expect(await file.exists(), isTrue,
          reason: 'Host fixture handoff timed out');
    }

    if (exporting) {
      await settings.update((s) {
        s.theme = 'dark';
        s.focusMinutes = 19;
        s.deviceId = 'qa-source-device';
        s.lastKnownPremium = true;
        s.routinePersonalizationSyncEnabled = true;
        s.notificationPrefs.focusComplete = false;
      });
      await SessionRepository(db).add(Session()
        ..type = 'focus'
        ..deviceId = 'qa-source-device'
        ..startedAt = DateTime(2026, 9, 19, 10)
        ..endedAt = DateTime(2026, 9, 19, 10, 1)
        ..activeSeconds = 60
        ..note = 'Synthetic cross-platform backup fixture');
      await db.writeTxn(() async {
        await db.lifeBuddyStateLocals
            .put(LifeBuddyStateLocal()..experience = 42);
      });
      final file =
          await service.createEncryptedBackup(recoveryCode: _fixtureCode);
      // The key must never be persisted or needed for a v2 export.
      expect(await keys.readExistingKey(), isNull);
      debugPrint('PORTABLE_EXPORT_FILE: ${file.path}');
      debugPrint('PORTABLE_EXPORT_ACK: ${directory.path}/portable_export_done');
      await waitForFile(File('${directory.path}/portable_export_done'));
    } else {
      await settings.update((s) => s.deviceId = 'qa-target-device');
      final file = File('${directory.path}/portable_import.lifeappbackup');
      debugPrint('PORTABLE_IMPORT_FILE: ${file.path}');
      await waitForFile(file);
      expect(await keys.readExistingKey(), isNull);
      final archive = await service.openBackup(file);
      expect(archive.metadata.requiresRecoveryCode, isTrue);
      await service.restorePrepared(
          await service.prepareArchive(archive, recoveryCode: _fixtureCode));
      final rows = await db.sessions.where().findAll();
      expect(rows, hasLength(1));
      expect(rows.single.note, 'Synthetic cross-platform backup fixture');
      expect(rows.single.activeSeconds, 60);
      final restored = await settings.ensure();
      expect(restored.deviceId, 'qa-target-device');
      expect(restored.theme, 'dark');
      expect(restored.focusMinutes, 19);
      expect(restored.lastKnownPremium, isFalse);
      expect(restored.routinePersonalizationSyncEnabled, isFalse);
      expect(restored.notificationPrefs.focusComplete, isTrue);
      expect((await db.lifeBuddyStateLocals.get(0))!.experience, 42);
      expect(await keys.readExistingKey(), isNull);
      await settings.update((s) => s.focusMinutes = 17);
      expect((await settings.ensure()).focusMinutes, 17);
      debugPrint(
          'PORTABLE_IMPORT_OK: record, character and preferences restored; '
          'current identity, entitlement and consent retained; no device key');
    }
    await db.close();
  }, timeout: const Timeout(Duration(minutes: 3)));
}
