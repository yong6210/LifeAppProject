import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/features/me/me_page.dart';
import 'package:life_app/features/routines/routines_page.dart';
import 'package:life_app/features/today/today_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/services/journal/journal_reminder_service.dart';
import 'package:life_app/services/notification_taps.dart';

/// Four tabs: 오늘 / 루틴 / 기록 / 나. Tabs stay alive once opened so their
/// scroll position survives switching.
class LifeAppShell extends ConsumerStatefulWidget {
  const LifeAppShell({
    super.key,
    required this.recordTab,
    required this.accountPageBuilder,
    this.onTabChanged,
  });

  /// The journal screen for the 기록 tab.
  final Widget recordTab;

  /// Full account screen opened from the 나 tab.
  final WidgetBuilder accountPageBuilder;

  /// Called with (from, to) when the user switches tabs, for analytics.
  final void Function(int from, int to)? onTabChanged;

  @override
  ConsumerState<LifeAppShell> createState() => _LifeAppShellState();
}

class _LifeAppShellState extends ConsumerState<LifeAppShell> {
  /// Index of the 기록 tab.
  static const int recordTabIndex = 2;

  final Set<int> _opened = {0};
  StreamSubscription<String>? _taps;

  @override
  void initState() {
    super.initState();
    _taps = NotificationTaps.stream.listen(_onNotificationTap);
    // A tap that launched the app arrives before this screen exists.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pending = NotificationTaps.takePending();
      if (pending != null) _onNotificationTap(pending);
    });
  }

  @override
  void dispose() {
    _taps?.cancel();
    super.dispose();
  }

  void _onNotificationTap(String payload) {
    if (!mounted || payload != JournalReminderService.tapPayload) return;
    NotificationTaps.takePending();
    final current = ref.read(appShellTabProvider);
    if (current == recordTabIndex) return;
    widget.onTabChanged?.call(current, recordTabIndex);
    ref.read(appShellTabProvider.notifier).select(recordTabIndex);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final index = ref.watch(appShellTabProvider);
    _opened.add(index);

    Widget tab(int i) {
      if (!_opened.contains(i)) return const SizedBox.shrink();
      return switch (i) {
        0 => const TodayPage(),
        1 => const RoutinesPage(),
        recordTabIndex => widget.recordTab,
        _ => MePage(accountPageBuilder: widget.accountPageBuilder),
      };
    }

    return Scaffold(
      backgroundColor: c.background,
      body: IndexedStack(
        index: index,
        sizing: StackFit.expand,
        children: [for (var i = 0; i < 4; i++) tab(i)],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.line)),
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (next) {
            if (next == index) return;
            widget.onTabChanged?.call(index, next);
            ref.read(appShellTabProvider.notifier).select(next);
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.event_available_outlined),
              selectedIcon: const Icon(Icons.event_available_rounded),
              label: l10n.tr('life_tab_today'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.repeat_rounded),
              label: l10n.tr('life_tab_routines'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.menu_book_outlined),
              selectedIcon: const Icon(Icons.menu_book_rounded),
              label: l10n.tr('life_tab_record'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline_rounded),
              selectedIcon: const Icon(Icons.person_rounded),
              label: l10n.tr('life_tab_me'),
            ),
          ],
        ),
      ),
    );
  }
}
