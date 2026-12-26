import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'notebook_paper.dart';
import 'pattern_tiles.dart';

/// What a theme prints on the paper behind text.
///
/// [CanvasPattern.ruled] is a school notebook: one hand-drawn line under every
/// row and a ballpoint margin line.
enum CanvasPattern { none, grid, dots, slants, dashes, ruled }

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
  }) : super(repaint: scroll);

  final CanvasPattern pattern;
  final Color color;

  /// Distance between two lines or dots.
  final double cell;

  /// Where the first line or dot lies while nothing is scrolled.
  final Offset origin;
  final ScrollController? scroll;

  /// Where the margin line of [CanvasPattern.ruled] stands, if it has one.
  final double? marginX;
  final Color? marginColor;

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
  /// [origin], so row `n` keeps its own line while the text scrolls.
  void _paintRuled(Canvas canvas, Size size, double scrolled) {
    final top = origin.dy - scrolled;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var row = math.max(1, (-top / cell).floor()); ; row++) {
      final y = top + row * cell - 0.5;
      if (y > size.height) break;
      paintPenLine(
        canvas,
        Offset(0, y),
        Offset(size.width, y),
        color,
        1.1,
        seed: row,
        jitter: 0.6,
      );
    }
    final x = marginX;
    final ink = marginColor;
    if (x != null && ink != null) {
      paintPenLine(
        canvas,
        Offset(x, 0),
        Offset(x, size.height),
        ink,
        2.2,
        seed: 41,
        jitter: 0.7,
      );
      // The thin second pass of a ballpoint.
      paintPenLine(
        canvas,
        Offset(x + 0.7, 0),
        Offset(x + 0.5, size.height),
        Color.lerp(ink, const Color(0xFF000000), 0.3)!.withValues(alpha: 0.5),
        0.8,
        seed: 77,
        jitter: 0.5,
      );
    }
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
      oldDelegate.marginColor != marginColor;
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
      (3600, 0.03),
      (3600, 0.05),
      (3000, 0.08),
      (700, 0.2),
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
