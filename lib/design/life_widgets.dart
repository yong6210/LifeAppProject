import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:life_app/design/life_tokens.dart';
import 'package:life_app/l10n/app_localizations.dart';

/// Large screen title with a small line above it, as on every tab.
class LifeScreenHeader extends StatelessWidget {
  const LifeScreenHeader({
    super.key,
    required this.title,
    this.overline,
    this.trailing,
  });

  final String title;
  final String? overline;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: LifeSpace.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (overline != null)
                  Text(
                    overline!,
                    style: TextStyle(
                      color: c.mute,
                      fontSize: LifeText.label,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                const SizedBox(height: 2),
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: LifeText.title,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: LifeSpace.md),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Small grey label above a group of rows, with an optional icon.
class LifeSectionLabel extends StatelessWidget {
  const LifeSectionLabel(this.text, {super.key, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, LifeSpace.xl, 4, LifeSpace.sm),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: c.mute),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Semantics(
              header: true,
              child: Text(
                text,
                style: TextStyle(
                  color: c.mute,
                  fontSize: LifeText.label,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded card. Children are separated by hairlines when [divided].
class LifeCard extends StatelessWidget {
  const LifeCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(LifeSpace.lg),
    this.color,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    final radius = BorderRadius.circular(LifeRadius.card);
    return Material(
      color: color ?? c.card,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// A card that stacks rows with a hairline between them.
class LifeList extends StatelessWidget {
  const LifeList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Material(
      color: c.card,
      borderRadius: BorderRadius.circular(LifeRadius.card),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: c.line),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// One row of a settings group: label, optional hint, value or control.
class LifeSettingsRow extends StatelessWidget {
  const LifeSettingsRow({
    super.key,
    required this.label,
    this.hint,
    this.value,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.showChevron = false,
  });

  final String label;
  final String? hint;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: LifeText.body,
                        color: destructive ? c.danger : c.ink,
                      ),
                    ),
                    if (hint != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          hint!,
                          style: TextStyle(
                            fontSize: LifeText.caption,
                            color: c.mute,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: LifeSpace.md),
                Text(
                  value!,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: LifeText.label, color: c.mute),
                ),
              ],
              if (trailing != null) ...[
                const SizedBox(width: LifeSpace.md),
                trailing!,
              ],
              if (showChevron) ...[
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, color: c.mute, size: 20),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The round check button used for routines and to-dos. The tap area is
/// 48 by 48 even though the circle is smaller.
class LifeCheckButton extends StatelessWidget {
  const LifeCheckButton({
    super.key,
    required this.checked,
    required this.onChanged,
    required this.semanticLabel,
  });

  final bool checked;
  final ValueChanged<bool> onChanged;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return Semantics(
      container: true,
      button: true,
      toggled: checked,
      label: semanticLabel,
      excludeSemantics: true,
      child: InkResponse(
        onTap: () => onChanged(!checked),
        radius: 24,
        child: SizedBox(
          width: kLifeTapTarget,
          height: kLifeTapTarget,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: checked ? c.primary : Colors.transparent,
                border: Border.all(
                  color: checked ? c.primary : c.line,
                  width: 2,
                ),
              ),
              child: checked
                  ? Icon(Icons.check_rounded, size: 17, color: c.onPrimary)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Ring that fills as today's routines are checked, with "2/6" inside.
class LifeProgressRing extends StatelessWidget {
  const LifeProgressRing({
    super.key,
    required this.done,
    required this.total,
    this.size = 64,
  });

  final int done;
  final int total;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    final l10n = context.l10n;
    final progress = total == 0 ? 0.0 : done / total;
    return Semantics(
      container: true,
      label: l10n.tr('life_today_ring_semantics', {
        'done': '$done',
        'total': '$total',
      }),
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: progress),
          duration: const Duration(milliseconds: 300),
          builder: (context, value, _) => CustomPaint(
            painter: _RingPainter(
              progress: value,
              track: c.faint,
              fill: c.primary,
            ),
            child: Center(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$done',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                    TextSpan(
                      text: '/$total',
                      style: TextStyle(
                        fontSize: LifeText.caption,
                        fontWeight: FontWeight.w500,
                        color: c.mute,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.track,
    required this.fill,
  });

  final double progress;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 7.0;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2 + 1);
    final base = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(arcRect, 0, math.pi * 2, false, base);
    if (progress <= 0) return;
    final paint = Paint()
      ..color = fill
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0, 1),
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.track != track || old.fill != fill;
}

/// Full-width primary and secondary buttons side by side.
class LifeButtonRow extends StatelessWidget {
  const LifeButtonRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: LifeSpace.sm),
          Expanded(child: children[i]),
        ],
      ],
    );
  }
}

/// Grey secondary button that matches the primary [FilledButton].
class LifeSecondaryButton extends StatelessWidget {
  const LifeSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = LifeColors.of(context);
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: c.faint,
        foregroundColor: c.ink,
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}

/// Shows a short message at the bottom of the screen.
void showLifeToast(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: Duration(seconds: onAction == null ? 2 : 4),
        action: actionLabel == null || onAction == null
            ? null
            : SnackBarAction(
                label: actionLabel,
                textColor: LifeColors.dark.primary,
                onPressed: onAction,
              ),
      ),
    );
}
