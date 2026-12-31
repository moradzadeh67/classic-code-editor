import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'notebook_paper.dart';
import 'pattern_tiles.dart';

/// What a theme prints on the paper behind text.
///
/// [CanvasPattern.ruled] is a school notebook: a header closed by a red line,
/// one line under every row and a double ballpoint margin line.
enum CanvasPattern { none, grid, dots, slants, dashes, ruled }

/// Height of the narrow header above the first row of a [CanvasPattern.ruled]
/// editor, between the tabs and the header line. The header does not scroll.
const double kRuledHeaderHeight = 7;

/// Distance between two dots of [CanvasPattern.dots].
const double kDotSpacing = 14;

/// Side of one square of [CanvasPattern.grid] for a line of code of
/// [lineHeight]: 30% smaller than the line, in whole pixels so that every line
/// of the grid stays equally sharp.
double gridCell(double lineHeight) => (lineHeight * 0.7).roundToDouble();

/// How much smaller than drawn the tiles of [CanvasPattern.slants] and
/// [CanvasPattern.dashes] are printed.
const double _tileScale = 1 / 3;

/// Draws a [CanvasPattern] that scrolls along with the text on it.
class CanvasPatternPainter extends CustomPainter {
  CanvasPatternPainter({
    required this.pattern,
    required this.color,
    required this.cell,
    this.origin = Offset.zero,
    this.scroll,
    this.marginX,
    this.marginColor,
    this.headerColor,
    this.headerHaloColor,
    this.paperColor,
    this.drop = 0,
  }) : super(repaint: scroll);

  final CanvasPattern pattern;
  final Color color;

  /// Distance between two lines or dots.
  final double cell;

  /// Where the first line or dot lies while nothing is scrolled.
  final Offset origin;
  final ScrollController? scroll;

  /// Where the left of the two margin lines of [CanvasPattern.ruled] stands.
  final double? marginX;
  final Color? marginColor;

  /// The line under the header of [CanvasPattern.ruled], which stands just
  /// above [origin], and the tint along its upper edge.
  final Color? headerColor;
  final Color? headerHaloColor;

  /// The sheet's own color; given, the printed lines look worn.
  final Color? paperColor;

  /// How far the horizontal lines of [CanvasPattern.ruled], the header line
  /// included, are printed below the row edges.
  final double drop;

  @override
  void paint(Canvas canvas, Size size) {
    if (pattern == CanvasPattern.none || cell < 2 || size.isEmpty) return;
    final controller = scroll;
    final scrolled = controller != null && controller.hasClients
        ? controller.offset
        : 0.0;
    if (pattern == CanvasPattern.ruled) {
      _paintRuled(canvas, size, scrolled);
      return;
    }
    if (pattern == CanvasPattern.slants || pattern == CanvasPattern.dashes) {
      _paintTiles(
        canvas,
        size,
        pattern == CanvasPattern.slants ? kSlantSegments : kDashSegments,
        scrolled,
      );
      return;
    }
    final left = origin.dx % cell;
    final top = (origin.dy - scrolled) % cell;
    final paint = Paint()..color = color;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (pattern == CanvasPattern.grid) {
      for (var x = left; x < size.width; x += cell) {
        canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height), paint);
      }
      for (var y = top; y < size.height; y += cell) {
        canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), paint);
      }
    } else {
      final points = <double>[
        for (var y = top; y < size.height; y += cell)
          for (var x = left; x < size.width; x += cell) ...[x, y],
      ];
      canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.fromList(points),
        paint
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();
  }

  /// A line along the bottom of every row of height [cell], counted from
  /// [origin], so row `n` keeps its own line while the text scrolls. The header
  /// above [origin] and its line stay where they are.
  void _paintRuled(Canvas canvas, Size size, double scrolled) {
    final top = origin.dy - scrolled;
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(0, origin.dy + 1 + drop, size.width, size.height),
    );
    for (var row = math.max(1, (-top / cell).floor()); ; row++) {
      final y = top + row * cell - 0.5 + drop;
      if (y > size.height) break;
      paintRuleStroke(
        canvas,
        Offset(0, y),
        Offset(size.width, y),
        color,
        1,
        row,
      );
    }
    canvas.restore();

    final header = headerColor;
    if (header != null) {
      final y = origin.dy - 1 + drop;
      paintHeaderRule(
        canvas,
        Offset(0, y),
        Offset(size.width, y),
        header,
        headerHaloColor,
      );
    }

    final x = marginX;
    final ink = marginColor;
    if (x != null && ink != null) {
      for (final (dx, seed) in const [(0.0, 41), (3.5, 77)]) {
        paintRuleStroke(
          canvas,
          Offset(x + dx, 0),
          Offset(x + dx, size.height),
          ink,
          1.2,
          seed,
        );
      }
    }

    final paper = paperColor;
    if (paper != null) paintPaperWear(canvas, size, paper);
    canvas.restore();
  }

  /// Repeats [segments] over [size]. One tile beyond every edge is drawn too,
  /// because a line may cross the border of its tile.
  void _paintTiles(
    Canvas canvas,
    Size size,
    List<double> segments,
    double scrolled,
  ) {
    final paint = Paint()..color = color;
    const tile = kPatternTile * _tileScale;
    final top = -(scrolled % tile) - tile;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var y = top; y < size.height + tile; y += tile) {
      for (var x = -tile; x < size.width + tile; x += tile) {
        for (var i = 0; i < segments.length; i += 5) {
          canvas.drawLine(
            Offset(x, y) + Offset(segments[i], segments[i + 1]) * _tileScale,
            Offset(x, y) +
                Offset(segments[i + 2], segments[i + 3]) * _tileScale,
            // Thinned less than it is shortened, so it stays visible.
            paint..strokeWidth = segments[i + 4] * 0.6,
          );
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CanvasPatternPainter oldDelegate) =>
      oldDelegate.pattern != pattern ||
      oldDelegate.color != color ||
      oldDelegate.cell != cell ||
      oldDelegate.origin != origin ||
      oldDelegate.scroll != scroll ||
      oldDelegate.marginX != marginX ||
      oldDelegate.marginColor != marginColor ||
      oldDelegate.headerColor != headerColor ||
      oldDelegate.headerHaloColor != headerHaloColor ||
      oldDelegate.paperColor != paperColor ||
      oldDelegate.drop != drop;
}

/// A sheet of paper in [color] with a faint grain. Every dark speck has a light
/// one at its upper left, so the surface looks rough instead of dirty.
///
/// The grain is one small tile, made once and repeated, so a full window costs
/// a single rectangle.
class PaperPainter extends CustomPainter {
  const PaperPainter(this.color);

  final Color color;

  static const int _side = 180;
  static ui.Image? _tile;

  static ui.Image _grain() {
    final cached = _tile;
    if (cached != null) return cached;
    final random = math.Random(7);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    // Many pale specks, and fewer and fewer dark ones.
    for (final (count, alpha) in const [
      (3600, 0.04),
      (3600, 0.065),
      (3200, 0.1),
      (950, 0.25),
    ]) {
      final points = <double>[
        for (var i = 0; i < count; i++) ...[
          random.nextInt(_side) + 0.5,
          random.nextInt(_side) + 0.5,
        ],
      ];
      canvas.save();
      canvas.translate(-1, -1);
      canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.fromList(points),
        Paint()
          ..color = const Color(0xFFFFFFFF)
              .withValues(alpha: math.min(alpha * 4, 0.4))
          ..strokeWidth = 1,
      );
      canvas.restore();
      canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.fromList(points),
        Paint()
          ..color = const Color(0xFF2B2418).withValues(alpha: alpha)
          ..strokeWidth = 1,
      );
    }
    // A few flecks large enough to be seen one by one, as in recycled paper.
    for (var i = 0; i < 55; i++) {
      canvas.drawCircle(
        Offset(
          2 + random.nextDouble() * (_side - 4),
          2 + random.nextDouble() * (_side - 4),
        ),
        0.5 + random.nextDouble() * 0.6,
        Paint()
          ..color =
              (i.isEven ? const Color(0xFF2B2418) : const Color(0xFF1F4D32))
                  .withValues(alpha: 0.4),
      );
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(_side, _side);
    picture.dispose();
    return _tile = image;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRect(box, Paint()..color = color);
    canvas.drawRect(
      box,
      Paint()
        ..shader = ImageShader(
          _grain(),
          TileMode.repeated,
          TileMode.repeated,
          Matrix4.identity().storage,
        ),
    );
  }

  @override
  bool shouldRepaint(PaperPainter oldDelegate) => oldDelegate.color != color;
}

/// One unbroken stroke of even strength that strays from straight by less
/// than half a pixel, in slow waves. The same [seed] gives the same waves.
void paintRuleStroke(
  Canvas canvas,
  Offset from,
  Offset to,
  Color color,
  double width,
  int seed,
) {
  final run = to - from;
  final length = run.distance;
  if (length <= 0) return;
  final along = run / length;
  final across = Offset(-along.dy, along.dx);
  final phase = math.Random(seed).nextDouble() * math.pi * 2;
  final path = Path();
  for (var t = 0.0; ; t += 8) {
    final at = math.min(t, length);
    final sway =
        math.sin(at / 97 + phase) * 0.25 + math.sin(at / 31 + phase * 2) * 0.1;
    final point = from + along * at + across * sway;
    if (t == 0) {
      path.moveTo(point.dx, point.dy);
    } else {
      path.lineTo(point.dx, point.dy);
    }
    if (at == length) break;
  }
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = color,
  );
}

/// The red rule under a notebook's header, with its [halo] beside it (above a
/// line drawn left to right, to the right of one drawn downwards).
void paintHeaderRule(
  Canvas canvas,
  Offset from,
  Offset to,
  Color color,
  Color? halo,
) {
  final run = to - from;
  if (run.distance <= 0) return;
  // The same seed, so the tint follows the line exactly.
  if (halo != null) {
    final aside = Offset(run.dy, -run.dx) / run.distance * 1.5;
    paintRuleStroke(canvas, from + aside, to + aside, halo, 1, 0);
  }
  paintRuleStroke(canvas, from, to, color, 2.34, 0);
}
