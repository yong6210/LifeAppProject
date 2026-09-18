import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/next_action/study_action.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/next_action/study_action_page.dart';
import 'package:life_app/features/next_action/recent_study_action_store.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/routine.dart';

class _MemoryStore extends RecentStudyActionStore {
  RecentStudyAction? value;
  bool failSave = false;
  bool failLoad = false;
  @override
  Future<RecentStudyAction?> load() async {
    if (failLoad) throw const FormatException('invalid saved data');
    return value;
  }

  @override
  Future<void> save(RecentStudyAction action) async {
    if (failSave) throw StateError('storage failed');
    value = action;
  }

  @override
  Future<void> clear() async {
    value = null;
    failLoad = false;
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

  Future<void> pump(
    WidgetTester tester,
    _MemoryStore store, {
    String lang = 'en',
    double width = 390,
    Future<bool> Function(Routine)? prepare,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          recentStudyActionStoreProvider.overrideWithValue(store),
          prepareStudyRoutineProvider
              .overrideWithValue(prepare ?? (_) async => true),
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
            home: StudyActionPage(
                timerBuilder: (_, __) =>
                    const Scaffold(body: Text('prepared-timer'))))));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.pumpAndSettle();
    final finder = find.text(text).first;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
      'changing time invalidates old candidates and accepts only whole minutes',
      (tester) async {
    await pump(tester, _MemoryStore());
    await tapText(tester, 'Show options');
    expect(find.byKey(const ValueKey('study-choice-25:0')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('study-minutes')), '8');
    await tester.pump();
    expect(find.byKey(const ValueKey('study-choice-25:0')), findsNothing);
    await tapText(tester, 'Show options');
    expect(find.byKey(const ValueKey('study-choice-8:0')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('study-minutes')), '2.5');
    await tapText(tester, 'Show options');
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('Enter a whole number from 2 to 90.'), findsOneWidget);
    expect(find.byKey(const ValueKey('study-choice-8:0')), findsNothing);
  });

  testWidgets(
      'selection saves locally then opens a prepared timer without autostart',
      (tester) async {
    final store = _MemoryStore();
    Routine? prepared;
    await pump(tester, store, prepare: (routine) async {
      prepared = routine;
      return true;
    });
    await tester.enterText(
        find.byKey(const Key('study-task')), 'Review mistakes');
    await tapText(tester, 'Show options');
    await tapText(tester, 'Open timer with this configuration');
    expect(find.text('prepared-timer'), findsOneWidget);
    expect(prepared!.steps.single.durationMinutes, 25);
    expect(store.value!.task, 'Review mistakes');
    expect(store.value!.action.signature, '25:0');
  });

  testWidgets('save failure preserves inputs and does not prepare a timer',
      (tester) async {
    final store = _MemoryStore()..failSave = true;
    var prepares = 0;
    await pump(tester, store, prepare: (_) async {
      prepares++;
      return true;
    });
    await tester.enterText(
        find.byKey(const Key('study-task')), 'Keep this task');
    await tapText(tester, 'Show options');
    await tapText(tester, 'Open timer with this configuration');
    expect(prepares, 0);
    expect(find.textContaining('Could not save'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 800));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<TextField>(find.byKey(const Key('study-task')))
            .controller!
            .text,
        'Keep this task');
    store.failSave = false;
    await tapText(tester, 'Open timer with this configuration');
    expect(prepares, 1);
    expect(find.text('prepared-timer'), findsOneWidget);
  });

  testWidgets('busy timer is kept and offers an explicit resume path',
      (tester) async {
    await pump(tester, _MemoryStore(), prepare: (_) async => false);
    await tapText(tester, 'Show options');
    await tapText(tester, 'Open timer with this configuration');
    expect(find.textContaining('There is a running or paused timer'),
        findsOneWidget);
    expect(find.text('prepared-timer'), findsNothing);
    await tapText(tester, 'Open existing timer');
    expect(find.text('prepared-timer'), findsOneWidget);
  });

  testWidgets('pending save offers a path back to the existing recovery screen',
      (tester) async {
    await pump(tester, _MemoryStore(), prepare: (_) async {
      throw TimerExecutionBusyException();
    });
    await tapText(tester, 'Show options');
    await tapText(tester, 'Open timer with this configuration');
    expect(find.text('Open existing timer'), findsOneWidget);
    await tapText(tester, 'Open existing timer');
    expect(find.text('prepared-timer'), findsOneWidget);
  });

  testWidgets('corrupt recent choice cannot silently be replaced',
      (tester) async {
    final store = _MemoryStore()..failLoad = true;
    var prepares = 0;
    await pump(tester, store, prepare: (_) async {
      prepares++;
      return true;
    });
    await tapText(tester, 'Show options');
    final buttons =
        tester.widgetList<OutlinedButton>(find.byType(OutlinedButton));
    expect(buttons.every((button) => button.onPressed == null), isTrue);
    await tapText(tester, 'Delete recent configuration');
    await tapText(tester, 'Open timer with this configuration');
    expect(prepares, 1);
  });

  testWidgets(
      'recent configuration reuses the actual selection, not just preference',
      (tester) async {
    final store = _MemoryStore()
      ..value = RecentStudyAction(
          task: 'Review',
          availableMinutes: 25,
          preference: StudyPreference.steady,
          action: StudyActionPlanner.all(25).first);
    Routine? prepared;
    await pump(tester, store, prepare: (routine) async {
      prepared = routine;
      return true;
    });
    await tapText(tester, 'Open timer with these settings');
    expect(prepared!.steps.single.durationMinutes, 5);
    expect(store.value!.availableMinutes, 25);
  });

  testWidgets('Korean candidates remain usable on a narrow screen',
      (tester) async {
    await pump(tester, _MemoryStore(), lang: 'ko', width: 320);
    await tapText(tester, '구성 보기');
    await tapText(tester, '직접 고르기');
    await tester.ensureVisible(find.byKey(const ValueKey('study-choice-20:5')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('study-choice-20:5')), findsOneWidget);
  });
}
