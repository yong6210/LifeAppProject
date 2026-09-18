import 'package:flutter/material.dart';

/// Global design tokens for consistent UI quality.
///
/// Brand colors are locked to two hex codes from a Coolors palette:
/// https://coolors.co/ee6c4d-3d5a80-98c1d9-e0fbfc-293241
///
/// - Primary accent: #3D5A80
/// - Secondary support: #98C1D9
///
/// All other colors should stay in neutral black/white/gray families.
class DesignPalette {
  static const primary = Color(0xFF3D5A80);
  static const secondary = Color(0xFF98C1D9);
}

class DesignNeutral {
  static const backgroundLight = Color(0xFFF5F6F8);
  static const backgroundDark = Color(0xFF0F172A);

  static const textPrimaryLight = Color(0xFF111827);
  static const textSecondaryLight = Color(0xFF6B7280);

  static const textPrimaryDark = Colors.white;
  static const textSecondaryDark = Color(0xFF9CA3AF);

  static const outlineLight = Color(0xFFD1D5DB);
  static const outlineDark = Color(0xFF374151);
}

class DesignRadius {
  static const small = 12.0;
  static const medium = 16.0;
  static const large = 24.0;
  static const xLarge = 28.0;
}

class DesignSpacing {
  static const xSmall = 8.0;
  static const small = 12.0;
  static const medium = 16.0;
  static const large = 20.0;
  static const xLarge = 24.0;
  static const xxLarge = 32.0;

  static const screenPadding = EdgeInsets.fromLTRB(20, 12, 20, 32);
}
