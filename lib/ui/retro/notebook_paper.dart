import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// A straight line drawn by hand: hardly wavy and pressed unevenly along its
/// length. The same [seed] always draws the same line.
void paintPenLine(
  Canvas canvas,
  Offset from,
  Offset to,
  Color color,
  double width, {
  required int seed,
  required double jitter,
}) {
  final random = math.Random(seed);
  final run = to - from;
  if (run.distance == 0) return;
  final pieces = math.max(2, (run.distance / 70).round());
  final normal = Offset(-run.dy, run.dx) / run.distance;
  final paint = Paint()..strokeCap = StrokeCap.round;
  var start = from;
  for (var i = 1; i <= pieces; i++) {
    final end =
        from +
        run * (i / pieces) +
        normal * ((random.nextDouble() - 0.5) * jitter);
    canvas.drawLine(
      start,
      end,
      paint
        ..strokeWidth = width * (0.88 + random.nextDouble() * 0.24)
        ..color = color.withValues(
          alpha: color.a * (0.82 + random.nextDouble() * 0.18),
        ),
    );
    start = end;
  }
}

/// The sheet behind a ruled editor: fine grain and very faint, shapeless
/// mottling over whatever color lies below. It does not scroll.
class NotebookPaperPainter extends CustomPainter {
  const NotebookPaperPainter();

  static const int _side = 180;
  static ui.Image? _tile;

  static ui.Image _grain() {
    final cached = _tile;
    if (cached != null) return cached;
    final random = math.Random(5);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    // Four strengths of speck, a quarter of them each.
    for (final alpha in const [0.012, 0.034, 0.056, 0.08]) {
      canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.fromList(<double>[
          for (var i = 0; i < _side * _side ~/ 360; i++) ...[
            random.nextInt(_side - 1) + 0.5,
            random.nextInt(_side - 1) + 0.5,
          ],
        ]),
        Paint()
          ..color = const Color(0xFF55585E).withValues(alpha: alpha)
          ..strokeWidth = 1
          ..strokeCap = StrokeCap.round,
      );
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(_side, _side);
    picture.dispose();
    return _tile = image;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final box = Offset.zero & size;
    canvas.save();
    canvas.clipRect(box);
    final random = math.Random(5);
    for (var i = 0; i < 40; i++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(
            random.nextDouble() * size.width,
            random.nextDouble() * size.height,
          ),
          width: 60 + random.nextDouble() * 160,
          height: 30 + random.nextDouble() * 80,
        ),
        Paint()
          ..color = const Color(0xFF6B7078)
              .withValues(alpha: 0.012 + random.nextDouble() * 0.022)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
      );
    }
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
    canvas.restore();
  }

  @override
  bool shouldRepaint(NotebookPaperPainter oldDelegate) => false;
}
