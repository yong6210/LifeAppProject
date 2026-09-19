import 'package:flutter/material.dart';
import 'package:life_app/features/workout/workout_reports_page.dart';
import 'package:life_app/features/meal/meal_entries_page.dart';
import 'package:life_app/features/sleep/sleep_reports_page.dart';
import 'package:life_app/features/sleep/bedtime_sound_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/schedule/schedule_page.dart';
import 'package:life_app/features/sleep/bedtime_plan_page.dart';
import 'package:life_app/features/sleep/bedtime_plan_store.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/features/day/day_schedule.dart';

class DayOverviewCard extends ConsumerWidget {
  const DayOverviewCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final now = ref.watch(dayClockProvider).asData?.value ?? DateTime.now();
    final planAsync = ref.watch(bedtimePlanProvider);
    final schedules = ref.watch(scheduleControllerProvider);
    final plan = planAsync.asData?.value;
    final expired = plan != null && !plan.wakeAt.isAfter(now);
    final todayEnd = DateTime(now.year, now.month, now.day + 1);
    final remaining = scheduleInWindow(schedules.entries, now, todayEnd);
    final conflicts = plan == null || expired
        ? <DayScheduleItem>[]
        : scheduleInWindow(schedules.entries,
            plan.prepareAt.isAfter(now) ? plan.prepareAt : now, plan.wakeAt);

    return Card(
        key: const Key('day-overview'),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.tr('day_title'),
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(l10n.tr('day_intro')),
            const SizedBox(height: 16),
            if (schedules.isLoading)
              Text(l10n.tr('day_loading'))
            else if (schedules.error != null) ...[
              Text(l10n.tr('day_load_error')),
              TextButton(
                  onPressed: () =>
                      ref.read(scheduleControllerProvider.notifier).refresh(),
                  child: Text(l10n.tr('bedtime_retry'))),
            ] else if (remaining.isEmpty)
              Text(l10n.tr('day_empty'))
            else ...[
              for (final item in remaining.take(3))
                Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                        '${item.entry.title}\n${bedtimeDateLabel(context, item.start)} – ${bedtimeDateLabel(context, item.end)}')),
              if (remaining.length > 3)
                Text(l10n.tr('day_more', {'count': '${remaining.length - 3}'})),
            ],
            const Divider(height: 28),
            if (planAsync.isLoading)
              Text(l10n.tr('bedtime_loading'))
            else if (planAsync.hasError) ...[
              Text(l10n.tr('bedtime_load_error')),
              TextButton(
                  onPressed: () => ref.invalidate(bedtimePlanProvider),
                  child: Text(l10n.tr('bedtime_retry'))),
            ] else if (plan == null)
              Text(l10n.tr('day_no_bedtime'))
            else ...[
              Text(l10n.tr(expired ? 'day_previous_plan' : 'bedtime_title'),
                  style: Theme.of(context).textTheme.titleMedium),
              Text(l10n.tr('bedtime_prepare_at',
                  {'time': bedtimeDateLabel(context, plan.prepareAt)})),
              Text(l10n.tr('bedtime_bed_at',
                  {'time': bedtimeDateLabel(context, plan.bedtime)})),
              Text(l10n.tr('bedtime_wake_at',
                  {'time': bedtimeDateLabel(context, plan.wakeAt)})),
              if (expired)
                Text(l10n.tr('day_expired'))
              else if (plan.isLateAt(now))
                Text(l10n.tr('bedtime_late',
                    {'minutes': '${plan.availableMinutesAt(now)}'}))
              else
                Text(l10n.tr('day_until_preparation', {
                  'minutes': '${plan.prepareAt.difference(now).inMinutes}'
                })),
              if (!schedules.isLoading &&
                  schedules.error == null &&
                  conflicts.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                        l10n.tr('day_conflict', {
                          'titles': conflicts
                              .map((item) => item.entry.title)
                              .toSet()
                              .join(', '),
                        }),
                        key: const Key('day-bedtime-conflict'))),
            ],
            const SizedBox(height: 8),
            Text(l10n.tr('bedtime_no_alarm')),
            const SizedBox(height: 12),
            Wrap(spacing: 12, runSpacing: 4, children: [
              OutlinedButton.icon(
                  key: const Key('home-workout-record'),
                  onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                          builder: (_) => const WorkoutReportsPage())),
                  icon: const Icon(Icons.fitness_center),
                  label: Text(l10n.tr('workout_report_title'))),
              OutlinedButton.icon(
                  key: const Key('home-meal-record'),
                  onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                          builder: (_) => const MealEntriesPage())),
                  icon: const Icon(Icons.restaurant_outlined),
                  label: Text(l10n.tr('meal_title'))),
              OutlinedButton.icon(
                  key: const Key('home-bedtime-sound'),
                  onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                          builder: (_) => const BedtimeSoundPage())),
                  icon: const Icon(Icons.headphones_outlined),
                  label: Text(l10n.tr('bed_sound_title'))),
              FilledButton.icon(
                  key: const Key('home-bedtime-plan'),
                  onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                          builder: (_) => const BedtimePlanPage())),
                  icon: const Icon(Icons.bedtime_outlined),
                  label: Text(l10n.tr('day_open_bedtime'))),
              OutlinedButton.icon(
                  key: const Key('home-sleep-report'),
                  onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                          builder: (_) => const SleepReportsPage())),
                  icon: const Icon(Icons.wb_sunny_outlined),
                  label: Text(l10n.tr('sleep_report_title'))),
              OutlinedButton.icon(
                  key: const Key('home-day-schedule'),
                  onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(builder: (_) => const SchedulePage())),
                  icon: const Icon(Icons.event_outlined),
                  label: Text(l10n.tr('day_open_schedule'))),
            ]),
          ]),
        ));
  }
}
