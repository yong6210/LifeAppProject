import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/design/life_widgets.dart';
import 'package:life_app/features/backup/backup_passphrase_dialogs.dart';
import 'package:life_app/features/backup/life_backup_page.dart';
import 'package:life_app/features/onboarding/starter_onboarding_page.dart';
import 'package:life_app/features/routines/routine_labels.dart';
import 'package:life_app/features/today/today_selectors.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/providers/backup_providers.dart';
import 'package:life_app/providers/day_settings_providers.dart';
import 'package:life_app/providers/journal_providers.dart';
import 'package:life_app/providers/schedule_providers.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/services/schedule/logical_day.dart';

/// "나": backup on top, then life settings, app settings and the account.
/// Everything else from the old My tab is one tap away under Account.
class MePage extends ConsumerWidget {
  const MePage({super.key, required this.accountPageBuilder});

  /// Opens the full account screen (sign-in, subscription, deletion). The
  /// app shell passes it in so this tab does not depend on that screen.
  final WidgetBuilder accountPageBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final dayStart = ref.watch(dayStartHourProvider);
    final remindersOn = ref.watch(routineRemindersEnabledProvider);
    final closeDay = ref.watch(closeDayReminderProvider).value;
    final locale = ref.watch(appLocaleControllerProvider);

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            LifeSpace.screen,
            LifeSpace.xxl,
            LifeSpace.screen,
            LifeSpace.xxl * 2,
          ),
          children: [
            LifeScreenHeader(
              overline: l10n.tr('life_me_overline'),
              title: l10n.tr('life_tab_me'),
            ),
            const BackupHeroCard(),
            _GroupLabel(l10n.tr('life_me_group_life')),
            LifeList(
              children: [
                LifeSettingsRow(
                  label: l10n.tr('life_me_day_start'),
                  hint: l10n.tr('life_me_day_start_hint'),
                  value: dayStartLabel(l10n, dayStart),
                  showChevron: true,
                  onTap: () => showDayStartPicker(context, ref),
                ),
                LifeSettingsRow(
                  label: l10n.tr('life_me_reminders'),
                  hint: l10n.tr('life_me_reminders_hint'),
                  trailing: Switch(
                    value: remindersOn,
                    // The schedule controller re-applies reminders when
                    // this value changes.
                    onChanged: (value) => ref
                        .read(routineRemindersEnabledProvider.notifier)
                        .set(value),
                  ),
                ),
                LifeSettingsRow(
                  key: const Key('me-close-day-row'),
                  label: l10n.tr('life_me_close_day'),
                  hint: closeDay == null || !closeDay.enabled
                      ? l10n.tr('life_me_close_day_hint')
                      : l10n.tr('life_me_close_day_at', {
                          'time': MaterialLocalizations.of(
                            context,
                          ).formatTimeOfDay(closeDay.timeOfDay),
                        }),
                  onTap: closeDay == null || !closeDay.enabled
                      ? null
                      : () => pickCloseDayTime(context, ref),
                  trailing: Switch(
                    key: const Key('me-close-day-switch'),
                    value: closeDay?.enabled ?? false,
                    onChanged: closeDay == null
                        ? null
                        : (value) => setCloseDayReminder(context, ref, value),
                  ),
                ),
              ],
            ),
            _GroupLabel(l10n.tr('life_me_group_app')),
            LifeList(
              children: [
                LifeSettingsRow(
                  label: l10n.tr('life_me_language'),
                  value: switch (locale?.languageCode) {
                    'ko' => l10n.tr('life_me_language_ko'),
                    'en' => l10n.tr('life_me_language_en'),
                    _ => l10n.tr('life_me_language_system'),
                  },
                  showChevron: true,
                  onTap: () => _pickLanguage(context, ref),
                ),
                LifeSettingsRow(
                  label: l10n.tr('life_me_theme'),
                  value: l10n.tr('life_me_theme_system'),
                ),
                LifeSettingsRow(
                  label: l10n.tr('life_me_onboarding_again'),
                  showChevron: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      fullscreenDialog: true,
                      builder: (_) => const StarterOnboardingPage(),
                    ),
                  ),
                ),
              ],
            ),
            _GroupLabel(l10n.tr('life_me_group_account')),
            LifeList(
              children: [
                LifeSettingsRow(
                  label: l10n.tr('life_me_account'),
                  hint: l10n.tr('life_me_account_hint'),
                  showChevron: true,
                  onTap: () => Navigator.of(
                    context,
                  ).push(MaterialPageRoute<void>(builder: accountPageBuilder)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickLanguage(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final current =
        ref.read(appLocaleControllerProvider)?.languageCode ?? 'system';
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: _ChoiceList<String>(
          title: l10n.tr('life_me_language'),
          selected: current,
          options: [
            ('system', l10n.tr('life_me_language_system'), null),
            ('ko', l10n.tr('life_me_language_ko'), null),
            ('en', l10n.tr('life_me_language_en'), null),
          ],
        ),
      ),
    );
    if (choice == null || choice == current) return;
    await ref.read(appLocaleControllerProvider.notifier).setLocale(choice);
  }
}

/// Lets the user choose when a new day starts.
/// Turns the evening close-the-day reminder on or off.
Future<void> setCloseDayReminder(
  BuildContext context,
  WidgetRef ref,
  bool enabled,
) async {
  final l10n = context.l10n;
  final localizations = MaterialLocalizations.of(context);
  await ref.read(closeDayReminderProvider.notifier).setEnabled(enabled);
  final time = ref.read(closeDayReminderProvider).value?.timeOfDay;
  if (!context.mounted) return;
  showLifeToast(
    context,
    enabled && time != null
        ? l10n.tr('life_toast_close_day_on', {
            'time': localizations.formatTimeOfDay(time),
          })
        : l10n.tr('life_toast_close_day_off'),
  );
}

/// Lets the user move the close-the-day reminder to another time.
Future<void> pickCloseDayTime(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;
  final current = ref.read(closeDayReminderProvider).value?.timeOfDay ??
      const TimeOfDay(hour: 21, minute: 0);
  final picked = await showTimePicker(
    context: context,
    initialTime: current,
    helpText: l10n.tr('life_close_day_time_help'),
  );
  if (picked == null || picked == current || !context.mounted) return;
  final localizations = MaterialLocalizations.of(context);
  await ref.read(closeDayReminderProvider.notifier).setTime(picked);
  if (!context.mounted) return;
  showLifeToast(
    context,
    l10n.tr('life_toast_close_day_on', {
      'time': localizations.formatTimeOfDay(picked),
    }),
  );
}

Future<void> showDayStartPicker(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;
  final current = ref.read(dayStartHourProvider);
  final choice = await showModalBottomSheet<int>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: _ChoiceList<int>(
        title: l10n.tr('life_me_day_start'),
        selected: current,
        options: [
          for (final hour in kDayStartHourChoices)
            (
              hour,
              dayStartLabel(l10n, hour),
              l10n.tr('life_day_start_hint_$hour'),
            ),
        ],
      ),
    ),
  );
  if (choice == null || choice == current) return;
  await ref.read(dayStartHourProvider.notifier).set(choice);
  if (context.mounted) {
    showLifeToast(
      context,
      l10n.tr('life_toast_day_start', {'label': dayStartLabel(l10n, choice)}),
    );
  }
}

class _ChoiceList<T> extends StatelessWidget {
  const _ChoiceList({
    required this.title,
    required this.selected,
    required this.options,
  });

  final String title;
  final T selected;
  final List<(T, String, String?)> options;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        LifeSpace.screen,
        0,
        LifeSpace.screen,
        LifeSpace.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: LifeText.heading,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: LifeSpace.md),
          for (final (value, label, hint) in options)
            Padding(
              padding: const EdgeInsets.only(bottom: LifeSpace.sm),
              child: Material(
                color: value == selected ? c.soft : c.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: value == selected ? c.primary : c.line,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.of(context).pop(value),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (hint != null)
                                Text(
                                  hint,
                                  style: TextStyle(
                                    color: c.mute,
                                    fontSize: LifeText.tiny,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (value == selected)
                          Icon(Icons.check_rounded, color: c.primary),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: TextStyle(
            fontSize: LifeText.caption,
            fontWeight: FontWeight.w700,
            color: c.mute,
          ),
        ),
      ),
    );
  }
}

/// Card at the top of "나": when the last backup was made, what goes into
/// it, and buttons for the backup screen and a backup now.
class BackupHeroCard extends ConsumerWidget {
  const BackupHeroCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = LifeColors.of(context);
    final today = ref.watch(logicalTodayProvider);
    final entries = ref.watch(scheduleControllerProvider).entries;
    final lastBackup = ref
        .watch(settingsFutureProvider)
        .asData
        ?.value
        .lastBackupAt;
    final busy = ref.watch(backupControllerProvider).isLoading;
    final routineCount = activeRoutines(entries).length;
    final todoCount = entries.where((e) => !e.isRepeating).length;

    final String title;
    final String subtitle;
    if (lastBackup == null) {
      title = l10n.tr('life_backup_never');
      subtitle = l10n.tr('life_backup_never_hint');
    } else {
      final days = daysBetween(lastBackup.toLocal(), today).clamp(0, 9999);
      title = days == 0
          ? l10n.tr('life_backup_today')
          : l10n.tr('life_backup_days_ago', {'days': '$days'});
      subtitle = monthDayText(l10n, lastBackup.toLocal());
    }

    return Container(
      padding: const EdgeInsets.all(LifeSpace.lg + 2),
      decoration: BoxDecoration(
        color: c.soft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(LifeRadius.button),
                ),
                child: Icon(Icons.verified_user_outlined, color: c.primary),
              ),
              const SizedBox(width: LifeSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: LifeText.caption,
                        color: c.mute,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: LifeSpace.md),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _IncludedChip(
                l10n.tr('life_backup_chip_routines', {
                  'count': '$routineCount',
                }),
              ),
              _IncludedChip(
                l10n.tr('life_backup_chip_todos', {'count': '$todoCount'}),
              ),
              _IncludedChip(l10n.tr('life_backup_chip_journal')),
              _IncludedChip(l10n.tr('life_backup_chip_settings')),
            ],
          ),
          const SizedBox(height: LifeSpace.md),
          LifeButtonRow(
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: c.card,
                  foregroundColor: c.ink,
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const LifeBackupPage(),
                  ),
                ),
                child: Text(l10n.tr('life_backup_settings')),
              ),
              FilledButton(
                onPressed: busy ? null : () => backUpNow(context, ref),
                child: Text(l10n.tr('life_backup_now')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IncludedChip extends StatelessWidget {
  const _IncludedChip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(LifeRadius.pill),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: LifeText.caption,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Asks for a backup password, makes the encrypted file and opens the
/// share sheet so the user can keep it in Drive, iCloud or elsewhere.
Future<void> backUpNow(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;
  final passphrase = await askBackupPassphrase(context);
  if (passphrase == null) return;
  await ref
      .read(backupControllerProvider.notifier)
      .performBackup(passphrase: passphrase.isEmpty ? null : passphrase);
  if (!context.mounted) return;
  final state = ref.read(backupControllerProvider);
  showLifeToast(
    context,
    state.hasError
        ? backupErrorText(l10n, state.error!)
        : l10n.tr('life_backup_done_toast'),
  );
}
