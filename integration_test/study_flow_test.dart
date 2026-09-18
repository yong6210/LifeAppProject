import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:life_app/features/next_action/study_flow_entry.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/next_action/recent_study_action_store.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/timer_dependencies.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/models/session.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/db_provider.dart';
import 'package:life_app/providers/diagnostics_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/services/db.dart';
import 'package:life_app/services/diagnostics/timer_diagnostics_service.dart';
import 'package:life_app/services/notification_schedule_status.dart';
import '../test/timer/timer_controller_test.dart'
    show
        FakeTimerAudio,
        FakeNotificationBridge,
        FakeForegroundBridge,
        FakeBackgroundBridge;

// Native preferences are namespaced; no normal user data is cleared or reused.
class _Preferences extends Fake implements SharedPreferences {
  _Preferences(this.inner, this.prefix);
  final SharedPreferences inner;
  final String prefix;
  @override
  String? getString(String key) => inner.getString('$prefix$key');
  @override
  Future<bool> setString(String key, String value) =>
      inner.setString('$prefix$key', value);
  @override
  Future<bool> remove(String key) => inner.remove('$prefix$key');
}

class _Diagnostics extends Fake implements TimerDiagnosticsService {
  @override
  Future<void> appendAccuracySample(TimerAccuracySample sample) async {}
}

class _DeniedAlerts extends FakeNotificationBridge {
  @override
  Future<void> scheduleTimerEnd(
      {required int id,
      required String title,
      required String body,
      required DateTime scheduledAt}) async {
    throw const NotificationScheduleException('test-denied',
        permissionRequired: true);
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
      'study entry, pause/back, partial finish, reuse and natural result',
      (tester) async {
    final directory = await Directory((await getTemporaryDirectory()).path)
        .createTemp('life_study_qa_');
    final db = await Isar.open(DB.schemas,
        name: 'study_flow_qa', directory: directory.path, inspector: false);
    final nativePreferences = await SharedPreferences.getInstance();
    final prefix = 'study_qa_${DateTime.now().microsecondsSinceEpoch}_';
    final preferences = _Preferences(nativePreferences, prefix);
    var clockOffset = Duration.zero;
    ProviderContainer makeContainer() => ProviderContainer(overrides: [
          isarProvider.overrideWith((ref) async => db),
          settingsFutureProvider
              .overrideWith((ref) async => Settings()..deviceId = 'study-qa'),
          timerControllerProvider.overrideWith(() => TimerController(
              now: () => DateTime.now().add(clockOffset),
              preferences: () async => preferences)),
          recentStudyActionStoreProvider.overrideWithValue(
              RecentStudyActionStore(preferences: () async => preferences)),
          timerDiagnosticsServiceProvider
              .overrideWith((ref) async => _Diagnostics()),
          timerDependenciesProvider.overrideWithValue(TimerDependencies(
              audio: FakeTimerAudio(),
              notifications: _DeniedAlerts(),
              foreground: FakeForegroundBridge(),
              background: FakeBackgroundBridge())),
        ]);
    var container = makeContainer();
    Future<void> mount() async {
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              theme: AppTheme.lightTheme(),
              locale: const Locale('ko'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: const Scaffold(body: SafeArea(child: StudyFlowEntry())))));
      await tester.pumpAndSettle();
    }

    Future<void> waitFor(bool Function() condition) async {
      for (var i = 0; i < 100 && !condition(); i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(condition(), isTrue);
    }

    Future<void> tap(Finder target) async {
      await waitFor(() =>
          target.evaluate().isNotEmpty ||
          find.byType(Scrollable).evaluate().isNotEmpty);
      if (target.evaluate().isEmpty) {
        await tester.scrollUntilVisible(target.first, 200,
            scrollable: find.byType(Scrollable).last);
      }
      await tester.ensureVisible(target.first);
      await tester.pumpAndSettle();
      await tester.tap(target.first);
      await tester.pumpAndSettle();
    }

    var surfaceConverted = false;
    Future<void> screenshot(String name) async {
      if (Platform.isAndroid && !surfaceConverted) {
        await binding.convertFlutterSurfaceToImage();
        surfaceConverted = true;
      }
      await tester.pumpAndSettle();
      final bytes = await binding.takeScreenshot(name);
      final output = Directory(
          '${(await getApplicationSupportDirectory()).path}/study_flow_qa_artifacts');
      await output.create(recursive: true);
      final file = File('${output.path}/$name.png');
      await file.writeAsBytes(bytes);
      // Read this path from the test log to inspect the actual rendered screen.
      debugPrint('N3_SCREENSHOT: ${file.path}');
    }

    try {
      await mount();
      await tap(find.byKey(const Key('home-next-study-action')));
      await tester.enterText(find.byKey(const Key('study-task')), '오답 세 문제 확인');
      await tester.enterText(find.byKey(const Key('study-minutes')), '2');
      await tap(find.text('구성 보기'));
      await tap(find.descendant(
          of: find.byKey(const ValueKey('study-choice-2:0')),
          matching: find.byType(OutlinedButton)));
      await waitFor(() => find
          .byKey(const Key('study-execution-toggle'))
          .evaluate()
          .isNotEmpty);
      expect(container.read(timerControllerProvider).isRunning, isFalse);
      expect(find.text('종료 알림 설정'), findsOneWidget);
      await tap(find.byKey(const Key('study-execution-toggle')));
      clockOffset += const Duration(seconds: 10);
      await waitFor(() =>
          container.read(timerControllerProvider).segmentRemainingSeconds <
          115);
      await tap(find.byKey(const Key('study-return-configuration')));
      expect(container.read(timerControllerProvider).isRunning, isFalse);
      final remaining =
          container.read(timerControllerProvider).segmentRemainingSeconds;
      await tap(find.text('그대로 타이머 열기'));
      await waitFor(() => find.text('기존 타이머 열기').evaluate().isNotEmpty);
      await tap(find.text('기존 타이머 열기'));
      expect(container.read(timerControllerProvider).segmentRemainingSeconds,
          remaining);
      await tap(find.text('여기서 마치고 기록하기'));
      await tap(find.text('일부 진행했어요'));
      await waitFor(() => find.text('이번 집중 구간을 기록했어요').evaluate().isNotEmpty);
      expect(await db.sessions.count(), 1);
      var rows = await db.sessions.where().findAll();
      expect(rows.single.tags, contains('study_outcome:partial'));
      final firstKey = rows.single.executionId;
      await screenshot('study_partial_result');
      await tap(find.byKey(const Key('study-return-configuration')));

      // Simulate provider/app-state recreation; native DB and preferences persist.
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await nativePreferences.reload();
      container = makeContainer();
      await mount();
      await tap(find.byKey(const Key('home-next-study-action')));
      await waitFor(() => find.text('그대로 타이머 열기').evaluate().isNotEmpty);
      await tap(find.text('그대로 타이머 열기'));
      await waitFor(() => find
          .byKey(const Key('study-execution-toggle'))
          .evaluate()
          .isNotEmpty);
      expect(
          container.read(timerControllerProvider).segmentRemainingSeconds, 120);
      expect(container.read(timerControllerProvider).isRunning, isFalse);
      await tap(find.byKey(const Key('study-return-configuration')));
      await tap(find.text('구성 보기'));
      await tap(find.descendant(
          of: find.byKey(const ValueKey('study-choice-1:1')),
          matching: find.byType(OutlinedButton)));
      await tap(find.byKey(const Key('study-execution-toggle')));
      clockOffset += const Duration(minutes: 1);
      await waitFor(() =>
          container.read(timerControllerProvider).currentSegment.type ==
          'rest');
      expect(container.read(timerControllerProvider).isRunning, isFalse);
      await waitFor(() => find.text('최근 집중 기록').evaluate().isNotEmpty);
      await tap(find.text('확인하지 않고 시간만 저장'));
      await waitFor(
          () => find.text('사용자 확인: 확인하지 않고 시간만 저장').evaluate().isNotEmpty);
      rows = await db.sessions.where().findAll();
      expect(rows, hasLength(2));
      final natural = rows.singleWhere((row) => row.executionId != firstKey);
      expect(natural.activeSeconds, 60);
      expect(natural.note, '오답 세 문제 확인');
      expect(natural.tags, contains('study_outcome:unconfirmed'));
      await screenshot('study_natural_result');
      await tap(find.byKey(const Key('study-end-rest')));
      expect(container.read(timerControllerProvider).sessionStartedAt, isNull);
      expect(await db.sessions.count(), 2);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await db.close();
      await directory.delete(recursive: true);
      for (final key in nativePreferences
          .getKeys()
          .where((key) => key.startsWith(prefix))
          .toList()) {
        await nativePreferences.remove(key);
      }
    }
  });
}
