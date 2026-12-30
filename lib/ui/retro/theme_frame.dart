import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'pencil_textures.dart';

/// How a theme draws the edges of buttons, panels and fields.
enum FrameStyle {
  /// The Windows 9x look: a light and a dark 2 px edge (the four classic
  /// themes).
  bevel,

  /// One solid ink line with a hard, unblurred shadow.
  brutalist,
}

/// The frame part of a theme. `RetroBorder` reads it, so a widget never has to
/// know which family of themes is active.
@immutable
class ThemeFrame {
  /// The classic 3D frame. Its colors are the theme's `borderLight` and
  /// `borderDark`, so it has no settings of its own.
  const ThemeFrame.bevel()
    : style = FrameStyle.bevel,
      ink = const Color(0xFF000000),
      borderWidth = 2,
      fieldWidth = 2,
      shadowColor = const Color(0xFF000000),
      shadowOffset = 0,
      shadowGap = 0,
      jitter = 0,
      doubleLine = false,
      shadowsOnRequest = false,
      plainSplitters = false,
      pencilFill = false,
      hatch = false,
      crayon = false,
      chalk = false,
      trim = null;

  const ThemeFrame.brutalist({
    required this.ink,
    required this.shadowColor,
    this.borderWidth = 2.5,
    this.fieldWidth = 2,
    this.shadowOffset = 3,
    this.shadowGap = 0,
    this.jitter = 0,
    this.doubleLine = false,
    this.shadowsOnRequest = false,
    this.plainSplitters = false,
    this.pencilFill = false,
    this.hatch = false,
    this.crayon = false,
    this.chalk = false,
    this.trim,
  }) : style = FrameStyle.brutalist;

  final FrameStyle style;

  /// Color of the outline.
  final Color ink;

  /// Line width of panels, popups and tabs.
  final double borderWidth;

  /// Line width of buttons and text fields.
  final double fieldWidth;

  final Color shadowColor;

  /// How far the hard shadow reaches to the right and down.
  final double shadowOffset;

  /// Empty slit between outline and shadow, for themes where both have the
  /// same light color; a chalk shadow is drawn this much further out.
  final double shadowGap;

  /// How far a hand-drawn line may wander from the straight one; 0 is a ruler.
  final double jitter;

  /// Adds a second, thinner pencil line around the outline.
  final bool doubleLine;

  /// Only the widgets that ask for it cast a shadow, not every button and
  /// panel.
  final bool shadowsOnRequest;

  /// The strips between the panels stay blank; dragging them still works.
  final bool plainSplitters;

  /// Some fill colors are hatched with a colored pencil.
  final bool pencilFill;

  /// Shadows and bright fills are hatched with pencil strokes.
  final bool hatch;

  /// The hatching is loose and irregular, and yellow is scribbled on with a
  /// pencil instead of being painted flat.
  final bool crayon;

  /// Shadows are drawn by hand with a piece of chalk.
  final bool chalk;

  /// Color of a second line inside panels and popups, with a small square in
  /// each corner; none when null.
  final Color? trim;

  bool get isBrutalist => style == FrameStyle.brutalist;

  @override
  bool operator ==(Object other) =>
      other is ThemeFrame &&
      other.style == style &&
      other.ink == ink &&
      other.borderWidth == borderWidth &&
      other.fieldWidth == fieldWidth &&
      other.shadowColor == shadowColor &&
      other.shadowOffset == shadowOffset &&
      other.shadowGap == shadowGap &&
      other.jitter == jitter &&
      other.doubleLine == doubleLine &&
      other.shadowsOnRequest == shadowsOnRequest &&
      other.plainSplitters == plainSplitters &&
      other.pencilFill == pencilFill &&
      other.hatch == hatch &&
      other.crayon == crayon &&
      other.chalk == chalk &&
      other.trim == trim;

  @override
  int get hashCode => Object.hash(
    style,
    ink,
    borderWidth,
    fieldWidth,
    shadowColor,
    shadowOffset,
    shadowGap,
    jitter,
    doubleLine,
    shadowsOnRequest,
    plainSplitters,
    pencilFill,
    hatch,
    crayon,
    chalk,
    trim,
  );
}

/// The kinds of frames a brutalist theme knows.
enum BrutalistShape {
  /// A button or tab standing on its shadow.
  raised,

  /// The same button, sunk into its shadow.
  pressed,

  /// A text field, list or readout: an outline without a shadow.
  field,

  /// A strip across the window, such as the menu bar.
  bar,

  /// A block of the main window, with a shadow and the pencil line.
  panel,

  /// A dialog or tooltip above everything else.
  popup,
}

/// A solid frame with a hard shadow.
///
/// The shadow of a button or panel is drawn **inside** the widget's own box. A
/// `BoxShadow` would paint over the 2-3 px gaps of the layout, where the next
/// widget covers half of it. Here the face gives up [ThemeFrame.shadowOffset]
/// pixels at the right and the bottom instead, so no widget changes its size or
/// position when the theme changes. Only popups, which nothing can cover, cast
/// their shadow outside.
@immutable
class BrutalistDecoration extends Decoration {
  const BrutalistDecoration({
    required this.frame,
    required this.fill,
    required this.shape,
    this.shadow = true,
    this.shadowColor,
    this.sink,
  });

  final ThemeFrame frame;
  final Color fill;
  final BrutalistShape shape;

  /// False for a shape that stands flat, with no room kept for a shadow.
  final bool shadow;

  /// Replaces [ThemeFrame.shadowColor] for one shape.
  final Color? shadowColor;

  /// How far a button face has sunk into its shadow: 0 standing on it, 1 sunk
  /// into it. Null takes that from [shape]; a press animation sets a value in
  /// between, so the face slides rather than jumps.
  final double? sink;

  /// Blends two button faces of one frame. The shape and the flags come from
  /// the nearer end; the fill and the sink are blended.
  static BrutalistDecoration between(
    BrutalistDecoration a,
    BrutalistDecoration b,
    double t,
  ) {
    final from = a._sink;
    final to = b._sink;
    return BrutalistDecoration(
      frame: b.frame,
      fill: Color.lerp(a.fill, b.fill, t)!,
      shape: b.shape,
      shadow: t < 0.5 ? a.shadow : b.shadow,
      shadowColor: t < 0.5 ? a.shadowColor : b.shadowColor,
      sink: from + (to - from) * t,
    );
  }

  @override
  Decoration? lerpFrom(Decoration? a, double t) =>
      a is BrutalistDecoration && a.frame == frame
      ? between(a, this, t)
      : super.lerpFrom(a, t);

  @override
  Decoration? lerpTo(Decoration? b, double t) =>
      b is BrutalistDecoration && b.frame == frame
      ? between(this, b, t)
      : super.lerpTo(b, t);

  bool get _hasRoomForShadow =>
      shadow &&
      (shape == BrutalistShape.raised ||
          shape == BrutalistShape.pressed ||
          shape == BrutalistShape.panel);

  /// Whether this is a button face that can sink into its shadow.
  bool get _sinkable =>
      shape == BrutalistShape.raised || shape == BrutalistShape.pressed;

  /// 0 standing on its shadow, 1 sunk into it.
  double get _sink => sink ?? (shape == BrutalistShape.pressed ? 1 : 0);

  /// The room a shadow takes out of the box.
  double get _room => _hasRoomForShadow ? frame.shadowOffset : 0.0;

  /// How far the face has moved down and right, inside its room.
  double get _shift => _sinkable ? _sink * _room : 0.0;

  /// How far the shadow reaches past the face.
  double get _reach => _sinkable ? _room - _shift : frame.shadowOffset;

  /// Whether a shadow is painted: a button while it still stands on one, and
  /// panels and popups always.
  bool get _castsShadow =>
      shadow &&
      frame.shadowOffset > 0 &&
      (_sinkable
          ? _reach > 0
          : shape == BrutalistShape.panel || shape == BrutalistShape.popup);

  double get lineWidth => switch (shape) {
    BrutalistShape.raised ||
    BrutalistShape.pressed ||
    BrutalistShape.field => frame.fieldWidth,
    _ => frame.borderWidth,
  };

  /// The same 2 px on every edge as the classic bevel, whatever the outline's
  /// real width, so the content sits exactly where it does in the old themes.
  /// A panel keeps its content off the shadow as well, because headers and
  /// lists run right up to its edge.
  @override
  EdgeInsetsGeometry get padding {
    if (shape != BrutalistShape.panel) return const EdgeInsets.all(2);
    final line = frame.borderWidth.ceilToDouble();
    final room = shadow ? frame.shadowOffset : 0.0;
    return EdgeInsets.fromLTRB(line, line, line + room, line + room);
  }

  @override
  bool get isComplex => frame.jitter > 0;

  /// Where the face lies inside [box].
  Rect faceOf(Rect box) {
    final room = _room;
    final shift = _shift;
    return Rect.fromLTWH(
      box.left + shift,
      box.top + shift,
      math.max(0, box.width - room),
      math.max(0, box.height - room),
    );
  }

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _BrutalistPainter(this);

  @override
  bool operator ==(Object other) =>
      other is BrutalistDecoration &&
      other.frame == frame &&
      other.fill == fill &&
      other.shape == shape &&
      other.shadow == shadow &&
      other.shadowColor == shadowColor &&
      other.sink == sink;

  @override
  int get hashCode =>
      Object.hash(frame, fill, shape, shadow, shadowColor, sink);
}

class _BrutalistPainter extends BoxPainter {
  _BrutalistPainter(this.decoration);

  final BrutalistDecoration decoration;

  /// Length of one hand-drawn stroke.
  static const double _stroke = 46;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null || size.isEmpty) return;
    final frame = decoration.frame;
    final box = offset & size;
    final face = decoration.faceOf(box);
    if (face.isEmpty) return;

    if (decoration._castsShadow) {
      final reach = decoration._reach;
      final strip = shadowPath(face, frame, reach);
      if (frame.chalk) {
        _chalkShadow(canvas, face, frame, decoration.shadowColor, reach);
      } else if (frame.crayon) {
        _crayonShadow(canvas, strip, face, frame, reach);
      } else if (frame.hatch) {
        _pencilShadow(canvas, strip, face, frame, reach);
      } else {
        canvas.drawPath(
          strip,
          Paint()..color = decoration.shadowColor ?? frame.shadowColor,
        );
      }
    }

    // Seeded by the size only: a repaint draws the very same line again, so
    // nothing trembles while the user types or scrolls.
    final random = math.Random(size.width.round() * 7919 + size.height.round());
    final line = face.deflate(decoration.lineWidth / 2);
    final outline = Path()..moveTo(line.left, line.top);
    _lineTo(outline, line.topLeft, line.topRight, random);
    _lineTo(outline, line.topRight, line.bottomRight, random);
    _lineTo(outline, line.bottomRight, line.bottomLeft, random);
    _lineTo(outline, line.bottomLeft, line.topLeft, random);
    outline.close();
    final scribbled = frame.crayon && isCrayonYellow(decoration.fill);
    if (scribbled) {
      canvas.save();
      canvas.clipPath(outline);
      paintCrayon(canvas, face, decoration.fill);
      canvas.restore();
    } else {
      canvas.drawPath(
        outline,
        frame.pencilFill
            ? PencilTextures.paintFor(decoration.fill)
            : (Paint()..color = decoration.fill),
      );
    }
    // Only strong colors are hatched: white and paper stay clean.
    if (!scribbled &&
        frame.hatch &&
        HSVColor.fromColor(decoration.fill).saturation > 0.5) {
      _hatch(
        canvas,
        line,
        Color.lerp(decoration.fill, frame.ink, 0.2)!,
        spacing: 3,
      );
    }
    canvas.drawPath(
      outline,
      Paint()
        ..color = frame.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = decoration.lineWidth
        ..strokeJoin = StrokeJoin.miter,
    );
    final trim = frame.trim;
    if (trim != null &&
        (decoration.shape == BrutalistShape.panel ||
            decoration.shape == BrutalistShape.popup)) {
      _trimmings(canvas, face, trim, frame);
    }
    if (frame.doubleLine &&
        (decoration.shape == BrutalistShape.panel ||
            decoration.shape == BrutalistShape.popup)) {
      _pencilLine(canvas, line, frame, random);
    }
  }

  /// A thin line just inside the outline and a notch in each corner.
  void _trimmings(Canvas canvas, Rect face, Color trim, ThemeFrame frame) {
    canvas.drawRect(
      face.deflate(decoration.lineWidth + 1),
      Paint()
        ..color = trim
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    const size = 7.0;
    for (final corner in [
      face.topLeft,
      face.topRight - const Offset(size, 0),
      face.bottomLeft - const Offset(0, size),
      face.bottomRight - const Offset(size, size),
    ]) {
      final notch = corner & const Size(size, size);
      canvas.drawRect(notch, Paint()..color = frame.ink);
      canvas.drawRect(notch.deflate(2), Paint()..color = trim);
    }
  }

  /// A shadow shaded in by hand: a light gray ground, slanted strokes and a
  /// thin edge. Only the two visible strips are hatched.
  void _pencilShadow(
    Canvas canvas,
    Path strip,
    Rect face,
    ThemeFrame frame,
    double reach,
  ) {
    final color = frame.shadowColor;
    canvas.drawPath(strip, Paint()..color = color.withValues(alpha: 0.4));
    canvas.save();
    canvas.clipPath(strip);
    for (final side in [
      Rect.fromLTRB(
        face.right,
        face.top + reach,
        face.right + reach,
        face.bottom + reach,
      ),
      Rect.fromLTRB(
        face.left + reach,
        face.bottom,
        face.right,
        face.bottom + reach,
      ),
    ]) {
      _hatch(canvas, side, color, spacing: 2.2);
    }
    canvas.restore();
    canvas.drawPath(
      strip,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7,
    );
  }

  /// A shadow scribbled with a pencil: uneven strokes that run a little over
  /// the edge. Seeded by the size, so it stays still between repaints.
  void _crayonShadow(
    Canvas canvas,
    Path strip,
    Rect face,
    ThemeFrame frame,
    double reach,
  ) {
    final color = frame.shadowColor;
    // The strokes are laid out for the full reach, so the random sequence
    // stays the same while a press slides the shadow; only the ends move.
    final full = frame.shadowOffset;
    final random = math.Random(face.width.round() * 31 + face.height.round());
    double spread(double by) => (random.nextDouble() * 2 - 1) * by;
    canvas.drawPath(strip, Paint()..color = color.withValues(alpha: 0.55));
    canvas.save();
    // What runs into the face is covered by the face, painted afterwards.
    canvas.clipRect(
      Rect.fromLTRB(
        face.left,
        face.top,
        face.right + reach + 1,
        face.bottom + reach + 1,
      ),
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    void stroke(Offset from, Offset to) {
      pen
        ..color = color.withValues(alpha: 0.8 + random.nextDouble() * 0.2)
        ..strokeWidth = 0.5 + random.nextDouble() * 0.5;
      canvas.drawLine(from, to, pen);
    }

    // Down the right edge.
    for (
      var y = face.top + full;
      y < face.bottom + full;
      y += 0.9 + random.nextDouble()
    ) {
      stroke(
        Offset(face.right - 1, y + reach * 0.7 + spread(1)),
        Offset(face.right + reach + spread(1.2), y - reach * 0.3 + spread(1)),
      );
    }
    // Along the bottom edge.
    for (
      var x = face.left + full;
      x < face.right + full;
      x += 0.9 + random.nextDouble()
    ) {
      stroke(
        Offset(x - reach * 0.4 + spread(1), face.bottom + reach + spread(1.2)),
        Offset(x + reach * 0.6 + spread(1), face.bottom - 1),
      );
    }
    canvas.restore();
  }

  /// A shadow drawn with chalk: a few broken, wobbly passes along the right
  /// and bottom edges, with dust around them. Seeded by the size.
  void _chalkShadow(
    Canvas canvas,
    Rect face,
    ThemeFrame frame,
    Color? tint,
    double reach,
  ) {
    final color = tint ?? frame.shadowColor;
    final random = math.Random(
      face.width.round() * 53 + face.height.round() * 7,
    );
    double spread(double by) => (random.nextDouble() * 2 - 1) * by;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final dust = Paint();
    void edge(Offset from, Offset to, Offset out) {
      final length = (to - from).distance;
      if (length <= 0) return;
      final along = (to - from) / length;
      for (var pass = 0; pass < 3; pass++) {
        final away = frame.shadowGap + reach * (0.35 + pass * 0.32);
        var at = spread(3);
        while (at < length) {
          final piece = 3 + random.nextDouble() * 11;
          final end = math.min(at + piece, length + 1.5);
          pen
            ..color = color.withValues(alpha: 0.3 + random.nextDouble() * 0.6)
            ..strokeWidth = 0.6 + random.nextDouble() * 1.1;
          canvas.drawLine(
            from + along * at + out * (away + spread(0.9)),
            from + along * end + out * (away + spread(0.9)),
            pen,
          );
          // The chalk skips on the board now and then.
          at = end + random.nextDouble() * 2.5 - 0.5;
        }
      }
      for (var at = 0.0; at < length; at += 2 + random.nextDouble() * 3) {
        dust.color = color.withValues(alpha: 0.2 + random.nextDouble() * 0.5);
        canvas.drawCircle(
          from +
              along * at +
              out * (frame.shadowGap + random.nextDouble() * (reach + 1.2)),
          0.3 + random.nextDouble() * 0.6,
          dust,
        );
      }
    }

    edge(
      Offset(face.right, face.top + reach),
      Offset(face.right, face.bottom + reach * 0.7),
      const Offset(1, 0),
    );
    edge(
      Offset(face.left + reach, face.bottom),
      Offset(face.right + reach * 0.7, face.bottom),
      const Offset(0, 1),
    );
  }

  /// Parallel pencil strokes, rising to the right, inside [area].
  void _hatch(
    Canvas canvas,
    Rect area,
    Color color, {
    required double spacing,
  }) {
    if (area.isEmpty) return;
    final strokes = Path();
    // Every stroke is a line x + y = k, cut to the area.
    for (
      var k = area.left + area.top;
      k < area.right + area.bottom;
      k += spacing
    ) {
      final from = math.max(area.left, k - area.bottom);
      final to = math.min(area.right, k - area.top);
      if (to <= from) continue;
      strokes.moveTo(from, k - from);
      strokes.lineTo(to, k - to);
    }
    canvas.drawPath(
      strokes,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  /// Draws from [from] to [to] in short strokes that wander by at most
  /// [ThemeFrame.jitter]; the end point is always exact.
  void _lineTo(Path path, Offset from, Offset to, math.Random random) {
    final jitter = decoration.frame.jitter;
    final delta = to - from;
    final steps = jitter == 0
        ? 1
        : math.max(2, (delta.distance / _stroke).round());
    final horizontal = delta.dx.abs() > delta.dy.abs();
    for (var i = 1; i <= steps; i++) {
      final wander = i == steps ? 0.0 : (random.nextDouble() * 2 - 1) * jitter;
      final point = from + delta * (i / steps);
      path.lineTo(
        point.dx + (horizontal ? 0 : wander),
        point.dy + (horizontal ? wander : 0),
      );
    }
  }

  /// The second pencil stroke: it misses the corners a little, like a line
  /// drawn by hand.
  void _pencilLine(
    Canvas canvas,
    Rect line,
    ThemeFrame frame,
    math.Random random,
  ) {
    const gap = 1.6;
    const over = 3.0;
    final path = Path();
    void stroke(Offset from, Offset to) {
      path.moveTo(from.dx, from.dy);
      _lineTo(path, from, to, random);
    }

    stroke(
      Offset(line.left - over, line.top - gap),
      Offset(line.right + over, line.top + gap * 0.4),
    );
    stroke(
      Offset(line.right + gap, line.top - over),
      Offset(line.right - gap * 0.4, line.bottom + over),
    );
    stroke(
      Offset(line.left - gap, line.top - over),
      Offset(line.left + gap * 0.5, line.bottom + over),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = frame.ink.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
  }
}

/// The L-shaped strip to the right of and below [face].
Path shadowPath(Rect face, ThemeFrame frame, [double? reachOverride]) {
  final reach = reachOverride ?? frame.shadowOffset;
  final right = face.right + frame.shadowGap;
  final bottom = face.bottom + frame.shadowGap;
  return Path()
    ..moveTo(face.left + reach, bottom)
    ..lineTo(right, bottom)
    ..lineTo(right, face.top + reach)
    ..lineTo(face.right + reach, face.top + reach)
    ..lineTo(face.right + reach, face.bottom + reach)
    ..lineTo(face.left + reach, face.bottom + reach)
    ..close();
}

/// The dashed strip between two panels.
@immutable
class DashedStripDecoration extends Decoration {
  const DashedStripDecoration({required this.color, required this.axis});

  final Color color;

  /// The direction the strip runs in.
  final Axis axis;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _DashedStripPainter(this);

  @override
  bool operator ==(Object other) =>
      other is DashedStripDecoration &&
      other.color == color &&
      other.axis == axis;

  @override
  int get hashCode => Object.hash(color, axis);
}

class _DashedStripPainter extends BoxPainter {
  _DashedStripPainter(this.decoration);

  final DashedStripDecoration decoration;

  static const double _dash = 3;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null || size.isEmpty) return;
    final box = offset & size;
    final paint = Paint()..color = decoration.color;
    final horizontal = decoration.axis == Axis.horizontal;
    final length = horizontal ? size.width : size.height;
    final dashes = Path();
    for (var at = 0.0; at < length; at += _dash * 2) {
      final reach = math.min(_dash, length - at);
      dashes.addRect(
        horizontal
            ? Rect.fromLTWH(box.left + at, box.top, reach, size.height)
            : Rect.fromLTWH(box.left, box.top + at, size.width, reach),
      );
    }
    canvas.drawPath(dashes, paint);
    canvas.drawRect(
      box.deflate(0.5),
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }
}

/// Whether [color] is one of the yellows that get scribbled with a pencil.
bool isCrayonYellow(Color color) {
  final hsv = HSVColor.fromColor(color);
  return color.a == 1 && hsv.saturation > 0.2 && hsv.hue > 35 && hsv.hue < 65;
}

/// Fills [area] with [color] as a pencil would: patches of strokes that change
/// direction (/, | and \), some of them short, with a few bare spots. The
/// caller clips. Seeded by the size, so every repaint draws the same strokes.
void paintCrayon(Canvas canvas, Rect area, Color color) {
  final random = math.Random(
    area.width.round() * 131 + area.height.round() * 17,
  );
  canvas.drawRect(
    area,
    Paint()..color = Color.lerp(color, const Color(0xFFFFFFFF), 0.6)!,
  );
  final pen = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final height = area.height;
  var left = area.left - 4;
  while (left < area.right + 4) {
    final width = 14 + random.nextDouble() * 30;
    final kind = random.nextDouble();
    // Sideways run per pixel of height: negative is /, zero |, positive \.
    final lean = kind < 0.6
        ? -0.7
        : kind < 0.8
        ? 0.0
        : 0.6;
    for (var x = left; x < left + width; x += 1.0 + random.nextDouble()) {
      // A missed stroke leaves a little paper showing.
      if (random.nextDouble() < 0.07) continue;
      final tilt = lean + (random.nextDouble() - 0.5) * 0.3;
      // Now and then a stroke stops short.
      final short = random.nextDouble() < 0.15 ? height * 0.35 : 0.0;
      final top = area.top - 1 + random.nextDouble() * 2 + short;
      final bottom = area.bottom + 1 - random.nextDouble() * 2;
      pen
        ..color = color.withValues(alpha: 0.6 + random.nextDouble() * 0.4)
        ..strokeWidth = 0.7 + random.nextDouble() * 0.6;
      canvas.drawLine(
        Offset(x - tilt * height / 2, top),
        Offset(x + tilt * height / 2, bottom),
        pen,
      );
    }
    left += width;
  }
  // A second, level pass fills the box in a little more.
  for (
    var y = area.top + 1;
    y < area.bottom;
    y += 1.6 + random.nextDouble() * 1.4
  ) {
    var x = area.left - random.nextDouble() * 6;
    while (x < area.right) {
      final length = 14 + random.nextDouble() * 34;
      pen
        ..color = color.withValues(alpha: 0.55 + random.nextDouble() * 0.4)
        ..strokeWidth = 0.7 + random.nextDouble() * 0.7;
      canvas.drawLine(
        Offset(x, y + random.nextDouble() - 0.5),
        Offset(x + length, y + random.nextDouble() * 2 - 1),
        pen,
      );
      // Sometimes the pencil lifts and leaves a small gap.
      x += length + random.nextDouble() * 5 - 2;
    }
  }
}

/// A flat box filled by [paintCrayon]; any other color is painted flat. It is
/// still a [BoxDecoration], so its color reads like that of any flat box.
class CrayonDecoration extends BoxDecoration {
  const CrayonDecoration(Color color) : super(color: color);

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _CrayonPainter(color!);
}

class _CrayonPainter extends BoxPainter {
  _CrayonPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null || size.isEmpty) return;
    final area = offset & size;
    if (!isCrayonYellow(color)) {
      canvas.drawRect(area, Paint()..color = color);
      return;
    }
    canvas.save();
    canvas.clipRect(area);
    paintCrayon(canvas, area, color);
    canvas.restore();
  }
}
