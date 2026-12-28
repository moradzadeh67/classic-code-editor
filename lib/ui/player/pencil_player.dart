import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import '../retro/pencil_textures.dart';
import '../retro/theme_frame.dart';

/// How the control panels under the visualizer are drawn in the hand-made
/// themes (Sketchbook, Hand Drawn and Chalkboard): crooked pencil or chalk
/// lines in the theme's own colors. The visualizer itself stays neon, and every
/// other theme keeps the classic panels.
abstract final class PencilPlayer {
  static bool get active => const {
    ThemeType.sketchbook,
    ThemeType.handDrawn,
    ThemeType.chalkboard,
  }.contains(ThemeService.instance.currentTheme);

  static ThemeColorsData get _colors => ThemeService.instance.colors;

  /// Lines, icons and lettering on the paper.
  static Color get ink => active ? _colors.frame.ink : PlayerPalette.black;

  static Color get paper => _colors.panel;
  static Color get keyFace => _colors.buttonFace ?? _colors.panel;

  /// The marker color; lettering on it is always black.
  static Color get accent => _colors.activeTab ?? PlayerPalette.yellow;

  /// Sketchbook rules its lines and circles straight.
  static bool get _straight =>
      ThemeService.instance.currentTheme == ThemeType.sketchbook;

  /// The theme's frame, drawn with a shakier hand.
  static ThemeFrame frame({double shadow = 0}) => ThemeFrame.brutalist(
    ink: _colors.frame.ink,
    shadowColor: _colors.frame.shadowColor,
    borderWidth: 2,
    fieldWidth: 1.5,
    shadowOffset: shadow,
    jitter: _straight ? 0 : 1.4,
    doubleLine: !_straight,
    pencilFill: _colors.frame.pencilFill,
    hatch: true,
    crayon: _colors.frame.crayon,
    chalk: _colors.frame.chalk,
  );

  /// The body of a control panel.
  static Decoration body(Decoration classic) => active
      ? BrutalistDecoration(
          frame: frame(),
          fill: paper,
          shape: BrutalistShape.popup,
        )
      : classic;

  static Decoration key(Color face, {required bool pressed}) =>
      BrutalistDecoration(
        frame: frame(shadow: 2),
        fill: face,
        shape: pressed ? BrutalistShape.pressed : BrutalistShape.raised,
      );

  /// A slider's track or handle.
  static Decoration part(Color fill) => BrutalistDecoration(
    frame: frame(),
    fill: fill,
    shape: BrutalistShape.field,
  );

  static Decoration titleBar() => active
      ? (_colors.frame.crayon
            ? CrayonDecoration(accent)
            : PencilTextures.box(accent))
      : const BoxDecoration(color: PlayerPalette.titleBar);

  static Color get titleInk =>
      active ? PlayerPalette.black : PlayerPalette.white;

  /// A circle drawn by hand, the same at every repaint.
  static Path circle(Offset centre, double radius) {
    if (_straight) {
      return Path()..addOval(Rect.fromCircle(center: centre, radius: radius));
    }
    final random = math.Random(radius.round());
    final points = [
      for (var i = 0; i < 14; i++)
        centre +
            Offset.fromDirection(
              i * math.pi / 7,
              radius + random.nextDouble() * 1.8 - 0.9,
            ),
    ];
    return Path()..addPolygon(points, true);
  }

  /// A filled circle with its outline.
  static void disc(Canvas canvas, Offset centre, double radius, Color fill) {
    final shape = circle(centre, radius);
    canvas.drawPath(shape, Paint()..color = fill);
    canvas.drawPath(
      shape,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }
}
