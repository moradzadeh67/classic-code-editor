import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';

/// The toolbar's 16x16 pixel-art icons, in the style of a Windows 9x IDE.
///
/// Original artwork drawn for this app (no bitmaps are copied from any other
/// product). Each icon is a 16x16 grid of characters, one per pixel, looked up
/// in [_palette]; `.` is transparent. The palette is fixed on purpose: like
/// the bitmaps of the era, the icons keep their colors on every theme.
enum RetroToolbarIconType {
  newFile,
  open,
  save,
  analyze,
  cut,
  copy,
  paste,
  undo,
  redo,
  run,
  stop,
  debug,
  stepOver,
  stepInto,
  stepOut,
  resume,

  /// `Animate`: a green arrow with motion lines (slow-motion stepping).
  animate,

  /// Shown instead of [animate] while the animation runs.
  pauseAnimation,

  /// Opens / closes the Live Values pane: rings around a green dot.
  liveValues,
}

/// Classic 16-color palette (plus brown and amber for the clipboard and the
/// folder).
const Map<String, Color> _palette = <String, Color>{
  'k': Color(0xFF000000), // black
  'w': Color(0xFFFFFFFF), // white
  'g': Color(0xFFC0C0C0), // light gray
  'd': Color(0xFF808080), // dark gray
  'n': Color(0xFF000080), // navy
  'y': Color(0xFFFFFF00), // yellow
  'o': Color(0xFFD8A800), // amber (folder back)
  'u': Color(0xFF996633), // brown (clipboard)
  'r': Color(0xFFFF0000), // red
  'G': Color(0xFF008000), // green
  'l': Color(0xFF00FF00), // lime (the Live Values dot)
};

const List<String> _newFile = <String>[
  '................',
  '...kkkkkkk......',
  '...kwwwwwkk.....',
  '...kwwwwwkwk....',
  '...kwwwwwkkkk...',
  '...kwwwwwwwwk...',
  '...kwwwwwwwwk...',
  '...kwwwwwwwwk...',
  '...kwwwwwwwwk...',
  '...kwwwwwwwwk...',
  '...kwwwwwwwwk...',
  '...kwwwwwwwwk...',
  '...kwwwwwwwwk...',
  '...kwwwwwwwwk...',
  '...kkkkkkkkkk...',
  '................',
];

const List<String> _open = <String>[
  '................',
  '................',
  '................',
  '.kkkkk..........',
  'koooook.........',
  'kooooookkkkkkk..',
  'koooooooooooook.',
  'koookkkkkkkkkkkk',
  'kookyyyyyyyyyyk.',
  'kokyyyyyyyyyyk..',
  'kkyyyyyyyyyyk...',
  'kkkkkkkkkkkk....',
  '................',
  '................',
  '................',
  '................',
];

const List<String> _save = <String>[
  '................',
  '.kkkkkkkkkkkkkk.',
  '.knwwwwwwwwwwnk.',
  '.knwwwwwwwwwwnk.',
  '.knwwwwwwwwwwnk.',
  '.knwwwwwwwwwwnk.',
  '.knnnnnnnnnnnnk.',
  '.knnnnnnnnnnnnk.',
  '.knnggggggggnnk.',
  '.knngkkgggggnnk.',
  '.knngkkgggggnnk.',
  '.knngkkgggggnnk.',
  '.kknggggggggnnk.',
  '..kkkkkkkkkkkkk.',
  '................',
  '................',
];

const List<String> _analyze = <String>[
  '................',
  '................',
  '................',
  '................',
  '............GG..',
  '...........GGG..',
  '..........GGG...',
  '..GG.....GGG....',
  '..GGG...GGG.....',
  '...GGG.GGG......',
  '....GGGGG.......',
  '.....GGG........',
  '......G.........',
  '................',
  '................',
  '................',
];

const List<String> _cut = <String>[
  '................',
  '....k.....k.....',
  '....k.....k.....',
  '....kk...kk.....',
  '.....k...k......',
  '.....kk.kk......',
  '......kkk.......',
  '.......k........',
  '......nkn.......',
  '....nnn.nnn.....',
  '...n..n.n..n....',
  '...n..n.n..n....',
  '...n..n.n..n....',
  '....nn...nn.....',
  '................',
  '................',
];

const List<String> _copy = <String>[
  'kkkkkkk.........',
  'kwwwwwk.........',
  'kwkkkwk.........',
  'kwwwwwk.........',
  'kwkkkwk.........',
  'kwwwwkkkkkkkk...',
  'kwkkkkwwwwwwk...',
  'kwwwwkwkkkkwk...',
  'kkkkkkwwwwwwk...',
  '.....kwkkkkwk...',
  '.....kwwwwwwk...',
  '.....kwkkkkwk...',
  '.....kwwwwwwk...',
  '.....kkkkkkkk...',
  '................',
  '................',
];

const List<String> _paste = <String>[
  '......kkkk......',
  '..kkkkgddgkkkk..',
  '.kuuukggggkuuuk.',
  '.kuuuukkkkuuuuk.',
  '.kuuuuuuuuuuuuk.',
  '.kuuuuukkkkkkkkk',
  '.kuuuuukwwwwwwwk',
  '.kuuuuukwkkkkkwk',
  '.kuuuuukwwwwwwwk',
  '.kuuuuukwkkkkkwk',
  '.kuuuuukwwwwwwwk',
  '.kuuuuukwkkkwwwk',
  '.kuuuuukwwwwwwwk',
  '.kkkkkkkkkkkkkkk',
  '................',
  '................',
];

const List<String> _run = <String>[
  '................',
  '................',
  '................',
  '......G.........',
  '......GG........',
  '......GGG.......',
  '......GGGG......',
  '......GGGGG.....',
  '......GGGGGG....',
  '......GGGGG.....',
  '......GGGG......',
  '......GGG.......',
  '......GG........',
  '......G.........',
  '................',
  '................',
];

const List<String> _stop = <String>[
  '................',
  '................',
  '................',
  '................',
  '....rrrrrrrr....',
  '....rrrrrrrr....',
  '....rrrrrrrr....',
  '....rrrrrrrr....',
  '....rrrrrrrr....',
  '....rrrrrrrr....',
  '....rrrrrrrr....',
  '....rrrrrrrr....',
  '................',
  '................',
  '................',
  '................',
];

const List<String> _stepOver = <String>[
  '................',
  '................',
  '.....nnnnn......',
  '....n.....n.....',
  '...n.......n....',
  '...n.......n....',
  '...n.....nnnnn..',
  '...n......nnn...',
  '...........n....',
  '................',
  '................',
  '......kkk.......',
  '......kkk.......',
  '......kkk.......',
  '................',
  '................',
];

const List<String> _stepInto = <String>[
  '................',
  '.......n........',
  '.......n........',
  '.......n........',
  '.......n........',
  '.......n........',
  '....n..n..n.....',
  '.....n.n.n......',
  '......nnn.......',
  '.......n........',
  '................',
  '......kkk.......',
  '......kkk.......',
  '......kkk.......',
  '................',
  '................',
];

const List<String> _stepOut = <String>[
  '................',
  '.......n........',
  '......nnn.......',
  '.....n.n.n......',
  '....n..n..n.....',
  '.......n........',
  '.......n........',
  '.......n........',
  '.......n........',
  '................',
  '................',
  '......kkk.......',
  '......kkk.......',
  '......kkk.......',
  '................',
  '................',
];

const List<String> _resume = <String>[
  '................',
  '................',
  '................',
  '...nn.n.........',
  '...nn.nn........',
  '...nn.nnn.......',
  '...nn.nnnn......',
  '...nn.nnnnn.....',
  '...nn.nnnnnn....',
  '...nn.nnnnn.....',
  '...nn.nnnn......',
  '...nn.nnn.......',
  '...nn.nn........',
  '...nn.n.........',
  '................',
  '................',
];

const List<String> _animate = <String>[
  '................',
  '................',
  '................',
  '.........G......',
  '.........GG.....',
  '..dd.....GGG....',
  '.....GGGGGGGG...',
  'dddd.GGGGGGGGG..',
  '.....GGGGGGGG...',
  '..dd.....GGG....',
  '.........GG.....',
  '.........G......',
  '................',
  '................',
  '................',
  '................',
];

const List<String> _pauseAnimation = <String>[
  '................',
  '................',
  '................',
  '....nnn..nnn....',
  '....nnn..nnn....',
  '....nnn..nnn....',
  '....nnn..nnn....',
  '....nnn..nnn....',
  '....nnn..nnn....',
  '....nnn..nnn....',
  '....nnn..nnn....',
  '....nnn..nnn....',
  '....nnn..nnn....',
  '................',
  '................',
  '................',
];

/// Live Values: a dark disc with two white rings and a lime dot in the middle.
/// The one icon on an 18x18 grid (the button has room for it); it is drawn in
/// an 18 px box, still one logical pixel per icon pixel.
const List<String> _liveValues = <String>[
  '........ww........',
  '.....wwwwwwww.....',
  '...wwwkkkkkkwww...',
  '..wwwkkkkkkkkwww..',
  '..wwkkkwwwwkkkww..',
  '.wwkkkwkkkkwkkkww.',
  '.wkkkwkkkkkkwkkkw.',
  '.wkkwkkkllkkkwkkw.',
  'wwkkwkkllllkkwkkww',
  'wwkkwkkllllkkwkkww',
  '.wkkwkkkllkkkwkkw.',
  '.wkkkwkkkkkkwkkkw.',
  '.wwkkkwkkkkwkkkww.',
  '..wwkkkwwwwkkkww..',
  '..wwwkkkkkkkkwww..',
  '...wwwkkkkkkwww...',
  '.....wwwwwwww.....',
  '........ww........',
];

/// The rows of [type]'s pixel icon (16 rows of 16, 18 of 18 for Live Values),
/// or null for the vector icons: the two arrows (Undo, Redo,
/// [_UTurnArrowPainter]) and the Debug bug ([_BugPainter]).
List<String>? retroToolbarIconRows(RetroToolbarIconType type) => switch (type) {
  RetroToolbarIconType.newFile => _newFile,
  RetroToolbarIconType.open => _open,
  RetroToolbarIconType.save => _save,
  RetroToolbarIconType.analyze => _analyze,
  RetroToolbarIconType.cut => _cut,
  RetroToolbarIconType.copy => _copy,
  RetroToolbarIconType.paste => _paste,
  RetroToolbarIconType.undo || RetroToolbarIconType.redo => null,
  RetroToolbarIconType.run => _run,
  RetroToolbarIconType.stop => _stop,
  RetroToolbarIconType.debug => null,
  RetroToolbarIconType.stepOver => _stepOver,
  RetroToolbarIconType.stepInto => _stepInto,
  RetroToolbarIconType.stepOut => _stepOut,
  RetroToolbarIconType.resume => _resume,
  RetroToolbarIconType.animate => _animate,
  RetroToolbarIconType.pauseAnimation => _pauseAnimation,
  RetroToolbarIconType.liveValues => _liveValues,
};

/// Whether [symbol] is a pixel color of the icon palette (`.` is
/// transparent).
bool isRetroIconPaletteSymbol(String symbol) =>
    symbol == '.' || _palette.containsKey(symbol);

/// Whole-pixel shift that centers the drawn pixels of [rows] in their square
/// cell (the artwork itself may sit a little high or low in its grid).
@visibleForTesting
({int dx, int dy}) centeringShift(List<String> rows) {
  final cell = rows.length;
  var minX = cell, maxX = -1, minY = cell, maxY = -1;
  for (var y = 0; y < rows.length; y++) {
    for (var x = 0; x < rows[y].length; x++) {
      if (rows[y][x] == '.') continue;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
  }
  if (maxX < 0) return (dx: 0, dy: 0);
  final width = maxX - minX + 1;
  final height = maxY - minY + 1;
  return (dx: (cell - width) ~/ 2 - minX, dy: (cell - height) ~/ 2 - minY);
}

/// One toolbar icon at [size] (16 = one logical pixel per icon pixel; the
/// 18x18 Live Values icon is drawn at `size * 18 / 16`), always centered in
/// its box.
///
/// The palette symbols that are drawn differently on a dark theme.
const Map<String, Color> _chalkPalette = <String, Color>{
  'k': Color(0xFFF4F1EA),
  'w': Color(0xFF141414),
  'n': Color(0xFF7FB2FF),
  'G': Color(0xFFCCFF00),
  'r': Color(0xFFFF5A3C),
};

Color? _iconColor(String symbol, bool dark) =>
    (dark ? _chalkPalette[symbol] : null) ?? _palette[symbol];

class RetroToolbarIcon extends StatelessWidget {
  const RetroToolbarIcon(this.type, {super.key, this.size = 16});

  final RetroToolbarIconType type;
  final double size;

  @override
  Widget build(BuildContext context) {
    final rows = retroToolbarIconRows(type);
    final dark = ThemeService.instance.colors.dark;
    final CustomPainter painter = rows != null
        ? _PixelIconPainter(
            rows,
            dark: dark,
            // Its drawing is small inside its grid, so it is drawn larger than
            // its box and uses some of the button's padding.
            zoom: type == RetroToolbarIconType.liveValues ? 22 / 18 : 1,
          )
        : type == RetroToolbarIconType.debug
        ? _BugPainter(dark: dark)
        : _UTurnArrowPainter(
            mirrored: type == RetroToolbarIconType.redo,
            dark: dark,
          );
    // The ladybug takes the same 18px box as Live Values.
    final side = type == RetroToolbarIconType.debug
        ? size * 18 / 16
        : rows == null
        ? size
        : size * rows.length / 16;
    return SizedBox(
      width: side,
      height: side,
      child: CustomPaint(painter: painter),
    );
  }
}

class _PixelIconPainter extends CustomPainter {
  _PixelIconPainter(this.rows, {required this.dark, this.zoom = 1})
    : shift = centeringShift(rows);

  final bool dark;

  /// How much larger than its box the icon is drawn, around the center.
  final double zoom;

  final List<String> rows;
  final ({int dx, int dy}) shift;

  @override
  void paint(Canvas canvas, Size size) {
    final pixel = size.width / rows.length;
    final paint = Paint()..isAntiAlias = false;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(zoom);
    canvas.translate(-size.width / 2, -size.height / 2);
    for (var y = 0; y < rows.length; y++) {
      final row = rows[y];
      for (var x = 0; x < row.length; x++) {
        final color = _iconColor(row[x], dark);
        if (color == null) continue;
        paint.color = color;
        canvas.drawRect(
          Rect.fromLTWH(
            (x + shift.dx) * pixel,
            (y + shift.dy) * pixel,
            pixel,
            pixel,
          ),
          paint,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PixelIconPainter oldDelegate) =>
      oldDelegate.rows != rows || oldDelegate.dark != dark;
}

/// The Undo arrow: a U-turn whose head points left; Redo is its mirror.
///
/// A smooth navy stroke with round ends, drawn on the same 16x16 grid as the
/// pixel icons and centered in it.
class _UTurnArrowPainter extends CustomPainter {
  const _UTurnArrowPainter({required this.mirrored, required this.dark});

  final bool dark;

  final bool mirrored;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 16;
    canvas.save();
    if (mirrored) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.scale(unit);

    final stroke = Paint()
      ..color = _iconColor('n', dark)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Spans x 2.5..13.5 and y 2.5..13.5: centered in the 16x16 cell.
    final body = Path()
      ..moveTo(6, 13)
      ..lineTo(9.5, 13)
      // Half circle around the right side, from the bottom up to the top.
      ..arcToPoint(
        const Offset(9.5, 6),
        radius: const Radius.circular(3.5),
        clockwise: false,
      )
      ..lineTo(3, 6);
    final head = Path()
      ..moveTo(6.2, 2.8)
      ..lineTo(3, 6)
      ..lineTo(6.2, 9.2);

    canvas.drawPath(body, stroke);
    canvas.drawPath(head, stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_UTurnArrowPainter oldDelegate) =>
      oldDelegate.mirrored != mirrored || oldDelegate.dark != dark;
}

/// The Debug icon: a ladybug, drawn as vectors on a 28x28 art box.
///
/// It fills an 18px box, which leaves the button's 4px padding clear on all
/// sides inside its frame.
class _BugPainter extends CustomPainter {
  const _BugPainter({required this.dark});

  final bool dark;

  static const double _viewSide = 28;

  static const Color _black = Color(0xFF1A1A1A);
  static const Color _chalk = Color(0xFFF4F1EA);
  static const Color _red = Color(0xFFD8261C);

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  static Paint _fill(Color color) => Paint()..color = color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.height / _viewSide;
    // On a dark button the thin black parts would vanish: chalk draws them.
    final line = dark ? _chalk : _black;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    // The coordinates below start at (2, 2.5) of the approved drawing.
    canvas.translate(-16, -16.5);

    // Antennae.
    canvas.drawPath(
      Path()
        ..moveTo(13, 7)
        ..cubicTo(12, 4, 10, 2.5, 7.5, 2.5)
        ..moveTo(19, 7)
        ..cubicTo(20, 4, 22, 2.5, 24.5, 2.5),
      _stroke(line, 1.6),
    );

    // Three legs on each side.
    canvas.drawPath(
      Path()
        ..moveTo(8, 14)
        ..lineTo(3, 11)
        ..moveTo(7, 19)
        ..lineTo(2, 19)
        ..moveTo(8, 24)
        ..lineTo(3.5, 28)
        ..moveTo(24, 14)
        ..lineTo(29, 11)
        ..moveTo(25, 19)
        ..lineTo(30, 19)
        ..moveTo(24, 24)
        ..lineTo(28.5, 28),
      _stroke(line, 1.8),
    );

    // Head and eyes.
    const head = Offset(16, 10);
    canvas.drawCircle(head, 5, _fill(_black));
    if (dark) canvas.drawCircle(head, 5, _stroke(_chalk, 1));
    canvas.drawCircle(const Offset(13.8, 8.6), 1.1, _fill(_chalk));
    canvas.drawCircle(const Offset(18.2, 8.6), 1.1, _fill(_chalk));

    // Red shell, its seam, the collar and the spots.
    final shell = Rect.fromCenter(
      center: const Offset(16, 20),
      width: 20,
      height: 21,
    );
    canvas.drawOval(shell, _fill(_red));
    canvas.drawOval(shell, _stroke(_black, 1.4));
    canvas.drawLine(
      const Offset(16, 10),
      const Offset(16, 30.5),
      _stroke(_black, 1.4),
    );
    canvas.drawPath(
      Path()
        ..moveTo(10.5, 13.5)
        ..quadraticBezierTo(16, 9, 21.5, 13.5)
        ..quadraticBezierTo(16, 16, 10.5, 13.5)
        ..close(),
      _fill(_black),
    );
    final spot = _fill(_black);
    canvas.drawCircle(const Offset(11, 19), 2.2, spot);
    canvas.drawCircle(const Offset(21, 19), 2.2, spot);
    canvas.drawCircle(const Offset(12.5, 25.5), 1.8, spot);
    canvas.drawCircle(const Offset(19.5, 25.5), 1.8, spot);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_BugPainter oldDelegate) => oldDelegate.dark != dark;
}
