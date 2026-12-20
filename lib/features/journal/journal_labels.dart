import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/l10n/app_localizations.dart';

/// Mood shown in the current language. Free text from older entries or
/// backups is shown as written.
String moodLabel(AppLocalizations l10n, String mood) {
  final kind = JournalMood.parse(mood);
  return kind == null ? mood.trim() : l10n.tr(kind.labelKey);
}

/// Emoji for a saved mood, or a neutral face for free text.
String moodEmoji(String mood) => JournalMood.parse(mood)?.emoji ?? '🙂';

/// Energy level in the current language, or the saved text.
String energyLabel(AppLocalizations l10n, String energy) {
  final kind = JournalEnergy.parse(energy);
  return kind == null ? energy.trim() : l10n.tr(kind.labelKey);
}

/// "7" or "6.5", without a trailing ".0".
String hoursText(double value) => value == value.roundToDouble()
    ? '${value.round()}'
    : value.toStringAsFixed(1);
