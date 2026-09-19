import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/day/day_schedule.dart';
import 'package:intl/intl.dart';
import 'package:life_app/features/schedule/schedule_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/services/schedule/schedule_models.dart';
import 'package:life_app/services/schedule/schedule_store.dart';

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

class _Store extends ScheduleStore {
  List<ScheduleEntry> entries = const [];
  @override
  Future<List<ScheduleEntry>> loadEntries() async => entries;
  @override
  Future<List<CustomRoutine>> loadRoutines() async => const [];
  Completer<void>? pending;
  bool fail = false;
  int writes = 0;
  @override
  Future<void> saveEntries(List<ScheduleEntry> value) async {
    writes++;
    if (pending != null) await pending!.future;
    if (fail) throw StateError('save failed');
    entries = value;
  }
}

void main() {
  testWidgets('pending schedule save blocks duplicate submit and dismissal',
      (tester) async {
    final store = _Store()..pending = Completer<void>();
    final strings = await _openEditor(tester, store);
    final save = find.widgetWithText(FilledButton, strings.tr('common_add'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    final submit = tester.widget<FilledButton>(save).onPressed!;
    submit();
    submit(); // A second tap can arrive before the next frame.
    await tester.pump();
    expect(store.writes, 1);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    expect(find.text(strings.tr('day_save_error')), findsNothing);
    final cancel = find.widgetWithText(TextButton, strings.tr('common_cancel'));
    expect(tester.widget<TextButton>(cancel).onPressed, isNull);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(BottomSheet), findsOneWidget);
    // Scrim taps and sheet drags must not dismiss an in-flight write either.
    await tester.tapAt(const Offset(5, 5));
    await tester.drag(find.byType(BottomSheet), const Offset(0, 600));
    await tester.pump();
    expect(find.byType(BottomSheet), findsOneWidget);
    store.pending!.complete();
    await tester.pumpAndSettle();
    expect(store.entries.single.title, 'Pending appointment');
    expect(find.byType(BottomSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed schedule save keeps draft and allows explicit retry',
      (tester) async {
    final store = _Store()..fail = true;
    final strings = await _openEditor(tester, store);
    final save = find.widgetWithText(FilledButton, strings.tr('common_add'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(store.entries, isEmpty);
    expect(find.text('Pending appointment'), findsOneWidget);
    expect(find.text(strings.tr('day_save_error')), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
    store.fail = false;
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(store.writes, 2);
    expect(store.entries.single.title, 'Pending appointment');
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('idle cancel and system back discard without writing',
      (tester) async {
    final store = _Store();
    final strings = await _openEditor(tester, store);
    final cancel = find.widgetWithText(TextButton, strings.tr('common_cancel'));
    await tester.ensureVisible(cancel);
    await tester.pumpAndSettle();
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(store.writes, 0);
    expect(store.entries, isEmpty);
  });

  for (final language in ['ko', 'en']) {
    testWidgets(
        'explicit dates keep an overnight schedule on reopening in $language',
        (tester) async {
      final store = _Store();
      final strings = await _openEditor(tester, store, language: language);
      final start = DateTime(2030, 12, 31, 23, 30);
      final end = DateTime(2031, 1, 1, 0, 15);
      await _pick(tester, 'schedule-start', start);
      expect(find.byKey(const Key('schedule-invalid-range')), findsOneWidget);
      await _pick(tester, 'schedule-end', end);
      expect(find.byKey(const Key('schedule-invalid-range')), findsNothing);
      final add = find.widgetWithText(FilledButton, strings.tr('common_add'));
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      final entry = store.entries.single;
      expect(entry.startTime, start);
      expect(entry.endTime, end);
      expect(entry.endTime.difference(entry.startTime).inMinutes, 45);
      expect(
          scheduleInWindow(
                  store.entries, DateTime(2031, 1, 1), DateTime(2031, 1, 1, 7))
              .single
              .entry
              .id,
          entry.id);
      expect(find.textContaining(DateFormat.yMd(language).add_Hm().format(end)),
          findsOneWidget);
      await tester.tap(find.text('Pending appointment'));
      await tester.pumpAndSettle();
      expect(_fieldText(tester, 'schedule-start'),
          contains(DateFormat.yMd(language).add_Hm().format(start)));
      expect(_fieldText(tester, 'schedule-end'),
          contains(DateFormat.yMd(language).add_Hm().format(end)));
      final save = find.widgetWithText(FilledButton, strings.tr('common_save'));
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(store.entries, hasLength(1));
      expect(store.entries.single.id, entry.id);
      expect(store.entries.single.endTime, end);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('canceling either picker keeps both original endpoints',
      (tester) async {
    final store = _Store();
    await _openEditor(tester, store);
    final before = _fieldText(tester, 'schedule-start');
    final other = _fieldText(tester, 'schedule-end');
    await tester.tap(find.byKey(const Key('schedule-start')));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(DatePickerDialog))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsNothing);
    expect(_fieldText(tester, 'schedule-start'), before);
    await tester.tap(find.byKey(const Key('schedule-start')));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(DatePickerDialog)))
        .pop(DateTime(2030, 12, 31));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(TimePickerDialog))).pop();
    await tester.pumpAndSettle();
    expect(_fieldText(tester, 'schedule-start'), before);
    expect(_fieldText(tester, 'schedule-end'), other);
    expect(store.writes, 0);
  });

  testWidgets('equal or earlier end stays visible and cannot be saved',
      (tester) async {
    final store = _Store();
    final strings = await _openEditor(tester, store);
    final start = DateTime(2030, 12, 31, 23, 30);
    await _pick(tester, 'schedule-start', start);
    for (final end in [start, start.subtract(const Duration(minutes: 30))]) {
      await _pick(tester, 'schedule-end', end);
      expect(_fieldText(tester, 'schedule-end'),
          contains(DateFormat.yMd('en').add_Hm().format(end)));
      expect(find.byKey(const Key('schedule-invalid-range')), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull);
      expect(store.writes, 0);
      expect(
          tester
              .widget<TextButton>(
                  find.widgetWithText(TextButton, strings.tr('common_cancel')))
              .onPressed,
          isNotNull);
    }
  });

  for (final language in ['ko', 'en']) {
    testWidgets(
        'first schedule editor saves with app theme at 320px in $language',
        (tester) async {
      tester.view.physicalSize = const Size(320, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      late AppLocalizations strings;
      await tester.runAsync(() async {
        strings = await AppLocalizations.load(Locale(language));
      });
      final store = _Store();
      await tester.pumpWidget(ProviderScope(
          overrides: [scheduleStoreProvider.overrideWithValue(store)],
          child: MaterialApp(
              theme: AppTheme.lightTheme(),
              locale: Locale(language),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: [
                _Strings(strings),
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(1.3)),
                  child: child!),
              home: const SchedulePage())));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final title = find.byWidgetPredicate((widget) =>
          widget is TextField &&
          widget.decoration?.labelText == strings.tr('schedule_field_title'));
      await tester.enterText(title, 'First appointment');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final save = find.descendant(
          of: find.byType(BottomSheet),
          matching:
              find.widgetWithText(FilledButton, strings.tr('common_add')));
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      expect(save.hitTestable(), findsOneWidget);
      expect(tester.getSize(save).width, lessThan(320));
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(store.entries.single.title, 'First appointment');
      expect(find.text('First appointment'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

Future<AppLocalizations> _openEditor(WidgetTester tester, _Store store,
    {String language = 'en'}) async {
  tester.view.physicalSize = const Size(400, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  late AppLocalizations strings;
  await tester.runAsync(() async {
    strings = await AppLocalizations.load(Locale(language));
  });
  await tester.pumpWidget(ProviderScope(
      overrides: [scheduleStoreProvider.overrideWithValue(store)],
      child: MaterialApp(
          theme: AppTheme.lightTheme(),
          locale: Locale(language),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            _Strings(strings),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const SchedulePage())));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(FloatingActionButton));
  await tester.pumpAndSettle();
  await tester.enterText(
      find.byWidgetPredicate((widget) =>
          widget is TextField &&
          widget.decoration?.labelText == strings.tr('schedule_field_title')),
      'Pending appointment');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  return strings;
}

String _fieldText(WidgetTester tester, String key) => tester
    .widgetList<Text>(
        find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text)))
    .map((text) => text.data ?? '')
    .join(' ');

Future<void> _pick(WidgetTester tester, String key, DateTime value) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  expect(find.byType(DatePickerDialog), findsOneWidget);
  // Supply picker results to exercise the editor's atomic date/time commit,
  // without duplicating Flutter's calendar and clock-selection tests.
  Navigator.of(tester.element(find.byType(DatePickerDialog))).pop(value);
  await tester.pumpAndSettle();
  expect(find.byType(TimePickerDialog), findsOneWidget);
  Navigator.of(tester.element(find.byType(TimePickerDialog)))
      .pop(TimeOfDay.fromDateTime(value));
  await tester.pumpAndSettle();
}
