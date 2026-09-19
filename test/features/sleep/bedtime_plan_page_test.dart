import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/sleep/bedtime_plan.dart';
import 'package:life_app/features/sleep/bedtime_plan_page.dart';
import 'package:life_app/features/sleep/bedtime_plan_store.dart';
import 'package:life_app/l10n/app_localizations.dart';

class _Store extends BedtimePlanStore {
  BedtimePlan? plan;
  bool failLoad = false;
  bool failSave = false;
  int saves = 0;
  Completer<void>? pending;
  @override
  Future<BedtimePlan?> load() async {
    if (failLoad) throw StateError('load');
    return plan;
  }

  @override
  Future<void> save(BedtimePlan value) async {
    saves++;
    if (pending != null) await pending!.future;
    if (failSave) throw StateError('save');
    plan = value;
  }

  @override
  Future<void> clear() async {
    plan = null;
  }
}

void main() {
  for (final lang in ['ko', 'en']) {
    testWidgets('save and reopen at 320px with large text in $lang',
        (tester) async {
      final store = _Store();
      await _pump(tester, store, lang: lang, narrow: true);
      final save = find.byKey(const Key('bedtime-save'));
      await tester.scrollUntilVisible(save, 200);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(store.plan, isNotNull);
      expect(find.byType(BedtimePlanPage), findsNothing);
      await tester.tap(find.byKey(const Key('open')));
      await tester.pumpAndSettle();
      expect(
          find.textContaining(bedtimeDateLabel(
              tester.element(find.byType(BedtimePlanPage)),
              store.plan!.wakeAt)),
          findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
          find.byKey(const Key('bedtime-remove')), 200);
      await Scrollable.ensureVisible(
          tester.element(find.byKey(const Key('bedtime-remove'))),
          alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bedtime-remove')));
      await tester.pumpAndSettle();
      expect(store.plan, isNull);
    });
  }

  testWidgets(
      'late plan displays reduced opportunity and keeps exact wake date',
      (tester) async {
    final now = DateTime.now();
    final store = _Store()
      ..plan = BedtimePlan(
          wakeAt: now.add(const Duration(hours: 6, minutes: 30)),
          opportunityMinutes: 480,
          preparationMinutes: 20);
    final wake = store.plan!.wakeAt;
    await _pump(tester, store, now: now);
    expect(find.byKey(const Key('bedtime-late')), findsOneWidget);
    expect(find.textContaining('370 min'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('bedtime-save')), 200);
    await tester.tap(find.byKey(const Key('bedtime-save')));
    await tester.pumpAndSettle();
    expect(store.plan!.wakeAt, wake);
  });

  testWidgets('load failure is retryable and cannot overwrite an unseen plan',
      (tester) async {
    final store = _Store()..failLoad = true;
    await _pump(tester, store);
    expect(find.byKey(const Key('bedtime-save')), findsNothing);
    expect(find.text('Could not load your bedtime plan.'), findsOneWidget);
    store.failLoad = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('bedtime-save')), findsOneWidget);
  });

  testWidgets(
      'save failure preserves editor and previous plan; pending save cannot duplicate',
      (tester) async {
    final store = _Store()
      ..failSave = true
      ..pending = Completer<void>();
    await _pump(tester, store);
    final save = find.byKey(const Key('bedtime-save'));
    await tester.scrollUntilVisible(save, 200);
    await tester.tap(save);
    await tester.pump();
    await tester.tap(save);
    expect(store.saves, 1);
    store.pending!.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('bedtime-error')), findsOneWidget);
    expect(store.plan, isNull);
    store.failSave = false;
    await tester.scrollUntilVisible(save, 200);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(store.saves, 2);
    expect(store.plan, isNotNull);
  });

  testWidgets('expired plan needs explicit date edit and can be removed',
      (tester) async {
    final now = DateTime.now();
    final store = _Store()
      ..plan = BedtimePlan(
          wakeAt: now.subtract(const Duration(days: 1)),
          opportunityMinutes: 480,
          preparationMinutes: 20);
    await _pump(tester, store, now: now);
    expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('bedtime-save')))
            .onPressed,
        isNull);
    await tester.scrollUntilVisible(
        find.byKey(const Key('bedtime-remove')), 200);
    await Scrollable.ensureVisible(
        tester.element(find.byKey(const Key('bedtime-remove'))),
        alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bedtime-remove')));
    await tester.pumpAndSettle();
    expect(store.plan, isNull);
  });
}

Future<void> _pump(WidgetTester tester, _Store store,
    {String lang = 'en', bool narrow = false, DateTime? now}) async {
  tester.view.physicalSize = Size(narrow ? 320 : 800, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  late AppLocalizations strings;
  await tester.runAsync(() async {
    strings = await AppLocalizations.load(Locale(lang));
  });
  await tester.pumpWidget(ProviderScope(
      overrides: [
        bedtimePlanStoreProvider.overrideWithValue(store),
        dayClockProvider
            .overrideWith((ref) => Stream.value(now ?? DateTime.now())),
      ],
      child: MaterialApp(
        locale: Locale(lang),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          _Strings(strings),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate
        ],
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(narrow ? 1.3 : 1)),
            child: child!),
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    key: const Key('open'),
                    onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                            builder: (_) => const BedtimePlanPage())),
                    child: const Text('Open')))),
      )));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('open')));
  await tester.pumpAndSettle();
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
