import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:life_app/features/meal/meal_entry.dart';
import 'package:life_app/features/meal/meal_entry_editor.dart';
import 'package:life_app/features/meal/meal_entry_store.dart';
import 'package:life_app/l10n/app_localizations.dart';
import 'package:life_app/widgets/page_frame.dart';

String mealTimeLabel(BuildContext context, DateTime time) =>
    DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag())
        .add_jm()
        .format(time.toLocal());

class MealEntriesPage extends ConsumerWidget {
  const MealEntriesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    void open({MealEntry? initial, MealEntry? reuse}) =>
        Navigator.of(context).push<void>(MaterialPageRoute(
            builder: (_) => MealEntryEditor(initial: initial, reuse: reuse)));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('meal_title'))),
      body: AppPageFrame(
          child: ref.watch(mealEntriesProvider).when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(l10n.tr('meal_load_error')),
                  TextButton(
                      onPressed: () => ref.invalidate(mealEntriesProvider),
                      child: Text(l10n.tr('bedtime_retry'))),
                ])),
                data: (entries) => ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: entries.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.tr('meal_intro')),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                                key: const Key('meal-add'),
                                onPressed: () => open(),
                                icon: const Icon(Icons.add),
                                label: Text(l10n.tr('meal_add'))),
                            const SizedBox(height: 16),
                            Text(l10n.tr(entries.isEmpty
                                ? 'meal_empty'
                                : 'meal_recent')),
                            const SizedBox(height: 12),
                          ]);
                    }
                    final entry = entries[index - 1];
                    return Card(
                        key: Key('meal-entry-${entry.id}'),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(entry.food,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                Text(
                                    '${l10n.tr('meal_kind_${entry.kind.name}')} · ${mealTimeLabel(context, entry.eatenAt)}'),
                                Text(entry.portion ??
                                    l10n.tr('meal_portion_unknown')),
                                Text(l10n.tr('meal_nutrition_unknown')),
                                Wrap(spacing: 8, children: [
                                  TextButton(
                                      key: Key('meal-edit-${entry.id}'),
                                      onPressed: () => open(initial: entry),
                                      child: Text(l10n.tr('meal_edit'))),
                                  TextButton(
                                      key: Key('meal-reuse-${entry.id}'),
                                      onPressed: () => open(reuse: entry),
                                      child: Text(l10n.tr('meal_reuse'))),
                                ]),
                              ]),
                        ));
                  },
                ),
              )),
    );
  }
}
