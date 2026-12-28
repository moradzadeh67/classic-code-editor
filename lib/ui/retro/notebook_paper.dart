import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// The sheet behind a ruled editor: fine grain and nothing else, so the sheet
/// is even all over. It does not scroll.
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

ui.Image? _wearTile;

/// Specks of bare paper over whatever was printed on it, so that ink looks old
/// without getting lighter or darker in patches. Drawn with [paper], they are
/// invisible wherever nothing was printed.
void paintPaperWear(Canvas canvas, Size size, Color paper) {
  canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..shader = ImageShader(
        _wearTile ??= _wear(),
        TileMode.repeated,
        TileMode.repeated,
        Matrix4.identity().storage,
      )
      ..colorFilter = ColorFilter.mode(paper, BlendMode.srcIn),
  );
}

ui.Image _wear() {
  const side = 180;
  final random = math.Random(9);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  for (var i = 0; i < 1100; i++) {
    canvas.drawRect(
      Rect.fromLTWH(
        random.nextInt(side).toDouble(),
        random.nextInt(side).toDouble(),
        1,
        1,
      ),
      Paint()
        ..color = const Color(0xFFFFFFFF)
            .withValues(alpha: 0.2 + random.nextDouble() * 0.35),
    );
  }
  final picture = recorder.endRecording();
  final image = picture.toImageSync(side, side);
  picture.dispose();
  return image;
}
