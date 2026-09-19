import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/timer_page.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/widgets/page_frame.dart';

final preparePersonalWorkoutProvider = Provider((ref) =>
    ({required String name, required int minutes}) => ref
        .read(timerControllerProvider.notifier)
        .preparePersonalWorkout(name: name, minutes: minutes));

class PersonalWorkoutPage extends ConsumerStatefulWidget {
  const PersonalWorkoutPage({super.key});
  @override
  ConsumerState<PersonalWorkoutPage> createState() =>
      _PersonalWorkoutPageState();
}

class _PersonalWorkoutPageState extends ConsumerState<PersonalWorkoutPage> {
  final _name = TextEditingController();
  final _minutes = TextEditingController();
  bool _busy = false;
  bool _blocked = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _minutes.dispose();
    super.dispose();
  }

  void _openTimer() => Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute(builder: (_) => const TimerPage()));

  Future<void> _prepare() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final minutes = int.tryParse(_minutes.text);
    if (_name.text.trim().isEmpty ||
        minutes == null ||
        minutes < 1 ||
        minutes > 180) {
      setState(() => _error = 'personal_workout_invalid');
      return;
    }
    setState(() {
      _busy = true;
      _blocked = false;
      _error = null;
    });
    try {
      final ready = await ref.read(preparePersonalWorkoutProvider)(
          name: _name.text.trim(), minutes: minutes);
      if (!mounted) return;
      if (ready) {
        _openTimer();
      } else {
        setState(() {
          _blocked = true;
          _error = 'workout_existing_execution';
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'workout_start_failed');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.tr('personal_workout_title'))),
        body: AppPageFrame(
            child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(l10n.tr('personal_workout_intro')),
            const SizedBox(height: 16),
            TextField(
              key: const Key('personal-workout-name'),
              controller: _name,
              enabled: !_busy,
              maxLength: 120,
              decoration: InputDecoration(
                  labelText: l10n.tr('workout_report_activity')),
            ),
            TextField(
              key: const Key('personal-workout-minutes'),
              controller: _minutes,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 3,
              decoration: InputDecoration(
                  labelText: l10n.tr('personal_workout_minutes'),
                  helperText: l10n.tr('personal_workout_minutes_help'),
                  helperMaxLines: 4),
            ),
            const SizedBox(height: 12),
            Text(l10n.tr('personal_workout_timer_help')),
            const SizedBox(height: 16),
            if (_error != null)
              Text(l10n.tr(_error!), key: const Key('personal-workout-error')),
            if (_blocked)
              TextButton(
                  key: const Key('personal-workout-existing'),
                  onPressed: _busy ? null : _openTimer,
                  child: Text(l10n.tr('personal_workout_existing'))),
            FilledButton(
                key: const Key('personal-workout-prepare'),
                onPressed: _busy ? null : _prepare,
                child: Text(l10n.tr(
                    _busy ? 'bedtime_saving' : 'personal_workout_prepare'))),
          ],
        )),
      ),
    );
  }
}
