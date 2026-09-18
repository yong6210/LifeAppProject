import 'package:intl/intl.dart';

import 'package:life_app/features/journal/journal_entry.dart';
import 'package:life_app/services/journal/journal_mood_codec.dart';

typedef JournalTranslate = String Function(String key,
    [Map<String, String>? params]);

class LifeBuddyComment {
  const LifeBuddyComment({required this.ruleId, required this.message});

  final String ruleId;
  final String message;
}

class LifeBuddyCommentEngine {
  const LifeBuddyCommentEngine();

  LifeBuddyComment? generate(
    List<JournalEntry> entries, {
    JournalTranslate? tr,
  }) {
    if (entries.isEmpty) {
      return _comment(
        ruleId: 'comment_empty',
        key: 'journal_buddy_comment_empty',
        tr: tr,
      );
    }

    final sorted = [...entries]..sort((a, b) => b.date.compareTo(a.date));
    final latest = sorted.first;
    final recent = sorted.take(3).toList();
    final mood = JournalMoodCodec.normalize(latest.mood);
    final notes = latest.notes?.toLowerCase().trim() ?? '';

    LifeBuddyComment? match;

    if (sorted.length == 1) {
      return _comment(
        ruleId: 'rule_32_first_entry',
        key: 'journal_buddy_comment_first_entry',
        tr: tr,
      );
    }

    final hasThreePositive = recent.length >= 3 &&
        _allSatisfy(recent, (entry) => JournalMoodCodec.isPositive(entry.mood));
    final hasThreeNegative = recent.length >= 3 &&
        _allSatisfy(recent, (entry) => JournalMoodCodec.isNegative(entry.mood));

    if (hasThreePositive) {
      match = _comment(
        ruleId: 'rule_6_three_positive',
        key: 'journal_buddy_comment_three_positive',
        tr: tr,
      );
    } else if (hasThreeNegative) {
      match = _comment(
        ruleId: 'rule_39_three_negative',
        key: 'journal_buddy_comment_three_negative',
        tr: tr,
      );
    }

    if (match != null) {
      return match;
    }

    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final latestDate = DateFormat('yyyy-MM-dd').format(latest.date);
    final isToday = today == latestDate;

    if (_containsAny(notes, ['야근', '야간', 'overtime'])) {
      return _comment(
        ruleId: 'rule_25_overtime',
        key: 'journal_buddy_comment_overtime',
        tr: tr,
      );
    }

    if (_containsAny(notes, ['혼자', '외롭', 'lonely'])) {
      return _comment(
        ruleId: 'rule_26_lonely',
        key: 'journal_buddy_comment_lonely',
        tr: tr,
      );
    }

    if (_containsAny(notes, ['시험', '면접', '면접준비', 'interview', 'exam'])) {
      return _comment(
        ruleId: 'rule_27_exam',
        key: 'journal_buddy_comment_exam',
        tr: tr,
      );
    }

    if (_containsAny(notes, ['시간 부족', '상황이 바빠', '시간없', 'time shortage'])) {
      return _comment(
        ruleId: 'rule_35_time_short',
        key: 'journal_buddy_comment_time_short',
        tr: tr,
      );
    }

    if (_containsAny(notes, ['감사', '고마워', 'thank'])) {
      return _comment(
        ruleId: 'rule_24_gratitude',
        key: 'journal_buddy_comment_gratitude',
        tr: tr,
      );
    }

    if (notes.length >= 80 && mood == JournalMoodCodec.drained) {
      return _comment(
        ruleId: 'rule_14_long_entry',
        key: 'journal_buddy_comment_long_entry',
        tr: tr,
      );
    }

    if (mood == JournalMoodCodec.drained) {
      return _comment(
        ruleId: 'rule_10_no_workout',
        key: 'journal_buddy_comment_no_workout',
        tr: tr,
      );
    }

    if (mood == JournalMoodCodec.tired) {
      return _comment(
        ruleId: 'rule_9_focus_failed',
        key: 'journal_buddy_comment_focus_failed',
        tr: tr,
      );
    }

    if (mood == JournalMoodCodec.worried) {
      return _comment(
        ruleId: 'rule_11_sleep_missed',
        key: 'journal_buddy_comment_sleep_missed',
        tr: tr,
      );
    }

    if (JournalMoodCodec.isPositive(mood)) {
      return _comment(
        ruleId: 'rule_5_short_positive',
        key: 'journal_buddy_comment_short_positive',
        tr: tr,
      );
    }

    if (!isToday) {
      return _comment(
        ruleId: 'rule_31_no_entry_today',
        key: 'journal_buddy_comment_no_entry_today',
        tr: tr,
      );
    }

    return _comment(
      ruleId: 'comment_fallback',
      key: 'journal_buddy_comment_fallback',
      tr: tr,
    );
  }

  LifeBuddyComment _comment({
    required String ruleId,
    required String key,
    JournalTranslate? tr,
  }) {
    return LifeBuddyComment(ruleId: ruleId, message: tr?.call(key) ?? key);
  }

  bool _containsAny(String source, Iterable<String> needles) {
    for (final needle in needles) {
      if (needle.isEmpty) continue;
      if (source.contains(needle.toLowerCase())) {
        return true;
      }
    }
    return false;
  }

  bool _allSatisfy(
    List<JournalEntry> entries,
    bool Function(JournalEntry entry) test,
  ) {
    if (entries.isEmpty) return false;
    for (final entry in entries) {
      if (!test(entry)) return false;
    }
    return true;
  }
}
