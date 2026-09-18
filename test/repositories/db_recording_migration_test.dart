import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/providers/db_provider.dart';
import 'package:life_app/providers/session_providers.dart';
import 'package:life_app/models/change_log.dart';
import 'package:life_app/repositories/daily_summary_repository.dart';
import 'package:life_app/utils/session_day_accounting.dart';
import 'package:isar/isar.dart';
import 'package:life_app/features/life_buddy/life_buddy_models.dart';
import 'package:life_app/models/daily_summary_local.dart';
import 'package:life_app/models/life_buddy_state_local.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/repositories/life_buddy_repository.dart';
import 'package:life_app/repositories/session_repository.dart';
import 'package:life_app/services/db.dart';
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
