import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../retro/theme_frame.dart';

/// Draws the splitters as one framed band colored with a pencil. The
/// strips are found through their keys and joined, so the outline runs
/// unbroken round every junction.
class DrawnDividerPainter extends CustomPainter {
  DrawnDividerPainter({
    required this.host,
    required this.columns,
    required this.row,
    required this.fill,
    required this.ink,
    required this.inkWidth,
    required this.jitter,
  });

  /// The [CustomPaint] that uses this painter.
  final GlobalKey host;

  /// The vertical splitters, and the horizontal one they run down into. Only
  /// those on screen: one that is leaving the tree cannot be asked where it is.
  final List<GlobalKey> columns;
  final GlobalKey? row;
  final Color fill;
  final Color ink;

  /// The theme's own line width and unsteadiness, so that the band is drawn
  /// like its other frames.
  final double inkWidth;
  final double jitter;

  @override
  void paint(Canvas canvas, Size size) {
    final root = host.currentContext?.findRenderObject();
    if (root == null) return;
    Rect? rectOf(GlobalKey key) {
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return null;
      return box.localToGlobal(Offset.zero, ancestor: root) & box.size;
    }

    // Centered in the space seen: the panels above cast their shadow into the
    // gap, and the tabs below stand a little clear of it.
    final across = (row == null ? null : rectOf(row!))?.shift(
      const Offset(0, 2),
    );
    final strips = <Rect>[?across];
    for (final key in columns) {
      final strip = rectOf(key);
      if (strip == null) continue;
      strips.add(
        across == null
            ? strip
            : Rect.fromLTRB(strip.left, strip.top, strip.right, across.bottom),
      );
    }
    if (strips.isEmpty) return;

    // Half a pixel off each side keeps the band slim under its thicker line.
    Rect slim(Rect strip) => strip.width < strip.height
        ? Rect.fromLTRB(
            strip.left + 0.5,
            strip.top,
            strip.right - 0.5,
            strip.bottom,
          )
        : Rect.fromLTRB(
            strip.left,
            strip.top + 0.5,
            strip.right,
            strip.bottom - 0.5,
          );
    var shape = Path()..addRect(slim(strips.first));
    for (final strip in strips.skip(1)) {
      shape = Path.combine(
        PathOperation.union,
        shape,
        Path()..addRect(slim(strip)),
      );
    }

    canvas.save();
    canvas.clipPath(shape);
    for (final strip in strips) {
      if (strip.width >= strip.height) {
        paintCrayon(canvas, strip, fill);
        continue;
      }
      // The pencil works along the strip, so an upright one is turned.
      canvas.save();
      canvas.translate(strip.right, strip.top);
      canvas.rotate(math.pi / 2);
      paintCrayon(canvas, Offset.zero & strip.size.flipped, fill);
      canvas.restore();
    }
    canvas.restore();

    canvas.drawPath(
      _byHand(shape),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = ink
        ..strokeWidth = inkWidth,
    );
  }

  /// [shape] redrawn with the theme's slight unsteadiness, corners kept, the
  /// same on every repaint.
  Path _byHand(Path shape) {
    final random = math.Random(5);
    final result = Path();
    for (final metric in shape.computeMetrics()) {
      var heading = metric.getTangentForOffset(0)!.vector;
      var since = 0;
      for (var at = 0.0; at < metric.length; at++) {
        final tangent = metric.getTangentForOffset(at)!;
        final corner = (tangent.vector - heading).distance > 0.5;
        heading = tangent.vector;
        if (at > 0 && !corner && ++since < 8) continue;
        since = 0;
        final off = corner ? 0.0 : (random.nextDouble() * 2 - 1) * jitter;
        final point =
            tangent.position +
            Offset(-tangent.vector.dy, tangent.vector.dx) * off;
        at == 0
            ? result.moveTo(point.dx, point.dy)
            : result.lineTo(point.dx, point.dy);
      }
      result.close();
    }
    return result;
  }

  // The strips move with a drag, so every build repaints.
  @override
  bool shouldRepaint(DrawnDividerPainter oldDelegate) => true;
}

/// Draws the splitters as the stitched spine of a leather notebook: a narrow
/// strip with a dashed thread down its middle and a brass rivet at each end.
class StitchedDividerPainter extends CustomPainter {
  StitchedDividerPainter({
    required this.host,
    required this.columns,
    required this.row,
    required this.leather,
    required this.thread,
    required this.brass,
  });

  /// The [CustomPaint] that uses this painter.
  final GlobalKey host;

  /// The vertical splitters, and the horizontal one they run down into. Only
  /// those on screen: one that is leaving the tree cannot be asked where it is.
  final List<GlobalKey> columns;
  final GlobalKey? row;
  final Color leather;
  final Color thread;
  final Color brass;

  /// Breadth of a strip, a little more than the splitter that takes the drag.
  static const double _breadth = 8;
  static const double _stitch = 7;
  static const double _gap = 5;
  static const double _rivet = 3.5;

  @override
  void paint(Canvas canvas, Size size) {
    final root = host.currentContext?.findRenderObject();
    if (root == null) return;
    Rect? rectOf(GlobalKey key) {
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return null;
      return box.localToGlobal(Offset.zero, ancestor: root) & box.size;
    }

    // Centered in the space seen: the panels cast their shadow into the gap.
    final across = (row == null ? null : rectOf(row!))?.shift(
      const Offset(0, 1),
    );
    final junctions = <Offset>[];
    for (final key in columns) {
      final strip = rectOf(key);
      if (strip == null) continue;
      final x = strip.center.dx + 1;
      // Down to the middle of the row's strip, which is painted over it.
      final bottom = across?.center.dy ?? strip.bottom;
      _spine(canvas, Offset(x, strip.top), Offset(x, bottom));
      if (across != null) junctions.add(Offset(x, bottom));
    }
    if (across != null) {
      _spine(canvas, across.centerLeft, across.centerRight);
    }
    // Last, so each sits whole on top of both strips.
    for (final junction in junctions) {
      _drawRivet(canvas, junction);
    }
  }

  void _spine(Canvas canvas, Offset from, Offset to) {
    final length = (to - from).distance;
    if (length <= 4 * _rivet) return;
    final along = (to - from) / length;
    final side = Offset(-along.dy, along.dx) * (_breadth / 2);
    final band = Rect.fromPoints(from + side, to - side);
    canvas.drawRect(band, Paint()..color = leather);
    canvas.drawRect(
      band,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = brass,
    );

    final stitch = Paint()
      ..color = thread
      ..strokeWidth = 2;
    const margin = 2 * _rivet + _gap;
    for (var at = margin; at < length - margin; at += _stitch + _gap) {
      canvas.drawLine(
        from + along * at,
        from + along * math.min(at + _stitch, length - margin),
        stitch,
      );
    }

    _drawRivet(canvas, from + along * _rivet);
    // A strip that runs into the row gets its rivet at the junction instead.
    if (from.dy == to.dy || row?.currentContext == null) {
      _drawRivet(canvas, to - along * _rivet);
    }
  }

  void _drawRivet(Canvas canvas, Offset centre) {
    canvas.drawCircle(centre, _rivet, Paint()..color = brass);
    canvas.drawCircle(centre, 1.2, Paint()..color = leather);
  }

  // The strips move with a drag, so every build repaints.
  @override
  bool shouldRepaint(StitchedDividerPainter oldDelegate) => true;
}
