import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:life_app/design/design_tokens.dart';

/// Life Buddy design system - Inspired by Figma design
/// Mindful Lab Palette with iOS aesthetics
class AppTheme {
  // Surface backgrounds
  static const _surfaceBackgroundLight = DesignNeutral.backgroundLight;
  static const _surfaceBackgroundDark = DesignNeutral.backgroundDark;

  // Muted text colors
  static const _neutralSubtitleLight = DesignNeutral.textSecondaryLight;
  static const _neutralSubtitleDark = DesignNeutral.textSecondaryDark;

  // Locked brand palette (2 colors only).
  static const brandPrimary = DesignPalette.primary;
  static const brandSecondary = DesignPalette.secondary;

  // Backward-compatible aliases for existing feature code.
  static const eucalyptus = brandPrimary;
  static const eucalyptusLight = brandSecondary;
  static const eucalyptusDark = brandPrimary;

  static const teal = brandPrimary;
  static const tealLight = brandSecondary;
  static const tealDark = brandPrimary;

  static const coral = brandPrimary;
  static const coralLight = brandSecondary;
  static const coralDark = brandPrimary;

  static const electricViolet = brandPrimary;
  static const electricVioletLight = brandSecondary;
  static const electricVioletDark = brandPrimary;

  static const lime = brandSecondary;
  static const limeLight = brandSecondary;
  static const limeDark = brandSecondary;

  // Activity-specific colors (for backward compatibility)
  static const accentBlue = brandPrimary;
  static const accentGreen = brandPrimary;
  static const accentPurple = brandPrimary;
  static const accentOrange = brandSecondary;

  static ColorScheme get _fallbackLightScheme => const ColorScheme(
        brightness: Brightness.light,
        primary: brandPrimary,
        onPrimary: Colors.white,
        primaryContainer: brandSecondary,
        onPrimaryContainer: Color(0xFF111827),
        secondary: brandSecondary,
        onSecondary: Color(0xFF111827),
        secondaryContainer: Colors.white,
        onSecondaryContainer: Color(0xFF111827),
        tertiary: brandPrimary,
        onTertiary: Colors.white,
        tertiaryContainer: brandSecondary,
        onTertiaryContainer: Color(0xFF111827),
        error: Color(0xFF4B5563),
        onError: Colors.white,
        errorContainer: Color(0xFFE5E7EB),
        onErrorContainer: Color(0xFF111827),
        surface: Colors.white,
        onSurface: Color(0xFF111827),
        surfaceBright: Colors.white,
        surfaceContainerLowest: _surfaceBackgroundLight,
        surfaceContainerHighest: Color(0xFFE5E7EB),
        onSurfaceVariant: Color(0xFF6B7280),
        outline: Color(0xFFD1D5DB),
        shadow: Colors.black,
        inverseSurface: Color(0xFF111827),
        onInverseSurface: Colors.white,
        inversePrimary: brandSecondary,
        surfaceTint: Colors.transparent,
      );

  static ColorScheme get _fallbackDarkScheme => const ColorScheme(
        brightness: Brightness.dark,
        primary: brandSecondary,
        onPrimary: Color(0xFF0F172A),
        primaryContainer: Color(0xFF1E293B),
        onPrimaryContainer: brandSecondary,
        secondary: brandSecondary,
        onSecondary: Color(0xFF0F172A),
        secondaryContainer: Color(0xFF334155),
        onSecondaryContainer: Colors.white,
        tertiary: brandPrimary,
        onTertiary: Colors.white,
        tertiaryContainer: Color(0xFF1E293B),
        onTertiaryContainer: brandSecondary,
        error: Color(0xFF9CA3AF),
        onError: Color(0xFF111827),
        errorContainer: Color(0xFF1F2937),
        onErrorContainer: Color(0xFFE5E7EB),
        surface: Color(0xFF111827),
        onSurface: Colors.white,
        surfaceDim: Color(0xFF0F172A),
        surfaceContainerLowest: _surfaceBackgroundDark,
        surfaceContainerHighest: Color(0xFF1F2937),
        onSurfaceVariant: Color(0xFF9CA3AF),
        outline: Color(0xFF374151),
        shadow: Colors.black,
        inverseSurface: Color(0xFFF5F6F8),
        onInverseSurface: Color(0xFF111827),
        inversePrimary: brandPrimary,
        surfaceTint: Colors.transparent,
      );

  static ThemeData lightTheme({ColorScheme? dynamicColor}) {
    // Dynamic colors are intentionally ignored to preserve locked brand tokens.
    dynamicColor;
    final scheme = _fallbackLightScheme.copyWith(
      surface: Colors.white,
      surfaceContainerLowest: _surfaceBackgroundLight,
    );

    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      brightness: Brightness.light,
    );

    // iOS Typography system
    final textTheme = base.textTheme
        .apply(
          fontFamily: 'Pretendard',
          displayColor: scheme.onSurface,
          bodyColor: scheme.onSurface,
        )
        .copyWith(
          // iOS Large Title (34px, bold) -> displayLarge
          displayLarge: TextStyle(
            color: scheme.onSurface,
            fontSize: 34,
            fontWeight: FontWeight.w700,
            height: 1.15,
            letterSpacing: 0.34, // 0.01em
          ),
          // iOS Title 1 (28px, bold) -> displayMedium
          displayMedium: TextStyle(
            color: scheme.onSurface,
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1.2,
            letterSpacing: 0,
          ),
          // iOS Title 2 (22px, semibold) -> headlineLarge
          headlineLarge: TextStyle(
            color: scheme.onSurface,
            fontSize: 22,
            fontWeight: FontWeight.w600,
            height: 1.25,
            letterSpacing: 0,
          ),
          // iOS Title 3 (20px, semibold) -> headlineMedium
          headlineMedium: TextStyle(
            color: scheme.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.w600,
            height: 1.3,
            letterSpacing: 0,
          ),
          // iOS Headline (17px, semibold) -> headlineSmall
          headlineSmall: TextStyle(
            color: scheme.onSurface,
            fontSize: 17,
            fontWeight: FontWeight.w600,
            height: 1.35,
            letterSpacing: 0,
          ),
          // iOS Body (17px, regular) -> titleLarge
          titleLarge: TextStyle(
            color: scheme.onSurface,
            fontSize: 17,
            fontWeight: FontWeight.w400,
            height: 1.47,
            letterSpacing: 0,
          ),
          // iOS Callout (16px, regular) -> titleMedium
          titleMedium: TextStyle(
            color: scheme.onSurface,
            fontSize: 16,
            fontWeight: FontWeight.w400,
            height: 1.5,
            letterSpacing: 0,
          ),
          // iOS Subheadline (15px, regular) -> titleSmall
          titleSmall: TextStyle(
            color: scheme.onSurface,
            fontSize: 15,
            fontWeight: FontWeight.w400,
            height: 1.47,
            letterSpacing: 0,
          ),
          // iOS Body (17px, regular) -> bodyLarge
          bodyLarge: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w400,
            height: 1.47,
            letterSpacing: 0,
            color: _neutralSubtitleLight,
          ),
          // iOS Callout (16px, regular) -> bodyMedium
          bodyMedium: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            height: 1.5,
            letterSpacing: 0,
            color: _neutralSubtitleLight,
          ),
          // iOS Footnote (13px, regular) -> bodySmall
          bodySmall: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            height: 1.38,
            letterSpacing: 0,
            color: _neutralSubtitleLight,
          ),
          // iOS Subheadline (15px, regular) -> labelLarge
          labelLarge: TextStyle(
            color: scheme.onSurface,
            fontSize: 15,
            fontWeight: FontWeight.w400,
            height: 1.47,
            letterSpacing: 0,
          ),
          // iOS Caption1 (12px, regular) -> labelMedium
          labelMedium: TextStyle(
            color: scheme.onSurface,
            fontSize: 12,
            fontWeight: FontWeight.w400,
            height: 1.33,
            letterSpacing: 0,
          ),
          // iOS Caption2 (11px, regular) -> labelSmall
          labelSmall: TextStyle(
            color: scheme.onSurface,
            fontSize: 11,
            fontWeight: FontWeight.w400,
            height: 1.27,
            letterSpacing: 0,
          ),
        );

    return base.copyWith(
      scaffoldBackgroundColor: _surfaceBackgroundLight,
      textTheme: textTheme,
      // iOS Card design - minimal shadows, clean borders
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12), // iOS style 12px
          side: BorderSide.none, // No border for iOS cards
        ),
        shadowColor: Colors.black.withValues(alpha: 0.05),
      ),
      appBarTheme: base.appBarTheme.copyWith(
        elevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      // Modern button designs with refined spacing
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size.fromHeight(56),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          textStyle: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.surfaceContainerHighest,
          elevation: 0,
          foregroundColor: scheme.onSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.3)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: textTheme.labelLarge,
        ),
      ),
      // Refined chip design
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: scheme.surfaceContainerHighest,
        selectedColor: scheme.primaryContainer,
        side: BorderSide.none,
        labelStyle: textTheme.labelMedium,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      // Clean list tile design
      listTileTheme: base.listTileTheme.copyWith(
        iconColor: scheme.primary,
        tileColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        titleTextStyle: textTheme.titleMedium,
        subtitleTextStyle: textTheme.bodyMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: base.dialogTheme.copyWith(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      navigationBarTheme: base.navigationBarTheme.copyWith(
        backgroundColor: scheme.surface.withValues(alpha: 0.95),
        indicatorColor: scheme.primaryContainer,
        elevation: 0,
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.primary,
            );
          }
          return textTheme.labelMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          );
        }),
      ),
      switchTheme: base.switchTheme.copyWith(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.primary;
          }
          return scheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.primary.withValues(alpha: 0.3);
          }
          return scheme.surfaceContainerHighest;
        }),
      ),
      dividerTheme: base.dividerTheme.copyWith(
        color: scheme.outline.withValues(alpha: 0.12),
        thickness: 1,
        space: 1,
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }

  static ThemeData darkTheme({ColorScheme? dynamicColor}) {
    // Dynamic colors are intentionally ignored to preserve locked brand tokens.
    dynamicColor;
    final scheme = _fallbackDarkScheme.copyWith(
      surface: _surfaceBackgroundDark,
      surfaceContainerLowest: _surfaceBackgroundDark,
    );

    final base = ThemeData(
      colorScheme: scheme,
      brightness: Brightness.dark,
      useMaterial3: true,
    );

    // iOS Typography system - Dark mode
    final textTheme = base.textTheme
        .apply(
          fontFamily: 'Pretendard',
          displayColor: scheme.onSurface,
          bodyColor: scheme.onSurface,
        )
        .copyWith(
          // iOS Large Title (34px, bold) -> displayLarge
          displayLarge: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w700,
            height: 1.15,
            letterSpacing: 0.34,
            color: Colors.white,
          ),
          // iOS Title 1 (28px, bold) -> displayMedium
          displayMedium: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1.2,
            letterSpacing: 0,
            color: Colors.white,
          ),
          // iOS Title 2 (22px, semibold) -> headlineLarge
          headlineLarge: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            height: 1.25,
            letterSpacing: 0,
            color: Colors.white,
          ),
          // iOS Title 3 (20px, semibold) -> headlineMedium
          headlineMedium: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            height: 1.3,
            letterSpacing: 0,
            color: Colors.white,
          ),
          // iOS Headline (17px, semibold) -> headlineSmall
          headlineSmall: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            height: 1.35,
            letterSpacing: 0,
            color: Colors.white,
          ),
          // iOS Body (17px, regular) -> titleLarge
          titleLarge: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w400,
            height: 1.47,
            letterSpacing: 0,
            color: Colors.white,
          ),
          // iOS Callout (16px, regular) -> titleMedium
          titleMedium: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            height: 1.5,
            letterSpacing: 0,
            color: Colors.white,
          ),
          // iOS Subheadline (15px, regular) -> titleSmall
          titleSmall: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            height: 1.47,
            letterSpacing: 0,
            color: Colors.white,
          ),
          // iOS Body (17px, regular) -> bodyLarge
          bodyLarge: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w400,
            height: 1.47,
            letterSpacing: 0,
            color: _neutralSubtitleDark,
          ),
          // iOS Callout (16px, regular) -> bodyMedium
          bodyMedium: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            height: 1.5,
            letterSpacing: 0,
            color: _neutralSubtitleDark,
          ),
          // iOS Footnote (13px, regular) -> bodySmall
          bodySmall: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            height: 1.38,
            letterSpacing: 0,
            color: _neutralSubtitleDark,
          ),
          // iOS Subheadline (15px, regular) -> labelLarge
          labelLarge: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            height: 1.47,
            letterSpacing: 0,
            color: Colors.white,
          ),
          // iOS Caption1 (12px, regular) -> labelMedium
          labelMedium: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            height: 1.33,
            letterSpacing: 0,
            color: Colors.white,
          ),
          // iOS Caption2 (11px, regular) -> labelSmall
          labelSmall: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w400,
            height: 1.27,
            letterSpacing: 0,
            color: Colors.white,
          ),
        );

    return base.copyWith(
      scaffoldBackgroundColor: _surfaceBackgroundDark,
      textTheme: textTheme,
      // iOS Card design - Dark mode
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12), // iOS style 12px
          side: BorderSide.none, // No border for iOS cards
        ),
        shadowColor: Colors.black.withValues(alpha: 0.2),
      ),
      appBarTheme: base.appBarTheme.copyWith(
        elevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size.fromHeight(56),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          textStyle: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0,
          shadowColor: Colors.transparent,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.surfaceContainerHighest,
          elevation: 0,
          foregroundColor: scheme.onSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.4)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: textTheme.labelLarge,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: scheme.surfaceContainerHighest,
        selectedColor: scheme.primaryContainer,
        side: BorderSide.none,
        labelStyle: textTheme.labelMedium,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      listTileTheme: base.listTileTheme.copyWith(
        iconColor: scheme.primary,
        tileColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        titleTextStyle: textTheme.titleMedium,
        subtitleTextStyle: textTheme.bodyMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: base.dialogTheme.copyWith(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      navigationBarTheme: base.navigationBarTheme.copyWith(
        backgroundColor: scheme.surface.withValues(alpha: 0.95),
        indicatorColor: scheme.primaryContainer,
        elevation: 0,
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.primary,
            );
          }
          return textTheme.labelMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          );
        }),
      ),
      switchTheme: base.switchTheme.copyWith(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.primary;
          }
          return scheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.primary.withValues(alpha: 0.3);
          }
          return scheme.surfaceContainerHighest;
        }),
      ),
      dividerTheme: base.dividerTheme.copyWith(
        color: scheme.outline.withValues(alpha: 0.2),
        thickness: 1,
        space: 1,
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }
}
