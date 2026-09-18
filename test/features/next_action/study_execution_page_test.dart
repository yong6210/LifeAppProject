import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/next_action/study_execution_page.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/features/timer/focus_result_providers.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/timer_plan.dart';
import 'package:life_app/features/timer/timer_state.dart';
import 'package:life_app/features/timer/widgets/focus_finish_panel.dart';
import 'package:life_app/features/timer/widgets/natural_focus_result_panel.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/settings.dart';

class _Timer extends TimerController {
  _Timer({this.running = false, this.study = true, this.rest = false});
  final bool running, study, rest;
  bool failPause = false;
  int toggles = 0, resets = 0;
  @override
  bool get isStudyFlow => study;
  @override
  String? get focusTaskLabel => 'Review';
  @override
  TimerState build() => TimerState.idle(
          plan: rest
              ? TimerPlan(mode: 'custom_routine', segments: [
                  TimerSegment(
                      id: 'rest',
                      type: 'rest',
                      duration: const Duration(minutes: 1),
                      recordSession: false),
                ])
              : TimerPlanFactory.createPlan('focus', Settings()))
      .copyWith(isRunning: running);
  @override
  Future<void> toggleStartStop() async {
    if (failPause) throw StateError('pause failed');
    toggles++;
    state = state.copyWith(isRunning: !state.isRunning);
  }

  @override
  Future<void> endStudyRest() async {
    resets++;
    ref.read(studyExecutionFinishedProvider.notifier).state = true;
  }
}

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, AppLocalizations> strings;
  setUpAll(() async {
    strings = {
      for (final lang in ['en', 'ko'])
        lang: await AppLocalizations.load(Locale(lang))
    };
  });
  Future<void> pump(WidgetTester tester, _Timer timer,
      {String lang = 'en',
      bool failure = false,
      bool finished = false,
      FocusFinishReceipt? receipt,
      double width = 390,
      double scale = 1}) async {
    tester.view.physicalSize = Size(width, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          timerControllerProvider.overrideWith(() => timer),
          latestFocusResultProvider.overrideWith((ref) => Stream.value(null)),
          studyExecutionFinishedProvider.overrideWith((ref) => finished),
          if (receipt != null)
            focusFinishStateProvider.overrideWith((ref) => FocusFinishState(
                phase: FocusFinishPhase.saved, receipt: receipt)),
          focusCompletionSaveProvider.overrideWith((ref) => failure
              ? FocusCompletionSavePhase.failed
              : FocusCompletionSavePhase.idle),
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
            home: Builder(
                builder: (context) => Scaffold(
                    body: TextButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                                builder: (_) => const StudyExecutionPage())),
                        child: const Text('configuration')))))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('configuration'));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'start needs no notification prompt and no unrelated feature entry',
      (tester) async {
    final timer = _Timer();
    await pump(tester, timer);
    await tester.tap(find.byKey(const Key('study-execution-toggle')));
    await tester.pumpAndSettle();
    expect(timer.toggles, 1);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Go premium'), findsNothing);
    expect(find.text('Set up end alerts'), findsOneWidget);
  });
  testWidgets('system back pauses once before returning to configuration',
      (tester) async {
    final timer = _Timer(running: true);
    await pump(tester, timer);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(timer.toggles, 1);
    expect(timer.state.isRunning, isFalse);
    expect(find.text('configuration'), findsOneWidget);
  });

  testWidgets(
      'environment guide preserves timer and stays hidden while running',
      (tester) async {
    final timer = _Timer();
    await pump(tester, timer);
    final before = timer.state;
    await tester.tap(find.byKey(const Key('focus-environment-help')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('focus-environment-close')));
    await tester.pumpAndSettle();
    expect(timer.state, same(before));
    expect(timer.toggles, 0);
    expect(timer.resets, 0);
    await tester.tap(find.byKey(const Key('study-execution-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('focus-environment-help')), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
  });
  testWidgets('failed pause keeps the execution screen', (tester) async {
    final timer = _Timer(running: true)..failPause = true;
    await pump(tester, timer);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Study session'), findsOneWidget);
    expect(find.textContaining('Could not complete'), findsOneWidget);
    expect(timer.state.isRunning, isTrue);
  });
  testWidgets('natural save failure hides execution controls', (tester) async {
    await pump(tester, _Timer(), failure: true, finished: true);
    expect(find.byKey(const Key('study-execution-finished')), findsNothing);
    expect(find.byKey(const Key('study-execution-toggle')), findsNothing);
    expect(find.text('Retry saving this record'), findsOneWidget);
    expect(find.textContaining('time could not be saved'), findsOneWidget);
  });
  testWidgets('foreign timer is not started, reset or replaced',
      (tester) async {
    final timer = _Timer(study: false, running: true);
    await pump(tester, timer);
    expect(find.text('Open existing timer'), findsOneWidget);
    expect(find.byKey(const Key('study-execution-toggle')), findsNothing);
    expect(timer.toggles, 0);
    expect(timer.resets, 0);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(timer.toggles, 0);
    expect(timer.state.isRunning, isTrue);
  });
  testWidgets(
      'final rest exposes a separate action to finish the configuration',
      (tester) async {
    final timer = _Timer(rest: true);
    await pump(tester, timer);
    await tester.tap(find.byKey(const Key('study-end-rest')));
    await tester.pumpAndSettle();
    expect(timer.resets, 1);
    expect(timer.toggles, 0);
    expect(find.byKey(const Key('study-execution-finished')), findsOneWidget);
    expect(find.byKey(const Key('study-execution-countdown')), findsNothing);
    expect(find.byKey(const Key('study-execution-toggle')), findsNothing);
  });

  testWidgets('finished study returns without starting another timer',
      (tester) async {
    final timer = _Timer();
    await pump(tester, timer, finished: true);
    expect(find.byKey(const Key('study-execution-countdown')), findsNothing);
    expect(find.text('Set up end alerts'), findsNothing);
    await tester.tap(find.byKey(const Key('study-return-configuration')));
    await tester.pumpAndSettle();
    expect(find.text('configuration'), findsOneWidget);
    expect(timer.toggles, 0);
    expect(timer.resets, 0);
  });

  testWidgets('finished Korean screen supports narrow layout and large text',
      (tester) async {
    await pump(tester, _Timer(),
        finished: true, lang: 'ko', width: 320, scale: 1.6);
    expect(find.text('이번 구성의 타이머를 마쳤어요'), findsOneWidget);
    expect(find.byKey(const Key('study-return-configuration')).hitTestable(),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('restored manual receipt shows finished without live finish flag',
      (tester) async {
    await pump(tester, _Timer(),
        receipt: FocusFinishReceipt(
            executionId: 'restored-study',
            seconds: 15,
            startedAt: DateTime(2026, 9, 19, 10),
            endedAt: DateTime(2026, 9, 19, 10, 0, 15),
            deviceId: 'test-device',
            note: 'Review',
            outcome: StudyOutcome.partial,
            daySecondsJson: null));
    expect(find.byKey(const Key('study-execution-finished')), findsOneWidget);
    expect(find.byKey(const Key('study-execution-toggle')), findsNothing);
    expect(find.byType(FocusFinishPanel), findsOneWidget);
    expect(find.byType(NaturalFocusResultPanel), findsNothing);
  });

  testWidgets('Korean controls remain usable with large text on narrow screen',
      (tester) async {
    await pump(tester, _Timer(), lang: 'ko', width: 320, scale: 1.6);
    expect(find.text('집중 시작'), findsOneWidget);
    await tester
        .ensureVisible(find.byKey(const Key('study-return-configuration')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
