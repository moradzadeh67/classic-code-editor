import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/music_service.dart';
import '../../services/theme_service.dart';
import 'mini_player_bar.dart';
import 'player_view.dart';
import 'player_widgets.dart';
import 'visualizer_levels.dart';

/// The visualizer window of the music player: neon columns that follow the
/// song, its time and its name on black. A click on the picture changes the
/// [VisualizerMode]. Dragging the picture or the title moves it anywhere in the
/// window (also out of the Console area); the title bar docks, resizes and
/// closes it.
///
/// The spectrum is only asked for while this widget is on screen.
class VisualizerBox extends StatefulWidget {
  const VisualizerBox({super.key, required this.service});

  final MusicService service;

  static double widthFor({required bool small}) => small ? 360 : 480;

  /// Frame, title bar, gap and the 400 x 240 screen.
  static double heightFor(double width) => 30 + (width - 8) * 240 / 400;

  @override
  State<VisualizerBox> createState() => _VisualizerBoxState();
}

class _VisualizerBoxState extends State<VisualizerBox> {
  static const Duration _frame = Duration(milliseconds: 40);

  final PlayerViewController _view = PlayerViewController.instance;

  final VisualizerLevels _levels = VisualizerLevels(16);
  final ValueNotifier<int> _repaint = ValueNotifier<int>(0);
  Timer? _timer;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_frame, (_) => unawaited(_tick()));
    widget.service.addListener(_redraw);
    _view.addListener(_redraw);
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.service.removeListener(_redraw);
    _view.removeListener(_redraw);
    _repaint.dispose();
    super.dispose();
  }

  void _redraw() => _repaint.value++;

  Future<void> _tick() async {
    if (_asking) return;
    final playing = widget.service.isPlaying;
    if (!playing && _levels.isSilent) return;
    _asking = true;
    final spectrum = playing
        ? await widget.service.spectrum()
        : const <double>[];
    _asking = false;
    if (!mounted) return;
    _levels.step(spectrum, _frame.inMilliseconds / 1000);
    _redraw();
  }

  void _drag(Offset delta) {
    // Once floating, the position is known; this state may even be gone, when
    // the drag pulled the box out of the Console area.
    final from = _view.place == VisualizerPlace.floating
        ? _view.floatAt
        : (context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero);
    _view.dragBox(from, delta);
  }

  /// The playing list, between the upper grid and the time; a click opens it.
  /// [scale] is from the screen's 400 x 240 space.
  Widget _listName(double scale) {
    return Positioned(
      top: 61 * scale,
      left: 130 * scale,
      right: 130 * scale,
      height: 17 * scale,
      child: ListenableBuilder(
        listenable: widget.service,
        builder: (context, _) => Tooltip(
          message: 'Edit this playlist',
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              key: const ValueKey<String>('visualizer-list'),
              behavior: HitTestBehavior.opaque,
              onTap: _view.openPlaylist,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    const Icon(
                      Icons.queue_music_sharp,
                      size: 14,
                      color: PlayerPalette.amber,
                    ),
                    PlayerWords(
                      widget
                          .service
                          .playlists[widget.service.currentPlaylist]
                          .name,
                      size: 13,
                      color: PlayerPalette.amber,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _titleButton(
    String key,
    IconData icon,
    String tooltip,
    VoidCallback onTap,
  ) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        key: ValueKey<String>('visualizer-$key'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 22,
          height: 20,
          child: Icon(icon, size: 14, color: PlayerPalette.white),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = VisualizerBox.widthFor(small: _view.small);
    return Container(
      width: width,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: PlayerPalette.white,
        border: Border.all(color: PlayerPalette.black, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 20,
            color: PlayerPalette.titleBar,
            padding: const EdgeInsets.only(left: 6),
            child: Row(
              children: [
                Expanded(
                  child: MouseRegion(
                    cursor: SystemMouseCursors.move,
                    child: _DragArea(
                      key: const ValueKey<String>('visualizer-title'),
                      onDrag: _drag,
                      child: const SizedBox(
                        height: 20,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: PlayerWords(
                            'Classic Player',
                            size: 12,
                            color: PlayerPalette.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // In the Console area the panel follows the size instead.
                if (_view.place != VisualizerPlace.console)
                  _titleButton(
                    'controls',
                    _view.controlsOpen
                        ? Icons.keyboard_arrow_up_sharp
                        : Icons.keyboard_arrow_down_sharp,
                    _view.controlsOpen ? 'Fold the panel' : 'Show the panel',
                    _view.toggleControls,
                  ),
                if (_view.place != VisualizerPlace.corner)
                  _titleButton(
                    'corner',
                    Icons.north_east_sharp,
                    'Back to the top corner',
                    () => _view.moveTo(VisualizerPlace.corner),
                  ),
                if (_view.place != VisualizerPlace.console)
                  _titleButton(
                    'console',
                    Icons.vertical_align_bottom_sharp,
                    'Put it in the Console area',
                    () => _view.moveTo(VisualizerPlace.console),
                  ),
                _titleButton(
                  'equalizer',
                  Icons.equalizer_sharp,
                  'Equalizer',
                  _view.toggleEqualizer,
                ),
                _titleButton(
                  'size',
                  _view.small ? Icons.add_sharp : Icons.remove_sharp,
                  _view.small ? 'Bigger' : 'Smaller',
                  _view.toggleSize,
                ),
                _titleButton(
                  'close',
                  Icons.close_sharp,
                  'Close',
                  _view.closeVisualizer,
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          _DragArea(
            onDrag: _drag,
            child: GestureDetector(
              key: const ValueKey<String>('visualizer-screen'),
              onTap: _view.nextMode,
              child: AspectRatio(
                aspectRatio: 400 / 240,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: _VisualizerPainter(
                          levels: _levels,
                          service: widget.service,
                          mode: () => _view.mode,
                          repaint: _repaint,
                        ),
                      ),
                    ),
                    _listName((width - 8) / 400),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reports mouse drags over [child]. The recognizer belongs to the pointer, not
/// to this widget, so a drag goes on after the box it started on was replaced
/// by the floating one.
class _DragArea extends StatelessWidget {
  const _DragArea({super.key, required this.onDrag, required this.child});

  final ValueChanged<Offset> onDrag;
  final Widget child;

  void _start(PointerDownEvent event) {
    if (event.buttons != kPrimaryButton) return;
    final recognizer = PanGestureRecognizer();
    void release() => scheduleMicrotask(recognizer.dispose);
    recognizer
      ..onUpdate = ((details) => onDrag(details.delta))
      ..onEnd = ((_) => release())
      ..onCancel = release
      ..addPointer(event);
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: _start,
    child: child,
  );
}

/// Draws the screen in a 400 x 240 space, scaled to the widget.
class _VisualizerPainter extends CustomPainter {
  _VisualizerPainter({
    required this.levels,
    required this.service,
    required this.mode,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final VisualizerLevels levels;
  final MusicService service;
  final VisualizerMode Function() mode;

  static const double _vx = 200;
  static const double _vy = 100;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 400, size.height / 240);
    canvas.clipRect(const Rect.fromLTWH(0, 0, 400, 240));
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 400, 240),
      Paint()..color = PlayerPalette.black,
    );
    _rays(canvas);
    _ceiling(canvas);
    _floor(canvas);
    _bolt(canvas, 52, 34, 1);
    _bolt(canvas, 348, 34, -1);
    _lettering(canvas);
    _progress(canvas);
  }

  void _rays(Canvas canvas) {
    final paint = Paint()
      ..color = PlayerPalette.blue
      ..strokeWidth = 2.4;
    const rays = [
      (12.0, 46.0, 128.0, 88.0),
      (12.0, 70.0, 116.0, 92.0),
      (34.0, 198.0, 122.0, 148.0),
      (12.0, 168.0, 118.0, 140.0),
    ];
    for (final (x0, y0, x1, y1) in rays) {
      for (final (from, to) in [
        (Offset(x0, y0), Offset(x1, y1)),
        (Offset(400 - x0, y0), Offset(400 - x1, y1)),
      ]) {
        final length = (to - from).distance;
        final unit = (to - from) / length;
        var at = 0.0;
        // Long dashes at the edge, dots towards the centre.
        for (final dash in const [18.0, 14.0, 11.0, 8.0, 6.0, 4.0, 2.4, 2.4]) {
          if (at + dash > length) break;
          canvas.drawLine(from + unit * at, from + unit * (at + dash), paint);
          at += dash + 4;
        }
      }
    }
  }

  /// One trapezoid of a perspective grid.
  void _tile(
    Canvas canvas,
    int column,
    int columns,
    double top,
    double bottom,
    double step,
    Color color,
    bool lit, {
    double vanishing = _vy,
  }) {
    double x(double c, double y) =>
        _vx + (c - columns / 2) * step * (y - vanishing).abs();
    final path = Path()
      ..moveTo(x(column + .12, top), top)
      ..lineTo(x(column + .88, top), top)
      ..lineTo(x(column + .88, bottom), bottom)
      ..lineTo(x(column + .12, bottom), bottom)
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = lit ? color : color.withValues(alpha: 0.13),
    );
  }

  void _ceiling(Canvas canvas) {
    const colors = PlayerPalette.ceiling; // top (far up) to bottom
    // Lower rows are further away: flatter as well as narrower.
    const heights = [7.8, 6.7, 5.6, 4.6, 3.6, 2.7];
    for (var column = 0; column < 7; column++) {
      var top = 12.0;
      for (var row = 0; row < colors.length; row++) {
        _tile(
          canvas,
          column,
          7,
          top,
          top + heights[row],
          0.3,
          colors[row],
          // Seven columns out of sixteen bands, taken across the range.
          levels.isLit(
            mode(),
            column * 2 + 1,
            colors.length - 1 - row,
            colors.length,
          ),
        );
        top += heights[row] + 2.7;
      }
    }
  }

  void _floor(Canvas canvas) {
    const colors = PlayerPalette.floor; // far (top) to near (bottom)
    const heights = [2.8, 3.6, 4.5, 5.7, 7.1, 9.0, 12.0]; // far to near
    for (var column = 0; column < 9; column++) {
      var top = 152.0;
      for (var row = 0; row < colors.length; row++) {
        final height = heights[row];
        _tile(
          canvas,
          column,
          9,
          top,
          top + height,
          0.37,
          colors[row],
          levels.isLit(
            mode(),
            column * 15 ~/ 8,
            colors.length - 1 - row,
            colors.length,
          ),
          vanishing: 125,
        );
        top += height + 2.6;
      }
    }
  }

  /// An electric bolt with red and yellow sparks at its tip.
  void _bolt(Canvas canvas, double cx, double cy, double mirror) {
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(mirror * 0.55, 0.55);
    canvas.translate(-30, -32);
    Path path(List<(double, double)> points) =>
        Path()..addPolygon([for (final (x, y) in points) Offset(x, y)], true);
    final body = path(const [
      (46, 0),
      (18, 31),
      (31, 32),
      (3, 64),
      (50, 26),
      (36, 25),
      (58, 0),
    ]);
    canvas.drawPath(
      body,
      Paint()
        ..color = PlayerPalette.blue
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(body, Paint()..color = PlayerPalette.boltBody);
    canvas.drawPath(
      path(const [
        (49, 3),
        (25, 29),
        (38, 30),
        (16, 52),
        (42, 28),
        (30, 27),
        (53, 3),
      ]),
      Paint()..color = PlayerPalette.boltCore,
    );
    const tip = Offset(3, 64);
    const sparks = [
      Offset(-11, -2),
      Offset(-8, 7),
      Offset(0, 11),
      Offset(9, 6),
      Offset(-12, -9),
      Offset(12, -1),
    ];
    for (var i = 0; i < sparks.length; i++) {
      canvas.drawLine(
        tip,
        tip + sparks[i],
        Paint()
          ..strokeWidth = 2.5
          ..color = i.isOdd ? PlayerPalette.red : PlayerPalette.sparkYellow,
      );
    }
    canvas.drawCircle(tip, 4, Paint()..color = PlayerPalette.sparkYellow);
    canvas.restore();
  }

  /// Text with its baseline at [y]; [align] places it around [x].
  double _text(
    Canvas canvas,
    String text,
    double x,
    double y,
    double size,
    Color color, {
    TextAlign align = TextAlign.center,
    String family = 'CMUTypewriter',
    double maxWidth = 300,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: family,
          fontFamilyFallback: const ['CMUTypewriter'],
          fontSize: size,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    final left = switch (align) {
      TextAlign.left => x,
      TextAlign.right => x - painter.width,
      _ => x - painter.width / 2,
    };
    final baseline = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    painter.paint(canvas, Offset(left, y - baseline));
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// Room between two digits of the big time.
  static const double _digitGap = 4;

  /// The big time, in one of the editor's bundled faces, from [x] (its right
  /// end with [alignRight]) on the baseline 108.
  void _time(
    Canvas canvas,
    String digits,
    double x, {
    bool alignRight = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: digits,
        style: const TextStyle(
          fontFamily: 'RecursiveMonoCasual',
          fontSize: 40,
          letterSpacing: _digitGap,
          color: PlayerPalette.time,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // The spacing also follows the last digit.
    final left = alignRight ? x - painter.width + _digitGap : x;
    final baseline = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    painter.paint(canvas, Offset(left, 108 - baseline));
    painter.dispose();
  }

  void _lettering(Canvas canvas) {
    const digits = 'Trattatello'; // a macOS system face
    _text(canvas, 'MP3', 42, 104.5, 15, PlayerPalette.green);
    _text(
      canvas,
      'VOL ${(service.volume * 100).round()}',
      42,
      124.5,
      13,
      PlayerPalette.red,
    );
    _text(
      canvas,
      'VIS ${mode().index + 1}',
      358,
      104.5,
      15,
      PlayerPalette.yellow,
    );
    _text(
      canvas,
      service.isPlaying ? 'PLAY' : 'STOP',
      358,
      124.5,
      13,
      PlayerPalette.cyan,
    );

    if (service.bass) {
      _text(canvas, 'BASS', 42, 144.5, 13, PlayerPalette.orange);
    }
    if (service.eqOn && service.eqPreset != 'FLAT') {
      _text(canvas, 'EQ', 358, 144.5, 13, PlayerPalette.green);
    }

    final time = service.position;
    final seconds = (time.inSeconds % 60).toString().padLeft(2, '0');
    _time(
      canvas,
      '${time.inMinutes}'.padLeft(2, '0'),
      _vx - 11,
      alignRight: true,
    );
    _time(canvas, seconds, _vx + 11);
    for (final y in const [87.0, 101.0]) {
      canvas.drawCircle(
        Offset(_vx, y),
        4.6,
        Paint()..color = PlayerPalette.black,
      );
      canvas.drawCircle(
        Offset(_vx, y),
        3.6,
        Paint()..color = PlayerPalette.white,
      );
    }
    _text(
      canvas,
      service.error ?? service.title ?? 'Choose a music folder',
      _vx,
      137,
      service.error == null ? 20 : 13,
      service.error == null ? PlayerPalette.green : PlayerPalette.red,
      maxWidth: 230,
    );
    _text(
      canvas,
      formatSongTime(service.position),
      12,
      222,
      15,
      PlayerPalette.green,
      align: TextAlign.left,
      family: digits,
    );
    _text(
      canvas,
      formatSongTime(service.duration),
      388,
      222,
      15,
      PlayerPalette.red,
      align: TextAlign.right,
      family: digits,
    );
  }

  void _progress(Canvas canvas) {
    final length = service.duration.inMilliseconds;
    final done = length == 0
        ? 0
        : (service.position.inMilliseconds / length * 48).round();
    for (var i = 0; i < 48; i++) {
      final color = i < 11
          ? PlayerPalette.blue
          : i < 18
          ? PlayerPalette.green
          : PlayerPalette.orange;
      canvas.drawRect(
        Rect.fromLTWH(14 + i * 7.8, 228, 5.4, 5),
        Paint()..color = i < done ? color : color.withValues(alpha: 0.12),
      );
    }
  }

  @override
  bool shouldRepaint(_VisualizerPainter old) => true;
}
