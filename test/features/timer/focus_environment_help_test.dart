import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/timer/widgets/focus_environment_help.dart';
import 'package:life_app/l10n/app_localizations.dart';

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

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final lang in ['en', 'ko']) {
      testWidgets('$platform $lang guide is optional, scrollable and read-only',
          (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final calls = <String>[];
        for (final name in [
          'dev.life_app/permissions',
          'flutter.baseflow.com/permissions/methods',
          'plugins.flutter.io/shared_preferences',
        ]) {
          final channel = MethodChannel(name);
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, (call) async {
            calls.add('$name/${call.method}');
            return null;
          });
          addTearDown(() => TestDefaultBinaryMessengerBinding
              .instance.defaultBinaryMessenger
              .setMockMethodCallHandler(channel, null));
        }
        final l10n = strings[lang]!;
        await tester.pumpWidget(MaterialApp(
          theme: ThemeData(platform: platform),
          locale: Locale(lang),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            _Delegate(l10n),
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.6)),
              child: child!),
          home: const Scaffold(body: FocusEnvironmentHelpButton()),
        ));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        await tester.tap(find.byKey(const Key('focus-environment-help')));
        await tester.pumpAndSettle();
        final section = platform == TargetPlatform.android ? 'android' : 'ios';
        final other = section == 'android' ? 'ios' : 'android';
        expect(find.text(l10n.tr('focus_environment_${section}_title')),
            findsOneWidget);
        expect(find.text(l10n.tr('focus_environment_${other}_title')),
            findsNothing);
        expect(find.text(l10n.tr('focus_environment_scope')), findsOneWidget);
        final close = find.byKey(const Key('focus-environment-close'));
        expect(close.hitTestable(), findsOneWidget);
        await tester
            .ensureVisible(find.text(l10n.tr('focus_environment_return')));
        await tester.pumpAndSettle();
        expect(close.hitTestable(), findsOneWidget);
        await tester.tap(close);
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        expect(calls, isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
