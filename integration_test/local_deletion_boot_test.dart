import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:life_app/main.dart' as app;
import 'package:life_app/features/onboarding/onboarding_page.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/models/life_buddy_state_local.dart';
import 'package:life_app/repositories/session_repository.dart';
import 'package:life_app/repositories/settings_repository.dart';
import 'package:life_app/services/account/local_deletion_marker.dart';
import 'package:life_app/services/backup/encryption_key_manager.dart';
import 'package:life_app/services/db.dart';

/// Synthetic data only, on a disposable installation. No active app providers
/// exist while seeding; main() must erase before creating its ProviderScope.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('pending deletion runs before app boot and starts fresh',
      (tester) async {
    final db = await DB.instance();
    expect(await db.sessions.count(), 0, reason: 'Use a fresh QA install.');
    final marker = LocalDeletionMarker();
    expect(await marker.isPending(), isFalse);
    final settings = SettingsRepository(db);
    await settings.ensure();
    await settings.update((s) => s.hasCompletedOnboarding = true);
    await SessionRepository(db).add(Session()
      ..type = 'focus'
      ..deviceId = 'qa-delete'
      ..startedAt = DateTime(2026, 9, 19, 10)
      ..endedAt = DateTime(2026, 9, 19, 10, 1)
      ..note = 'Synthetic deletion fixture');
    await db.writeTxn(() async {
      await db.lifeBuddyStateLocals.put(LifeBuddyStateLocal()..experience = 42);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('journal_entries_v1', 'synthetic journal');
    await prefs.setString('next_action_recent_study_v1', 'synthetic recent');
    final keys = EncryptionKeyManager();
    await keys.obtainKey();
    final docs = await getApplicationDocumentsDirectory();
    final cache = await getTemporaryDirectory();
    await Directory('${cache.path}/share_plus').create(recursive: true);
    await Directory('${cache.path}/file_picker/fixture')
        .create(recursive: true);
    final files = [
      File('${docs.path}/schedule_entries.json'),
      File('${docs.path}/custom_routines.json'),
      File('${docs.path}/wearable_summary.json'),
      File('${docs.path}/sleep_sound_fixture.m4a'),
      File('${cache.path}/life_app_backup_fixture.lifeappbackup'),
      File('${cache.path}/renamed.lifeappbackup'),
      File('${cache.path}/share_plus/cross_domain_fixture.pdf'),
      File('${cache.path}/file_picker/fixture/renamed.lifeappbackup'),
      if (Platform.isIOS)
        File('${Directory.systemTemp.path}/picker_import.lifeappbackup'),
    ];
    for (final file in files) {
      await file.writeAsString('synthetic');
    }
    final unrelated = File('${docs.path}/unrelated_fixture.txt');
    await unrelated.writeAsString('keep');
    await marker.request();
    await db.close(); // Match cold startup: no open database/provider handles.
    await app.main();
    final clock = Stopwatch()..start();
    final complete = find.byKey(const ValueKey('local-delete-complete'));
    while (complete.evaluate().isEmpty &&
        clock.elapsed < const Duration(seconds: 40)) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find
          .byKey(const ValueKey('local-delete-failed'))
          .evaluate()
          .isNotEmpty) {
        fail(
            'Deletion blocked: ${tester.allWidgets.whereType<Text>().map((w) => w.data).join(' | ')}');
      }
    }
    expect(complete, findsOneWidget);
    expect(find.byType(ProviderScope), findsNothing);
    expect(db.isOpen, isFalse);
    expect(await File('${docs.path}/life_app.isar').exists(), isFalse);
    expect(await marker.isPending(), isFalse);
    expect(await keys.readExistingKey(), isNull);
    await prefs.reload();
    expect(prefs.getKeys(), isEmpty);
    for (final file in files) {
      expect(await file.exists(), isFalse);
    }
    expect(await unrelated.readAsString(), 'keep');
    await tester.tap(find.byType(FilledButton));
    final restart = Stopwatch()..start();
    while (find.byType(OnboardingPage).evaluate().isEmpty &&
        restart.elapsed < const Duration(seconds: 30)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(OnboardingPage), findsOneWidget);
    expect(await (await DB.instance()).sessions.count(), 0);
    expect(
        (await SettingsRepository(await DB.instance()).ensure())
            .hasCompletedOnboarding,
        isFalse);
    expect(tester.takeException(), isNull);
    debugPrint(
        'LOCAL_DELETE_OK: startup gate, DB file, preferences, backup key, owned files and fresh onboarding verified');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
