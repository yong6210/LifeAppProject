import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/home/home_execution_card.dart';
import 'package:life_app/features/next_action/study_action_page.dart';
import 'package:life_app/features/timer/focus_finish.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/timer_plan.dart';
import 'package:life_app/features/timer/timer_state.dart';
import 'package:life_app/l10n/app_localizations.dart';

class _Timer extends TimerController {
  _Timer({this.study = false});
  final bool study;
  Future<bool> Function()? check;
  int checks = 0;
  @override
  bool get isStudyFlow => study;
  @override
  String? get focusTaskLabel => study ? '긴 공부 이름으로 이어가기 확인' : null;
  @override
  TimerState build() => TimerState.idle(
          plan: TimerPlan(mode: 'custom_routine', segments: [
        TimerSegment(
            id: 'personal_workout',
            type: study ? 'focus' : 'workout',
            label: '내가 정한 운동 이름',
            duration: const Duration(minutes: 10)),
      ])).copyWith(
          sessionStartedAt: DateTime(2026, 9, 19),
          segmentStartedAt: DateTime(2026, 9, 19),
          remainingSeconds: 599,
          segmentRemainingSeconds: 599);
  @override
  Future<bool> hasUnfinishedExecution() async {
    checks++;
    return check == null ? true : await check!();
  }

  void update({bool running = false, int seconds = 598}) =>
      state = state.copyWith(
          isRunning: running,
          remainingSeconds: seconds,
          segmentRemainingSeconds: seconds);
}

class _Strings extends LocalizationsDelegate<AppLocalizations> {
  const _Strings(this.value);
  final AppLocalizations value;
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<AppLocalizations> load(Locale locale) => SynchronousFuture(value);
  @override
  bool shouldReload(_Strings old) => false;
}

void main() {
  Future<({ProviderContainer container, AppLocalizations strings})> pump(
      WidgetTester tester, _Timer timer,
      {String language = 'ko'}) async {
    tester.view.physicalSize = const Size(320, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    late AppLocalizations strings;
    await tester.runAsync(() async {
      strings = await AppLocalizations.load(Locale(language));
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [timerControllerProvider.overrideWith(() => timer)],
      child: MaterialApp(
        theme: AppTheme.lightTheme(),
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          _Strings(strings),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate
        ],
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!),
        home: const Scaffold(
            body: SingleChildScrollView(child: HomeExecutionCard())),
      ),
    ));
    await tester.pump();
    return (
      container: ProviderScope.containerOf(
          tester.element(find.byType(HomeExecutionCard))),
      strings: strings
    );
  }

  testWidgets(
      'waits for restoration; idle result hides the card without mutating timer',
      (tester) async {
    final pending = Completer<bool>();
    final timer = _Timer()..check = () => pending.future;
    final app = await pump(tester, timer);
    expect(find.text(app.strings.tr('home_execution_loading')), findsOneWidget);
    expect(find.byKey(const Key('home-open-execution')), findsNothing);
    final before = timer.state;
    pending.complete(false);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-current-execution')), findsNothing);
    expect(identical(before, timer.state), isTrue);
  });

  testWidgets(
      'failed check is visible and retry reloads rather than treating it as idle',
      (tester) async {
    var fail = true;
    final timer = _Timer()
      ..check = () async {
        if (fail) throw StateError('restore');
        return true;
      };
    final app = await pump(tester, timer);
    await tester.pumpAndSettle();
    expect(find.text(app.strings.tr('home_execution_error')), findsOneWidget);
    expect(find.byKey(const Key('home-open-execution')), findsNothing);
    fail = false;
    await tester.tap(find.byKey(const Key('home-execution-retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-open-execution')), findsOneWidget);
    expect(timer.checks, 2);
  });

  for (final language in ['ko', 'en']) {
    for (final study in [false, true]) {
      testWidgets(
          'running/paused $study timer remains stable across ticks in $language at 320px',
          (tester) async {
        final timer = _Timer(study: study);
        final app = await pump(tester, timer, language: language);
        await tester.pumpAndSettle();
        expect(
            find.text(app.strings.tr('home_execution_paused')), findsOneWidget);
        expect(
            find.text(study
                ? timer.focusTaskLabel!
                : timer.state.currentSegment.label!),
            findsOneWidget);
        timer.update(running: true);
        await tester.pumpAndSettle();
        expect(find.text(app.strings.tr('home_execution_running')),
            findsOneWidget);
        timer.update(running: true, seconds: 597);
        await tester.pump();
        expect(
            find.text(app.strings.tr('home_execution_loading')), findsNothing);
        expect(find.textContaining('9:57'), findsOneWidget);
        expect(timer.checks, 1);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('pending/failed saves are not presented as ordinary paused time',
      (tester) async {
    final timer = _Timer(study: true);
    final app = await pump(tester, timer);
    await tester.pumpAndSettle();
    for (final phase in [
      FocusCompletionSavePhase.saving,
      FocusCompletionSavePhase.failed
    ]) {
      app.container.read(focusCompletionSaveProvider.notifier).state = phase;
      await tester.pumpAndSettle();
      expect(find.text(app.strings.tr('home_execution_save')), findsOneWidget);
      expect(find.byKey(const Key('home-execution-remaining')), findsNothing);
      expect(find.byKey(const Key('home-open-execution')), findsOneWidget);
    }
  });

  testWidgets(
      'a finish during navigation check prevents opening and repeated taps',
      (tester) async {
    final timer = _Timer();
    final app = await pump(tester, timer);
    await tester.pumpAndSettle();
    final pending = Completer<bool>();
    timer.check = () => pending.future;
    final before = timer.state;
    await tester.tap(find.byKey(const Key('home-open-execution')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('home-open-execution')));
    expect(timer.checks, 2); // initial check plus one navigation check
    pending.complete(false);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-current-execution')), findsNothing);
    expect(identical(timer.state, before), isTrue);
    expect(
        app.container.read(existingStudyTimerProvider).asData!.value, isFalse);
  });
}
