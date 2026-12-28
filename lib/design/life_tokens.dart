import 'package:flutter/material.dart';

/// Design tokens for the 2026 redesign (오늘 / 루틴 / 기록 / 나).
///
/// Two colors carry meaning: green means done, orange means a streak that
/// is going or a day that was missed. Everything else is neutral.
@immutable
class LifeColors extends ThemeExtension<LifeColors> {
  const LifeColors({
    required this.background,
    required this.card,
    required this.ink,
    required this.mute,
    required this.line,
    required this.primary,
    required this.onPrimary,
    required this.soft,
    required this.streak,
    required this.streakSoft,
    required this.faint,
    required this.danger,
  });

  /// Screen background behind cards.
  final Color background;

  /// Cards, lists, the tab bar and sheets.
  final Color card;

  /// Main text.
  final Color ink;

  /// Secondary text.
  final Color mute;

  /// Hairlines between rows and empty check circles.
  final Color line;

  /// Done, buttons and the current tab.
  final Color primary;

  /// Text and icons on [primary].
  final Color onPrimary;

  /// Light tint of [primary] for highlighted panels.
  final Color soft;

  /// Streaks and missed days.
  final Color streak;

  /// Light tint of [streak].
  final Color streakSoft;

  /// Neutral fill for empty bars, chips and secondary buttons.
  final Color faint;

  /// Destructive actions.
  final Color danger;

  static const light = LifeColors(
    background: Color(0xFFF3F5F4),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF17201C),
    mute: Color(0xFF56645D),
    line: Color(0xFFE1E7E3),
    primary: Color(0xFF127A5A),
    onPrimary: Color(0xFFFFFFFF),
    soft: Color(0xFFE0F3EC),
    streak: Color(0xFFC2410C),
    streakSoft: Color(0xFFFFEEE4),
    faint: Color(0xFFECEFF0),
    danger: Color(0xFFB42318),
  );

  static const dark = LifeColors(
    background: Color(0xFF0D1210),
    card: Color(0xFF171F1B),
    ink: Color(0xFFE6EDE9),
    mute: Color(0xFF9AABA3),
    line: Color(0xFF26312C),
    primary: Color(0xFF5FD3AD),
    onPrimary: Color(0xFF05261C),
    soft: Color(0xFF173A2F),
    streak: Color(0xFFFF9A6B),
    streakSoft: Color(0xFF3B2117),
    faint: Color(0xFF1D2522),
    danger: Color(0xFFFF8B80),
  );

  /// Tokens for the current theme, falling back to [light].
  static LifeColors of(BuildContext context) =>
      Theme.of(context).extension<LifeColors>() ?? light;

  @override
  LifeColors copyWith({
    Color? background,
    Color? card,
    Color? ink,
    Color? mute,
    Color? line,
    Color? primary,
    Color? onPrimary,
    Color? soft,
    Color? streak,
    Color? streakSoft,
    Color? faint,
    Color? danger,
  }) {
    return LifeColors(
      background: background ?? this.background,
      card: card ?? this.card,
      ink: ink ?? this.ink,
      mute: mute ?? this.mute,
      line: line ?? this.line,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      soft: soft ?? this.soft,
      streak: streak ?? this.streak,
      streakSoft: streakSoft ?? this.streakSoft,
      faint: faint ?? this.faint,
      danger: danger ?? this.danger,
    );
  }

  @override
  LifeColors lerp(ThemeExtension<LifeColors>? other, double t) {
    if (other is! LifeColors) return this;
    return LifeColors(
      background: Color.lerp(background, other.background, t)!,
      card: Color.lerp(card, other.card, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      mute: Color.lerp(mute, other.mute, t)!,
      line: Color.lerp(line, other.line, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      soft: Color.lerp(soft, other.soft, t)!,
      streak: Color.lerp(streak, other.streak, t)!,
      streakSoft: Color.lerp(streakSoft, other.streakSoft, t)!,
      faint: Color.lerp(faint, other.faint, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

/// Spacing steps. Screens use only these.
abstract final class LifeSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;

  /// Horizontal padding of a screen.
  static const double screen = 18;
}

/// Corner radii.
abstract final class LifeRadius {
  static const double card = 18;
  static const double button = 14;
  static const double sheet = 24;
  static const double pill = 999;
}

/// Type scale.
abstract final class LifeText {
  static const double title = 30;
  static const double heading = 20;
  static const double body = 16;
  static const double label = 14;
  static const double caption = 13;
  static const double tiny = 12;
}

/// Minimum size of anything the user taps.
const double kLifeTapTarget = 48;
