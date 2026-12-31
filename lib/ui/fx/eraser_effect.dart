/// The board eraser of the Neon Concrete theme.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Paints [image] at [rect] being wiped away: [off] 0 is the whole picture, 1
/// is nothing left. The eraser goes back and forth from the top down, leaving
/// [chalk] dust where it works.
void paintEraser(
  Canvas canvas,
  ui.Image image,
  Rect rect, {
  required double off,
  required Color chalk,
}) {
  final passes = math.max(4, (rect.height / 55).round());
  final pitch = rect.height / passes;
  final width = pitch * 1.5;
  final path = Path();
  for (var i = 0; i < passes; i++) {
    final y = rect.top + pitch * (i + 0.5);
    final from = i.isEven ? rect.left - width : rect.right + width;
    final to = i.isEven ? rect.right + width : rect.left - width;
    if (i == 0) {
      path.moveTo(from, y);
    } else {
      path.lineTo(from, y);
    }
    path.lineTo(to, y);
  }
  final metric = path.computeMetrics().first;
  final reached = metric.length * off.clamp(0.0, 1.0);

  canvas.save();
  canvas.clipRect(rect);
  canvas.saveLayer(rect, Paint());
  canvas.drawImageRect(
    image,
    Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
    rect,
    Paint()..filterQuality = FilterQuality.low,
  );
  if (reached > 0 && off < 1) {
    canvas.drawPath(
      metric.extractPath(0, reached),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..blendMode = BlendMode.dstOut
        ..color = const Color(0xFF000000),
    );
  } else if (off >= 1) {
    canvas.drawRect(rect, Paint()..blendMode = BlendMode.clear);
  }
  canvas.restore();

  final tip = metric.getTangentForOffset(reached)?.position;
  if (tip != null && off > 0 && off < 1) {
    final random = math.Random((off * 40).floor());
    final dust = Paint()..color = chalk.withValues(alpha: 0.5);
    for (var i = 0; i < 24; i++) {
      canvas.drawCircle(
        tip +
            Offset(
              (random.nextDouble() - 0.5) * 70,
              (random.nextDouble() - 0.3) * pitch,
            ),
        random.nextDouble() * 1.6,
        dust,
      );
    }
    final eraser = Rect.fromCenter(
      center: tip,
      width: 30,
      height: math.min(56, pitch),
    );
    // Wood on top of felt.
    canvas.drawRect(eraser, Paint()..color = const Color(0xFFB98A52));
    canvas.drawRect(
      Rect.fromLTWH(eraser.right - 9, eraser.top, 9, eraser.height),
      Paint()..color = const Color(0xFF4A4A4A),
    );
    canvas.drawRect(
      eraser,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = chalk,
    );
  }
  canvas.restore();
}
