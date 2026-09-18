import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/timer_plan.dart';
import 'package:life_app/features/timer/timer_state.dart';
import 'package:life_app/features/timer/widgets/focus_finish_panel.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/settings.dart';

class _Timer extends TimerController {
  var pauses = 0;
  final outcomes = <StudyOutcome>[];
  String? task;
  @override
  TimerState build() =>
      TimerState.idle(plan: TimerPlanFactory.createPlan('focus', Settings()));
  @override
  Future<void> pauseForFocusFinish() async {
    pauses++;
  }

  @override
  Future<FocusFinishReceipt> finishFocusSession(
      {StudyOutcome outcome = StudyOutcome.unconfirmed, String? task}) async {
    outcomes.add(outcome);
    this.task = task;
    final receipt = _receipt(outcome);
    ref.read(focusFinishStateProvider.notifier).state =
        FocusFinishState(phase: FocusFinishPhase.saved, receipt: receipt);
    return receipt;
  }
}

FocusFinishReceipt _receipt(StudyOutcome outcome) => FocusFinishReceipt(
    executionId: 'finish-1',
    seconds: 75,
    startedAt: DateTime(2026, 9, 18, 10),
    endedAt: DateTime(2026, 9, 18, 10, 2),
    deviceId: 'test',
    note: 'Review',
    outcome: outcome,
    daySecondsJson: null);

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
  Future<_Timer> pump(WidgetTester tester,
      {String lang = 'en',
      int elapsed = 75,
      FocusFinishState status = const FocusFinishState(),
      Size size = const Size(390, 800),
      double scale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final timer = _Timer();
    final idle = timer.build();
    final state = idle.copyWith(
        segmentRemainingSeconds: idle.segmentTotalSeconds - elapsed,
        remainingSeconds: idle.totalSeconds - elapsed,
        segmentStartedAt: elapsed > 0 ? DateTime(2026, 9, 18, 10) : null);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          timerControllerProvider.overrideWith(() => timer),
          focusFinishStateProvider.overrideWith((ref) => status),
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
            home: Scaffold(
                body: ListView(children: [
              FocusFinishPanel(timer: state, task: 'Review'),
            ])))));
    await tester.pumpAndSettle();
    return timer;
  }

  testWidgets('pause before question; dismissing does not save or resume',
      (tester) async {
    final timer = await pump(tester);
    await tester.tap(find.text('Finish here and save'));
    await tester.pumpAndSettle();
    expect(timer.pauses, 1);
    expect(timer.outcomes, isEmpty);
    await tester.tap(find.text('Go back (keep paused)'));
    await tester.pumpAndSettle();
    expect(timer.outcomes, isEmpty);
    expect(find.text('Finish here and save'), findsOneWidget);
  });

  testWidgets(
      'progress report is optional and saved time is displayed separately',
      (tester) async {
    final timer = await pump(tester);
    await tester.tap(find.text('Finish here and save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save time without confirming progress'));
    await tester.pumpAndSettle();
    expect(timer.outcomes, [StudyOutcome.unconfirmed]);
    expect(timer.task, 'Review');
    expect(find.text('Elapsed timer time: 1 min 15 sec (excluding pauses)'),
        findsOneWidget);
    expect(find.text('Your report: Save time without confirming progress'),
        findsOneWidget);
  });

  testWidgets('zero-time timer has no finish action', (tester) async {
    await pump(tester, elapsed: 0);
    expect(find.text('Finish here and save'), findsNothing);
  });

  testWidgets('retry replaces failure with saved receipt', (tester) async {
    final timer = await pump(tester,
        status: FocusFinishState(
            phase: FocusFinishPhase.failed,
            receipt: _receipt(StudyOutcome.partial)));
    expect(find.text('Finish here and save'), findsNothing);
    await tester.tap(find.text('Retry saving this record'));
    await tester.pumpAndSettle();
    expect(timer.outcomes, hasLength(1));
    expect(find.text('This focus block is recorded'), findsOneWidget);
  });

  testWidgets('Korean question scrolls on short screen with enlarged text',
      (tester) async {
    final timer =
        await pump(tester, lang: 'ko', size: const Size(320, 480), scale: 1.6);
    await tester.tap(find.text('여기서 마치고 기록하기'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final skip = find.text('확인하지 않고 시간만 저장');
    await tester.ensureVisible(skip);
    await tester.pumpAndSettle();
    await tester.tap(skip);
    await tester.pumpAndSettle();
    expect(timer.outcomes, [StudyOutcome.unconfirmed]);
    expect(tester.takeException(), isNull);
  });
}
