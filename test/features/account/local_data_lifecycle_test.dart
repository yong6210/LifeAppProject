import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/account/local_data_lifecycle.dart';
import 'package:life_app/services/account/local_data_deletion_service.dart';
import 'package:life_app/services/account/local_deletion_marker.dart';

class _Marker extends LocalDeletionMarker {
  bool pending = false;
  @override
  Future<bool> isPending() async => pending;
  @override
  Future<void> request() async => pending = true;
  @override
  Future<void> complete() async => pending = false;
}

void main() {
  setUp(() => rootBundle.clear());
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
    }
  }

  testWidgets('ordinary startup failure does not claim deletion failed',
      (tester) async {
    var fail = true;
    final marker = _Marker();
    await tester.pumpWidget(LocalDataLifecycle(
        deletionService: LocalDataDeletionService(
            marker: marker, stopSteps: {}, eraseSteps: {}),
        boot: () async {
          if (fail) throw StateError('boot');
          return const MaterialApp(home: Text('recovered'));
        }));
    await settle(tester);
    expect(
        find.byKey(const ValueKey('local-delete-unavailable')), findsOneWidget);
    expect(find.byKey(const ValueKey('local-delete-failed')), findsNothing);
    expect(marker.pending, isFalse);
    fail = false;
    await tester.tap(find.byType(FilledButton));
    await settle(tester);
    expect(find.text('recovered'), findsOneWidget);
  });

  testWidgets(
      'startup blocks app boot until deletion succeeds and user continues',
      (tester) async {
    final marker = _Marker()..pending = true;
    final finish = Completer<void>();
    var boots = 0;
    final service = LocalDataDeletionService(
        marker: marker,
        stopSteps: {},
        eraseSteps: {'records': () => finish.future});
    await tester.pumpWidget(LocalDataLifecycle(
        deletionService: service,
        boot: () async {
          boots++;
          return const MaterialApp(home: Text('fresh-app'));
        }));
    await settle(tester);
    expect(boots, 0);
    finish.complete();
    await settle(tester);
    expect(find.byKey(const ValueKey('local-delete-complete')), findsOneWidget);
    expect(marker.pending, isFalse);
    expect(boots, 0);
    await tester.tap(find.byType(FilledButton));
    await settle(tester);
    expect(boots, 1);
    expect(find.text('fresh-app'), findsOneWidget);
  });

  testWidgets(
      'failed cleanup keeps app closed and retry completes remaining scope',
      (tester) async {
    final marker = _Marker()..pending = true;
    var fail = true;
    var boots = 0;
    final service =
        LocalDataDeletionService(marker: marker, stopSteps: {}, eraseSteps: {
      'files': () async {
        if (fail) throw StateError('failure');
      }
    });
    await tester.pumpWidget(LocalDataLifecycle(
        deletionService: service,
        boot: () async {
          boots++;
          return const SizedBox();
        }));
    await settle(tester);
    expect(find.byKey(const ValueKey('local-delete-failed')), findsOneWidget,
        reason: tester.allWidgets
                .whereType<Scaffold>()
                .map((w) => w.key)
                .toString() +
            tester.allWidgets.whereType<Text>().map((w) => w.data).toString());
    expect(marker.pending, isTrue);
    expect(boots, 0);
    fail = false;
    await tester.tap(find.byType(FilledButton));
    await settle(tester);
    expect(find.byKey(const ValueKey('local-delete-complete')), findsOneWidget);
    expect(marker.pending, isFalse);
    expect(boots, 0);
  });

  testWidgets('request unmounts old app but cannot erase in the writer process',
      (tester) async {
    final marker = _Marker();
    var erased = 0;
    var stopped = 0;
    final service = LocalDataDeletionService(
        marker: marker,
        stopSteps: {},
        eraseSteps: {'records': () async => erased++});
    await tester.pumpWidget(LocalDataLifecycle(
        deletionService: service,
        boot: () async {
          return MaterialApp(
              home: Builder(
                  builder: (context) => TextButton(
                        onPressed: () => LocalDataLifecycle.maybeOf(context)!
                            .requestDeletion(() async => stopped++),
                        child: const Text('request'),
                      )));
        }));
    await settle(tester);
    await tester.tap(find.text('request'));
    await settle(tester);
    expect(marker.pending, isTrue);
    expect(stopped, 1);
    expect(erased, 0);
    expect(find.text('request'), findsNothing);
    expect(find.byKey(const ValueKey('local-delete-restart')), findsOneWidget,
        reason: tester.allWidgets
                .whereType<Scaffold>()
                .map((w) => w.key)
                .toString() +
            tester.allWidgets.whereType<Text>().map((w) => w.data).toString());
    expect(find.byType(FilledButton), findsNothing);
  });
}
