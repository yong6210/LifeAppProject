import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/backup/backup_recovery_dialog.dart';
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
  const fixtureCode =
      '01234567-89ABCDEF-01234567-89ABCDEF-01234567-89ABCDEF-01234567-89ABCDEF';

  Future<void> open(WidgetTester tester,
      {String? code, required ValueChanged<String?> onResult}) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ko'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        _Delegate(),
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(body: Builder(builder: (context) {
        return TextButton(
          child: const Text('open'),
          onPressed: () async => onResult(await showDialog<String>(
            context: context,
            builder: (_) => BackupRecoveryDialog(generatedCode: code),
          )),
        );
      })),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'creation requires saved acknowledgement and entire matching code',
      (tester) async {
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    String? result;
    await open(tester, code: fixtureCode, onResult: (value) => result = value);
    await tester.enterText(find.byType(TextField), fixtureCode);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.byType(BackupRecoveryDialog), findsOneWidget);
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.enterText(find.byType(TextField), 'short');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(result, isNull);
    await tester.enterText(find.byType(TextField), fixtureCode.toLowerCase());
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(result, fixtureCode);
    expect(find.byType(BackupRecoveryDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('restore rejects malformed input and accepts formatted code',
      (tester) async {
    String? result;
    await open(tester, onResult: (value) => result = value);
    expect(find.byType(SelectableText), findsNothing);
    final input = tester.widget<TextField>(find.byType(TextField));
    expect(input.obscureText, isTrue);
    expect(input.enableSuggestions, isFalse);
    await tester.enterText(find.byType(TextField), 'not a recovery code');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(result, isNull);
    final formatted = fixtureCode.toLowerCase().replaceAll('-', ' ');
    await tester.enterText(find.byType(TextField), formatted);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(result, formatted);
  });

  testWidgets('cancel returns no recovery code', (tester) async {
    var resolved = false;
    await open(tester, code: fixtureCode, onResult: (value) {
      resolved = true;
      expect(value, isNull);
    });
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(TextButton)));
    await tester.pumpAndSettle();
    expect(resolved, isTrue);
  });
}
