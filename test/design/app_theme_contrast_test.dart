import 'package:flutter_test/flutter_test.dart';
import 'package:life_app/design/app_theme.dart';

void main() {
  test('light theme timer, headings and labels have readable surface contrast',
      () {
    final theme = AppTheme.lightTheme();
    final background = theme.scaffoldBackgroundColor.computeLuminance();
    final styles = [
      theme.textTheme.displayLarge,
      theme.textTheme.displayMedium,
      theme.textTheme.headlineLarge,
      theme.textTheme.headlineMedium,
      theme.textTheme.headlineSmall,
      theme.textTheme.titleLarge,
      theme.textTheme.titleMedium,
      theme.textTheme.titleSmall,
      theme.textTheme.labelLarge,
      theme.textTheme.labelMedium,
      theme.textTheme.labelSmall
    ];
    for (final style in styles) {
      expect(style?.color, isNotNull,
          reason: 'No implicit foreground on a light surface');
      final foreground = style!.color!.computeLuminance();
      final ratio = (background + 0.05) / (foreground + 0.05);
      expect(ratio, greaterThanOrEqualTo(4.5));
    }
  });
}
