import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/sleep/bedtime_date_label.dart';
import 'package:life_app/features/sleep/bedtime_sound_controller.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/widgets/page_frame.dart';

class BedtimeSoundPage extends ConsumerStatefulWidget {
  const BedtimeSoundPage({super.key});
  @override
  ConsumerState<BedtimeSoundPage> createState() => _BedtimeSoundPageState();
}

class _BedtimeSoundPageState extends ConsumerState<BedtimeSoundPage> {
  bool _leaving = false;
  bool _canPop = false;

  Future<void> _leave() async {
    if (_leaving) return;
    setState(() => _leaving = true);
    final stopped =
        await ref.read(bedtimeSoundControllerProvider.notifier).stop();
    if (!mounted) return;
    if (!stopped) {
      setState(() => _leaving = false);
      return;
    }
    setState(() => _canPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(bedtimeSoundControllerProvider);
    final controller = ref.read(bedtimeSoundControllerProvider.notifier);
    final playing = state.phase == BedtimeSoundPhase.playing;
    final status = switch (state.phase) {
      BedtimeSoundPhase.loading => 'bed_sound_loading',
      BedtimeSoundPhase.preparing => 'bed_sound_preparing',
      BedtimeSoundPhase.playing => 'bed_sound_playing',
      BedtimeSoundPhase.paused => 'bed_sound_paused',
      BedtimeSoundPhase.ended => 'bed_sound_ended',
      BedtimeSoundPhase.stopping => 'bed_sound_stopping',
      BedtimeSoundPhase.idle => 'bed_sound_idle',
    };
    final controls = state.error == 'bed_sound_load_error'
        ? FilledButton(
            onPressed: _leaving ? null : controller.load,
            child: Text(l10n.tr('bedtime_retry')))
        : Wrap(spacing: 12, runSpacing: 8, children: [
            FilledButton.icon(
                key: const Key('bed-sound-play'),
                onPressed: state.busy || state.stopFailed || _leaving
                    ? null
                    : playing
                        ? () => controller.pause()
                        : controller.start,
                icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                label: Text(l10n.tr(playing
                    ? 'bed_sound_pause'
                    : state.hasDeadline
                        ? 'bed_sound_resume'
                        : 'bed_sound_start'))),
            OutlinedButton.icon(
                key: const Key('bed-sound-stop'),
                onPressed: _leaving ||
                        state.phase == BedtimeSoundPhase.stopping ||
                        state.phase == BedtimeSoundPhase.loading
                    ? null
                    : () => controller.stop(),
                icon: const Icon(Icons.stop),
                label: Text(l10n.tr('bed_sound_stop'))),
          ]);
    return PopScope(
      canPop: _canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
              key: const Key('bed-sound-back'),
              onPressed: _leaving ? null : _leave,
              tooltip: l10n.tr('bed_sound_close'),
              icon: const Icon(Icons.arrow_back)),
          title: Text(l10n.tr('bed_sound_title')),
        ),
        bottomNavigationBar:
            SafeArea(minimum: const EdgeInsets.all(16), child: controls),
        body: AppPageFrame(
            child: ListView(padding: const EdgeInsets.all(24), children: [
          const Icon(Icons.water_drop_outlined, size: 64),
          const SizedBox(height: 16),
          Text(l10n.tr('bed_sound_rain'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 12),
          Text(l10n.tr('bed_sound_intro')),
          const SizedBox(height: 24),
          Text(l10n.tr(status),
              key: const Key('bed-sound-status'),
              style: Theme.of(context).textTheme.titleLarge),
          if (state.endsAt != null) ...[
            const SizedBox(height: 8),
            Text(
                l10n.tr('bed_sound_deadline',
                    {'time': bedtimeDateLabel(context, state.endsAt!)}),
                key: const Key('bed-sound-deadline')),
            Text(l10n.tr('bed_sound_pause_rule')),
          ],
          const SizedBox(height: 24),
          Text(l10n.tr('bed_sound_duration')),
          Wrap(spacing: 12, children: [
            for (final minutes in [15, 30, 60])
              ChoiceChip(
                key: Key('bed-sound-$minutes'),
                label:
                    Text(l10n.tr('bed_sound_minutes', {'minutes': '$minutes'})),
                selected: state.minutes == minutes,
                onSelected: state.busy ||
                        state.hasDeadline ||
                        state.stopFailed ||
                        _leaving
                    ? null
                    : (_) => controller.selectMinutes(minutes),
              ),
          ]),
          const SizedBox(height: 16),
          if (state.error != null) ...[
            Text(l10n.tr(state.error!), key: const Key('bed-sound-error')),
            const SizedBox(height: 16),
          ],
          const SizedBox(height: 24),
          Text(l10n.tr('bed_sound_volume')),
          const SizedBox(height: 8),
          Text(l10n.tr('bed_sound_exit_rule')),
          const SizedBox(height: 8),
          Text(l10n.tr('bed_sound_background')),
        ])),
      ),
    );
  }
}
