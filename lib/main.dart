import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:life_app/core/firebase/firebase_initializer.dart';
import 'package:life_app/design/life_theme.dart';
import 'package:life_app/features/account/account_page.dart';
import 'package:life_app/features/journal/journal_page.dart';
import 'package:life_app/features/onboarding/starter_onboarding_page.dart';
import 'package:life_app/features/shell/life_app_shell.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/features/today/daily_progress.dart';
import 'package:life_app/l10n/l10n_loader.dart';
import 'package:life_app/providers/daily_progress_providers.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/session_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/providers/backup_providers.dart';
import 'package:life_app/services/analytics/analytics_service.dart';
import 'package:life_app/services/analytics/growth_kpi_events.dart';
import 'package:life_app/services/journal/journal_reminder_service.dart';
import 'package:life_app/services/notification_service.dart';
import 'package:life_app/services/background/workmanager_scheduler.dart';
import 'package:life_app/services/subscription/revenuecat_service.dart';
import 'package:life_app/services/widget/widget_update_service.dart';
import 'package:life_app/l10n/app_localizations.dart';

Future<void> main() async {
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      runApp(const ProviderScope(child: MyApp()));
      unawaited(_bootstrapServices());
    },
    (error, stack) {
      unawaited(
        AnalyticsService.recordError(
          error,
          stack,
          fatal: true,
          reason: 'uncaught_zone',
        ),
      );
    },
  );
}

Future<void> _bootstrapServices() async {
  try {
    await FirebaseInitializer.ensureInitialized();
  } catch (_) {
    // Continue boot; Firebase operations will throw descriptive errors later.
  }
  await AnalyticsService.init();
  unawaited(GrowthKpiEvents.applyDashboardContext());
  await NotificationService.init();
  // Sets up the evening close-the-day reminder (on unless turned off).
  unawaited(JournalReminderService.ensureScheduled());
  await TimerWorkmanagerGuard.initialize();
  await WidgetUpdateService.init();
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Locale? locale = ref.watch(appLocaleControllerProvider);

    // Re-schedules the close-the-day reminder in the language chosen in the
    // app once settings load and whenever it changes.
    ref.listen<Locale?>(appLocaleControllerProvider, (previous, next) {
      if (previous != next) {
        unawaited(JournalReminderService.ensureScheduled(locale: next));
      }
    });

    // Keeps the home screen widget on today's routines and streak.
    ref.listen<TodayWidgetSnapshot?>(todayWidgetSnapshotProvider, (
      previous,
      next,
    ) {
      if (next == null || next == previous) return;
      unawaited(
        loadAppLocalizations(ref.read(appLocaleControllerProvider)).then(
          (l10n) => WidgetUpdateService.updateToday(
            snapshot: next,
            l10n: l10n,
            today: ref.read(logicalTodayProvider),
            dayStartHour: ref.read(dayStartHourProvider),
          ),
        ),
      );
    });

    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.tr('app_title'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      theme: LifeTheme.light(),
      darkTheme: LifeTheme.dark(),
      themeMode: ThemeMode.system,
      home: const MyHomePage(),
    );
  }
}

class MyHomePage extends ConsumerStatefulWidget {
  const MyHomePage({super.key});

  @override
  ConsumerState<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends ConsumerState<MyHomePage> {
  bool _isPresentingOnboarding = false;
  bool _hasPromptedOnboardingThisLaunch = false;
  ProviderSubscription<AsyncValue<Settings>>? _settingsSubscription;

  @override
  void initState() {
    super.initState();
    _settingsSubscription = ref.listenManual<AsyncValue<Settings>>(
      settingsFutureProvider,
      (previous, next) {
        next.whenData((settings) {
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            if (!mounted) return;
            await _maybeShowBackupReminder(settings);
            await _maybePresentOnboarding(settings);
          });
        });
      },
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _settingsSubscription?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(revenueCatControllerProvider);

    // Primary shell tabs: Today / Routines / Record / Me
    return LifeAppShell(
      recordTab: const JournalPage(),
      accountPageBuilder: (_) => const AccountPage(),
      onTabChanged: (from, to) => unawaited(
        AnalyticsService.logEvent('app_tab_switch', {'from': from, 'to': to}),
      ),
    );
  }

  Future<void> _maybeShowBackupReminder(Settings settings) async {
    final reminderService =
        await ref.read(backupReminderServiceProvider.future);
    final shouldNotify = await reminderService.shouldNotify(settings);
    if (!shouldNotify || !mounted) {
      return;
    }

    final l10n = context.l10n;
    final lastBackup = settings.lastBackupAt;
    final now = DateTime.now().toUtc();
    final daysSince =
        lastBackup == null ? null : now.difference(lastBackup.toUtc()).inDays;
    await NotificationService.showBackupReminder(
      title: l10n.tr('backup_reminder_title'),
      body: l10n.tr('backup_reminder_body'),
    );
    await reminderService.markNotified();
    await AnalyticsService.logEvent('backup_reminder_shown', {
      if (daysSince != null) 'days_since_last_backup': daysSince,
      'has_backup': lastBackup != null,
    });
  }

  Future<void> _maybePresentOnboarding(Settings settings) async {
    if (settings.hasCompletedOnboarding) {
      _isPresentingOnboarding = false;
      return;
    }

    if (_isPresentingOnboarding ||
        _hasPromptedOnboardingThisLaunch ||
        !mounted) {
      return;
    }

    _isPresentingOnboarding = true;
    _hasPromptedOnboardingThisLaunch = true;
    final completed = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => const StarterOnboardingPage(),
      ),
    );
    if (!mounted) {
      return;
    }
    _isPresentingOnboarding = false;
    if (completed == true) {
      await AnalyticsService.logEvent('onboarding_gate_completed', {
        'source': 'launch',
      });
      return;
    }

    await AnalyticsService.logEvent('onboarding_gate_dismissed', {
      'source': 'launch',
    });
  }
}

// Legacy home widgets removed during dashboard refactor
