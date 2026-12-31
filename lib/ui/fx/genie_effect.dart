/// The player's windows pouring into their button and springing out of it.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Rows of the bent picture.
const int _rows = 24;

/// Part of the opening spent leaving the button; the rest is the spring.
const double _leaving = 0.65;

/// Paints [image], whose place is [panel], on its way into or out of [button].
/// [t] is the animation's own progress, 0 to 1, in both directions.
void paintGenie(
  Canvas canvas,
  ui.Image image,
  Rect panel,
  Rect button, {
  required double t,
  required bool opening,
  Rect? source,
}) {
  // The part of [image] that shows the panel; all of it unless [source] says.
  final from =
      source ??
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble());
  if (!opening) {
    _paintPoured(canvas, image, from, panel, button, t);
    return;
  }
  if (t < _leaving) {
    final out = Curves.easeOut.transform(t / _leaving);
    _paintPoured(canvas, image, from, panel, button, 1 - out);
    return;
  }
  // Past its size and back, dying away, anchored at the button.
  final s = (t - _leaving) / (1 - _leaving);
  final scale = 1 + 0.06 * math.sin(s * math.pi * 2) * (1 - s);
  canvas.save();
  canvas.translate(button.center.dx, panel.top);
  canvas.scale(scale);
  canvas.translate(-button.center.dx, -panel.top);
  _paintPoured(canvas, image, from, panel, button, 0);
  canvas.restore();
}

/// [poured] 0 is the panel as it is, 1 is all of it inside the button. The
/// sides bend towards the button first, then the rows follow, top first.
void _paintPoured(
  Canvas canvas,
  ui.Image image,
  Rect from,
  Rect panel,
  Rect button,
  double poured,
) {
  final pinch = Curves.easeInOut.transform((poured / 0.45).clamp(0.0, 1.0));
  final slide = ((poured - 0.2) / 0.8).clamp(0.0, 1.0);
  final positions = <Offset>[];
  final texture = <Offset>[];
  for (var i = 0; i <= _rows; i++) {
    final v = i / _rows;
    final gone = Curves.easeIn.transform(
      (slide * 1.8 - v * 0.8).clamp(0.0, 1.0),
    );
    final bend = math.max(gone, pinch * (1 - Curves.easeInOut.transform(v)));
    final y = ui.lerpDouble(
      panel.top + v * panel.height,
      button.center.dy,
      gone,
    )!;
    positions
      ..add(Offset(ui.lerpDouble(panel.left, button.left, bend)!, y))
      ..add(Offset(ui.lerpDouble(panel.right, button.right, bend)!, y));
    texture
      ..add(Offset(from.left, from.top + v * from.height))
      ..add(Offset(from.right, from.top + v * from.height));
  }
  final shader = ui.ImageShader(
    image,
    TileMode.clamp,
    TileMode.clamp,
    Matrix4.identity().storage,
    filterQuality: FilterQuality.low,
  );
  final vertices = ui.Vertices(
    VertexMode.triangleStrip,
    positions,
    textureCoordinates: texture,
  );
  canvas.drawVertices(vertices, BlendMode.srcOver, Paint()..shader = shader);
  vertices.dispose();
  shader.dispose();
}
