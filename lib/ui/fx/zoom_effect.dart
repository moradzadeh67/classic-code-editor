/// The Windows 9x zoom, used by the Sketchbook theme.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'fx_side.dart';

/// Side of one dissolving block.
const double _block = 8;

/// The order the cells of a 4 x 4 group go out in (ordered dither).
const List<int> _bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

/// Paints [image] at [rect] on its way out: [off] 0 is the whole picture, 1 is
/// nothing. The picture dissolves in square blocks while an inverted outline
/// flies to [side], the way Windows 95 minimized a window.
void paintZoom(
  Canvas canvas,
  ui.Image image,
  Rect rect, {
  required double off,
  required FxSide side,
}) {
  _paintDissolved(canvas, image, rect, (off / 0.65).clamp(0.0, 1.0));

  final travel = ((off - 0.15) / 0.85).clamp(0.0, 1.0);
  if (travel <= 0 || travel >= 1) return;
  final end = Rect.fromCenter(
    center: side.pointOf(rect),
    width: 24,
    height: 12,
  );
  final outline = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..color = const Color(0xFFFFFFFF)
    ..blendMode = BlendMode.difference;
  for (var trail = 0; trail < 3; trail++) {
    final at = travel - trail * 0.09;
    if (at < 0) continue;
    canvas.drawRect(Rect.lerp(rect, end, at)!.deflate(1), outline);
  }
}

void _paintDissolved(Canvas canvas, ui.Image image, Rect rect, double gone) {
  if (gone >= 1) return;
  final scale = image.width / rect.width;
  final sources = <Rect>[];
  final transforms = <RSTransform>[];
  final columns = (rect.width / _block).ceil();
  final rows = (rect.height / _block).ceil();
  for (var y = 0; y < rows; y++) {
    for (var x = 0; x < columns; x++) {
      if ((_bayer[(y % 4) * 4 + x % 4] + 1) / 16 <= gone) continue;
      final left = x * _block;
      final top = y * _block;
      sources.add(
        Rect.fromLTRB(
          left * scale,
          top * scale,
          math.min(left + _block, rect.width) * scale,
          math.min(top + _block, rect.height) * scale,
        ),
      );
      transforms.add(
        RSTransform(1 / scale, 0, rect.left + left, rect.top + top),
      );
    }
  }
  if (sources.isEmpty) return;
  canvas.drawAtlas(
    image,
    transforms,
    sources,
    null,
    null,
    null,
    Paint()..filterQuality = FilterQuality.low,
  );
}
