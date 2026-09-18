import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/features/timer/focus_result_providers.dart';
import 'package:life_app/features/timer/widgets/focus_buddy_reply.dart';
import 'package:life_app/features/timer/widgets/natural_focus_result_panel.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/session.dart';

class _Delegate extends LocalizationsDelegate<AppLocalizations> {
  const _Delegate(this.value);
  final AppLocalizations value;
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<AppLocalizations> load(Locale locale) => SynchronousFuture(value);
  @override
  bool shouldReload(covariant _Delegate old) => false;
}

Session _session({String key = 'natural-1', List<String>? tags}) => Session()
  ..executionId = key
  ..type = 'focus'
  ..deviceId = 'test'
  ..startedAt = DateTime(2026, 9, 19, 10)
  ..endedAt = DateTime(2026, 9, 19, 10, 2)
  ..activeSeconds = 75
  ..note = 'Review mistakes'
  ..tags = tags ?? ['timer_end:elapsed'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, AppLocalizations> strings;
  setUpAll(() async {
    strings = {
      for (final lang in ['en', 'ko'])
        lang: await AppLocalizations.load(Locale(lang))
    };
  });
  late Session? latest;
  late StreamController<Session?> updates;
  late List<(String, StudyOutcome)> calls;
  var failures = 0;
  var loadFails = false;
  Completer<void>? gate;
  setUp(() {
    latest = _session();
    updates = StreamController.broadcast();
    calls = [];
    failures = 0;
    loadFails = false;
    gate = null;
  });
  tearDown(() => updates.close());

  Future<void> pump(WidgetTester tester,
      {String lang = 'en', double width = 390, double scale = 1}) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          latestFocusResultProvider.overrideWith((ref) async* {
            if (loadFails) throw StateError('DB read failed');
            yield latest;
            yield* updates.stream;
          }),
          saveFocusOutcomeProvider.overrideWithValue((key, outcome) async {
            calls.add((key, outcome));
            await gate?.future;
            if (failures > 0) {
              failures--;
              throw StateError('DB write failed');
            }
            if (latest?.executionId != key) return false;
            latest = _session(
                key: key,
                tags: ['timer_end:elapsed', 'study_outcome:${outcome.name}']);
            updates.add(latest);
            return true;
          }),
        ],
        child: MaterialApp(
            locale: Locale(lang),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: [
              _Delegate(strings[lang]!),
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate
            ],
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!),
            home: const Scaffold(
                body:
                    SingleChildScrollView(child: NaturalFocusResultPanel())))));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final target = find.text(text).first;
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets(
      'natural end is not a task completion and skip is an optional report',
      (tester) async {
    await pump(tester);
    expect(find.text('Your report: Not yet reported'), findsOneWidget);
    expect(find.text('Elapsed timer time: 1 min 15 sec (excluding pauses)'),
        findsOneWidget);
    expect(find.text('Review mistakes'), findsOneWidget);
    expect(find.text('2026-09-19 10:02'), findsOneWidget);
    expect(find.byType(FocusBuddyReply), findsOneWidget);
    await tap(tester, 'Save time without confirming progress');
    expect(calls, [('natural-1', StudyOutcome.unconfirmed)]);
    expect(find.text('Your report: Save time without confirming progress'),
        findsOneWidget);
    expect(find.text('Finished the intended task'), findsNothing);
    expect(latest!.durationSeconds, 75);
  });

  testWidgets(
      'committed answer loads after reopening without requesting it again',
      (tester) async {
    latest = _session(tags: ['timer_end:elapsed', 'study_outcome:partial']);
    await pump(tester);
    expect(find.text('Your report: Made some progress'), findsOneWidget);
    expect(find.text('Finished the intended task'), findsNothing);
    expect(find.text('Edit answer'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets(
      'save failure retains answer for retry and double tap cannot duplicate request',
      (tester) async {
    failures = 1;
    await pump(tester);
    await tap(tester, 'Made some progress');
    expect(find.textContaining('Could not save your answer'), findsOneWidget);
    gate = Completer<void>();
    await tap(tester, 'Retry this answer');
    expect(
        tester
            .widgetList<TextButton>(find.byType(TextButton))
            .every((button) => button.onPressed == null),
        isTrue);
    expect(calls, hasLength(2));
    gate!.complete();
    await tester.pumpAndSettle();
    expect(calls, [
      ('natural-1', StudyOutcome.partial),
      ('natural-1', StudyOutcome.partial)
    ]);
    expect(find.text('Your report: Made some progress'), findsOneWidget);
  });

  testWidgets('new result cannot receive the old in-flight answer',
      (tester) async {
    await pump(tester);
    gate = Completer<void>();
    await tap(tester, 'Made some progress');
    latest = _session(key: 'natural-2');
    updates.add(latest);
    await tester.pumpAndSettle();
    gate!.complete();
    await tester.pumpAndSettle();
    expect(calls.single.$1, 'natural-1');
    expect(latest!.executionId, 'natural-2');
    expect(reportedStudyOutcome(latest!), isNull);
    expect(find.text('Your report: Not yet reported'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'editing an answer can be cancelled or saved without changing time',
      (tester) async {
    latest = _session(tags: ['timer_end:elapsed', 'study_outcome:partial']);
    await pump(tester);
    await tap(tester, 'Edit answer');
    await tap(tester, 'Keep previous answer');
    expect(calls, isEmpty);
    await tap(tester, 'Edit answer');
    await tap(tester, 'Finished the intended task');
    expect(calls, [('natural-1', StudyOutcome.complete)]);
    expect(latest!.durationSeconds, 75);
    expect(
        find.text('Your report: Finished the intended task'), findsOneWidget);
  });

  testWidgets('read failure is visible and reloadable', (tester) async {
    loadFails = true;
    await pump(tester);
    expect(find.textContaining('Could not load'), findsOneWidget);
    loadFails = false;
    await tap(tester, 'Could not load the focus record. Tap to retry.');
    expect(find.text('Most recent focus record'), findsOneWidget);
  });

  testWidgets(
      'legacy and manual finish records are not relabelled as natural ends',
      (tester) async {
    latest = _session(tags: ['timer_end:user', 'study_outcome:partial']);
    await pump(tester);
    expect(find.text('Most recent focus record'), findsNothing);
    latest = _session(tags: []);
    updates.add(latest);
    await tester.pumpAndSettle();
    expect(find.text('Most recent focus record'), findsNothing);
  });

  testWidgets(
      'Korean result and companion are usable with narrow enlarged text',
      (tester) async {
    await pump(tester, lang: 'ko', width: 320, scale: 1.6);
    await tap(tester, '일부 진행했어요');
    expect(find.text('사용자 확인: 일부 진행했어요'), findsOneWidget);
    expect(find.text('라이프버디'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
