import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The page of a spiral notebook bound on its left side: a strip of desk, the
/// punched holes with their wire rings, and the red margin line.
class SpiralBindingPainter extends CustomPainter {
  const SpiralBindingPainter({
    required this.paper,
    required this.desk,
    required this.ink,
    required this.wire,
    required this.margin,
  });

  final Color paper;
  final Color desk;
  final Color ink;
  final Color wire;
  final Color margin;

  /// Width of the desk strip the rings wrap around.
  static const double _desk = 9;

  /// Distance between two rings.
  static const double _pitch = 30;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = desk);
    final page = Rect.fromLTRB(_desk, 0, size.width, size.height);
    canvas.drawRect(page, Paint()..color = paper);
    final random = math.Random(8);
    final grain = Paint()..color = ink.withValues(alpha: 0.13);
    for (var i = 0; i < page.width * page.height / 60; i++) {
      canvas.drawCircle(
        Offset(
          page.left + random.nextDouble() * page.width,
          random.nextDouble() * page.height,
        ),
        0.5,
        grain,
      );
    }
    canvas.drawLine(page.topLeft, page.bottomLeft, _pen(ink, 1.3));

    final line = Path()..moveTo(29, 0);
    for (var y = 18.0; y < size.height + 18; y += 18) {
      line.lineTo(29 + random.nextDouble() - 0.5, y);
    }
    canvas.drawPath(line, _pen(margin, 1.3));

    final shade = Color.lerp(wire, ink, 0.35)!;
    for (var y = 20.0; y < size.height - 18; y += _pitch) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(20, y + 9), width: 10, height: 10),
        Paint()..color = ink,
      );
      // The wire comes back from under the page, in shade ...
      final under = Path()
        ..moveTo(3, y + 7)
        ..quadraticBezierTo(2, y + 13, _desk, y + 13);
      canvas.drawPath(under, _pen(ink, 5.4));
      canvas.drawPath(under, _pen(shade, 3));
      // ... and arches over the edge into the hole.
      final ring = Path()
        ..moveTo(20, y + 9)
        ..cubicTo(17, y - 1, 5, y - 3, 3, y + 7);
      canvas.drawPath(
        ring.shift(const Offset(1.5, 3)),
        _pen(ink.withValues(alpha: 0.2), 5),
      );
      canvas.drawPath(ring, _pen(ink, 6.4));
      canvas.drawPath(ring, _pen(wire, 3.8));
      canvas.drawPath(
        ring.shift(const Offset(0, -0.9)),
        _pen(paper.withValues(alpha: 0.8), 0.9),
      );
    }
    canvas.restore();
  }

  Paint _pen(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = width;

  @override
  bool shouldRepaint(SpiralBindingPainter old) =>
      old.paper != paper ||
      old.desk != desk ||
      old.ink != ink ||
      old.wire != wire ||
      old.margin != margin;
}

/// Dashed rules under the rows of a list, moving with its scroll. They stop
/// short of both sides.
class DashedRulesPainter extends CustomPainter {
  DashedRulesPainter({
    required this.color,
    required this.rowHeight,
    required this.scroll,
  }) : super(repaint: scroll);

  final Color color;
  final double rowHeight;
  final ScrollController scroll;

  @override
  void paint(Canvas canvas, Size size) {
    final offset = scroll.hasClients ? scroll.offset : 0.0;
    final pen = Paint()
      ..color = color
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    var y = rowHeight - offset % rowHeight;
    for (; y <= size.height; y += rowHeight) {
      for (var x = 11.0; x < size.width - 10; x += 5) {
        canvas.drawLine(Offset(x, y - 0.5), Offset(x + 2.5, y - 0.5), pen);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(DashedRulesPainter old) =>
      old.color != color || old.rowHeight != rowHeight || old.scroll != scroll;
}
