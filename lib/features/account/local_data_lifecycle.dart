import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/services/account/local_data_deletion_service.dart';
import 'package:life_app/services/notification_service.dart';
import 'package:life_app/services/background/foreground_timer_service.dart';
import 'package:life_app/services/background/workmanager_scheduler.dart';

/// Owns the app scope. A deletion requested in this process is never performed
/// here: old asynchronous writers must die before the next startup cleans up.
class LocalDataLifecycle extends StatefulWidget {
  const LocalDataLifecycle(
      {super.key, required this.boot, this.deletionService});
  final Future<Widget> Function() boot;
  final LocalDataDeletionService? deletionService;

  static LocalDataLifecycleState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Access>()?.owner;

  @override
  State<LocalDataLifecycle> createState() => LocalDataLifecycleState();
}

enum _Phase { loading, unavailable, failed, restart, complete, app }

class LocalDataLifecycleState extends State<LocalDataLifecycle> {
  late final _service = widget.deletionService ?? LocalDataDeletionService();
  _Phase _phase = _Phase.loading;
  Widget? _app;
  bool _busy = false;
  List<String> _failures = const [];

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _phase = _Phase.loading;
    });
    try {
      if (await _service.marker.isPending()) {
        final result = await _service.deleteAtStartup();
        if (!mounted) return;
        setState(() {
          _failures = result.failedSteps;
          _phase = result.complete ? _Phase.complete : _Phase.failed;
        });
      } else {
        await _boot();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _failures = const ['startup'];
          _phase = _Phase.unavailable;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _boot() async {
    NotificationService.resumeAfterDeletion();
    final app = await widget.boot();
    if (mounted) {
      setState(() {
        _app = app;
        _phase = _Phase.app;
      });
    }
  }

  Future<void> requestDeletion(Future<void> Function() stopRuntime) async {
    if (_busy || _phase != _Phase.app) return;
    setState(() => _busy = true);
    try {
      // If persisting the request fails, the caller gets an error. No erasure.
      await _service.marker.request();
      NotificationService.blockForDeletion();
      final failures = <String>[];
      for (final step in <String, DeletionStep>{
        'runtime': stopRuntime,
        'background': TimerWorkmanagerGuard.cancelGuard,
        'foreground': ForegroundTimerService.stopForDeletion,
        'notifications': NotificationService.cancelAllForDeletion,
      }.entries) {
        try {
          await step.value();
        } catch (_) {
          failures.add(step.key);
        }
      }
      if (mounted) {
        setState(() {
          _app = null; // Dispose every app provider and cached screen.
          _failures = failures;
          _phase = _Phase.restart;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _Phase.app) {
      return _Access(
          owner: this, child: IgnorePointer(ignoring: _busy, child: _app!));
    }
    return MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(builder: (context) {
        final l10n = context.l10n;
        final loading = _phase == _Phase.loading;
        final restart = _phase == _Phase.restart;
        final complete = _phase == _Phase.complete;
        final unavailable = _phase == _Phase.unavailable;
        return Scaffold(
            key: ValueKey('local-delete-${_phase.name}'),
            body: SafeArea(
                child: Center(
                    child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (loading) const CircularProgressIndicator(),
                  const SizedBox(height: 20),
                  Text(
                      l10n.tr(loading
                          ? 'local_delete_loading'
                          : restart
                              ? 'local_delete_restart_title'
                              : complete
                                  ? 'local_delete_complete'
                                  : unavailable
                                      ? 'local_delete_startup_failed'
                                      : 'local_delete_failed'),
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  if (!loading)
                    Text(l10n.tr(restart
                        ? 'local_delete_restart_body'
                        : complete
                            ? 'local_delete_complete_body'
                            : unavailable
                                ? 'local_delete_startup_failure_body'
                                : 'local_delete_failure_body')),
                  if (_failures.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(_failures
                        .map((key) => l10n.tr('local_delete_step_$key'))
                        .join(', ')),
                  ],
                  const SizedBox(height: 24),
                  if (!loading && !restart)
                    FilledButton(
                      onPressed: _busy ? null : _start,
                      child: Text(l10n.tr(complete
                          ? 'local_delete_start_fresh'
                          : 'local_delete_retry')),
                    ),
                  if (restart && Platform.isAndroid)
                    OutlinedButton(
                      onPressed: () => SystemNavigator.pop(),
                      child: Text(l10n.tr('local_delete_close_app')),
                    ),
                ]),
              ),
            ))));
      }),
    );
  }
}

class _Access extends InheritedWidget {
  const _Access({required this.owner, required super.child});
  final LocalDataLifecycleState owner;
  @override
  bool updateShouldNotify(_Access oldWidget) => owner != oldWidget.owner;
}
