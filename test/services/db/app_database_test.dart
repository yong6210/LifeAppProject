import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/life_buddy/life_buddy_models.dart';
import 'package:life_app/models/change_log.dart';
import 'package:life_app/models/daily_summary_local.dart';
import 'package:life_app/models/routine.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/repositories/change_log_repository.dart';
import 'package:life_app/repositories/daily_summary_repository.dart';
import 'package:life_app/repositories/life_buddy_repository.dart';
import 'package:life_app/repositories/routine_repository.dart';
import 'package:life_app/repositories/session_repository.dart';
import 'package:life_app/repositories/settings_repository.dart';
import 'package:life_app/services/backup/backup_service.dart';
import 'package:life_app/services/db/app_database.dart';

import '../../helpers/test_database.dart';

void main() {
  late Directory tempDir;
  late AppDatabase db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('app_db_test_');
    db = await openTestDatabase(tempDir);
  });

  tearDown(() async {
    if (db.isOpen) await db.close();
    await tempDir.delete(recursive: true);
  });

  group('SettingsRepository', () {
    test('creates one settings row with a device id and logs it', () async {
      final repo = SettingsRepository(db);
      final first = await repo.ensure();
      final second = await repo.ensure();

      expect(first.deviceId, startsWith('dev-'));
      expect(second.deviceId, first.deviceId);
      final logs = await ChangeLogRepository(db).fetchUnprocessed();
      expect(logs.map((l) => l.entity), [Settings.entityName]);
    });

    test('keeps every field through update and reload', () async {
      final repo = SettingsRepository(db);
      await repo.ensure();
      await repo.update((s) {
        s
          ..theme = 'dark'
          ..soundIds = ['rain']
          ..presets = [
            Preset()
              ..id = 'p1'
              ..name = '공부'
              ..durationMinutes = 50,
          ]
          ..notificationPrefs = (NotificationPrefs()..sleepAlarm = false)
          ..sleepMixerWhiteLevel = 0.65
          ..lastBackupAt = DateTime.utc(2026, 12, 1, 9)
          ..backupHistory = [
            BackupLogEntry()
              ..timestamp = DateTime.utc(2026, 12, 1, 9)
              ..bytes = 10
              ..errorMessage = 'x',
          ];
      });

      final loaded = await repo.get();
      expect(loaded.theme, 'dark');
      expect(loaded.soundIds, ['rain']);
      expect(loaded.presets.single.name, '공부');
      expect(loaded.presets.single.durationMinutes, 50);
      expect(loaded.notificationPrefs.sleepAlarm, isFalse);
      expect(loaded.notificationPrefs.focusComplete, isTrue);
      expect(loaded.sleepMixerWhiteLevel, closeTo(0.65, 1e-9));
      expect(
        loaded.lastBackupAt!.isAtSameMomentAs(DateTime.utc(2026, 12, 1, 9)),
        isTrue,
      );
      expect(loaded.backupHistory.single.errorMessage, 'x');
    });

    test('settings saved by an older version get defaults for new keys', () {
      final settings = Settings.fromJson({
        'theme': 'light',
        'focusMinutes': 40,
      });
      expect(settings.theme, 'light');
      expect(settings.focusMinutes, 40);
      expect(settings.restMinutes, 5);
      expect(settings.lifeBuddyTone, 'friend');
      expect(settings.notificationPrefs.restComplete, isTrue);
    });
  });

  group('SessionRepository', () {
    Session session(DateTime start, int minutes, {String type = 'focus'}) =>
        Session()
          ..type = type
          ..startedAt = start
          ..endedAt = start.add(Duration(minutes: minutes))
          ..deviceId = 'dev-a'
          ..tags = ['a', 'b'];

    test('add assigns ids, fills the day summary and logs changes', () async {
      final repo = SessionRepository(db);
      final start = DateTime(2026, 12, 20, 9);
      final a = session(start, 25);
      final b = session(start.add(const Duration(hours: 2)), 15);
      await repo.add(a);
      await repo.add(b);

      expect(a.id, isPositive);
      expect(b.id, greaterThan(a.id));
      final summary = await DailySummaryRepository(
        db,
      ).get(DateTime(2026, 12, 20), 'dev-a');
      expect(summary!.focusMinutes, 40);

      final loaded = await repo.getOnLocalDate(DateTime(2026, 12, 20));
      expect(loaded.map((s) => s.id), [a.id, b.id]);
      expect(loaded.first.tags, ['a', 'b']);
      expect(loaded.first.startedAt, start);

      final logs = await ChangeLogRepository(db).fetchUnprocessed();
      expect(logs.map((l) => l.entity).toSet(), {
        Session.entityName,
        DailySummaryLocal.entityName,
      });
    });

    test('delete takes the minutes back off the day summary', () async {
      final repo = SessionRepository(db);
      final a = session(DateTime(2026, 12, 20, 9), 30, type: 'rest');
      await repo.add(a);
      await repo.deleteById(a.id);

      final summary = await DailySummaryRepository(
        db,
      ).get(DateTime(2026, 12, 20), 'dev-a');
      expect(summary!.restMinutes, 0);
      expect(await repo.count(), 0);
    });

    test('watchOnLocalDate emits now and after each change', () async {
      final repo = SessionRepository(db);
      final events = <int>[];
      final sub = repo
          .watchOnLocalDate(DateTime(2026, 12, 20))
          .listen((list) => events.add(list.length));
      await pumpEventQueue();
      await repo.add(session(DateTime(2026, 12, 20, 9), 10));
      await pumpEventQueue();
      await repo.add(session(DateTime(2026, 12, 21, 9), 10));
      await pumpEventQueue();
      await sub.cancel();

      expect(events, [0, 1, 1]);
    });

    test('a failed write does not notify listeners', () async {
      var notified = 0;
      final sub = db
          .watch({Session.table}, fireImmediately: false)
          .listen((_) => notified++);
      await expectLater(
        db.write({Session.table}, (txn) async {
          throw StateError('boom');
        }),
        throwsStateError,
      );
      await pumpEventQueue();
      await sub.cancel();
      expect(notified, 0);
    });
  });

  test(
    'DailySummaryRepository upsert replaces the row for the same day',
    () async {
      final repo = DailySummaryRepository(db);
      final day = DateTime(2026, 12, 20);
      await repo.upsert(
        DailySummaryLocal()
          ..date = day
          ..deviceId = 'dev-a'
          ..sleepMinutes = 400,
      );
      await repo.upsert(
        DailySummaryLocal()
          ..date = day
          ..deviceId = 'dev-a'
          ..sleepMinutes = 420,
      );

      final rows = await repo.fetchBetween(day, day);
      expect(rows, hasLength(1));
      expect(rows.single.sleepMinutes, 420);
    },
  );

  test('RoutineRepository keeps steps and sorts newest first', () async {
    final repo = RoutineRepository(db);
    final older = Routine()
      ..name = '아침'
      ..createdAt = DateTime.utc(2026, 1, 1)
      ..steps = [
        RoutineStep()
          ..mode = 'workout'
          ..durationMinutes = 10
          ..playSound = true
          ..soundId = 'bell',
      ];
    final newer = Routine()
      ..name = '저녁'
      ..createdAt = DateTime.utc(2026, 2, 1);
    await repo.upsert(older);
    await repo.upsert(newer);

    final all = await repo.getAll();
    expect(all.map((r) => r.name), ['저녁', '아침']);
    final step = all.last.steps.single;
    expect(step.mode, 'workout');
    expect(step.soundId, 'bell');

    older.name = '아침 루틴';
    await repo.upsert(older);
    expect((await repo.getById(older.id))!.name, '아침 루틴');
    await repo.delete(newer.id);
    expect((await repo.getAll()).map((r) => r.name), ['아침 루틴']);
  });

  test(
    'LifeBuddyRepository saves, watches and ignores older remote state',
    () async {
      final repo = LifeBuddyRepository(db);
      final initial = await repo.ensure();
      expect(initial.level, 1);

      final seen = <int>[];
      final sub = repo.watch().listen((s) => seen.add(s.level));
      await pumpEventQueue();
      await repo.save(
        const LifeBuddyState(
          level: 3,
          experience: 42,
          mood: LifeBuddyMood.steady,
          room: RoomLoadout(equipped: {DecorSlot.accent: 'plant'}),
        ),
      );
      await pumpEventQueue();
      await repo.replaceFromRemote(
        const LifeBuddyState(
          level: 9,
          experience: 0,
          mood: LifeBuddyMood.steady,
          room: RoomLoadout(equipped: {}),
        ),
        updatedAt: DateTime.utc(2000),
      );
      await pumpEventQueue();
      await sub.cancel();

      final current = await repo.current();
      expect(current.level, 3);
      expect(current.room.equipped[DecorSlot.accent], 'plant');
      expect(seen.first, 1);
      expect(seen, contains(3));
      expect(seen, isNot(contains(9)));
    },
  );

  test('backup JSON export and import bring every table back', () async {
    await SettingsRepository(db).update((s) => s.theme = 'dark');
    await SessionRepository(db).add(
      Session()
        ..type = 'sleep'
        ..startedAt = DateTime(2026, 12, 19, 23)
        ..endedAt = DateTime(2026, 12, 20, 7)
        ..deviceId = 'dev-a',
    );
    await RoutineRepository(db).upsert(Routine()..name = '아침');
    final before = await db.exportTables();
    final bytes = await exportDatabaseJson(db);

    await db.clearAllTables();
    expect(await SessionRepository(db).count(), 0);

    await importDatabaseJson(db, bytes);
    expect(await db.exportTables(), before);
    expect((await SettingsRepository(db).get()).theme, 'dark');
  });

  test('account wipe empties every table', () async {
    await SettingsRepository(db).ensure();
    await RoutineRepository(db).upsert(Routine()..name = 'x');
    await db.clearAllTables();
    final tables = await db.exportTables();
    expect(tables.values.every((rows) => rows.isEmpty), isTrue);
    expect(tables.keys.toSet(), AppDatabase.dataTables.toSet());
    expect(await ChangeLogRepository(db).fetchUnprocessed(), isEmpty);
  });
}
