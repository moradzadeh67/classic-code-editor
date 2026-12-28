import 'package:material_ui/material_ui.dart';

/// The side of the frame whose stroke runs on past a corner.
enum Overrun {
  topRightAlong,
  topRightUp,
  topLeftAlong,
  bottomRightDown,
  bottomLeftAlong,
  bottomLeftDown,
}

/// Which corners of which bottom tab were drawn a little too far. Only six in
/// all, so that it looks done by hand rather than patterned.
const Map<String, List<(Overrun, double)>> kTabOverruns = {
  'Console': [(Overrun.topRightAlong, 8)],
  'Diagnostics': [(Overrun.bottomRightDown, 4)],
  'Terminal': [(Overrun.bottomLeftAlong, 5.5)],
  'Watch': [(Overrun.topLeftAlong, 5)],
  'Source Control': [(Overrun.topRightUp, 4), (Overrun.bottomLeftDown, 4)],
};

/// Continues some lines of a button's frame past their corners.
class SketchCornersPainter extends CustomPainter {
  const SketchCornersPainter({
    required this.overruns,
    required this.ink,
    required this.width,
    required this.shadow,
    required this.inset,
  });

  final List<(Overrun, double)> overruns;
  final Color ink;
  final double width;

  /// Room the button keeps at its right and bottom for its shadow.
  final double shadow;

  /// Margin around the button's box.
  final EdgeInsets inset;

  @override
  void paint(Canvas canvas, Size size) {
    final box = inset.deflateRect(Offset.zero & size);
    final line = Rect.fromLTRB(
      box.left,
      box.top,
      box.right - shadow,
      box.bottom - shadow,
    ).deflate(width / 2);
    final pen = Paint()
      ..color = ink
      ..strokeWidth = width * 0.85
      ..strokeCap = StrokeCap.round;
    for (final (side, length) in overruns) {
      // A touch off the straight line, as a hand would leave it.
      final drift = length * 0.09;
      final (from, to) = switch (side) {
        Overrun.topRightAlong => (
          line.topRight,
          line.topRight + Offset(length, -drift),
        ),
        Overrun.topRightUp => (
          line.topRight,
          line.topRight + Offset(drift, -length),
        ),
        Overrun.topLeftAlong => (
          line.topLeft,
          line.topLeft + Offset(-length, drift),
        ),
        Overrun.bottomRightDown => (
          line.bottomRight,
          line.bottomRight + Offset(drift, length),
        ),
        Overrun.bottomLeftAlong => (
          line.bottomLeft,
          line.bottomLeft + Offset(-length, drift),
        ),
        Overrun.bottomLeftDown => (
          line.bottomLeft,
          line.bottomLeft + Offset(-drift, length),
        ),
      };
      canvas.drawLine(from, to, pen);
    }
  }

  @override
  bool shouldRepaint(SketchCornersPainter old) =>
      old.overruns != overruns ||
      old.ink != ink ||
      old.width != width ||
      old.shadow != shadow ||
      old.inset != inset;
}
