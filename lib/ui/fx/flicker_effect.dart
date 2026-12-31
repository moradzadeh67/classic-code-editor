/// The failing neon tube of the Chalkboard theme.
library;

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// How bright the sign is, step by step, on its way out.
const List<double> _steps = [
  1, 0.25, 1, 1, 0.1, 0.8, 0, 0.9, 0.2, 0, 0.6, 0, 0, 0.35, 0, 0, //
];

/// Paints [image] at [rect] flickering out: [off] 0 is the whole picture, 1 is
/// dark. A tube of color [glow] runs around it and dies with it.
void paintFlicker(
  Canvas canvas,
  ui.Image image,
  Rect rect, {
  required double off,
  required Color glow,
}) {
  final at = (off.clamp(0.0, 1.0) * (_steps.length - 1)).floor();
  final light = _steps[at];
  if (light <= 0) return;
  canvas.drawImageRect(
    image,
    Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
    rect,
    Paint()
      ..filterQuality = FilterQuality.low
      ..color = Color.fromRGBO(0, 0, 0, light),
  );
  if (off <= 0) return;
  final tube = rect.deflate(3);
  canvas.drawRect(
    tube,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..color = glow.withValues(alpha: light)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
  );
  canvas.drawRect(
    tube,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Color.lerp(
        glow,
        const Color(0xFFFFFFFF),
        0.6,
      )!.withValues(alpha: light),
  );
}
