import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/meal/meal_entry_editor.dart';
import 'package:life_app/features/meal/meal_entry_store.dart';
import '../../support/meal_journey.dart';
import 'meal_entry_store_test.dart' show MealPreferences;

void main() {
  for (final language in ['ko', 'en']) {
    testWidgets(
        'record, reuse draft/cancel/save, edit and delete at 320px in $language',
        (tester) async {
      tester.view.physicalSize = const Size(320, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final prefs = MealPreferences();
      final store = MealEntryStore(preferences: () async => prefs);
      await pumpMeals(tester, store, language);
      await exerciseMealJourney(tester, store);
    });
  }
  testWidgets(
      'failed save keeps draft; pending retry blocks double taps and navigation',
      (tester) async {
    final prefs = MealPreferences()..failWrite = true;
    final store = MealEntryStore(preferences: () async => prefs);
    final strings = await pumpMeals(tester, store, 'ko');
    await tapMeal(tester, 'meal-add');
    await tapMeal(tester, 'meal-save');
    expect(find.text(strings.tr('meal_invalid_food')), findsOneWidget);
    expect(prefs.writes, 0);
    await tester.enterText(find.byKey(const Key('meal-food')), '샌드위치');
    await tapMeal(tester, 'meal-save');
    expect(find.text(strings.tr('meal_save_error')), findsOneWidget);
    expect(await store.load(), isEmpty);
    expect(
        tester
            .widget<TextField>(find.byKey(const Key('meal-food')))
            .controller!
            .text,
        '샌드위치');
    prefs.failWrite = false;
    prefs.pending = Completer<void>();
    await tester.tap(find.byKey(const Key('meal-save')));
    await tester.pump();
    expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('meal-save')))
            .onPressed,
        isNull);
    await tester.tap(find.byKey(const Key('meal-save')));
    await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await tester.pump();
    expect(find.byType(MealEntryEditor), findsOneWidget);
    expect(prefs.writes, 2);
    prefs.pending!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(MealEntryEditor), findsNothing);
    expect(await store.load(), hasLength(1));
  });
  testWidgets('unreadable history shows retry and no write entry',
      (tester) async {
    final prefs = MealPreferences();
    prefs.values[MealEntryStore.storageKey] = '{bad';
    final strings = await pumpMeals(
        tester, MealEntryStore(preferences: () async => prefs), 'en');
    expect(find.text(strings.tr('meal_load_error')), findsOneWidget);
    expect(find.byKey(const Key('meal-add')), findsNothing);
    expect(prefs.writes, 0);
  });
  testWidgets('canceling time picker keeps the original meal time',
      (tester) async {
    final store = MealEntryStore(preferences: () async => MealPreferences());
    await pumpMeals(tester, store, 'en');
    await tapMeal(tester, 'meal-add');
    final before =
        tester.widget<Text>(find.byKey(const Key('meal-time-value'))).data;
    await tapMeal(tester, 'meal-pick-time');
    final material =
        MaterialLocalizations.of(tester.element(find.byType(DatePickerDialog)));
    await tester.tap(find.text(material.okButtonLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(material.cancelButtonLabel));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('meal-time-value'))).data,
        before);
  });
}
