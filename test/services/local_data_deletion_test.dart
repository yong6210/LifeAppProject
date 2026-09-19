import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/services/account/local_deletion_marker.dart';
import 'package:life_app/services/account/local_data_deletion_service.dart';

void main() {
  late Directory root;
  late LocalDeletionMarker marker;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('life_delete_test_');
    marker = LocalDeletionMarker(directory: () async => root);
  });
  tearDown(() async => root.delete(recursive: true));

  test('incomplete or failed staged request never authorizes deletion',
      () async {
    final staging = File('${root.path}/local_deletion_pending_v1.tmp');
    await staging.writeAsString('partial');
    expect(await marker.isPending(), isFalse);
    await staging.delete();
    final obstruction = await Directory(staging.path).create();
    await expectLater(marker.request(), throwsA(isA<FileSystemException>()));
    expect(await marker.isPending(), isFalse);
    await obstruction.delete();
    await marker.request();
    expect(await marker.isPending(), isTrue);
    expect(await staging.exists(), isFalse);
  });

  test('plugin copies and renamed imports are removed only from app cache',
      () async {
    final cache = await Directory('${root.path}/cache').create();
    final docs = await Directory('${root.path}/docs').create();
    for (final directory in [cache, docs]) {
      for (final name in ['share_plus', 'file_picker', 'timer_audio_cache']) {
        await Directory('${directory.path}/$name').create();
        await File('${directory.path}/$name/personal.pdf')
            .writeAsString('copy');
      }
      await File('${directory.path}/renamed.lifeappbackup')
          .writeAsString('copy');
    }
    await deleteOwnedLocalFiles(roots: [docs, cache], cacheDirectory: cache);
    expect(await cache.list().isEmpty, isTrue);
    expect(await docs.list().length, 4);
  });

  test('no destructive step runs without a persisted request', () async {
    var erased = false;
    final service = LocalDataDeletionService(
        marker: marker,
        stopSteps: {},
        eraseSteps: {'records': () async => erased = true});
    await expectLater(service.deleteAtStartup(), throwsStateError);
    expect(erased, isFalse);
  });

  test('stop failure blocks storage deletion and survives service recreation',
      () async {
    await marker.request();
    final order = <String>[];
    final service = LocalDataDeletionService(marker: marker, stopSteps: {
      'notifications': () async {
        order.add('stop');
        throw StateError('failed');
      },
      'background': () async => order.add('other-stop'),
    }, eraseSteps: {
      'records': () async => order.add('erase')
    });
    expect((await service.deleteAtStartup()).failedSteps, ['notifications']);
    expect(order, ['stop', 'other-stop']);
    final reopened = LocalDeletionMarker(directory: () async => root);
    expect(await reopened.isPending(), isTrue);
  });

  test('partial erasure never reports success; retry is idempotent', () async {
    await marker.request();
    var fail = true;
    final file = File('${root.path}/records')..writeAsStringSync('fixture');
    final service =
        LocalDataDeletionService(marker: marker, stopSteps: {}, eraseSteps: {
      'records': () async {
        if (await file.exists()) await file.delete();
      },
      'preferences': () async {
        if (fail) throw StateError('not saved');
      },
    });
    expect((await service.deleteAtStartup()).failedSteps, ['preferences']);
    expect(await file.exists(), isFalse);
    expect(await marker.isPending(), isTrue);
    fail = false;
    expect((await service.deleteAtStartup()).complete, isTrue);
    expect(await marker.isPending(), isFalse);
  });

  test(
      'duplicate retry shares one operation and marker remains until completion',
      () async {
    await marker.request();
    final started = Completer<void>();
    final finish = Completer<void>();
    var calls = 0;
    final service =
        LocalDataDeletionService(marker: marker, stopSteps: {}, eraseSteps: {
      'records': () async {
        calls++;
        started.complete();
        await finish.future;
      },
    });
    final first = service.deleteAtStartup();
    await started.future;
    final second = service.deleteAtStartup();
    expect(identical(first, second), isTrue);
    expect(await marker.isPending(), isTrue);
    finish.complete();
    expect((await first).complete, isTrue);
    expect((await second).complete, isTrue);
    expect(calls, 1);
  });

  test('request removal failure cannot become a success', () async {
    final blocked = _FailingCompletionMarker(root);
    await blocked.request();
    final service = LocalDataDeletionService(
        marker: blocked, stopSteps: {}, eraseSteps: {});
    expect((await service.deleteAtStartup()).failedSteps, ['request']);
    expect(await blocked.isPending(), isTrue);
  });

  test(
      'owned file cleanup includes schedules and backups but preserves unrelated files',
      () async {
    for (final name in [
      'schedule_entries.json',
      'schedule_entries.json.tmp',
      'custom_routines.json',
      'wearable_summary.json',
      'sleep_sound_fixture.m4a',
      'life_app_backup_temp.isar',
      'life_app_backup_fixture.lifeappbackup',
      'life_app_timer_accuracy_1.csv',
      'cross_domain_fixture.pdf',
      'keep.txt',
      'unrelated.lifeappbackup'
    ]) {
      await File('${root.path}/$name').writeAsString('synthetic');
    }
    for (final name in ['sleep_summaries', 'restore_abc123']) {
      await Directory('${root.path}/$name').create();
      await File('${root.path}/$name/child').writeAsString('synthetic');
    }
    await marker.request();
    await deleteOwnedLocalFiles(roots: [root, root]);
    expect(await File('${root.path}/keep.txt').exists(), isTrue);
    expect(await File('${root.path}/unrelated.lifeappbackup').exists(), isTrue);
    expect(await marker.isPending(), isTrue);
    expect((await root.list().toList()), hasLength(3));
    await deleteOwnedLocalFiles(roots: [root]);
  });

  test('cleanup unlinks owned links without touching their external targets',
      () async {
    final outside =
        await Directory.systemTemp.createTemp('life_delete_external_');
    addTearDown(() => outside.delete(recursive: true));
    final retained = File('${outside.path}/personal.txt');
    await retained.writeAsString('keep');
    await Link('${root.path}/sleep_summaries').create(outside.path);
    final restore = await Directory('${root.path}/restore_test').create();
    await Link('${restore.path}/file').create(retained.path);
    await deleteOwnedLocalFiles(roots: [root]);
    expect(await retained.readAsString(), 'keep');
    expect(await root.list().isEmpty, isTrue);
  });
}

class _FailingCompletionMarker extends LocalDeletionMarker {
  _FailingCompletionMarker(Directory root) : super(directory: () async => root);
  @override
  Future<void> complete() async => throw const FileSystemException('synthetic');
}
