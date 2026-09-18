import 'package:flutter/material.dart';
import 'package:life_app/design/app_theme.dart';
import 'package:life_app/features/life_buddy/life_buddy_models.dart';
import 'package:life_app/l10n/app_localizations.dart';

class LifeBuddyMoodDetails {
  const LifeBuddyMoodDetails({
    required this.title,
    required this.description,
    required this.color,
    required this.emoji,
  });

  final String title;
  final String description;
  final Color color;
  final String emoji;
}

LifeBuddyMoodDetails describeMood(
  LifeBuddyMood mood,
  ThemeData theme,
  AppLocalizations l10n,
) {
  switch (mood) {
    case LifeBuddyMood.depleted:
      return LifeBuddyMoodDetails(
        title: l10n.tr('lifebuddy_mood_title_depleted'),
        description: l10n.tr('lifebuddy_feedback_depleted'),
        color: AppTheme.brandSecondary,
        emoji: '😴',
      );
    case LifeBuddyMood.low:
      return LifeBuddyMoodDetails(
        title: l10n.tr('lifebuddy_mood_title_low'),
        description: l10n.tr('lifebuddy_feedback_low'),
        color: AppTheme.brandSecondary,
        emoji: '🥱',
      );
    case LifeBuddyMood.steady:
      return LifeBuddyMoodDetails(
        title: l10n.tr('lifebuddy_mood_title_steady'),
        description: l10n.tr('lifebuddy_feedback_steady'),
        color: theme.colorScheme.primary,
        emoji: '🙂',
      );
    case LifeBuddyMood.thriving:
      return LifeBuddyMoodDetails(
        title: l10n.tr('lifebuddy_mood_title_thriving'),
        description: l10n.tr('lifebuddy_feedback_thriving'),
        color: AppTheme.brandPrimary,
        emoji: '😄',
      );
    case LifeBuddyMood.radiant:
      return LifeBuddyMoodDetails(
        title: l10n.tr('lifebuddy_mood_title_radiant'),
        description: l10n.tr('lifebuddy_feedback_radiant'),
        color: AppTheme.brandPrimary,
        emoji: '🤩',
      );
  }
}

class LifeBuddyBuffDetails {
  const LifeBuddyBuffDetails({required this.label, required this.description});

  final String label;
  final String description;
}

LifeBuddyBuffDetails describeBuff(
  LifeBuffType type,
  double value,
  AppLocalizations l10n,
) {
  final percent = (value * 100).toStringAsFixed(0);
  switch (type) {
    case LifeBuffType.focusXpMultiplier:
      return LifeBuddyBuffDetails(
        label: l10n.tr('lifebuddy_buff_focus_label', {'percent': percent}),
        description: l10n.tr('lifebuddy_buff_focus_desc'),
      );
    case LifeBuffType.restRecoveryMultiplier:
      return LifeBuddyBuffDetails(
        label: l10n.tr('lifebuddy_buff_rest_label', {'percent': percent}),
        description: l10n.tr('lifebuddy_buff_rest_desc'),
      );
    case LifeBuffType.sleepQualityBonus:
      return LifeBuddyBuffDetails(
        label: l10n.tr('lifebuddy_buff_sleep_label', {'percent': percent}),
        description: l10n.tr('lifebuddy_buff_sleep_desc'),
      );
  }
}

String slotLabel(DecorSlot slot, AppLocalizations l10n) {
  switch (slot) {
    case DecorSlot.bed:
      return l10n.tr('lifebuddy_slot_bed');
    case DecorSlot.desk:
      return l10n.tr('lifebuddy_slot_desk');
    case DecorSlot.lighting:
      return l10n.tr('lifebuddy_slot_lighting');
    case DecorSlot.wall:
      return l10n.tr('lifebuddy_slot_wall');
    case DecorSlot.floor:
      return l10n.tr('lifebuddy_slot_floor');
    case DecorSlot.accent:
      return l10n.tr('lifebuddy_slot_accent');
  }
}

String decorItemName(DecorItem item, AppLocalizations l10n) {
  final key = 'lifebuddy_decor_${item.id}_name';
  final localized = l10n.tr(key);
  return localized == key ? item.name : localized;
}

String decorItemDescription(DecorItem item, AppLocalizations l10n) {
  final key = 'lifebuddy_decor_${item.id}_description';
  final localized = l10n.tr(key);
  return localized == key ? item.description : localized;
}
