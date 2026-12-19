import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/design/life_widgets.dart';
import 'package:life_app/features/routines/routine_labels.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/services/schedule/logical_day.dart';
import 'package:life_app/services/schedule/schedule_models.dart';

/// A routine offered on the first screen.
class StarterRoutine {
  const StarterRoutine({
    required this.key,
    required this.slot,
    required this.weekdays,
  });

  /// Localization key of the routine's name.
  final String key;
  final ScheduleTimeSlot slot;
  final List<int> weekdays;
}

/// First routines for someone who just started living alone.
const List<StarterRoutine> kStarterRoutines = [
  StarterRoutine(
    key: 'life_starter_wake',
    slot: ScheduleTimeSlot.morning,
    weekdays: [1, 2, 3, 4, 5, 6, 7],
  ),
  StarterRoutine(
    key: 'life_starter_water',
    slot: ScheduleTimeSlot.morning,
    weekdays: [1, 2, 3, 4, 5, 6, 7],
  ),
  StarterRoutine(
    key: 'life_starter_lunch',
    slot: ScheduleTimeSlot.day,
    weekdays: [1, 2, 3, 4, 5],
  ),
  StarterRoutine(
    key: 'life_starter_laundry',
    slot: ScheduleTimeSlot.day,
    weekdays: [6],
  ),
  StarterRoutine(
    key: 'life_starter_recycling',
    slot: ScheduleTimeSlot.evening,
    weekdays: [3, 6],
  ),
  StarterRoutine(
    key: 'life_starter_dishes',
    slot: ScheduleTimeSlot.evening,
    weekdays: [1, 2, 3, 4, 5, 6, 7],
  ),
  StarterRoutine(
    key: 'life_starter_groceries',
    slot: ScheduleTimeSlot.evening,
    weekdays: [7],
  ),
  StarterRoutine(
    key: 'life_starter_prepare',
    slot: ScheduleTimeSlot.night,
    weekdays: [7, 1, 2, 3, 4],
  ),
];

/// Marks the first-run screen as seen. Tests replace it.
final markOnboardingCompleteProvider = Provider<Future<void> Function()>((ref) {
  return () => ref
      .read(settingsMutationControllerProvider.notifier)
      .completeOnboarding();
});

/// Builds the entries for the picked starter routines, beginning [today].
/// Names that already exist are skipped so running it twice adds nothing.
List<ScheduleEntry> buildStarterEntries({
  required List<StarterRoutine> picked,
  required String Function(String key) nameOf,
  required List<ScheduleEntry> existing,
  required DateTime today,
  required String Function() newId,
}) {
  final taken = existing
      .where((e) => e.isRepeating && !e.archived)
      .map((e) => e.title.trim())
      .toSet();
  final now = DateTime.now().toUtc();
  final result = <ScheduleEntry>[];
  for (final starter in picked) {
    final title = nameOf(starter.key);
    if (!taken.add(title)) continue;
    final start = DateTime(
      today.year,
      today.month,
      today.day,
      starter.slot.defaultHour,
    );
    final days = (starter.weekdays.toSet().toList())..sort();
    final rule = days.length == 7
        ? ScheduleRepeatRule.daily
        : ScheduleRepeatRule.custom;
    result.add(
      ScheduleEntry(
        id: newId(),
        title: title,
        startTime: start,
        endTime: start.add(const Duration(minutes: 30)),
        routineId: 'custom_manual',
        routineType: ScheduleRoutineType.custom,
        repeatRule: rule,
        weekdays: rule == ScheduleRepeatRule.custom ? days : const [],
        timeSlot: starter.slot,
        reminderEnabled: false,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }
  return result;
}

/// First run: pick a few living-alone routines, then when the day starts.
/// The routines go straight onto the Today screen. Pops `true` when done.
class StarterOnboardingPage extends ConsumerStatefulWidget {
  const StarterOnboardingPage({super.key});

  @override
  ConsumerState<StarterOnboardingPage> createState() =>
      _StarterOnboardingPageState();
}

class _StarterOnboardingPageState extends ConsumerState<StarterOnboardingPage> {
  int _step = 0;
  final Set<int> _picked = {0, 4, 5};
  late int _dayStart = ref.read(dayStartHourProvider);
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
          child: _step == 0 ? _routineStep(context) : _dayStartStep(context),
        ),
      ),
    );
  }

  Widget _routineStep(BuildContext context) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StepHeader(
          step: l10n.tr('life_onb_step', {'step': '1', 'total': '2'}),
          title: l10n.tr('life_onb_routines_title'),
          body: l10n.tr('life_onb_routines_body'),
        ),
        const SizedBox(height: LifeSpace.lg),
        Expanded(
          child: GridView.count(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.3,
            children: [
              for (var i = 0; i < kStarterRoutines.length; i++)
                _PickTile(
                  title: l10n.tr(kStarterRoutines[i].key),
                  subtitle: [
                    timeSlotLabel(l10n, kStarterRoutines[i].slot),
                    repeatText(l10n, kStarterRoutines[i].weekdays),
                  ].join(', '),
                  selected: _picked.contains(i),
                  onTap: () => setState(() {
                    if (!_picked.remove(i)) _picked.add(i);
                  }),
                ),
            ],
          ),
        ),
        const SizedBox(height: LifeSpace.md),
        LifeButtonRow(
          children: [
            LifeSecondaryButton(
              label: l10n.tr('life_onb_skip'),
              onPressed: _saving ? null : () => _finish(skipRoutines: true),
            ),
            FilledButton(
              onPressed: _picked.isEmpty
                  ? null
                  : () => setState(() => _step = 1),
              child: Text(
                l10n.tr('life_onb_next', {'count': '${_picked.length}'}),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            l10n.tr('life_onb_later'),
            style: TextStyle(fontSize: LifeText.caption, color: c.mute),
          ),
        ),
      ],
    );
  }

  Widget _dayStartStep(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StepHeader(
          step: l10n.tr('life_onb_step', {'step': '2', 'total': '2'}),
          title: l10n.tr('life_onb_day_title'),
          body: l10n.tr('life_onb_day_body'),
        ),
        const SizedBox(height: LifeSpace.lg),
        for (final hour in kDayStartHourChoices)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _PickTile(
              expand: true,
              title: dayStartLabel(l10n, hour),
              subtitle: l10n.tr('life_day_start_hint_$hour'),
              selected: _dayStart == hour,
              onTap: () => setState(() => _dayStart = hour),
            ),
          ),
        const Spacer(),
        LifeButtonRow(
          children: [
            LifeSecondaryButton(
              label: l10n.tr('life_onb_back'),
              onPressed: _saving ? null : () => setState(() => _step = 0),
            ),
            FilledButton(
              onPressed: _saving ? null : () => _finish(skipRoutines: false),
              child: Text(l10n.tr('life_onb_start')),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _finish({required bool skipRoutines}) async {
    final l10n = context.l10n;
    setState(() => _saving = true);
    var added = 0;
    if (!skipRoutines) {
      await ref.read(dayStartHourProvider.notifier).set(_dayStart);
      final today = logicalDay(ref.read(clockProvider)(), _dayStart);
      final store = ref.read(scheduleStoreProvider);
      final entries = buildStarterEntries(
        picked: [
          for (final i in (_picked.toList()..sort())) kStarterRoutines[i],
        ],
        nameOf: l10n.tr,
        existing: ref.read(scheduleControllerProvider).entries,
        today: today,
        newId: store.generateId,
      );
      await ref.read(scheduleControllerProvider.notifier).addEntries(entries);
      added = entries.length;
    }
    try {
      await ref.read(markOnboardingCompleteProvider)();
    } catch (_) {
      // The flag only stops the screen from showing again; the routines
      // are already saved.
    }
    ref.read(appShellTabProvider.notifier).select(0);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop(true);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          added > 0
              ? l10n.tr('life_onb_added_toast', {'count': '$added'})
              : l10n.tr('life_onb_ready_toast'),
        ),
      ),
    );
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({
    required this.step,
    required this.title,
    required this.body,
  });

  final String step;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          step,
          style: TextStyle(color: c.mute, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 28,
              height: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          body,
          style: TextStyle(color: c.mute, fontSize: LifeText.caption),
        ),
      ],
    );
  }
}

class _PickTile extends StatelessWidget {
  const _PickTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.expand = false,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.soft : c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? c.primary : c.line,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (expand) const SizedBox(width: double.infinity),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: LifeText.tiny, color: c.mute),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
