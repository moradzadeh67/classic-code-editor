import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A loose notebook page punched on its left side: the empty holes, with the
/// desk showing through them, and the red margin line.
class SpiralBindingPainter extends CustomPainter {
  const SpiralBindingPainter({
    required this.paper,
    required this.desk,
    required this.ink,
    required this.margin,
  });

  final Color paper;
  final Color desk;
  final Color ink;
  final Color margin;

  /// Distance between two holes.
  static const double _pitch = 30;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final page = Offset.zero & size;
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
    final line = Path()..moveTo(29, 0);
    for (var y = 18.0; y < size.height + 18; y += 18) {
      line.lineTo(29 + random.nextDouble() - 0.5, y);
    }
    canvas.drawPath(line, _pen(margin, 1.3));

    for (var y = 20.0; y < size.height - 18; y += _pitch) {
      _paintHole(canvas, Offset(15, y + 9));
    }
    canvas.restore();
  }

  /// A punched hole: the desk seen through the sheet, in the shade of the
  /// paper's upper edge, with light caught on the lower one.
  void _paintHole(Canvas canvas, Offset centre) {
    const radius = 7.5;
    final hole = Rect.fromCircle(center: centre, radius: radius);
    canvas.drawCircle(centre, radius, Paint()..color = desk);
    canvas.save();
    canvas.clipPath(Path()..addOval(hole));
    // What the shifted circle leaves uncovered is the shadow.
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(hole),
        Path()..addOval(hole.shift(const Offset(2.2, 3))),
      ),
      Paint()..color = ink.withValues(alpha: 0.55),
    );
    canvas.restore();
    canvas.drawCircle(centre, radius, _pen(ink.withValues(alpha: 0.6), 0.9));
    canvas.drawArc(
      hole.inflate(1),
      0,
      math.pi / 2 + 0.4,
      false,
      _pen(const Color(0xFFFFFFFF), 1.1),
    );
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
    // While a list is being rebuilt the old one stays attached until the end
    // of the frame, and `offset` asserts on two; the newest one is on screen.
    final offset = scroll.hasClients ? scroll.positions.last.pixels : 0.0;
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
