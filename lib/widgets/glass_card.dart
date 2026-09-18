import 'dart:ui';
import 'package:flutter/material.dart';

/// Glassmorphism card matching Figma design
/// Features backdrop blur and gradient backgrounds
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.margin,
    this.borderRadius = 24,
    this.blurSigma = 0,
    this.backgroundOpacity = 1,
    this.borderOpacity = 0.12,
    this.gradient,
    this.shadowColor,
    this.shadowOpacity = 0.3,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double blurSigma;
  final double backgroundOpacity;
  final double borderOpacity;
  final Gradient? gradient;
  final Color? shadowColor;
  final double shadowOpacity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final baseColor = theme.cardTheme.color ?? scheme.surfaceContainerHighest;

    Widget content = Container(
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: gradient == null
            ? baseColor.withValues(alpha: backgroundOpacity)
            : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: scheme.outline.withValues(
            alpha: isDark ? borderOpacity + 0.08 : borderOpacity,
          ),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: (shadowColor ?? scheme.shadow).withValues(
              alpha: isDark ? shadowOpacity * 0.28 : 0.05,
            ),
            blurRadius: isDark ? 22 : 14,
            offset: Offset(0, isDark ? 10 : 6),
          ),
        ],
      ),
      child: child,
    );

    if (blurSigma > 0) {
      content = ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: content,
        ),
      );
    }

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(borderRadius),
          child: content,
        ),
      );
    }

    return Padding(padding: margin ?? EdgeInsets.zero, child: content);
  }
}

/// Activity progress card with glassmorphism effect
class GlassActivityCard extends StatelessWidget {
  const GlassActivityCard({
    super.key,
    required this.icon,
    required this.title,
    required this.currentValue,
    required this.goalValue,
    required this.unit,
    required this.color,
    this.onTap,
    this.isCompleted = false,
  });

  final IconData icon;
  final String title;
  final int currentValue;
  final int goalValue;
  final String unit;
  final Color color;
  final VoidCallback? onTap;
  final bool isCompleted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final progress = (currentValue / goalValue).clamp(0.0, 1.0);

    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      borderRadius: 20,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [color.withValues(alpha: 0.18), color.withValues(alpha: 0.06)]
            : [color.withValues(alpha: 0.08), color.withValues(alpha: 0.02)],
      ),
      shadowColor: isCompleted ? color : null,
      shadowOpacity: isCompleted ? 0.25 : 0.2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon and arrow
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [color, color.withValues(alpha: 0.8)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.4),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Icon(
                  isCompleted ? Icons.check_circle : icon,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              Icon(
                Icons.arrow_outward,
                size: 16,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.3)
                    : Colors.black.withValues(alpha: 0.3),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Title
          Text(
            title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          // Progress
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                currentValue.toString(),
                style: theme.textTheme.displayMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : theme.colorScheme.onSurface,
                  height: 1,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '/ $goalValue $unit',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.5)
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: isDark
                  ? Colors.white.withValues(alpha: 0.1)
                  : color.withValues(alpha: 0.1),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}
