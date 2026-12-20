import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/design/life_widgets.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/routine_timer_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/services/schedule/routine_timer_store.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

/// Countdown for a routine with a timer. It keeps the end time rather than
/// counting ticks, so time spent in the background is not lost. When it
/// reaches zero the routine is checked for [day].
///
/// A started timer is also saved ([activeRoutineTimerProvider]), so if the
/// app is closed or killed it picks up where it was when this screen opens
/// again. Leaving the screen with Close or Back stops it, as before.
class RoutineTimerPage extends ConsumerStatefulWidget {
  const RoutineTimerPage({
    super.key,
    required this.routineId,
    required this.day,
  });

  final String routineId;
  final DateTime day;

  @override
  ConsumerState<RoutineTimerPage> createState() => _RoutineTimerPageState();
}

class _RoutineTimerPageState extends ConsumerState<RoutineTimerPage> {
  Timer? _ticker;
  DateTime? _endAt;

  /// Time left when paused; null before the first start.
  Duration? _remaining;
  bool _finished = false;

  /// True until the saved timer, if any, has been read back.
  bool _restoring = true;

  ScheduleEntry? get _routine => ref
      .read(scheduleControllerProvider)
      .entries
      .where((e) => e.id == widget.routineId)
      .firstOrNull;

  @override
  void initState() {
    super.initState();
    _alerts = ref.read(routineTimerAlertsProvider);
    _timers = ref.read(activeRoutineTimerProvider.notifier);
    _restore();
  }

  late final ActiveRoutineTimerController _timers;

  /// Picks up a timer for this routine and day that was running or paused
  /// when the app was closed. One that ended meanwhile checks the routine.
  Future<void> _restore() async {
    SavedRoutineTimer? saved;
    try {
      saved = await ref.read(activeRoutineTimerProvider.future);
    } catch (_) {
      saved = null;
    }
    if (!mounted) return;
    if (saved != null && saved.isFor(widget.routineId, widget.day)) {
      if (saved.isRunning) {
        _endAt = saved.endAt;
        if (saved.isFinishedAt(_now())) {
          setState(() => _restoring = false);
          // Wait for the routines to load before checking this one.
          await ref.read(scheduleControllerProvider.notifier).ready;
          // Keep the saved timer if the routines could not be read; Today
          // finishes it once they load.
          if (mounted && _routine != null) await _complete(fromTimer: true);
          return;
        }
        _ticker = Timer.periodic(
          const Duration(milliseconds: 250),
          (_) => _tick(),
        );
      } else {
        _remaining = saved.remaining;
      }
    }
    setState(() => _restoring = false);
  }

  SavedRoutineTimer _running(DateTime endAt) => SavedRoutineTimer.running(
    routineId: widget.routineId,
    day: widget.day,
    endAt: endAt,
  );

  Duration get _total => Duration(minutes: _routine?.timerMinutes ?? 25);

  @override
  void dispose() {
    _ticker?.cancel();
    // Leaving the screen stops the timer, so drop its pending alert and the
    // saved state. A finished timer has nothing pending. When the app is
    // killed this never runs, which is what keeps the timer for next time.
    if (!_finished) {
      _alerts.cancel().catchError((Object _) {});
      _timers.clear().catchError((Object _) {});
    }
    super.dispose();
  }

  late final RoutineTimerAlerts _alerts;

  void _scheduleAlert(DateTime endAt) {
    final title = _routine?.title ?? '';
    final l10n = context.l10n;
    _alerts
        .schedule(
          endAt,
          l10n.tr('life_timer_alert_title', {'title': title}),
          l10n.tr('life_timer_alert_body'),
        )
        .catchError((Object _) {});
  }

  DateTime _now() => ref.read(clockProvider)();

  void _start() {
    final endAt = _now().add(_remaining ?? _total);
    setState(() => _endAt = endAt);
    _scheduleAlert(endAt);
    _timers.save(_running(endAt)).catchError((Object _) {});
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
  }

  void _pause() {
    _ticker?.cancel();
    _alerts.cancel().catchError((Object _) {});
    final left = _left();
    setState(() {
      _remaining = left;
      _endAt = null;
    });
    _timers
        .save(
          SavedRoutineTimer.paused(
            routineId: widget.routineId,
            day: widget.day,
            remaining: left,
          ),
        )
        .catchError((Object _) {});
  }

  Duration _left() {
    final end = _endAt;
    if (end == null) return _remaining ?? _total;
    final left = end.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  void _tick() {
    if (!mounted) return;
    final left = _left();
    if (left == Duration.zero) {
      _ticker?.cancel();
      _complete(fromTimer: true);
      return;
    }
    setState(() {});
  }

  Future<void> _complete({required bool fromTimer}) async {
    if (_finished) return;
    _finished = true;
    // The app shows its own message, so the system one is not needed.
    _alerts.cancel().catchError((Object _) {});
    _timers.clear().catchError((Object _) {});
    final routine = _routine;
    if (routine == null) return;
    final l10n = context.l10n;
    await ref
        .read(scheduleControllerProvider.notifier)
        .setCompletion(routine, widget.day, true);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          fromTimer
              ? l10n.tr('life_timer_done_toast', {'title': routine.title})
              : l10n.tr('life_toast_done', {'title': routine.title}),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    // Rebuild once the routines have loaded.
    ref.watch(scheduleControllerProvider);
    final routine = _routine;
    final left = _left();
    final running = _endAt != null;
    final started = running || _remaining != null;
    final minutes = left.inMinutes.toString().padLeft(2, '0');
    final seconds = (left.inSeconds % 60).toString().padLeft(2, '0');

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(LifeSpace.xxl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                routine?.title ?? '',
                style: TextStyle(color: c.mute, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: LifeSpace.sm),
              Semantics(
                liveRegion: true,
                label: l10n.tr('life_timer_left_semantics', {
                  'minutes': '${left.inMinutes}',
                  'seconds': '${left.inSeconds % 60}',
                }),
                excludeSemantics: true,
                child: Text(
                  '$minutes:$seconds',
                  style: const TextStyle(
                    fontSize: 72,
                    fontWeight: FontWeight.w700,
                    height: 1,
                    letterSpacing: -2,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: LifeSpace.md),
              Text(
                l10n.tr('life_timer_note'),
                textAlign: TextAlign.center,
                style: TextStyle(color: c.mute, fontSize: LifeText.caption),
              ),
              const SizedBox(height: LifeSpace.xl),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: LifeButtonRow(
                  children: [
                    LifeSecondaryButton(
                      label: l10n.tr('life_close'),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    FilledButton(
                      onPressed: _restoring
                          ? null
                          : running
                          ? _pause
                          : _start,
                      child: Text(
                        running
                            ? l10n.tr('life_timer_pause')
                            : started
                            ? l10n.tr('life_timer_resume')
                            : l10n.tr('life_timer_start'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: LifeSpace.sm),
              TextButton(
                onPressed: () => _complete(fromTimer: false),
                child: Text(l10n.tr('life_timer_mark_done')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
