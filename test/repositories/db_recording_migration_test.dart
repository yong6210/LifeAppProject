import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:life_app/features/life_buddy/life_buddy_models.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/models/change_log.dart';
import 'package:life_app/models/daily_summary_local.dart';
import 'package:life_app/models/life_buddy_state_local.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/db_provider.dart';
import 'package:life_app/providers/session_providers.dart';
import 'package:life_app/repositories/daily_summary_repository.dart';
import 'package:life_app/repositories/life_buddy_repository.dart';
import 'package:life_app/repositories/session_repository.dart';
import 'package:life_app/repositories/settings_repository.dart';
import 'package:life_app/services/db.dart';
import 'package:life_app/utils/session_day_accounting.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../fixtures/session_schema_before_active_seconds.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.directory);
  final String directory;
  @override
  Future<String?> getApplicationDocumentsPath() async => directory;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late PathProviderPlatform originalPaths;
  setUpAll(() async => Isar.initializeIsarCore(download: true));
  setUp(() async {
    directory =
        await Directory.systemTemp.createTemp('life_recording_migration_');
    originalPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Paths(directory.path);
  });
  tearDown(() async {
    await Isar.getInstance('life_app')?.close();
    PathProviderPlatform.instance = originalPaths;
    await directory.delete(recursive: true);
  });

  test('startup deletion removes damaged storage without opening it', () async {
    final file = File('${directory.path}/life_app.isar');
    await file.writeAsString('not-a-valid-database');
    await DB.deleteAtStartup();
    expect(await file.exists(), isFalse);
    final fresh = await DB.instance();
    expect(await fresh.sessions.count(), 0);
  });

  test('startup deletion removes the database file and reopens empty',
      () async {
    final db = await DB.instance();
    await SettingsRepository(db).ensure();
    await LifeBuddyRepository(db).save(const LifeBuddyState(
        level: 5,
        experience: 42,
        mood: LifeBuddyMood.radiant,
        room: RoomLoadout(equipped: {})));
    await DB.deleteAtStartup();
    expect(db.isOpen, isFalse);
    expect(await File('${directory.path}/life_app.isar').exists(), isFalse);
    final fresh = await DB.instance();
    expect(await fresh.settings.count(), 0);
    expect(await fresh.lifeBuddyStateLocals.count(), 0);
    expect(await fresh.sessions.count(), 0);
    await SettingsRepository(fresh).ensure();
    expect((await SettingsRepository(fresh).ensure()).hasCompletedOnboarding,
        isFalse);
  });

  test('restore preserves the live handle, watchers and local entitlement',
      () async {
    final db = await DB.instance();
    final settingsRepo = SettingsRepository(db);
    await settingsRepo.ensure();
    await settingsRepo.update((s) {
      s.theme = 'dark';
      s.lastKnownPremium = true;
    });
    final began = DateTime(2026, 9, 19);
    final original = Session()
      ..id = 11
      ..type = 'focus'
      ..deviceId = 'device'
      ..startedAt = began
      ..endedAt = began.add(const Duration(minutes: 1));
    await SessionRepository(db).add(original);
    final snapshot = File('${directory.path}/saved.isar');
    await db.copyToFile(snapshot.path);
    await settingsRepo.update((s) {
      s.theme = 'light';
      s.lastKnownPremium = false;
      s.deviceId = 'current-device';
    });
    await db.writeTxn(() async {
      await db.sessions.clear();
      await db.sessions.put(Session()
        ..id = 22
        ..localDate = began
        ..type = 'focus'
        ..deviceId = 'device'
        ..startedAt = began
        ..endedAt = began.add(const Duration(minutes: 2)));
    });
    final nextChange = db.sessions.watchLazy().first;
    await DB.replaceWithBytes(await snapshot.readAsBytes());
    await nextChange.timeout(const Duration(seconds: 2));
    expect(await DB.instance(), same(db));
    expect(db.isOpen, isTrue);
    expect(await db.sessions.get(11), isNotNull);
    expect(await db.sessions.get(22), isNull);
    final restored = await settingsRepo.ensure();
    expect(restored.theme, 'dark');
    expect(restored.deviceId, 'current-device');
    expect(restored.lastKnownPremium, isFalse);
    expect(restored.backupHistory.first.action, 'restore');
    expect(restored.backupHistory.first.status, 'success');
    expect(await db.changeLogs.count(), 0);
    await settingsRepo.update((s) => s.focusMinutes = 17);
    expect((await settingsRepo.ensure()).focusMinutes, 17);
  });

  test('fresh installation never imports source entitlement or sync consent',
      () async {
    final db = await DB.instance();
    final repo = SettingsRepository(db);
    await repo.ensure();
    await repo.update((s) {
      s.deviceId = 'source';
      s.lastKnownPremium = true;
      s.routinePersonalizationSyncEnabled = true;
      s.notificationPrefs.focusComplete = false;
      s.theme = 'dark';
    });
    final snapshot = File('${directory.path}/source.isar');
    await db.copyToFile(snapshot.path);
    await db.writeTxn(() => db.settings.clear());
    await DB.replaceWithBytes(await snapshot.readAsBytes());
    final restored = await repo.ensure();
    expect(restored.deviceId, isNot('source'));
    expect(restored.deviceId, isNotEmpty);
    expect(restored.lastKnownPremium, isFalse);
    expect(restored.routinePersonalizationSyncEnabled, isFalse);
    expect(restored.notificationPrefs.focusComplete, isTrue);
    expect(restored.theme, 'dark');
  });

  test('invalid snapshot leaves records and the live database intact',
      () async {
    final db = await DB.instance();
    final settingsRepo = SettingsRepository(db);
    await settingsRepo.ensure();
    await settingsRepo.update((s) => s.focusMinutes = 19);
    await expectLater(DB.replaceWithBytes(Uint8List(64)), throwsA(anything));
    expect(await DB.instance(), same(db));
    expect(db.isOpen, isTrue);
    expect((await settingsRepo.ensure()).focusMinutes, 19);
    expect(
        (await directory
            .list()
            .where((f) => f.path.contains('restore_'))
            .toList()),
        isEmpty);
  });

  test('old session data survives schema upgrade and buddy survives reopen',
      () async {
    final old = await Isar.open([
      legacySessionSchema,
      ...DB.schemas
          .where((s) => s.name != 'Session' && s.name != 'LifeBuddyStateLocal'),
    ], name: 'life_app', directory: directory.path, inspector: false);
    final began = DateTime(2026, 9, 18, 10);
    final original = Session()
      ..type = 'focus'
      ..deviceId = 'device'
      ..startedAt = began
      ..endedAt = began.add(const Duration(minutes: 30));
    await SessionRepository(old).add(original);
    final id = original.id;
    await old.close();

    var db = await DB.instance();
    final restored = (await db.sessions.get(id))!;
    expect(restored.activeSeconds, isNull);
    expect(restored.durationSeconds, 1800);
    expect(restored.startedAt, began);
    final buddyRepo = LifeBuddyRepository(db);
    expect((await buddyRepo.ensure()).level, 1);
    const changed = LifeBuddyState(
        level: 5,
        experience: 42,
        mood: LifeBuddyMood.radiant,
        room: RoomLoadout(equipped: {DecorSlot.bed: 'bed_basic'}));
    await buddyRepo.save(changed);
    expect(await db.lifeBuddyStateLocals.count(), 1);
    await db.close();

    db = await DB.instance();
    final buddy = await LifeBuddyRepository(db).ensure();
    expect(buddy.level, 5);
    expect(buddy.experience, 42);
    expect(buddy.mood, LifeBuddyMood.radiant);
    expect(buddy.room.equipped[DecorSlot.bed], 'bed_basic');
    expect((await db.sessions.get(id))!.durationSeconds, 1800);
  });

  test(
      'summary counts active time and streams emit existing records immediately',
      () async {
    final db = await DB.instance();
    final repo = SessionRepository(db);
    final began = DateTime(2026, 9, 18, 10);
    final session = Session()
      ..type = 'focus'
      ..deviceId = 'device'
      ..startedAt = began
      ..endedAt = began.add(const Duration(minutes: 6))
      ..activeSeconds = 60;
    await repo.add(session);
    expect((await db.sessions.get(session.id))!.activeSeconds, 60);
    var summary = await db.dailySummaryLocals
        .getByDateDeviceId(DateTime(2026, 9, 18), 'device');
    expect(summary!.focusMinutes, 1);
    expect(await repo.watchAll().first.timeout(const Duration(seconds: 2)),
        hasLength(1));
    expect(
        await repo
            .watchInRange(began.subtract(const Duration(seconds: 1)),
                began.add(const Duration(minutes: 1)))
            .first
            .timeout(const Duration(seconds: 2)),
        hasLength(1));
    await repo.deleteById(session.id);
    summary = await db.dailySummaryLocals
        .getByDateDeviceId(DateTime(2026, 9, 18), 'device');
    expect(summary!.focusMinutes, 0);
  });
  Session midnightSession({String key = 'run-1'}) => Session()
    ..executionId = key
    ..type = 'focus'
    ..deviceId = 'device'
    ..startedAt = DateTime(2026, 9, 18, 23, 58)
    ..endedAt = DateTime(2026, 9, 19, 0, 3)
    ..activeSeconds = 300
    ..activeDaySecondsJson = jsonEncode({'2026-09-18': 120, '2026-09-19': 180});

  test(
      'committed record replay after DB reopen does not duplicate summaries or logs',
      () async {
    var db = await DB.instance();
    final original = midnightSession();
    await SessionRepository(db).add(original);
    final logCount = await db.changeLogs.count();
    await db.close();
    db = await DB.instance();
    final repo = SessionRepository(db);
    final retries = List.generate(4, (_) => midnightSession());
    await Future.wait(retries.map(repo.add));
    expect(await repo.count(), 1);
    expect(retries.every((s) => s.id == original.id), isTrue);
    expect(await db.changeLogs.count(), logCount);
    expect(
        (await db.dailySummaryLocals
                .getByDateDeviceId(DateTime(2026, 9, 18), 'device'))!
            .focusMinutes,
        2);
    expect(
        (await db.dailySummaryLocals
                .getByDateDeviceId(DateTime(2026, 9, 19), 'device'))!
            .focusMinutes,
        3);
    // A new execution with identical times is a legitimate separate record.
    await repo.add(midnightSession(key: 'run-2'));
    expect(await repo.count(), 2);
  });

  test(
      'cross-midnight today, range totals and repeated deletion stay consistent',
      () async {
    final db = await DB.instance();
    final repo = SessionRepository(db);
    final original = midnightSession();
    await repo.add(original);
    final container = ProviderContainer(overrides: [
      isarProvider.overrideWith((ref) async => db),
      sessionSummaryClockProvider
          .overrideWithValue(() => DateTime(2026, 9, 19, 12)),
    ]);
    addTearDown(container.dispose);
    final listener =
        container.listen(todaySummaryProvider, (previous, next) {});
    addTearDown(listener.close);
    expect((await container.read(todaySummaryProvider.future)).focus, 3);
    final days = DailySummaryRepository(db);
    final firstDay =
        await days.fetchBetween(DateTime(2026, 9, 18), DateTime(2026, 9, 19));
    expect(firstDay, hasLength(1));
    expect(firstDay.single.focusMinutes, 2);
    await repo.deleteById(original.id);
    await repo.deleteById(original.id);
    final summaries =
        await days.fetchBetween(DateTime(2026, 9, 18), DateTime(2026, 9, 20));
    expect(summaries.every((s) => s.focusMinutes == 0), isTrue);
    container.invalidate(todaySummaryProvider);
    expect((await container.read(todaySummaryProvider.future)).focus, 0);
  });

  test(
      'partial finish receipt replays once with outcome and elapsed time intact',
      () async {
    final receipt = FocusFinishReceipt(
        executionId: 'partial-focus-1',
        seconds: 90,
        startedAt: DateTime(2026, 9, 18, 23, 59),
        endedAt: DateTime(2026, 9, 19, 0, 2),
        deviceId: 'device',
        note: 'Review mistakes',
        outcome: StudyOutcome.partial,
        daySecondsJson: jsonEncode({'2026-09-18': 60, '2026-09-19': 30}));
    var db = await DB.instance();
    await SessionRepository(db).add(receipt.toSession());
    final logCount = await db.changeLogs.count();
    await db.close();
    db = await DB.instance();
    final restored = FocusFinishReceipt.fromJson(receipt.toJson());
    await SessionRepository(db).add(restored.toSession());
    final rows = await db.sessions.where().findAll();
    expect(rows, hasLength(1));
    expect(rows.single.durationSeconds, 90);
    expect(rows.single.note, 'Review mistakes');
    expect(rows.single.tags, ['timer_end:user', 'study_outcome:partial']);
    expect(sessionMinutesByDay(rows.single),
        {DateTime(2026, 9, 18): 1, DateTime(2026, 9, 19): 0});
    expect(await db.changeLogs.count(), logCount);
    expect(
        (await db.dailySummaryLocals.where().findAll())
            .fold<int>(0, (sum, day) => sum + day.focusMinutes),
        1);
  });

  test(
      'natural report is idempotent, retains elapsed fields and survives reopen',
      () async {
    var db = await DB.instance();
    final session = midnightSession()
      ..tags = ['timer_end:elapsed', 'custom:keep']
      ..note = 'Review';
    await SessionRepository(db).add(session);
    final count = await db.changeLogs.count();
    final summaries = await db.dailySummaryLocals.where().findAll();
    final repo = SessionRepository(db);
    expect((await repo.watchLatestFocus().first)!.executionId,
        session.executionId);
    expect(await repo.updateStudyOutcome('run-1', 'partial'), isTrue);
    await Future.wait(
        List.generate(3, (_) => repo.updateStudyOutcome('run-1', 'partial')));
    expect(await db.sessions.count(), 1);
    expect(await db.changeLogs.count(), count + 1);
    await db.close();
    db = await DB.instance();
    final row = (await SessionRepository(db).watchLatestFocus().first)!;
    expect(row.tags,
        ['timer_end:elapsed', 'custom:keep', 'study_outcome:partial']);
    expect(row.durationSeconds, 300);
    expect(row.startedAt, session.startedAt);
    expect(row.endedAt, session.endedAt);
    expect(row.activeDaySecondsJson, session.activeDaySecondsJson);
    expect(row.note, 'Review');
    expect(
        (await db.dailySummaryLocals.where().findAll())
            .map((s) => s.focusMinutes),
        summaries.map((s) => s.focusMinutes));
  });

  test('outcome update cannot recreate deleted records or modify other modes',
      () async {
    final db = await DB.instance();
    final repo = SessionRepository(db);
    final focus = midnightSession();
    final rest = midnightSession(key: 'rest')..type = 'rest';
    await repo.add(focus);
    await repo.add(rest);
    await repo.deleteById(focus.id);
    final logs = await db.changeLogs.count();
    expect(await repo.updateStudyOutcome('run-1', 'complete'), isFalse);
    expect(await repo.updateStudyOutcome('rest', 'complete'), isFalse);
    await expectLater(
        repo.updateStudyOutcome('rest', 'invented'), throwsArgumentError);
    expect(await db.sessions.count(), 1);
    expect(await db.changeLogs.count(), logs);
    expect(await repo.watchLatestFocus().first, isNull);
  });

  test('latest focus stream emits updates and deletion without timer snapshots',
      () async {
    final db = await DB.instance();
    final repo = SessionRepository(db);
    final first = midnightSession(key: 'first');
    await repo.add(first);
    final changed = repo.watchLatestFocus().firstWhere(
        (s) => s?.tags.contains('study_outcome:unconfirmed') == true);
    await repo.updateStudyOutcome('first', 'unconfirmed');
    expect((await changed.timeout(const Duration(seconds: 2)))!.executionId,
        'first');
    final second = midnightSession(key: 'second')
      ..endedAt = DateTime(2026, 9, 19, 0, 4);
    await repo.add(second);
    expect((await repo.watchLatestFocus().first)!.executionId, 'second');
    await repo.deleteById(second.id);
    expect((await repo.watchLatestFocus().first)!.executionId, 'first');
  });

  test('history date ranges exclude the following midnight', () async {
    final db = await DB.instance();
    final repo = SessionRepository(db);
    await repo.add(Session()
      ..type = 'focus'
      ..deviceId = 'device'
      ..startedAt = DateTime(2026, 9, 19)
      ..endedAt = DateTime(2026, 9, 19, 0, 1));
    expect(
        await repo
            .watchInRange(DateTime(2026, 9, 18), DateTime(2026, 9, 19))
            .first,
        isEmpty);
    expect(
        await repo
            .watchInRange(DateTime(2026, 9, 19), DateTime(2026, 9, 20))
            .first,
        hasLength(1));
  });

  test(
      'minute allocation preserves totals and unknown historical pauses stay on start day',
      () {
    final session = midnightSession()
      ..localDate = DateTime(2026, 9, 18)
      ..activeSeconds = 60
      ..activeDaySecondsJson = jsonEncode({'2026-09-18': 30, '2026-09-19': 30});
    expect(sessionMinutesByDay(session),
        {DateTime(2026, 9, 18): 1, DateTime(2026, 9, 19): 0});
    session.activeDaySecondsJson = null;
    expect(sessionMinutesByDay(session), {DateTime(2026, 9, 18): 1});
    session.activeDaySecondsJson = '{bad json';
    expect(sessionMinutesByDay(session), {DateTime(2026, 9, 18): 1});
    final days = <String, int>{};
    addActiveSecondsByDay(days, DateTime(2026, 9, 18, 23, 59, 30), 86460);
    expect(days, {'2026-09-18': 30, '2026-09-19': 86400, '2026-09-20': 30});
  });
}
