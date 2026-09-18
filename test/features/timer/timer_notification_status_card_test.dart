import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/features/timer/widgets/timer_notification_status_card.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/services/notification_schedule_status.dart';

class _LoadedDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _LoadedDelegate(this.value);
  final AppLocalizations value;
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<AppLocalizations> load(Locale locale) => SynchronousFuture(value);
  @override
  bool shouldReload(covariant _LoadedDelegate old) => value != old.value;
}

void main() {
  for (final language in ['en', 'ko']) {
    testWidgets(
        '$language shows failure and distinguishes timer from wake-up alarm',
        (tester) async {
      final loaded =
          await tester.runAsync(() => AppLocalizations.load(Locale(language)));
      await tester.pumpWidget(MaterialApp(
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          _LoadedDelegate(loaded!),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const Scaffold(
            body: TimerNotificationStatusCard(
                status: TimerNotificationStatus.failed, isSleep: true)),
      ));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(TimerNotificationStatusCard));
      final l10n = AppLocalizations.of(context);
      expect(find.text(l10n.tr('timer_notification_failed')), findsOneWidget);
      expect(
          find.text(l10n.tr('timer_notification_sleep_limit')), findsOneWidget);
      expect(find.text(l10n.tr('timer_notification_scheduled')), findsNothing);
    });
  }
}
