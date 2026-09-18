import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/account/local_deletion_card.dart';
import 'package:life_app/l10n/app_localizations.dart';

class _Delegate extends LocalizationsDelegate<AppLocalizations> {
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(AppLocalizations.testing(
          translations: Map.fromEntries(
              (jsonDecode(File('lib/l10n/intl_ko.arb').readAsStringSync())
                      as Map<String, dynamic>)
                  .entries
                  .where((e) => e.value is String)
                  .map((e) => MapEntry(e.key, e.value as String)))));
  @override
  bool shouldReload(covariant _Delegate old) => false;
}

void main() {
  Future<void> open(
      WidgetTester tester, Future<void> Function() onConfirm) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ko'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        _Delegate(),
        ...GlobalMaterialLocalizations.delegates
      ],
      home: Scaffold(
          body: SingleChildScrollView(
              child: LocalDeletionCard(onConfirm: onConfirm))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-local-deletion')));
    await tester.pumpAndSettle();
  }

  testWidgets('cancel and unchecked confirmation never request deletion',
      (tester) async {
    var calls = 0;
    await open(tester, () async => calls++);
    expect(
        tester
            .widget<FilledButton>(
                find.byKey(const Key('confirm-local-deletion')))
            .onPressed,
        isNull);
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(TextButton)));
    await tester.pumpAndSettle();
    expect(calls, 0);
  });
  testWidgets(
      'explicit acknowledgement allows one request and surfaces failure',
      (tester) async {
    var calls = 0;
    await open(tester, () async {
      calls++;
      throw StateError('request-not-saved');
    });
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-local-deletion')));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.textContaining('삭제 요청을 저장하지 못했어요'), findsOneWidget);
    expect(find.textContaining('request-not-saved'), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
  });
}
