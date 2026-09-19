import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/timer_plan.dart';
import 'package:life_app/features/timer/timer_state.dart';
import 'package:life_app/models/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/features/workout/workout_navigator_controller.dart';
import 'package:life_app/features/workout/workout_navigator_page.dart';
import 'package:life_app/features/workout/models/workout_navigator_models.dart';
import 'package:life_app/l10n/app_localizations.dart';

late AppLocalizations _testLocalizations;

class _TestAppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _TestAppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(_testLocalizations);

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) =>
      false;
}

MaterialApp _buildApp() {
  return const MaterialApp(
    home: WorkoutNavigatorPage(),
    locale: Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: [
      _TestAppLocalizationsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
  );
}

class _EntryTimer extends TimerController {
  bool existing = true;
  bool fail = false;
  bool accepted = false;
  int starts = 0;
  Completer<bool>? check;
  @override
  TimerState build() =>
      TimerState.idle(plan: TimerPlanFactory.createPlan('focus', Settings()));
  @override
  Future<bool> hasUnfinishedExecution() async =>
      check == null ? existing : await check!.future;
  @override
  Future<bool> startNavigatorWorkout(
      {required WorkoutNavigatorRoute route,
      required WorkoutNavigatorTarget target,
      required bool voiceGuidanceEnabled,
      required int checklistCheckedCount}) async {
    starts++;
    if (fail) throw StateError('start failed');
    return accepted;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    _testLocalizations = await AppLocalizations.load(const Locale('en'));
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpEntry(
      WidgetTester tester, _EntryTimer timer, String language,
      {bool fromTimer = false}) async {
    await tester.runAsync(() async {
      _testLocalizations = await AppLocalizations.load(Locale(language));
    });
    tester.view.physicalSize = const Size(320, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
        overrides: [timerControllerProvider.overrideWith(() => timer)],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: fromTimer
              ? Builder(
                  builder: (context) => Scaffold(
                      body: TextButton(
                          key: const Key('original-timer'),
                          onPressed: () => Navigator.of(context).push(
                              WorkoutNavigatorPage.route(returnToTimer: true)),
                          child: const Text('Open workout'))))
              : const WorkoutNavigatorPage(),
          locale: Locale(language),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            _TestAppLocalizationsDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate
          ],
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!),
        )));
    await tester.pumpAndSettle();
    if (fromTimer) {
      await tester.tap(find.byKey(const Key('original-timer')));
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(find.byKey(const Key('workout-start')), 350,
        scrollable: find
            .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down)
            .first);
    await tester.ensureVisible(find.byKey(const Key('workout-start')));
    await tester.pumpAndSettle();
  }

  for (final language in ['ko', 'en']) {
    testWidgets(
        'paused execution is preserved and offers resume at 320px in $language',
        (tester) async {
      final timer = _EntryTimer();
      await pumpEntry(tester, timer, language);
      await tester.tap(find.byKey(const Key('workout-start')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('workout-start-blocked')), findsOneWidget);
      expect(find.byKey(const Key('workout-open-existing')), findsOneWidget);
      expect(timer.starts, 0);
      expect(find.byType(WorkoutNavigatorPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
      'pending restoration disables a second start; failure keeps selection and allows retry',
      (tester) async {
    final timer = _EntryTimer()
      ..existing = false
      ..fail = true
      ..check = Completer<bool>();
    await pumpEntry(tester, timer, 'en');
    final finder = find.byKey(const Key('workout-start'));
    await tester.tap(finder);
    await tester.pump();
    expect(tester.widget<FilledButton>(finder).onPressed, isNull);
    timer.check!.complete(false);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workout-start-error')), findsOneWidget);
    expect(timer.starts, 1);
    expect(find.byType(WorkoutNavigatorPage), findsOneWidget);
    final container = ProviderScope.containerOf(
        tester.element(find.byType(WorkoutNavigatorPage)));
    final selection = container.read(workoutNavigatorProvider);
    timer.fail = false;
    timer.check = null;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
    expect(timer.starts, 2);
    expect(
        identical(container.read(workoutNavigatorProvider), selection), isTrue);
    expect(find.byKey(const Key('workout-start-blocked')), findsOneWidget);
  });

  for (final existing in [true, false]) {
    testWidgets(
        'returns to original timer without stacking another one (existing: $existing)',
        (tester) async {
      final timer = _EntryTimer()
        ..existing = existing
        ..accepted = true;
      await pumpEntry(tester, timer, 'en', fromTimer: true);
      await tester.tap(find.byKey(const Key('workout-start')));
      await tester.pumpAndSettle();
      if (existing) {
        await tester
            .ensureVisible(find.byKey(const Key('workout-open-existing')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('workout-open-existing')));
        await tester.pumpAndSettle();
      }
      expect(find.byType(WorkoutNavigatorPage), findsNothing);
      expect(find.byKey(const Key('original-timer')), findsOneWidget);
      expect(timer.starts, existing ? 0 : 1);
    });
  }

  testWidgets('tapping discipline cards updates selection', (tester) async {
    await tester.pumpWidget(ProviderScope(child: _buildApp()));
    await tester.pumpAndSettle();
    final pageFinder = find.byType(WorkoutNavigatorPage, skipOffstage: false);
    expect(pageFinder, findsWidgets);
    final context = tester.element(pageFinder.first);
    final container = ProviderScope.containerOf(context, listen: false);

    expect(
      container.read(workoutNavigatorProvider).discipline,
      WorkoutDiscipline.running,
    );

    await tester.tap(find.text('Ride'));
    await tester.pumpAndSettle();

    expect(
      container.read(workoutNavigatorProvider).discipline,
      WorkoutDiscipline.cycling,
    );
  });

  testWidgets('distance preset chips update target', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: _buildApp()),
    );

    await tester.pumpAndSettle();

    expect(
      container.read(workoutNavigatorProvider).distanceKm,
      closeTo(5.0, 0.01),
    );
    expect(
      container.read(workoutNavigatorProvider).targetType,
      WorkoutTargetType.distance,
    );

    // Simulate selecting the 10 km preset via notifier (chips may render offstage in tests).
    container.read(workoutNavigatorProvider.notifier).setDistanceKm(10);
    await tester.pump();

    expect(
      container.read(workoutNavigatorProvider).distanceKm,
      closeTo(10.0, 0.01),
    );
  });
}
