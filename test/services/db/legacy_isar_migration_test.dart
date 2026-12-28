import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:life_app/models/daily_summary_local.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/repositories/change_log_repository.dart';
import 'package:life_app/repositories/daily_summary_repository.dart';
import 'package:life_app/repositories/life_buddy_repository.dart';
import 'package:life_app/repositories/routine_repository.dart';
import 'package:life_app/repositories/session_repository.dart';
import 'package:life_app/repositories/settings_repository.dart';
import 'package:life_app/services/backup/backup_service.dart';
import 'package:life_app/services/db/app_database.dart';
import 'package:life_app/services/db/legacy_isar/legacy_isar_migration.dart';
import 'package:life_app/services/db/legacy_isar/legacy_isar_reader.dart';
import 'package:path/path.dart' as p;

import '../../helpers/test_database.dart';

/// Copies the database written by isar 3.1.0+1 into [dir] as `life_app.isar`.
void _placeFixture(Directory dir) {
  final gz = File('test/fixtures/legacy_isar/life_app_3.1.0.isar.gz');
  File(
    LegacyIsarReader.fileFor(dir.path),
  ).writeAsBytesSync(gzip.decode(gz.readAsBytesSync()));
}

/// Loads the native Isar library for this test machine. Linux uses the
/// copy that ships inside isar_community_flutter_libs; other systems
/// download it.
Future<void> _initIsarCore() async {
  final linuxLib = _packageFile(
    'isar_community_flutter_libs',
    'linux/libisar.so',
  );
  if (Abi.current() == Abi.linuxX64 && linuxLib != null) {
    await Isar.initializeIsarCore(libraries: {Abi.linuxX64: linuxLib.path});
  } else {
    await Isar.initializeIsarCore(download: true);
  }
}

/// [relativePath] inside the package [name], found through the project's
/// package config, or null.
File? _packageFile(String name, String relativePath) {
  final config = File('.dart_tool/package_config.json');
  if (!config.existsSync()) return null;
  final packages =
      (jsonDecode(config.readAsStringSync()) as Map)['packages'] as List;
  for (final package in packages.cast<Map<String, dynamic>>()) {
    if (package['name'] != name) continue;
    final root = config.uri.resolve(package['rootUri'] as String);
    final rootDir = root.path.endsWith('/') ? root : Uri.parse('$root/');
    final file = File.fromUri(rootDir.resolve(relativePath));
    return file.existsSync() ? file : null;
  }
  return null;
}

bool _same(DateTime? a, DateTime b) => a != null && a.isAtSameMomentAs(b);

/// DateTime(2026, 3, d) written with the time zone set to Asia/Seoul.
DateTime _seoulMidnight(int month, int day) =>
    DateTime.utc(2026, month, day).subtract(const Duration(hours: 9));

void main() {
  setUpAll(_initIsarCore);

  late Directory tempDir;
  late AppDatabase db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('legacy_isar_test_');
    db = await openTestDatabase(tempDir);
  });

  tearDown(() async {
    if (db.isOpen) await db.close();
    await tempDir.delete(recursive: true);
  });

  Future<void> expectFixtureData() async {
    final sessions = await SessionRepository(db).getAll();
    expect(sessions.map((s) => s.id).toSet(), {7, 9});
    final focus = sessions.firstWhere((s) => s.id == 7);
    expect(focus.type, 'focus');
    expect(_same(focus.startedAt, DateTime.utc(2026, 3, 1, 0, 30)), isTrue);
    expect(_same(focus.endedAt, DateTime.utc(2026, 3, 1, 1, 5)), isTrue);
    expect(_same(focus.localDate, _seoulMidnight(3, 1)), isTrue);
    expect(focus.deviceId, 'dev-legacy');
    expect(focus.tags, ['study', 'math']);
    expect(focus.note, '수학 숙제');
    expect(_same(focus.updatedAt, DateTime.utc(2026, 3, 1, 1, 6)), isTrue);
    final workout = sessions.firstWhere((s) => s.id == 9);
    expect(workout.endedAt, isNull);
    expect(workout.navigatorRouteId, 'route-1');
    expect(workout.navigatorTargetType, 'distance');
    expect(workout.navigatorTargetValue, 3.5);
    expect(workout.navigatorVoiceEnabled, isTrue);
    expect(workout.tags, isEmpty);

    final settings = await SettingsRepository(db).get();
    expect(settings.theme, 'dark');
    expect(settings.locale, 'ko');
    expect(settings.deviceId, 'dev-legacy');
    expect(settings.soundIds, ['rain', 'cafe']);
    final preset = settings.presets.single;
    expect(
      [preset.id, preset.name, preset.mode, preset.durationMinutes],
      ['p1', '공부', 'focus', 50],
    );
    expect(preset.autoPlaySound, isTrue);
    expect(preset.soundId, 'rain');
    expect(settings.notificationPrefs.restComplete, isFalse);
    expect(settings.notificationPrefs.focusComplete, isTrue);
    expect(_same(settings.lastBackupAt, DateTime.utc(2026, 2, 28, 12)), isTrue);
    expect(settings.focusMinutes, 50);
    expect(settings.restMinutes, 10);
    expect(settings.sleepMixerWhiteLevel, closeTo(0.65, 1e-9));
    expect(settings.sleepMixerPresetId, 'rain_light');
    expect(settings.backupPreferredProvider, 'Drive');
    expect(settings.backupHistory, hasLength(2));
    expect(settings.backupHistory.first.bytes, 2048);
    expect(settings.backupHistory.last.status, 'failure');
    expect(settings.backupHistory.last.errorMessage, 'wrong key');
    expect(settings.hasCompletedOnboarding, isTrue);
    expect(settings.lastKnownPremium, isTrue);
    expect(settings.lastMode, 'sleep');
    expect(settings.lifeBuddyTone, 'coach');
    expect(_same(settings.createdAt, DateTime.utc(2026, 1, 1)), isTrue);

    final routine = (await RoutineRepository(db).getById(3))!;
    expect(routine.name, '아침 루틴');
    expect(routine.colorTheme, 'mint');
    expect(routine.steps.map((s) => s.mode), ['focus', 'rest']);
    expect(routine.steps.first.playSound, isTrue);
    expect(routine.steps.first.soundId, 'cafe');
    expect(routine.steps.last.durationMinutes, 5);

    final summaries = DailySummaryRepository(db);
    final day1 = await summaries.get(_seoulMidnight(3, 1), 'dev-legacy');
    expect(day1!.id, 11);
    expect(day1.focusMinutes, 35);
    final day2 = await summaries.getById(12);
    expect(day2!.sleepMinutes, 420);

    final pending = await ChangeLogRepository(db).fetchUnprocessed();
    final pendingIds = pending.map((l) => l.id).toList();
    expect(pendingIds, contains(22));
    expect(pendingIds, isNot(contains(21)));
    expect(pending.firstWhere((l) => l.id == 22).entity, 'Settings');

    final buddy = await LifeBuddyRepository(db).current();
    expect(buddy.level, 4);
    expect(buddy.experience, 120.5);
  }

  test('moves a real isar 3.1.0+1 database into SQLite unchanged', () async {
    _placeFixture(tempDir);

    final result = await LegacyIsarMigration.run(db, directory: tempDir.path);

    expect(result, LegacyMigrationResult.migrated);
    await expectFixtureData();
    // The old file is kept, under a new name, so it is never read again.
    final isarPath = LegacyIsarReader.fileFor(tempDir.path);
    expect(File(isarPath).existsSync(), isFalse);
    expect(
      File('$isarPath${LegacyIsarMigration.migratedSuffix}').existsSync(),
      isTrue,
    );
    expect(
      await LegacyIsarMigration.run(db, directory: tempDir.path),
      LegacyMigrationResult.alreadyDone,
    );
  });

  test('new rows get ids after the migrated ones', () async {
    _placeFixture(tempDir);
    await LegacyIsarMigration.run(db, directory: tempDir.path);

    final session = Session()
      ..type = 'rest'
      ..startedAt = DateTime(2026, 12, 20, 9)
      ..endedAt = DateTime(2026, 12, 20, 9, 5)
      ..deviceId = 'dev-legacy';
    await SessionRepository(db).add(session);

    expect(session.id, greaterThan(9));
  });

  test('a fresh install has nothing to move', () async {
    expect(
      await LegacyIsarMigration.run(db, directory: tempDir.path),
      LegacyMigrationResult.nothingToMigrate,
    );
    expect(
      await LegacyIsarMigration.run(db, directory: tempDir.path),
      LegacyMigrationResult.alreadyDone,
    );
  });

  test('a failed read leaves the file alone and retries next launch', () async {
    _placeFixture(tempDir);
    Object? reported;

    final failed = await LegacyIsarMigration.run(
      db,
      directory: tempDir.path,
      reader: (dir, name) async => throw StateError('cannot open'),
      onError: (error, _) => reported = error,
    );

    expect(failed, LegacyMigrationResult.failed);
    expect(reported, isA<StateError>());
    expect(File(LegacyIsarReader.fileFor(tempDir.path)).existsSync(), isTrue);
    expect(await SessionRepository(db).count(), 0);

    // The app made its own settings row meanwhile; the real one wins.
    await SettingsRepository(db).ensure();
    final retried = await LegacyIsarMigration.run(db, directory: tempDir.path);
    expect(retried, LegacyMigrationResult.migrated);
    await expectFixtureData();
  });

  test('a retry keeps old rows that clash with rows made meanwhile', () async {
    _placeFixture(tempDir);
    await LegacyIsarMigration.run(
      db,
      directory: tempDir.path,
      reader: (dir, name) async => throw StateError('cannot open'),
    );

    // Before the retry the app saves a session with id 7 (taken by an old
    // session) on 1 March, a day that also has an old summary (35 focus).
    await db.write({Session.table}, (txn) async {
      await txn.insert(
        Session.table,
        (Session()
              ..id = 7
              ..type = 'rest'
              ..startedAt = DateTime.utc(2026, 3, 1, 3)
              ..endedAt = DateTime.utc(2026, 3, 1, 3, 10)
              ..localDate = _seoulMidnight(3, 1)
              ..deviceId = 'dev-legacy')
            .toRow(),
      );
    });
    await DailySummaryRepository(db).upsert(
      DailySummaryLocal()
        ..date = _seoulMidnight(3, 1)
        ..deviceId = 'dev-legacy'
        ..restMinutes = 10
        ..focusMinutes = 5,
    );

    final retried = await LegacyIsarMigration.run(db, directory: tempDir.path);

    expect(retried, LegacyMigrationResult.migrated);
    final sessions = await SessionRepository(db).getAll();
    expect(sessions, hasLength(3));
    expect(sessions.firstWhere((s) => s.id == 7).type, 'rest');
    final oldFocus = sessions.singleWhere((s) => s.note == '수학 숙제');
    expect(oldFocus.id, isNot(7));
    expect(oldFocus.tags, ['study', 'math']);
    final day = await DailySummaryRepository(
      db,
    ).get(_seoulMidnight(3, 1), 'dev-legacy');
    expect(day!.focusMinutes, 40);
    expect(day.restMinutes, 10);
  });

  test('restores a pre-switch backup that holds the Isar file', () async {
    _placeFixture(tempDir);
    final bytes = File(
      LegacyIsarReader.fileFor(tempDir.path),
    ).readAsBytesSync();
    File(LegacyIsarReader.fileFor(tempDir.path)).deleteSync();
    await SettingsRepository(db).update((s) => s.theme = 'light');

    await importLegacyIsarBytes(
      db,
      bytes,
      scratchDirectory: Directory(p.join(tempDir.path))..createSync(),
    );

    await expectFixtureData();
    // Scratch copies are cleaned up.
    expect(
      tempDir.listSync().where((e) => p.basename(e.path).startsWith('legacy')),
      isEmpty,
    );
  });

  test('every table the app uses is covered by the snapshot', () async {
    _placeFixture(tempDir);
    final snapshot = (await LegacyIsarReader.read(tempDir.path))!;
    expect(snapshot.toTables().keys.toSet(), AppDatabase.dataTables.toSet());
    expect(snapshot.recordCount, 9);
  });
}
