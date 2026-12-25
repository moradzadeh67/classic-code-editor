import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Pencil shading: short slanted strokes, dense and darker at the edges and
/// fading out toward the middle.
class PencilShadePainter extends CustomPainter {
  const PencilShadePainter(this.color);

  final Color color;

  /// Distance between two strokes.
  static const double _step = 4;

  /// Opacity of a stroke right at an edge.
  static const double _strength = 0.32;

  /// The band along the border that is pressed harder, and by how much.
  static const double _rim = 9;
  static const double _rimStrength = 0.16;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // How far the shading reaches in from an edge.
    final depth = math.min(size.width, size.height) * 0.45;
    final random = math.Random(11);
    final paint = Paint()
      ..strokeWidth = 0.8
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var y = 0.0; y < size.height + _step; y += _step) {
      for (var x = 0.0; x < size.width + _step; x += _step) {
        final px = x + (random.nextDouble() - 0.5) * _step;
        final py = y + (random.nextDouble() - 0.5) * _step;
        final edge = math.max(
          0.0,
          math.min(
            math.min(px, size.width - px),
            math.min(py, size.height - py),
          ),
        );
        final shade = 1 - edge / depth;
        if (shade <= 0) continue;
        final length = 5 + random.nextDouble() * 5;
        final rim = math.max(0.0, 1 - edge / _rim);
        final pressure = _strength * shade * shade + _rimStrength * rim;
        paint.color = color.withValues(
          alpha: pressure * (0.6 + random.nextDouble() * 0.4),
        );
        canvas.drawLine(
          Offset(px - length / 2, py + length / 2),
          Offset(px + length / 2, py - length / 2),
          paint,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PencilShadePainter oldDelegate) =>
      oldDelegate.color != color;
}
