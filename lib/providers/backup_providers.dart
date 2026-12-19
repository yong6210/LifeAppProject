import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/l10n/l10n_loader.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/db_provider.dart';
import 'package:life_app/providers/journal_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/repositories/settings_repository.dart';
import 'package:life_app/services/backup/backup_service.dart';
import 'package:life_app/services/backup/encryption_key_manager.dart';
import 'package:life_app/services/backup/backup_reminder_service.dart';
import 'package:life_app/services/backup/backup_banner_service.dart';
import 'package:life_app/services/db.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

final sharedPreferencesProvider = FutureProvider<SharedPreferences>((
  ref,
) async {
  return SharedPreferences.getInstance();
});

final backupControllerProvider = AsyncNotifierProvider<BackupController, void>(
  BackupController.new,
);

class BackupController extends AsyncNotifier<void> {
  late BackupService _backupService;

  @override
  Future<void> build() async {
    final isar = await ref.watch(isarProvider.future);
    _backupService = BackupService(
      keyManager: EncryptionKeyManager(),
      settingsDataSource: IsarBackupSettingsDataSource(
        SettingsRepository(isar),
      ),
      // Include the Tasks tab and the journal, which are not stored in Isar.
      extrasSource: UserContentBackupExtras(),
    );
    state = const AsyncData(null);
  }

  /// [passphrase] makes the backup restorable on another phone.
  Future<void> performBackup({String? passphrase}) async {
    state = const AsyncLoading();
    try {
      final file = await _backupService.createEncryptedBackup(
        passphrase: passphrase,
      );
      final l10n = await loadAppLocalizations();
      final xFile = XFile(
        file.path,
        mimeType: 'application/json',
        name: file.uri.pathSegments.last,
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [xFile],
          subject: l10n.tr('backup_share_subject'),
          text: l10n.tr('backup_share_text'),
        ),
      );
      state = const AsyncData(null);
      ref.invalidate(settingsFutureProvider);
    } catch (error, stack) {
      await _backupService.logFailure(action: 'backup', error: error);
      state = AsyncError(error, stack);
      ref.invalidate(settingsFutureProvider);
    }
  }

  /// [askPassphrase] is called when the chosen file was protected with a
  /// passphrase; returning null cancels the restore.
  Future<void> performRestore({
    Future<String?> Function()? askPassphrase,
  }) async {
    state = const AsyncLoading();
    try {
      final l10n = await loadAppLocalizations();
      final result = await FilePicker.platform.pickFiles(
        dialogTitle: l10n.tr('backup_picker_title'),
        type: FileType.custom,
        allowedExtensions: [_backupService.backupFileExtension],
      );
      if (result == null || result.files.isEmpty) {
        state = const AsyncData(null);
        return;
      }
      final path = result.files.single.path;
      if (path == null) {
        throw FormatException(l10n.tr('backup_picker_path_error'));
      }
      final file = File(path);
      String? passphrase;
      if (await _backupService.requiresPassphrase(file)) {
        passphrase = await askPassphrase?.call();
        if (passphrase == null || passphrase.isEmpty) {
          state = const AsyncData(null);
          return;
        }
      }
      await _backupService.restoreFromFile(file, passphrase: passphrase);
      await DB.instance();
      state = const AsyncData(null);
      ref.invalidate(settingsFutureProvider);
      // Routines, to-dos and the journal live outside Isar; reload them so
      // the restored data shows without restarting the app.
      ref.invalidate(scheduleControllerProvider);
      ref.invalidate(journalEntriesProvider);
      ref.invalidate(dayStartHourProvider);
      ref.invalidate(routineRemindersEnabledProvider);
    } catch (error, stack) {
      await _backupService.logFailure(action: 'restore', error: error);
      state = AsyncError(error, stack);
      ref.invalidate(settingsFutureProvider);
    }
  }
}

final backupReminderServiceProvider = FutureProvider<BackupReminderService>((
  ref,
) async {
  final prefs = await ref.watch(sharedPreferencesProvider.future);
  return BackupReminderService(preferences: prefs);
});

final backupBannerServiceProvider = FutureProvider<BackupBannerService>((
  ref,
) async {
  return BackupBannerService.create();
});
