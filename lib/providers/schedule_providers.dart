import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/services/notification_service.dart';
import 'package:life_app/services/schedule/schedule_models.dart';
import 'package:life_app/services/schedule/schedule_store.dart';

class ScheduleState {
  ScheduleState({
    required this.entries,
    required this.routines,
    this.isLoading = false,
    this.error,
  });

  factory ScheduleState.initial() =>
      ScheduleState(entries: const [], routines: const [], isLoading: true);

  final List<ScheduleEntry> entries;
  final List<CustomRoutine> routines;
  final bool isLoading;
  final Object? error;

  ScheduleState copyWith({
    List<ScheduleEntry>? entries,
    List<CustomRoutine>? routines,
    bool? isLoading,
    Object? error,
    bool clearError = false,
  }) {
    return ScheduleState(
      entries: entries ?? this.entries,
      routines: routines ?? this.routines,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class ScheduleController extends Notifier<ScheduleState> {
  late final ScheduleStore _store;
  late final RoutineReminderSync _syncReminders;

  @override
  ScheduleState build() {
    _store = ref.watch(scheduleStoreProvider);
    _syncReminders = ref.watch(routineReminderSyncProvider);
    // The switch loads its saved value asynchronously, so the first sync can
    // run with the default. Re-apply whenever the value changes.
    ref.listen<bool>(routineRemindersEnabledProvider, (previous, next) {
      if (previous != next) _scheduleReminders(state.entries);
    });
    _loaded = Future<void>.microtask(_load);
    return ScheduleState.initial();
  }

  Future<void> _loaded = Future<void>.value();

  /// Completes once the first load has finished, with or without an error.
  /// Every change waits for it, so an edit made while loading is not
  /// replaced by the older list from disk (or saved without it).
  Future<void> get ready => _loaded;

  Future<void> _load() async {
    try {
      final entries = await _store.loadEntries();
      final routines = await _store.loadRoutines();
      state = state.copyWith(
        entries: entries..sort((a, b) => a.startTime.compareTo(b.startTime)),
        routines: routines,
        isLoading: false,
        clearError: true,
      );
      _scheduleReminders(state.entries);
    } catch (error) {
      state = state.copyWith(isLoading: false, error: error);
    }
  }

  Future<void> refresh() async => _load();

  /// Reminders are best effort: a failure to schedule must never block
  /// saving the user's to-dos.
  void _scheduleReminders(List<ScheduleEntry> entries) {
    final enabled = ref.read(routineRemindersEnabledProvider);
    _syncReminders(enabled ? entries : const []).catchError((Object _) {});
  }

  /// Re-applies reminders, for example after the global switch changed.
  void resyncReminders() => _scheduleReminders(state.entries);

  /// Checks or unchecks [entry] for the given [day] and saves it.
  Future<void> setCompletion(ScheduleEntry entry, DateTime day, bool done) {
    final current = state.entries.firstWhere(
      (item) => item.id == entry.id,
      orElse: () => entry,
    );
    return addOrUpdateEntry(current.withCompletionOn(day, done));
  }

  /// Adds several entries with a single save, for the starter routines.
  Future<void> addEntries(List<ScheduleEntry> newEntries) async {
    await _loaded;
    if (newEntries.isEmpty) return;
    final entries = [...state.entries, ...newEntries]
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    state = state.copyWith(entries: entries, isLoading: true);
    await _store.saveEntries(entries);
    state = state.copyWith(
      entries: entries,
      isLoading: false,
      clearError: true,
    );
    _scheduleReminders(entries);
  }

  Future<void> addOrUpdateEntry(ScheduleEntry entry) async {
    await _loaded;
    final entries = [...state.entries];
    final existingIndex = entries.indexWhere((item) => item.id == entry.id);
    if (existingIndex >= 0) {
      entries[existingIndex] = entry;
    } else {
      entries.add(entry);
    }
    entries.sort((a, b) => a.startTime.compareTo(b.startTime));
    state = state.copyWith(entries: entries, isLoading: true);
    await _store.saveEntries(entries);
    state = state.copyWith(
      entries: entries,
      isLoading: false,
      clearError: true,
    );
    _scheduleReminders(entries);
  }

  Future<void> deleteEntry(String id) async {
    await _loaded;
    final entries = state.entries.where((entry) => entry.id != id).toList();
    state = state.copyWith(entries: entries, isLoading: true);
    await _store.saveEntries(entries);
    state = state.copyWith(
      entries: entries,
      isLoading: false,
      clearError: true,
    );
    _scheduleReminders(entries);
  }

  Future<void> addOrUpdateRoutine(CustomRoutine routine) async {
    await _loaded;
    final routines = [...state.routines];
    final index = routines.indexWhere((item) => item.id == routine.id);
    if (index >= 0) {
      routines[index] = routine;
    } else {
      routines.add(routine);
    }
    state = state.copyWith(routines: routines, isLoading: true);
    await _store.saveRoutines(routines);
    state = state.copyWith(
      routines: routines,
      isLoading: false,
      clearError: true,
    );
  }

  Future<void> deleteRoutine(String id) async {
    await _loaded;
    final routines = state.routines
        .where((routine) => routine.id != id)
        .toList();
    state = state.copyWith(routines: routines, isLoading: true);
    await _store.saveRoutines(routines);
    state = state.copyWith(
      routines: routines,
      isLoading: false,
      clearError: true,
    );
  }
}

typedef RoutineReminderSync = Future<void> Function(List<ScheduleEntry>);

/// Schedules local notifications for to-dos and routines. Tests can
/// override it with a no-op.
final routineReminderSyncProvider = Provider<RoutineReminderSync>((ref) {
  return NotificationService.syncRoutineReminders;
});

final scheduleStoreProvider = Provider<ScheduleStore>((ref) {
  return ScheduleStore();
});

final scheduleControllerProvider =
    NotifierProvider<ScheduleController, ScheduleState>(ScheduleController.new);
