import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:life_app/features/me/me_page.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/day_settings_providers.dart';

import '../../helpers/life_test_app.dart';

void main() {
  Widget page() =>
      MePage(accountPageBuilder: (_) => const Scaffold(body: Text('ACCOUNT')));

  testWidgets('backup card shows what is included and when', (tester) async {
    final settings = Settings()
      ..lastBackupAt = DateTime(2026, 12, 16, 21).toUtc();
    await pumpLife(
      tester,
      page(),
      settings: settings,
      store: InMemoryScheduleStore([
        testRoutine('a', '물 한 잔'),
        testRoutine('b', '설거지'),
        testTodo('t', '관리비'),
      ]),
    );
    expect(find.text('마지막 백업 3일 전'), findsOneWidget);
    expect(find.text('루틴 2개와 날짜별 체크'), findsOneWidget);
    expect(find.text('할 일 1개'), findsOneWidget);
  });

  testWidgets('never backed up says so', (tester) async {
    await pumpLife(tester, page(), store: InMemoryScheduleStore());
    expect(find.text('아직 백업한 적이 없어요'), findsOneWidget);
  });

  testWidgets('day start can be changed and is saved', (tester) async {
    final container = await pumpLife(
      tester,
      page(),
      store: InMemoryScheduleStore(),
    );
    expect(find.text('새벽 4시'), findsOneWidget);
    await tester.tap(find.text('하루 시작 시간'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('자정'));
    await tester.pumpAndSettle();

    expect(container.read(dayStartHourProvider), 0);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('life_day_start_hour_v1'), 0);
    expect(find.text('하루가 자정에 바뀌어요'), findsOneWidget);
  });

  testWidgets('reminder switch turns routine reminders off', (tester) async {
    final container = await pumpLife(
      tester,
      page(),
      store: InMemoryScheduleStore(),
    );
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(container.read(routineRemindersEnabledProvider), isFalse);
  });

  testWidgets('account row opens the full account screen', (tester) async {
    await pumpLife(tester, page(), store: InMemoryScheduleStore());
    await tester.scrollUntilVisible(find.text('계정과 구독'), 200);
    await tester.tap(find.text('계정과 구독'));
    await tester.pumpAndSettle();
    expect(find.text('ACCOUNT'), findsOneWidget);
  });

  testWidgets('back up now asks for a password first', (tester) async {
    final backup = FakeBackupController();
    await pumpLife(
      tester,
      page(),
      store: InMemoryScheduleStore(),
      backup: backup,
    );
    await tester.tap(find.text('지금 백업'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(backup.backups, 0);
  });
}
