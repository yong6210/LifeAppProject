import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/stats/stats_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/stats_providers.dart';
import 'package:life_app/utils/date_range.dart';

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

SummaryTotals _totals(int minutes) => SummaryTotals(
      focusMinutes: 0,
      restMinutes: 0,
      workoutMinutes: minutes,
      sleepMinutes: 0,
    );

// Bounded pumping also terminates when a regression continuously reloads.
Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  Future<AppLocalizations> pump(
    WidgetTester tester,
    String language,
    Future<List<StatsTrendEntry>> Function(StatsTrendRequest) fetch,
  ) async {
    tester.view.physicalSize = const Size(430, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    late AppLocalizations strings;
    await tester.runAsync(() async {
      strings = await AppLocalizations.load(Locale(language));
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        dailyTotalsProvider.overrideWith((ref) async => _totals(1)),
        weeklyTotalsProvider.overrideWith((ref) async => _totals(1)),
        monthlyTotalsProvider.overrideWith((ref) async => _totals(1)),
        weeklyHighlightProvider.overrideWith((ref) async => null),
        statsTrendProvider.overrideWith((ref, request) => fetch(request)),
      ],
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
        home: const StatsPage(),
      ),
    ));
    return strings;
  }

  for (final language in ['ko', 'en']) {
    testWidgets('loaded trends survive rebuilds and tab changes in $language',
        (tester) async {
      final pending = Completer<void>();
      final requests = <StatsTrendRequest>[];
      final strings = await pump(tester, language, (request) async {
        requests.add(request);
        await pending.future;
        final ranges = switch (request.bucket) {
          StatsTrendBucket.daily => dailyRanges(request.count),
          StatsTrendBucket.weekly => weeklyRanges(request.count),
          StatsTrendBucket.monthly => monthlyRanges(request.count),
        };
        return [
          for (final range in ranges)
            StatsTrendEntry(range: range, totals: _totals(1)),
        ];
      });
      await _frames(tester);
      expect(find.text(strings.tr('stats_loading_trend')), findsOneWidget);
      pending.complete();
      await _frames(tester);
      expect(find.text(strings.tr('stats_trend_title_daily')), findsOneWidget);
      expect(find.text(strings.tr('stats_loading_trend')), findsNothing);

      for (final tab in ['weekly', 'monthly', 'daily']) {
        await tester.tap(find.text(strings.tr('stats_tab_$tab')));
        await _frames(tester);
        expect(find.text(strings.tr('stats_trend_title_$tab')), findsOneWidget);
        expect(find.text(strings.tr('stats_loading_trend')), findsNothing);
      }
      // The three independent ranges are each fetched once, including return
      // to Daily after its widget has been rebuilt by async results/tab changes.
      expect(requests.map((r) => (r.bucket, r.count)).toList(), [
        (StatsTrendBucket.daily, 7),
        (StatsTrendBucket.weekly, 5),
        (StatsTrendBucket.monthly, 6),
      ]);
      expect(tester.takeException(), isNull);
    });

    for (final fails in [false, true]) {
      testWidgets('completed ${fails ? 'failed' : 'empty'} query in $language',
          (tester) async {
        final pending = Completer<List<StatsTrendEntry>>();
        var queries = 0;
        final strings = await pump(tester, language, (_) {
          queries++;
          return pending.future;
        });
        await _frames(tester);
        expect(find.text(strings.tr('stats_loading_trend')), findsOneWidget);
        if (fails) {
          pending.completeError(StateError('test query failure'));
        } else {
          pending.complete([
            StatsTrendEntry(range: todayRange(), totals: _totals(0)),
          ]);
        }
        await _frames(tester);
        expect(find.text(strings.tr('stats_loading_trend')), findsNothing);
        expect(
          fails
              ? find.textContaining(strings.tr('stats_error_trend_title'))
              : find.textContaining(strings.tr('stats_trend_empty_title')),
          findsOneWidget,
        );
        expect(queries, 1);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
