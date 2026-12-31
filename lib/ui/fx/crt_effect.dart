/// The picture tube of the VC++, Delphi, Visual Basic and Turbo Pascal themes.
library;

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Paints [image] at [rect] while the tube is being switched off: [off] 0 is
/// the whole picture, 1 is nothing. Switching on runs it backwards.
///
/// The picture flattens to a bright line, the line shrinks to a dot and the
/// dot fades together with the black of the tube.
void paintCrt(Canvas canvas, ui.Image image, Rect rect, {required double off}) {
  final flatten = Curves.easeIn.transform((off / 0.55).clamp(0.0, 1.0));
  final shrink = Curves.easeInOut.transform(
    ((off - 0.55) / 0.25).clamp(0.0, 1.0),
  );
  final fade = ((off - 0.8) / 0.2).clamp(0.0, 1.0);

  canvas.save();
  canvas.clipRect(rect);
  canvas.drawRect(rect, Paint()..color = Color.fromRGBO(0, 0, 0, 1 - fade));

  final height = ui.lerpDouble(rect.height, 2, flatten)!;
  final width = ui.lerpDouble(rect.width, 4, shrink)!;
  final picture = Rect.fromCenter(
    center: rect.center,
    width: width,
    height: height,
  );
  if (flatten < 1) {
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      picture,
      Paint()..filterQuality = FilterQuality.low,
    );
  }
  // The beam gets brighter as the same light is squeezed into less room.
  canvas.drawRect(
    picture,
    Paint()..color = Color.fromRGBO(255, 255, 255, flatten * (1 - fade)),
  );
  canvas.restore();
}
