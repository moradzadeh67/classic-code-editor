import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../services/music_service.dart';
import '../../services/theme_service.dart';
import 'pencil_player.dart';
import 'player_view.dart';
import 'player_widgets.dart';

/// The narrow upright control panel of the music player.
class PlayerPanel extends StatelessWidget {
  const PlayerPanel({super.key, required this.service});

  final MusicService service;

  static const double width = 104;

  Widget _icon(String key, IconData icon, VoidCallback onTap) => PlayerKey(
    key: ValueKey<String>('panel-$key'),
    pencil: PencilPlayer.active,
    face: PencilPlayer.active ? PencilPlayer.keyFace : PlayerPalette.keyFace,
    onTap: onTap,
    child: Icon(icon, size: 14, color: PencilPlayer.ink),
  );

  /// A coloured push bar with its name under it.
  Widget _colorKey(String key, String name, Color color, VoidCallback onTap) {
    return GestureDetector(
      key: ValueKey<String>('panel-$key'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlayerKey(
            width: 40,
            height: 16,
            pencil: PencilPlayer.active,
            face: _keyColor(color),
            onTap: onTap,
            child: const SizedBox.shrink(),
          ),
          const SizedBox(height: 2),
          PlayerWords(name, color: PencilPlayer.ink),
        ],
      ),
    );
  }

  /// The neon colors of the bars, turned into the theme's own.
  static Color _keyColor(Color color) {
    if (!PencilPlayer.active) return color;
    if (color == PlayerPalette.black) return PencilPlayer.ink;
    if (color == PlayerPalette.keyPressed) return PencilPlayer.keyFace;
    return PencilPlayer.accent;
  }

  /// The black dial with its red and white rings.
  Widget _source() {
    if (PencilPlayer.active) {
      return SizedBox(
        width: 64,
        height: 64,
        child: CustomPaint(
          painter: _SketchedDialPainter(),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              PlayerWords('SOURCE', size: 10, color: PencilPlayer.ink),
              const SizedBox(height: 6),
              PlayerWords('MP3', color: PencilPlayer.ink),
            ],
          ),
        ),
      );
    }
    Widget ring(Color color, double width, Widget child) => Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: PlayerPalette.black,
        border: Border.all(color: color, width: width),
      ),
      child: child,
    );
    return SizedBox(
      width: 64,
      height: 64,
      child: ring(
        PlayerPalette.red,
        4,
        ring(
          PlayerPalette.white,
          2,
          const Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 12,
                child: PlayerWords(
                  'SOURCE',
                  size: 10,
                  color: PlayerPalette.white,
                ),
              ),
              Positioned(
                top: 29,
                child: PlayerWords('MP3', color: PlayerPalette.white),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _volume() {
    double drag = 0;
    return Tooltip(
      message: 'Volume: drag up or down, or click a side',
      child: GestureDetector(
        key: const ValueKey<String>('panel-volume'),
        onTapUp: (details) => unawaited(
          service.changeVolume(
            details.localPosition.dx < 33
                ? -MusicService.volumeStep
                : MusicService.volumeStep,
          ),
        ),
        onVerticalDragUpdate: (details) {
          drag -= details.delta.dy;
          if (drag.abs() < 8) return;
          final step = drag > 0
              ? MusicService.volumeStep
              : -MusicService.volumeStep;
          drag = 0;
          unawaited(service.changeVolume(step));
        },
        child: CustomPaint(
          size: const Size(66, 66),
          painter: _KnobPainter(service.volume),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = PlayerViewController.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([service, view, ThemeService.instance]),
      builder: (context, _) => Container(
        width: width,
        decoration: PencilPlayer.body(
          BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [PlayerPalette.white, PlayerPalette.ice],
            ),
            border: Border.all(color: PlayerPalette.black, width: 2),
          ),
        ),
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 20,
              decoration: PencilPlayer.titleBar(),
              padding: const EdgeInsets.only(left: 6),
              child: Row(
                children: [
                  Expanded(
                    child: PlayerWords(
                      'Player',
                      size: 12,
                      color: PencilPlayer.titleInk,
                    ),
                  ),
                  GestureDetector(
                    key: const ValueKey<String>('panel-close'),
                    behavior: HitTestBehavior.opaque,
                    onTap: view.togglePanel,
                    child: SizedBox(
                      width: 22,
                      height: 20,
                      child: Icon(
                        Icons.close_sharp,
                        size: 14,
                        color: PencilPlayer.titleInk,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            _source(),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _icon(
                  'previous',
                  Icons.skip_previous_sharp,
                  () => unawaited(service.previous()),
                ),
                _icon('play', Icons.play_arrow_sharp, () {
                  if (!service.isPlaying) unawaited(service.togglePlay());
                }),
                _icon(
                  'next',
                  Icons.skip_next_sharp,
                  () => unawaited(service.next()),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _icon('pause', Icons.pause_sharp, () {
                  if (service.isPlaying) unawaited(service.togglePlay());
                }),
                _icon(
                  'stop',
                  Icons.stop_sharp,
                  () => unawaited(service.stop()),
                ),
                TapRegion(
                  groupId: kPlaylistTapGroup,
                  child: _icon(
                    'eject',
                    Icons.queue_music_sharp,
                    view.togglePlaylist,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _volume(),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _colorKey('vis', 'VIS', PlayerPalette.black, view.nextMode),
                _colorKey(
                  'shuffle',
                  service.shuffle ? 'SHUF ON' : 'SHUF',
                  service.shuffle
                      ? PlayerPalette.yellow
                      : PlayerPalette.keyPressed,
                  () => unawaited(service.toggleShuffle()),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _colorKey(
                  'bass',
                  service.bass ? 'BASS ON' : 'BASS',
                  service.bass
                      ? PlayerPalette.orange
                      : PlayerPalette.keyPressed,
                  () => unawaited(service.toggleBass()),
                ),
                _colorKey(
                  'equalizer',
                  'EQ',
                  PlayerPalette.purple,
                  view.toggleEqualizer,
                ),
              ],
            ),
            const SizedBox(height: 8),
            PlayerKey(
              key: const ValueKey<String>('panel-repeat'),
              width: 86,
              height: 24,
              pressed: service.repeat,
              pencil: PencilPlayer.active,
              face: !PencilPlayer.active
                  ? PlayerPalette.keyFace
                  : service.repeat
                  ? PencilPlayer.accent
                  : PencilPlayer.keyFace,
              onTap: () => unawaited(service.toggleRepeat()),
              child: PlayerWords(
                service.repeat ? 'REPEAT ON' : 'REPEAT',
                size: 12,
                color: service.repeat ? PlayerPalette.black : PencilPlayer.ink,
              ),
            ),
            const SizedBox(height: 4),
            PlayerKey(
              key: const ValueKey<String>('panel-screen'),
              width: 86,
              height: 24,
              pressed: view.place != VisualizerPlace.closed,
              pencil: PencilPlayer.active,
              face: !PencilPlayer.active
                  ? PlayerPalette.keyFace
                  : view.place != VisualizerPlace.closed
                  ? PencilPlayer.accent
                  : PencilPlayer.keyFace,
              onTap: view.toggleVisualizer,
              child: PlayerWords(
                'SCREEN',
                size: 12,
                color: view.place != VisualizerPlace.closed
                    ? PlayerPalette.black
                    : PencilPlayer.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The round volume knob: a ring of ticks and a dot that turns with [value].
class _KnobPainter extends CustomPainter {
  _KnobPainter(this.value) : theme = ThemeService.instance.currentTheme;

  final double value;

  /// Another theme draws another knob.
  final ThemeType theme;

  /// The same knob drawn by hand.
  void _sketch(Canvas canvas, Offset centre, double radius) {
    PencilPlayer.disc(canvas, centre, radius - 1, PencilPlayer.keyFace);
    final tick = Paint()
      ..color = PencilPlayer.ink
      ..strokeWidth = 1.4;
    for (var i = 0; i < 20; i++) {
      final angle = i * math.pi / 10;
      canvas.drawLine(
        centre + Offset.fromDirection(angle, radius - 8),
        centre + Offset.fromDirection(angle, radius - 4),
        tick,
      );
    }
    PencilPlayer.disc(canvas, centre, radius - 11, PencilPlayer.paper);
    final angle = math.pi * (0.75 + 1.5 * value);
    PencilPlayer.disc(
      canvas,
      centre + Offset.fromDirection(angle, radius - 19),
      4,
      PencilPlayer.accent,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.width / 2;
    Offset at(double angle, double distance) =>
        centre + Offset(math.cos(angle), math.sin(angle)) * distance;
    if (PencilPlayer.active) {
      _sketch(canvas, centre, radius);
      return;
    }
    canvas.drawCircle(centre, radius, Paint()..color = PlayerPalette.black);
    canvas.drawCircle(centre, radius - 3, Paint()..color = PlayerPalette.white);
    for (var i = 0; i < 20; i++) {
      final angle = i * math.pi / 10;
      canvas.drawLine(
        at(angle, radius - 8),
        at(angle, radius - 4),
        Paint()
          ..color = PlayerPalette.black
          ..strokeWidth = 2,
      );
    }
    canvas.drawCircle(centre, radius - 9, Paint()..color = PlayerPalette.black);
    canvas.drawCircle(centre, radius - 11, Paint()..color = PlayerPalette.red);
    canvas.drawCircle(
      centre,
      radius - 15,
      Paint()..color = PlayerPalette.white,
    );
    // From half past seven (silent) round to half past four (full).
    final angle = math.pi * (0.75 + 1.5 * value);
    canvas.drawCircle(
      at(angle, radius - 20),
      3.5,
      Paint()..color = PlayerPalette.blue,
    );
  }

  @override
  bool shouldRepaint(_KnobPainter old) =>
      old.value != value || old.theme != theme;
}

/// The two rings around "SOURCE MP3", drawn by hand.
class _SketchedDialPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    PencilPlayer.disc(canvas, centre, size.width / 2 - 1, PencilPlayer.accent);
    PencilPlayer.disc(canvas, centre, size.width / 2 - 6, PencilPlayer.paper);
  }

  @override
  bool shouldRepaint(_SketchedDialPainter old) => true;
}
