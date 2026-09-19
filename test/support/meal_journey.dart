import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/meal/meal_entries_page.dart';
import 'package:life_app/features/meal/meal_entry_editor.dart';
import 'package:life_app/features/meal/meal_entry_store.dart';
import 'package:life_app/l10n/app_localizations.dart';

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

Future<AppLocalizations> pumpMeals(
    WidgetTester tester, MealEntryStore store, String language) async {
  late AppLocalizations strings;
  await tester.runAsync(() async {
    strings = await AppLocalizations.load(Locale(language));
  });
  await tester.pumpWidget(ProviderScope(
    overrides: [mealEntryStoreProvider.overrideWithValue(store)],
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
        home: const MealEntriesPage()),
  ));
  await tester.pumpAndSettle();
  return strings;
}

Future<void> tapMeal(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 160,
        scrollable: find
            .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down)
            .first);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> exerciseMealJourney(
    WidgetTester tester, MealEntryStore store) async {
  await tapMeal(tester, 'meal-add');
  await tester.enterText(find.byKey(const Key('meal-food')), '비빔밥');
  await tester.enterText(find.byKey(const Key('meal-portion')), '반 그릇');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tapMeal(tester, 'meal-kind-lunch');
  await tapMeal(tester, 'meal-pick-time');
  final material =
      MaterialLocalizations.of(tester.element(find.byType(DatePickerDialog)));
  final today = DateTime.now();
  final yesterday = DateTime(today.year, today.month, today.day - 1);
  await tester.tap(find.byTooltip(material.inputDateModeButtonLabel));
  await tester.pumpAndSettle();
  await tester.enterText(
      find.byType(TextFormField), material.formatCompactDate(yesterday));
  await tester.tap(find.text(material.okButtonLabel).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(material.okButtonLabel).last);
  await tester.pumpAndSettle();
  await tapMeal(tester, 'meal-save');
  final first = (await store.load()).single;
  expect(first.food, '비빔밥');
  expect(DateUtils.dateOnly(first.eatenAt.toLocal()), yesterday);
  expect(first.recordedAt.isAfter(first.eatenAt), isTrue);
  expect(first.portion, '반 그릇');

  await tapMeal(tester, 'meal-reuse-${first.id}');
  expect(find.byType(MealEntryEditor), findsOneWidget);
  expect(
      tester
          .widget<TextField>(find.byKey(const Key('meal-food')))
          .controller!
          .text,
      '비빔밥');
  expect(await store.load(), hasLength(1));
  await tester.tap(find.byType(BackButton));
  await tester.pumpAndSettle();
  expect(await store.load(), hasLength(1));

  await tapMeal(tester, 'meal-reuse-${first.id}');
  await tester.enterText(find.byKey(const Key('meal-portion')), '');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tapMeal(tester, 'meal-save');
  final entries = await store.load();
  expect(entries, hasLength(2));
  final second = entries.firstWhere((e) => e.id != first.id);
  expect(second.portion, isNull);
  expect(second.eatenAt.isBefore(first.eatenAt), isFalse);

  await tapMeal(tester, 'meal-edit-${second.id}');
  await tester.enterText(find.byKey(const Key('meal-food')), '국수');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tapMeal(tester, 'meal-save');
  final edited = (await store.load()).firstWhere((e) => e.id == second.id);
  expect(edited.food, '국수');
  expect(edited.recordedAt, second.recordedAt);
  expect(await store.load(), hasLength(2));
  await tapMeal(tester, 'meal-edit-${first.id}');
  await tapMeal(tester, 'meal-delete');
  await tapMeal(tester, 'meal-confirm-delete');
  expect((await store.load()).single.id, second.id);
  expect(tester.takeException(), isNull);
}
