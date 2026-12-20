import 'package:flutter/material.dart';

import 'package:life_app/features/journal/journal_entry.dart';

/// A mood drawn as a round face: a tinted circle with eyes and a mouth that
/// goes from a frown (awful) to a wide smile (great). Free text that is not
/// one of the five moods gets a neutral grey face.
class MoodFace extends StatelessWidget {
  const MoodFace({super.key, required this.mood, this.size = 32});

  final JournalMood? mood;
  final double size;

  /// Face color for [mood], grey for free text.
  static Color colorOf(JournalMood? mood) =>
      mood == null ? const Color(0xFFA3A3A3) : Color(mood.colorValue);

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _FacePainter(mood ?? JournalMood.okay, colorOf(mood)),
      ),
    );
  }
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.mood, this.color);

  final JournalMood mood;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 24 x 24 grid, like the mockup's icons.
    final k = size.width / 24;
    canvas.scale(k);
    const center = Offset(12, 12);
    canvas.drawCircle(
      center,
      10,
      Paint()..color = color.withValues(alpha: 0.18),
    );
    canvas.drawCircle(
      center,
      10,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    final eye = Paint()..color = color;
    canvas.drawCircle(const Offset(9, 10), 1.2, eye);
    canvas.drawCircle(const Offset(15, 10), 1.2, eye);
    final mouth = Path();
    switch (mood) {
      case JournalMood.awful:
        mouth
          ..moveTo(8, 16.5)
          ..quadraticBezierTo(12, 13, 16, 16.5);
      case JournalMood.bad:
        mouth
          ..moveTo(8.5, 16)
          ..quadraticBezierTo(12, 14.4, 15.5, 16);
      case JournalMood.okay:
        mouth
          ..moveTo(8.5, 15.5)
          ..lineTo(15.5, 15.5);
      case JournalMood.good:
        mouth
          ..moveTo(8.5, 14.5)
          ..quadraticBezierTo(12, 16.5, 15.5, 14.5);
      case JournalMood.great:
        mouth
          ..moveTo(8, 14)
          ..quadraticBezierTo(12, 18.5, 16, 14);
    }
    canvas.drawPath(
      mouth,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.mood != mood || old.color != color;
}
