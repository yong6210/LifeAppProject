import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/l10n/l10n_loader.dart';
import 'package:life_app/providers/db_provider.dart';
import 'package:life_app/providers/online_services_policy.dart';
import 'package:life_app/providers/remote_config_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/repositories/settings_repository.dart';
import 'package:life_app/services/analytics/backup_provider_config_analytics.dart';
import 'package:life_app/services/backup/backup_banner_service.dart';
import 'package:life_app/services/backup/backup_provider_catalog.dart';
import 'package:life_app/services/backup/backup_reminder_service.dart';
import 'package:life_app/services/backup/backup_service.dart';
import 'package:life_app/services/backup/encryption_key_manager.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

final sharedPreferencesProvider = FutureProvider<SharedPreferences>((
  ref,
) async {
  return SharedPreferences.getInstance();
});

final backupServiceProvider = FutureProvider<BackupService>((ref) async {
  final isar = await ref.watch(isarProvider.future);
  return BackupService(
    keyManager: EncryptionKeyManager(),
    settingsDataSource: IsarBackupSettingsDataSource(
      SettingsRepository(isar),
    ),
  );
});

enum BackupOutcome { saved, exportUnconfirmed, restored }

final backupShareProvider = Provider<Future<ShareResult> Function(ShareParams)>(
  (ref) => SharePlus.instance.share,
);

final backupControllerProvider =
    AsyncNotifierProvider<BackupController, BackupOutcome?>(
  BackupController.new,
);

class BackupController extends AsyncNotifier<BackupOutcome?> {
  late BackupService _backupService;

  @override
  Future<BackupOutcome?> build() async {
    _backupService = await ref.watch(backupServiceProvider.future);
    return null;
  }

  Future<void> performBackup({
    required Future<String?> Function() requestRecoveryCode,
    required Rect? Function() sharePositionOrigin,
    required Future<bool> Function(String fileName) confirmSaved,
    bool share = false,
  }) async {
    if (state.isLoading) return;
    state = const AsyncLoading();
    try {
      final code = await requestRecoveryCode();
      if (code == null) {
        state = const AsyncData(null);
        return;
      }
      final file =
          await _backupService.createEncryptedBackup(recoveryCode: code);
      // Resolve after the code dialog/file creation: layout or route can change.
      final origin = sharePositionOrigin();
      if (origin == null || origin.isEmpty) {
        state = const AsyncData(null);
        return;
      }
      final l10n = await loadAppLocalizations();
      var confirmationFileName = file.uri.pathSegments.last;
      if (share) {
        final xFile = XFile(
          file.path,
          mimeType: 'application/json',
          name: file.uri.pathSegments.last,
        );
        final shareResult = await ref.read(backupShareProvider)(
          ShareParams(
            files: [xFile],
            sharePositionOrigin: origin,
            subject: l10n.tr('backup_share_subject'),
            text: l10n.tr('backup_share_text'),
          ),
        );
        if (shareResult.status == ShareResultStatus.dismissed) {
          state = const AsyncData(null);
          return;
        }
      } else {
        final bytes = await file.readAsBytes();
        final destination = await FilePicker.platform.saveFile(
          dialogTitle: l10n.tr('backup_save_picker_title'),
          fileName: file.uri.pathSegments.last,
          type: FileType.any,
          bytes: bytes,
        );
        if (destination == null) {
          state = const AsyncData(null);
          return;
        }
        // The user may rename the file in the native picker. Only use the
        // returned basename: Android 8.3.7 fabricates a Downloads parent even
        // when another provider was selected, so it is not a reliable location.
        confirmationFileName = p.basename(destination);
        // Mobile implementations write the supplied bytes. Desktop pickers
        // return a path only; never treat an Android content URI as a File.
        if (!Platform.isAndroid && !Platform.isIOS) {
          await File(destination).writeAsBytes(bytes, flush: true);
        }
      }
      // Even "success" only means a destination accepted the share. It does
      // not prove the file is safely stored; "unavailable" proves even less.
      if (await confirmSaved(confirmationFileName)) {
        await _backupService.recordConfirmedBackup(file);
        state = const AsyncData(BackupOutcome.saved);
      } else {
        state = const AsyncData(BackupOutcome.exportUnconfirmed);
      }
      ref.invalidate(settingsFutureProvider);
    } catch (error, stack) {
      await _logFailure('backup', error);
      state = AsyncError(error, stack);
      ref.invalidate(settingsFutureProvider);
    }
  }

  void _checkRestoreAllowed() {
    final timer = ref.read(timerControllerProvider);
    if (timer.isRunning || timer.sessionStartedAt != null) {
      throw const BackupRestoreException('backup_restore_timer_active');
    }
    if (ref.read(onlineServicesPolicyProvider).syncEnabled) {
      throw const BackupRestoreException('backup_restore_sync_active');
    }
  }

  Future<void> _logFailure(String action, Object error) async {
    try {
      await _backupService.logFailure(action: action, error: error);
    } catch (_) {
      // Preserve the original failure even if recording its history fails.
    }
  }

  Future<void> performRestore({
    required Future<bool> Function(BackupMetadata metadata) confirm,
    Future<String?> Function()? requestRecoveryCode,
  }) async {
    if (state.isLoading) return;
    state = const AsyncLoading();
    try {
      _checkRestoreAllowed();
      final l10n = await loadAppLocalizations();
      final result = await FilePicker.platform.pickFiles(
        dialogTitle: l10n.tr('backup_picker_title'),
        // Native MIME registries do not recognize .lifeappbackup. Validate
        // size, manifest and authenticated ciphertext after selection instead.
        type: FileType.any,
        withData: false,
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
      final archive = await _backupService.openBackup(file);
      String? code;
      if (archive.metadata.requiresRecoveryCode) {
        code = await requestRecoveryCode?.call();
        if (code == null) {
          state = const AsyncData(null);
          return;
        }
      }
      final prepared =
          await _backupService.prepareArchive(archive, recoveryCode: code);
      if (!await confirm(prepared.metadata)) {
        state = const AsyncData(null);
        return;
      }
      _checkRestoreAllowed();
      await _backupService.restorePrepared(prepared);
      state = const AsyncData(BackupOutcome.restored);
      ref.invalidate(settingsFutureProvider);
    } catch (error, stack) {
      await _logFailure('restore', error);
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

final backupProviderOptionsProvider = Provider<List<BackupProviderOption>>((
  ref,
) {
  final remoteConfig = ref.watch(remoteConfigProvider);
  return remoteConfig.maybeWhen(
    data: (snapshot) {
      final result = parseBackupProviderOptions(
        snapshot.backupProviderOptionsJson,
      );
      unawaited(BackupProviderConfigAnalytics.logConfigResolved(result));
      return result.options;
    },
    orElse: () => defaultBackupProviderOptions,
  );
});
