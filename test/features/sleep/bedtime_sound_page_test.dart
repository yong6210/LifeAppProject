import 'package:life_app/design/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/sleep/bedtime_sound_controller.dart';
import 'package:life_app/features/sleep/bedtime_sound_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'bedtime_sound_controller_test.dart'
    show FakeBedtimeEngine, FakeBedtimeStore;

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
  for (final lang in ['ko', 'en']) {
    testWidgets('sound controls, close, and reopen work at 320px in $lang',
        (tester) async {
      tester.view.physicalSize = const Size(320, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      late AppLocalizations strings;
      await tester.runAsync(() async {
        strings = await AppLocalizations.load(Locale(lang));
      });
      final store = FakeBedtimeStore();
      final engines = <FakeBedtimeEngine>[];
      await tester.pumpWidget(ProviderScope(
          overrides: [
            bedtimeSoundStoreProvider.overrideWithValue(store),
            bedtimeSoundEngineProvider.overrideWith((ref) {
              final engine = FakeBedtimeEngine();
              engines.add(engine);
              return engine;
            }),
            bedtimeSoundCanStartProvider.overrideWithValue(() async => true),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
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
                    .copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!),
            home: Builder(
                builder: (context) => Scaffold(
                    body: TextButton(
                        key: const Key('open-sound'),
                        onPressed: () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                                builder: (_) => const BedtimeSoundPage())),
                        child: const Text('Open')))),
          )));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open-sound')));
      await tester.pumpAndSettle();
      expect(engines.single.starts, 0);
      await tester.tap(find.byKey(const Key('bed-sound-15')));
      await tester.scrollUntilVisible(
          find.byKey(const Key('bed-sound-play')), 150);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bed-sound-play')));
      await tester.pumpAndSettle();
      expect(engines.single.starts, 1);
      expect(store.value.minutes, 15);
      final deadline = store.value.endsAt;
      await tester.scrollUntilVisible(
          find.byKey(const Key('bed-sound-play')), 150);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bed-sound-play')));
      await tester.pumpAndSettle();
      expect(store.value.endsAt, deadline);
      expect(find.text(strings.tr('bed_sound_paused')), findsOneWidget);
      await tester.scrollUntilVisible(
          find.byKey(const Key('bed-sound-play')), 150);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bed-sound-play')));
      await tester.pumpAndSettle();
      expect(engines.single.starts, 2);
      await tester.tap(find.byKey(const Key('bed-sound-back')));
      await tester.pumpAndSettle();
      expect(find.byType(BedtimeSoundPage), findsNothing);
      expect(engines.single.disposed, isTrue);
      expect(store.value.endsAt, isNull);
      await tester.tap(find.byKey(const Key('open-sound')));
      await tester.pumpAndSettle();
      expect(engines.length, 2);
      expect(engines.last.starts, 0);
      expect(
          tester
              .widget<ChoiceChip>(find.byKey(const Key('bed-sound-15')))
              .selected,
          isTrue);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('bed-sound-back')));
      await tester.pumpAndSettle();
    });
  }
}
