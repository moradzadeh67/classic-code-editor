/// The folding paper of the Hand Drawn theme.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'fx_side.dart';

/// Panels of the accordion.
const int _folds = 6;

/// Paints [image] at [rect] folding up against [side]: [off] 0 is the flat
/// sheet, 1 is nothing. A pencil line of color [ink] runs around the paper.
void paintFold(
  Canvas canvas,
  ui.Image image,
  Rect rect, {
  required double off,
  required FxSide side,
  required Color ink,
}) {
  final folded = Curves.easeInOut.transform(off.clamp(0.0, 1.0));
  final left = 1 - folded;
  final fade = ((off - 0.85) / 0.15).clamp(0.0, 1.0);
  final sheet = side.keep(rect, left);
  if (sheet.isEmpty) return;

  final across = side.horizontal ? rect.height : rect.width;
  final depth = math.min(18.0, across * 0.08) * math.sin(folded * math.pi);
  final positions = <Offset>[];
  final texture = <Offset>[];
  final shades = <Rect>[];
  for (var i = 0; i < _folds; i++) {
    final a = i / _folds;
    final b = (i + 1) / _folds;
    // The creases go in and out by turns.
    final inA = i.isOdd ? depth : 0.0;
    final inB = i.isOdd ? 0.0 : depth;
    final List<Offset> quad;
    final List<Offset> source;
    if (side.horizontal) {
      final x0 = sheet.left + sheet.width * a;
      final x1 = sheet.left + sheet.width * b;
      quad = [
        Offset(x0, sheet.top + inA),
        Offset(x1, sheet.top + inB),
        Offset(x1, sheet.bottom - inB),
        Offset(x0, sheet.bottom - inA),
      ];
      source = [
        Offset(a * image.width, 0),
        Offset(b * image.width, 0),
        Offset(b * image.width, image.height.toDouble()),
        Offset(a * image.width, image.height.toDouble()),
      ];
    } else {
      final y0 = sheet.top + sheet.height * a;
      final y1 = sheet.top + sheet.height * b;
      quad = [
        Offset(sheet.left + inA, y0),
        Offset(sheet.right - inA, y0),
        Offset(sheet.right - inB, y1),
        Offset(sheet.left + inB, y1),
      ];
      source = [
        Offset(0, a * image.height),
        Offset(image.width.toDouble(), a * image.height),
        Offset(image.width.toDouble(), b * image.height),
        Offset(0, b * image.height),
      ];
    }
    for (final corner in const [0, 1, 2, 0, 2, 3]) {
      positions.add(quad[corner]);
      texture.add(source[corner]);
    }
    if (i.isOdd) {
      shades.add(Rect.fromPoints(quad[0], quad[2]));
    }
  }

  final shader = ui.ImageShader(
    image,
    TileMode.clamp,
    TileMode.clamp,
    Matrix4.identity().storage,
    filterQuality: FilterQuality.low,
  );
  final vertices = ui.Vertices(
    VertexMode.triangles,
    positions,
    textureCoordinates: texture,
  );
  canvas.drawVertices(
    vertices,
    BlendMode.srcOver,
    Paint()
      ..shader = shader
      ..color = Color.fromRGBO(0, 0, 0, 1 - fade),
  );
  vertices.dispose();
  shader.dispose();

  final shade = Paint()
    ..color = Color.fromRGBO(0, 0, 0, 0.18 * math.sin(folded * math.pi));
  for (final face in shades) {
    canvas.drawRect(face, shade);
  }

  if (off <= 0) return;
  // Two passes that do not quite meet, like a line drawn twice.
  final pencil = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4
    ..color = ink.withValues(alpha: (1 - fade) * math.min(1.0, off * 6));
  for (var pass = 0; pass < 2; pass++) {
    canvas.drawPath(_scribble(sheet.deflate(2), pass), pencil);
  }
}

/// The outline of [rect] with an unsteady hand. The same every frame.
Path _scribble(Rect rect, int pass) {
  final random = math.Random(7 + pass);
  Offset shake(Offset point) =>
      point + Offset(random.nextDouble() * 4 - 2, random.nextDouble() * 4 - 2);
  final corners = [
    rect.topLeft,
    rect.topRight,
    rect.bottomRight,
    rect.bottomLeft,
  ];
  final path = Path();
  for (var i = 0; i < 4; i++) {
    final from = corners[i];
    final to = corners[(i + 1) % 4];
    final start = shake(from);
    path.moveTo(start.dx, start.dy);
    for (var step = 1; step <= 4; step++) {
      final point = shake(Offset.lerp(from, to, step / 4)!);
      path.lineTo(point.dx, point.dy);
    }
  }
  return path;
}
