import 'dart:math' as math;
import 'package:flutter/material.dart';

class ReliabilityRing extends StatelessWidget {
  const ReliabilityRing({super.key, required this.fraction, required this.centerLabel, this.size = 120});
  final double fraction;
  final String centerLabel;
  final double size;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
        // Never wider than the room it gets, so a narrow card shrinks it to a
        // smaller circle instead of squeezing it into an oval.
        final side = math.min(size, constraints.maxWidth);
        return _ring(context, side);
      });

  Widget _ring(BuildContext context, double size) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: size, height: size,
      child: Stack(alignment: Alignment.center, children: [
        CustomPaint(
          size: Size(size, size),
          painter: ReliabilityRingPainter(
            fraction: fraction,
            track: scheme.surfaceContainerHigh,
            fill: scheme.primary,
          ),
        ),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Text(centerLabel, textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 2),
          Text('Reliability', style: Theme.of(context).textTheme.labelSmall),
        ]),
      ]),
    );
  }
}

/// The ring itself: a [track] circle with [fill] drawn over [fraction] of it, from the
/// top, clockwise. Public so a test can read the colours it was given.
class ReliabilityRingPainter extends CustomPainter {
  ReliabilityRingPainter({required this.fraction, required this.track, required this.fill});
  final double fraction;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.083;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final trackPaint = Paint()..color = track..style = PaintingStyle.stroke..strokeWidth = stroke;
    final fillPaint = Paint()..color = fill..style = PaintingStyle.stroke..strokeWidth = stroke..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, trackPaint);
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * fraction, false, fillPaint);
  }

  @override
  bool shouldRepaint(covariant ReliabilityRingPainter oldDelegate) =>
      oldDelegate.fraction != fraction || oldDelegate.track != track || oldDelegate.fill != fill;
}
