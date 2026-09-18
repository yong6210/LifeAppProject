/// Destructive synthetic-data harness for a FRESH disposable emulator/simulator.
/// Never distribute this binary. Ordinary lib/main.dart does not import it.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/account/local_data_lifecycle.dart';
import 'package:life_app/features/onboarding/onboarding_page.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/main.dart' as app;
import 'package:life_app/models/life_buddy_state_local.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/providers/online_services_policy.dart';
import 'package:life_app/repositories/session_repository.dart';
import 'package:life_app/repositories/settings_repository.dart';
import 'package:life_app/services/account/local_deletion_marker.dart';
import 'package:life_app/services/backup/backup_service.dart';
import 'package:life_app/services/backup/encryption_key_manager.dart';
import 'package:life_app/services/db.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Public test key for synthetic records ONLY. No actual user backup uses this.
const _testCode =
    '01234567-89ABCDEF-01234567-89ABCDEF-01234567-89ABCDEF-01234567-89ABCDEF';
const _fixtureNote = 'Synthetic process-deletion fixture';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!const bool.fromEnvironment('LIFEAPP_PROCESS_DELETE_QA') ||
      const String.fromEnvironment('FLAVOR') != 'dev') {
    runApp(const MaterialApp(home: Text('QA harness disabled')));
    return;
  }
  final support = await getApplicationSupportDirectory();
  final qa = Directory('${support.path}/process_deletion_qa');
  final report = File('${qa.path}/report.json');
  try {
    const policy = OnlineServicesPolicy.fromEnvironment();
    _require(
        !policy.requiresFirebase && !policy.purchases, 'Online QA refused');
    final previous = await report.exists()
        ? jsonDecode(await report.readAsString()) as Map<String, dynamic>
        : null;
    if (previous == null) {
      await _request(qa, report);
    } else {
      _require(previous['phase'] == 'requested', 'Unexpected QA phase');
      _require(previous['requestPid'] != pid, 'OS process did not change');
      await _verifyAfterRestart(qa, report, previous);
    }
  } catch (error, stack) {
    await qa.create(recursive: true);
    await _write(report, {'phase': 'failed', 'pid': pid, 'error': '$error'});
    debugPrint('PROCESS_DELETE_QA_FAILED: $error\n$stack');
  }
}

void _require(bool condition, String message) {
  if (!condition) throw StateError(message);
}

Future<void> _write(File file, Map<String, dynamic> value) async {
  final staged = File('${file.path}.tmp');
  await staged.writeAsString(jsonEncode(value), flush: true);
  await staged.rename(file.path);
}

Element? _find(bool Function(Element) predicate) {
  Element? found;
  void visit(Element element) {
    if (found != null) return;
    if (predicate(element)) {
      found = element;
    } else {
      element.visitChildren(visit);
    }
  }

  final root = WidgetsBinding.instance.rootElement;
  if (root != null) visit(root);
  return found;
}

Future<Element> _waitElement(bool Function(Element) predicate) async {
  final clock = Stopwatch()..start();
  while (clock.elapsed < const Duration(seconds: 45)) {
    final element = _find(predicate);
    if (element != null) return element;
    if (_find((e) => e.widget.key == const ValueKey('local-delete-failed')) !=
        null) {
      throw StateError('Deletion UI reported failure');
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw TimeoutException('QA app state not reached');
}

Future<void> _request(Directory qa, File report) async {
  final docs = await getApplicationDocumentsDirectory();
  final prefs = await SharedPreferences.getInstance();
  final marker = LocalDeletionMarker();
  _require(!await File('${docs.path}/life_app.isar').exists(),
      'Existing database: use a fresh disposable QA install');
  _require(prefs.getKeys().isEmpty && !await marker.isPending(),
      'Existing preferences/request: refusing to seed');
  final keys = EncryptionKeyManager();
  _require(await keys.readExistingKey() == null, 'Existing backup key');
  await qa.create(recursive: true);
  final db = await DB.instance();
  final settings = SettingsRepository(db);
  await settings.ensure();
  await settings.update((s) {
    s.hasCompletedOnboarding = true;
    s.locale = 'en';
    s.theme = 'light';
  });
  await SessionRepository(db).add(Session()
    ..type = 'focus'
    ..deviceId = 'synthetic-process-qa'
    ..startedAt = DateTime(2026, 9, 19, 10)
    ..endedAt = DateTime(2026, 9, 19, 10, 1)
    ..note = _fixtureNote);
  await db.writeTxn(() async {
    await db.lifeBuddyStateLocals.put(LifeBuddyStateLocal()..experience = 42);
  });
  final service = BackupService(
      keyManager: keys,
      settingsDataSource: IsarBackupSettingsDataSource(settings));
  await keys.obtainKey();
  final backup = await service.createEncryptedBackup(recoveryCode: _testCode);
  // Test-only preserved copy, outside the production deletion allowlist.
  // This simulates a separately held backup; it is NOT a system share-sheet test.
  await backup.copy('${qa.path}/preserved-backup.fixture');
  await prefs.setString('journal_entries_v1', 'synthetic journal');
  final cache = await getTemporaryDirectory();
  final owned = [
    File('${docs.path}/schedule_entries.json'),
    File('${docs.path}/sleep_sound_process_qa.m4a'),
    File('${cache.path}/share_plus/synthetic.pdf'),
  ];
  for (final file in owned) {
    await file.parent.create(recursive: true);
    await file.writeAsString('synthetic');
  }
  await app.main();
  final appElement = await _waitElement((e) => e.widget is app.MyApp);
  final container = ProviderScope.containerOf(appElement, listen: false);
  final timer = container.read(timerControllerProvider.notifier);
  await timer.setPreset('focus', 5);
  await timer.toggleStartStop().timeout(const Duration(seconds: 15));
  await Future<void>.delayed(const Duration(seconds: 2));
  _require(
      container.read(timerControllerProvider).isRunning, 'Timer not running');
  final remaining =
      container.read(timerControllerProvider).segmentRemainingSeconds;
  _require(remaining < 300 && remaining > 290, 'Timer did not tick');
  final alerts =
      await FlutterLocalNotificationsPlugin().pendingNotificationRequests();
  final foreground =
      Platform.isAndroid ? await FlutterForegroundTask.isRunningService : false;
  final host =
      _find((e) => e is StatefulElement && e.state is LocalDataLifecycleState)
          as StatefulElement;
  await (host.state as LocalDataLifecycleState)
      .requestDeletion(timer.stopForLocalDeletion);
  await _waitElement(
      (e) => e.widget.key == const ValueKey('local-delete-restart'));
  _require(await marker.isPending(), 'Deletion request missing');
  _require(
      await db.sessions.count() == 1, 'Request erased/committed records early');
  _require(
      await owned.first.exists(), 'Request erased files in writer process');
  await _write(report, {
    'phase': 'requested',
    'requestPid': pid,
    'timerRemainingBeforeRequest': remaining,
    'alertsBeforeRequest': alerts.length,
    'foregroundBeforeRequest': foreground,
    'ownedPaths': owned.map((f) => f.path).toList(),
  });
  debugPrint('PROCESS_DELETE_QA_REQUESTED: pid=$pid');
}

Future<void> _verifyAfterRestart(
    Directory qa, File report, Map<String, dynamic> previous) async {
  _require(
      await LocalDeletionMarker().isPending(), 'Request did not survive exit');
  await app.main();
  await _waitElement(
      (e) => e.widget.key == const ValueKey('local-delete-complete'));
  _require(
      _find((e) => e.widget is ProviderScope) == null, 'App booted too early');
  final docs = await getApplicationDocumentsDirectory();
  _require(
      !await File('${docs.path}/life_app.isar').exists(), 'Database remains');
  _require(!await LocalDeletionMarker().isPending(), 'Request remains');
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  _require(prefs.getKeys().isEmpty, 'Preferences remain');
  final keys = EncryptionKeyManager();
  _require(await keys.readExistingKey() == null, 'Device backup key remains');
  final cache = await getTemporaryDirectory();
  _require(!await Directory('${cache.path}/timer_audio_cache').exists(),
      'Generated audio cache remains');
  for (final path in previous['ownedPaths'] as List<dynamic>) {
    _require(!await File(path as String).exists(), 'Owned file remains');
  }
  _require(
      (await FlutterLocalNotificationsPlugin().pendingNotificationRequests())
          .isEmpty,
      'Pending alerts remain');
  if (Platform.isAndroid) {
    _require(!await FlutterForegroundTask.isRunningService,
        'Foreground task remains');
  }
  // Save an inspectable checkpoint before fresh settings/restore are created.
  await _write(report, {...previous, 'phase': 'deleted', 'restartPid': pid});
  final continueButton =
      _find((e) => e.widget is FilledButton)!.widget as FilledButton;
  continueButton.onPressed!();
  await _waitElement((e) => e.widget is OnboardingPage);
  final freshDb = await DB.instance();
  _require(await freshDb.sessions.count() == 0, 'Fresh database not empty');
  final settings = SettingsRepository(freshDb);
  final deviceId = (await settings.ensure()).deviceId;
  final service = BackupService(
      keyManager: keys,
      settingsDataSource: IsarBackupSettingsDataSource(settings));
  await service.restoreFromFile(File('${qa.path}/preserved-backup.fixture'),
      recoveryCode: _testCode);
  final restored = await freshDb.sessions.getAll([1]);
  _require(
      await freshDb.sessions.count() == 1 &&
          restored.single?.note == _fixtureNote,
      'Backup session mismatch');
  _require((await freshDb.lifeBuddyStateLocals.get(0))?.experience == 42,
      'Backup buddy mismatch');
  _require((await settings.ensure()).deviceId == deviceId,
      'Device identity replaced');
  _require(
      await keys.readExistingKey() == null, 'v2 restored/stored device key');
  await prefs.reload();
  _require(
      !prefs.containsKey('journal_entries_v1'), 'Excluded journal reappeared');
  _require(!prefs.containsKey('timer_state_v2'), 'Deleted timer reappeared');
  await Future<void>.delayed(const Duration(seconds: 2));
  _require(
      await freshDb.sessions.count() == 1, 'Old timer wrote a late record');
  await _write(report, {
    ...previous,
    'phase': 'verified',
    'restartPid': pid,
    'deletionBeforeAppBoot': true,
    'freshOnboarding': true,
    'restoredSessions': 1,
    'restoredBuddyExperience': 42,
    'deviceKeyAbsentAfterRestore': true,
    'journalAndActiveTimerNotRestored': true,
    'filePickerAndShareSheetTested': false,
    'physicalDeviceTested': false,
  });
  debugPrint('PROCESS_DELETE_QA_VERIFIED: pid=$pid');
}
