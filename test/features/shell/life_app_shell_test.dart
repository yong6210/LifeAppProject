import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:life_app/features/shell/life_app_shell.dart';
import 'package:life_app/services/journal/journal_reminder_service.dart';
import 'package:life_app/services/notification_taps.dart';

import '../../helpers/life_test_app.dart';

void main() {
  Widget shell({List<(int, int)>? switches}) => LifeAppShell(
    recordTab: const Scaffold(body: Center(child: Text('JOURNAL'))),
    accountPageBuilder: (_) => const Scaffold(body: Text('ACCOUNT')),
    onTabChanged: (from, to) => switches?.add((from, to)),
  );

  testWidgets('four tabs: today, routines, journal, me', (tester) async {
    final switches = <(int, int)>[];
    await pumpLife(
      tester,
      shell(switches: switches),
      store: InMemoryScheduleStore([testRoutine('a', '물 한 잔')]),
    );

    expect(find.text('12월 19일 토요일'), findsOneWidget);
    await tester.tap(find.byType(NavigationDestination).at(1));
    await tester.pumpAndSettle();
    expect(find.text('1개 · 이번 주 0% 달성'), findsOneWidget);
    await tester.tap(find.byType(NavigationDestination).at(2));
    await tester.pumpAndSettle();
    expect(find.text('JOURNAL'), findsOneWidget);
    await tester.tap(find.byType(NavigationDestination).at(3));
    await tester.pumpAndSettle();
    expect(find.text('설정과 백업'), findsOneWidget);
    expect(switches, [(0, 1), (1, 2), (2, 3)]);
  });

  testWidgets('the journal card on Today opens the journal tab', (
    tester,
  ) async {
    await pumpLife(tester, shell(), store: InMemoryScheduleStore());
    // The quick to-do field has its own Scrollable, so name the list.
    await tester.scrollUntilVisible(
      find.text('오늘 하루 어땠어요?'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('오늘 하루 어땠어요?'));
    await tester.pumpAndSettle();
    expect(find.text('JOURNAL'), findsOneWidget);
  });

  testWidgets('tapping the close-the-day reminder opens the journal tab', (
    tester,
  ) async {
    final switches = <(int, int)>[];
    await pumpLife(
      tester,
      shell(switches: switches),
      store: InMemoryScheduleStore(),
    );
    NotificationTaps.add(JournalReminderService.tapPayload);
    await tester.pumpAndSettle();
    expect(find.text('JOURNAL'), findsOneWidget);
    expect(switches, [(0, 2)]);
    expect(NotificationTaps.takePending(), isNull);
  });

  testWidgets('a reminder tap that launched the app opens the journal tab', (
    tester,
  ) async {
    NotificationTaps.add(JournalReminderService.tapPayload);
    await pumpLife(tester, shell(), store: InMemoryScheduleStore());
    expect(find.text('JOURNAL'), findsOneWidget);
  });

  testWidgets('other notification taps leave the tab alone', (tester) async {
    await pumpLife(tester, shell(), store: InMemoryScheduleStore());
    NotificationTaps.add('routine_reminder');
    await tester.pumpAndSettle();
    expect(find.text('JOURNAL'), findsNothing);
    NotificationTaps.takePending();
  });
}
