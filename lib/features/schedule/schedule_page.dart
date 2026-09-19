import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import 'package:life_app/design/design_tokens.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/services/schedule/schedule_models.dart';
import 'package:life_app/widgets/glass_card.dart';
import 'package:life_app/widgets/page_frame.dart';
import 'package:life_app/widgets/product_primitives.dart';

class SchedulePage extends ConsumerStatefulWidget {
  const SchedulePage({super.key});

  @override
  ConsumerState<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends ConsumerState<SchedulePage> {
  final _uuid = const Uuid();

  @override
  Widget build(BuildContext context) {
    final scheduleState = ref.watch(scheduleControllerProvider);
    final l10n = context.l10n;
    final entries = scheduleState.entries;
    final grouped = _groupEntriesByDay(entries);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tr('schedule_page_title')),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.read(scheduleControllerProvider.notifier).refresh(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        icon: const Icon(Icons.add),
        label: Text(l10n.tr('schedule_add_block')),
        onPressed: scheduleState.isLoading || scheduleState.error != null
            ? null
            : () async {
                await _showEntryEditor(context, l10n);
              },
      ),
      body: AppPageFrame(
        maxWidth: 920,
        safeArea: false,
        child: scheduleState.error != null
            ? Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(l10n.tr('day_load_error')),
                TextButton(
                    onPressed: () =>
                        ref.read(scheduleControllerProvider.notifier).refresh(),
                    child: Text(l10n.tr('bedtime_retry'))),
              ]))
            : scheduleState.isLoading && entries.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: () =>
                        ref.read(scheduleControllerProvider.notifier).refresh(),
                    child: grouped.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: DesignSpacing.screenPadding,
                            children: [
                              GlassCard(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.tr('schedule_page_title'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineMedium
                                          ?.copyWith(
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.onSurface,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(l10n.tr('schedule_empty_state')),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: DesignSpacing.screenPadding.copyWith(
                              bottom: 88,
                            ),
                            itemCount: grouped.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 24),
                            itemBuilder: (context, index) {
                              final group = grouped[index];
                              return _ScheduleDaySection(
                                date: group.date,
                                entries: group.entries,
                                onEdit: (entry) => _showEntryEditor(
                                  context,
                                  l10n,
                                  existing: entry,
                                ),
                                onDelete: (entry) async {
                                  try {
                                    await ref
                                        .read(
                                            scheduleControllerProvider.notifier)
                                        .deleteEntry(entry.id);
                                  } catch (_) {
                                    if (context.mounted) {
                                      showAppMessageSnackBar(
                                          context, l10n.tr('day_save_error'));
                                    }
                                  }
                                },
                              );
                            },
                          ),
                  ),
      ),
    );
  }

  Future<void> _showEntryEditor(
    BuildContext context,
    AppLocalizations l10n, {
    ScheduleEntry? existing,
  }) async {
    final notifier = ref.read(scheduleControllerProvider.notifier);
    final routines = ref.read(scheduleControllerProvider).routines;
    final now = DateTime.now();
    final entryId = existing?.id ?? _uuid.v4();
    final createdAt = existing?.createdAt ?? now.toUtc();
    var saving = false;
    final initialStart = existing?.startTime.toLocal() ?? now;
    final initialEnd =
        existing?.endTime.toLocal() ?? now.add(const Duration(hours: 1));
    final titleController = TextEditingController(text: existing?.title ?? '');
    final notesController = TextEditingController(text: existing?.notes ?? '');
    var startTime = initialStart;
    var endTime = initialEnd;
    var repeatRule = existing?.repeatRule ?? ScheduleRepeatRule.none;
    var routineType = existing?.routineType ?? ScheduleRoutineType.builtIn;
    // TODO(schedule-data): Replace fallback routine metadata with repository-backed defaults.
    // 현재 기본 루틴 ID와 라벨이 코드 상수로 고정되어 사용자 설정/DB 값과 동기화되지 않습니다.
    var routineId =
        existing?.routineId ?? routines.firstOrNull?.id ?? 'focus_default';
    var routineLabel = existing?.title ?? l10n.tr('schedule_default_focus');
    if (existing != null) {
      routineLabel = existing.title;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // Barrier taps and drag dismissal bypass the editor's save action.
      // Use explicit cancel/system back while idle; keep writes on screen.
      isDismissible: false,
      enableDrag: false,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            top: 24,
          ),
          child: StatefulBuilder(
            builder: (context, setState) {
              Future<void> pickDateTime({required bool start}) async {
                final initial = start ? startTime : endTime;
                final earliest = DateTime(now.year - 10);
                final latest = DateTime(now.year + 10, 12, 31);
                final date = await showDatePicker(
                  context: context,
                  initialDate: initial,
                  firstDate: initial.isBefore(earliest) ? initial : earliest,
                  lastDate: initial.isAfter(latest) ? initial : latest,
                );
                if (date == null || !context.mounted) return;
                final time = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay.fromDateTime(initial),
                );
                if (time == null || !context.mounted) return;
                // Commit both parts together. Cancellation never changes the
                // original value, and editing one endpoint never moves the other.
                setState(() {
                  final value = DateTime(
                      date.year, date.month, date.day, time.hour, time.minute);
                  if (start) {
                    startTime = value;
                  } else {
                    endTime = value;
                  }
                });
              }

              final validRange = endTime.isAfter(startTime);
              return PopScope(
                canPop: !saving,
                child: ExcludeFocus(
                  excluding: saving,
                  child: AbsorbPointer(
                    absorbing: saving,
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            existing == null
                                ? l10n.tr('schedule_add_block')
                                : l10n.tr('schedule_edit_block'),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 20),
                          TextField(
                            controller: titleController,
                            decoration: InputDecoration(
                              labelText: l10n.tr('schedule_field_title'),
                              hintText: l10n.tr('schedule_field_title_hint'),
                              errorText: titleController.text.trim().isEmpty &&
                                      titleController.text.isNotEmpty
                                  ? l10n.tr('schedule_field_title_error_empty')
                                  : null,
                            ),
                            maxLength: 100,
                            textCapitalization: TextCapitalization.sentences,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _TimeField(
                                  key: const Key('schedule-start'),
                                  label: l10n.tr('schedule_field_start'),
                                  value: startTime,
                                  onTap: () => pickDateTime(start: true),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _TimeField(
                                  key: const Key('schedule-end'),
                                  label: l10n.tr('schedule_field_end'),
                                  value: endTime,
                                  onTap: () => pickDateTime(start: false),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (!validRange)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(l10n.tr('schedule_invalid_range'),
                                  key: const Key('schedule-invalid-range'),
                                  style: TextStyle(
                                      color:
                                          Theme.of(context).colorScheme.error)),
                            ),
                          DropdownMenu<ScheduleRepeatRule>(
                            initialSelection: repeatRule,
                            label: Text(l10n.tr('schedule_field_repeat')),
                            dropdownMenuEntries: [
                              for (final rule in ScheduleRepeatRule.values)
                                DropdownMenuEntry(
                                  value: rule,
                                  label:
                                      l10n.tr('schedule_repeat_${rule.name}'),
                                ),
                            ],
                            onSelected: (value) {
                              if (value != null) {
                                setState(() => repeatRule = value);
                              }
                            },
                          ),
                          const SizedBox(height: 12),
                          DropdownMenu<ScheduleRoutineType>(
                            initialSelection: routineType,
                            label: Text(l10n.tr('schedule_field_routine_type')),
                            dropdownMenuEntries: [
                              for (final type in ScheduleRoutineType.values)
                                DropdownMenuEntry(
                                  value: type,
                                  label: l10n.tr(
                                    'schedule_routine_type_${type.name}',
                                  ),
                                ),
                            ],
                            onSelected: (value) {
                              if (value != null) {
                                setState(() => routineType = value);
                              }
                            },
                          ),
                          const SizedBox(height: 12),
                          if (routineType == ScheduleRoutineType.custom)
                            DropdownMenu<String>(
                              initialSelection: routines.isEmpty
                                  ? null
                                  : routines
                                      .firstWhere(
                                        (routine) => routine.id == routineId,
                                        orElse: () => routines.first,
                                      )
                                      .id,
                              label:
                                  Text(l10n.tr('schedule_field_select_custom')),
                              dropdownMenuEntries: [
                                for (final routine in routines)
                                  DropdownMenuEntry(
                                    value: routine.id,
                                    label: routine.title,
                                  ),
                              ],
                              onSelected: (value) {
                                if (value != null) {
                                  setState(() {
                                    routineId = value;
                                    routineLabel = routines
                                        .firstWhere(
                                            (routine) => routine.id == value)
                                        .title;
                                  });
                                }
                              },
                            )
                          else
                            TextField(
                              controller:
                                  TextEditingController(text: routineLabel),
                              readOnly: true,
                              decoration: InputDecoration(
                                labelText:
                                    l10n.tr('schedule_field_built_in_label'),
                                helperText:
                                    l10n.tr('schedule_field_built_in_helper'),
                              ),
                            ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: notesController,
                            maxLines: 3,
                            maxLength: 500,
                            decoration: InputDecoration(
                              labelText: l10n.tr('schedule_field_notes'),
                              hintText: l10n.tr('schedule_field_notes_hint'),
                              helperText:
                                  l10n.tr('schedule_field_notes_helper'),
                            ),
                            textCapitalization: TextCapitalization.sentences,
                          ),
                          const SizedBox(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: saving
                                    ? null
                                    : () => Navigator.pop(context),
                                child: Text(l10n.tr('common_cancel')),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 56)),
                                onPressed: saving || !validRange
                                    ? null
                                    : () async {
                                        if (saving ||
                                            !endTime.isAfter(startTime)) {
                                          return;
                                        }
                                        final title =
                                            titleController.text.trim();
                                        if (title.isEmpty) {
                                          showAppMessageSnackBar(
                                            context,
                                            l10n.tr(
                                                'schedule_field_title_required'),
                                            backgroundColor: Theme.of(context)
                                                .colorScheme
                                                .errorContainer,
                                            foregroundColor: Theme.of(
                                              context,
                                            ).colorScheme.onErrorContainer,
                                          );
                                          return;
                                        }
                                        FocusManager.instance.primaryFocus
                                            ?.unfocus();
                                        setState(() => saving = true);
                                        try {
                                          await notifier.addOrUpdateEntry(
                                            ScheduleEntry(
                                              id: entryId,
                                              startTime: startTime,
                                              endTime: endTime,
                                              title: title,
                                              routineId: routineId,
                                              routineType: routineType,
                                              repeatRule: repeatRule,
                                              notes: notesController.text
                                                      .trim()
                                                      .isEmpty
                                                  ? null
                                                  : notesController.text.trim(),
                                              createdAt: createdAt,
                                              updatedAt: DateTime.now().toUtc(),
                                            ),
                                          );
                                          if (!context.mounted) {
                                            return;
                                          }
                                          Navigator.pop(context);
                                        } catch (_) {
                                          if (context.mounted) {
                                            showAppMessageSnackBar(context,
                                                l10n.tr('day_save_error'));
                                          }
                                        } finally {
                                          if (context.mounted) {
                                            setState(() => saving = false);
                                          }
                                        }
                                      },
                                child: Text(
                                  saving
                                      ? l10n.tr('bedtime_saving')
                                      : existing == null
                                          ? l10n.tr('common_add')
                                          : l10n.tr('common_save'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  List<_ScheduleEntryGroup> _groupEntriesByDay(List<ScheduleEntry> entries) {
    final Map<DateTime, List<ScheduleEntry>> grouped = {};
    for (final entry in entries) {
      final localStart = entry.startTime.toLocal();
      final dateKey =
          DateTime(localStart.year, localStart.month, localStart.day);
      grouped.putIfAbsent(dateKey, () => []).add(entry);
    }
    final groups = grouped.entries
        .map(
          (entry) => _ScheduleEntryGroup(
            date: entry.key,
            entries: entry.value
              ..sort((a, b) => a.startTime.compareTo(b.startTime)),
          ),
        )
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return groups;
  }
}

class _ScheduleEntryGroup {
  const _ScheduleEntryGroup({required this.date, required this.entries});

  final DateTime date;
  final List<ScheduleEntry> entries;
}

class _ScheduleDaySection extends StatelessWidget {
  const _ScheduleDaySection({
    required this.date,
    required this.entries,
    required this.onEdit,
    required this.onDelete,
  });

  final DateTime date;
  final List<ScheduleEntry> entries;
  final ValueChanged<ScheduleEntry> onEdit;
  final ValueChanged<ScheduleEntry> onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final dateLabel =
        DateFormat.yMMMMEEEEd(Localizations.localeOf(context).toLanguageTag())
            .format(date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          dateLabel,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 16),
        ...entries.map((entry) {
          final localStart = entry.startTime.toLocal();
          final localEnd = entry.endTime.toLocal();
          final locale = Localizations.localeOf(context).toLanguageTag();
          final endLabel = DateUtils.isSameDay(localStart, localEnd)
              ? DateFormat.Hm().format(localEnd)
              : DateFormat.yMd(locale).add_Hm().format(localEnd);
          final timeLabel = '${DateFormat.Hm().format(localStart)} – $endLabel';
          return GlassCard(
            margin: const EdgeInsets.only(bottom: 12),
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.schedule_outlined),
              title: Text(entry.title),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(timeLabel),
                  Text(l10n.tr('schedule_repeat_${entry.repeatRule.name}')),
                  if (entry.notes != null && entry.notes!.isNotEmpty)
                    Text(entry.notes!),
                ],
              ),
              onTap: () => onEdit(entry),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => onDelete(entry),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _TimeField extends StatelessWidget {
  const _TimeField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final DateTime value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border.all(
            color: theme.colorScheme.outline.withValues(alpha: 0.55),
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.labelMedium),
            const SizedBox(height: 6),
            Text(
              DateFormat.yMd(Localizations.localeOf(context).toLanguageTag())
                  .add_Hm()
                  .format(value),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
