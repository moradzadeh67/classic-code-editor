/// The rolling scroll of the Quest theme.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'fx_side.dart';

/// Paints [image] at [rect] being rolled up towards [side]: [off] 0 is the
/// open sheet, 1 is nothing. The roll is made of [paper] with [ink] edges and
/// [gold] bands, and grows as the sheet goes into it.
void paintScroll(
  Canvas canvas,
  ui.Image image,
  Rect rect, {
  required double off,
  required FxSide side,
  required Color paper,
  required Color ink,
  required Color gold,
}) {
  final rolled = Curves.easeInOut.transform(off.clamp(0.0, 1.0));
  final sheet = side.keep(rect, 1 - rolled);
  canvas.save();
  canvas.clipRect(rect);
  if (!sheet.isEmpty) {
    canvas.save();
    canvas.clipRect(sheet);
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      rect,
      Paint()..filterQuality = FilterQuality.low,
    );
    canvas.restore();
  }
  if (off > 0 && off < 1) {
    final thick = 12 + 18 * rolled;
    // The roll sits on the sheet's free edge.
    final roll = switch (side) {
      FxSide.left => Rect.fromLTWH(
        sheet.right - thick / 2,
        rect.top,
        thick,
        rect.height,
      ),
      FxSide.right => Rect.fromLTWH(
        sheet.left - thick / 2,
        rect.top,
        thick,
        rect.height,
      ),
      FxSide.top => Rect.fromLTWH(
        rect.left,
        sheet.bottom - thick / 2,
        rect.width,
        thick,
      ),
      FxSide.bottom => Rect.fromLTWH(
        rect.left,
        sheet.top - thick / 2,
        rect.width,
        thick,
      ),
    };
    final round = Paint()
      ..shader = ui.Gradient.linear(
        side.horizontal ? roll.centerLeft : roll.topCenter,
        side.horizontal ? roll.centerRight : roll.bottomCenter,
        [
          Color.lerp(paper, ink, 0.45)!,
          Color.lerp(paper, const Color(0xFFFFFFFF), 0.5)!,
          Color.lerp(paper, ink, 0.65)!,
        ],
        [0, 0.38, 1],
      );
    canvas.drawRect(roll, round);
    final band = math.min(10.0, roll.longestSide / 8);
    for (final end in [0.0, 1.0]) {
      final knob = side.horizontal
          ? Rect.fromLTWH(
              roll.left,
              roll.top + end * (roll.height - band),
              roll.width,
              band,
            )
          : Rect.fromLTWH(
              roll.left + end * (roll.width - band),
              roll.top,
              band,
              roll.height,
            );
      canvas.drawRect(knob, Paint()..color = gold);
      canvas.drawRect(
        knob,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = ink,
      );
    }
    canvas.drawRect(
      roll,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = ink,
    );
  }
  canvas.restore();
}
