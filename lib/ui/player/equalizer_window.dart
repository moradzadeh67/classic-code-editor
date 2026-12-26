import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../services/music_service.dart';
import '../../services/theme_service.dart';
import 'player_view.dart';
import 'player_widgets.dart';

/// The equalizer of the music player, with its presets.
class EqualizerWindow extends StatelessWidget {
  const EqualizerWindow({
    super.key,
    required this.service,
    required this.onDrag,
  });

  final MusicService service;

  /// The title bar was dragged by this much.
  final ValueChanged<Offset> onDrag;

  static const double width = 480;
  static const double height = 8 + 20 + 2 + _screenHeight + 36;

  static const double _screenWidth = width - 8;
  static const double _screenHeight = 210;

  /// Left of the first band, and the width of one.
  static const double _left = 34;
  static const double _column = (_screenWidth - _left - 6) / 13;

  /// Where +12 and -12 dB are.
  static const double _top = 34;
  static const double _bottom = 178;

  void _move(Offset at) {
    final band = ((at.dx - _left) / _column).floor().clamp(
      0,
      MusicService.eqFrequencies.length - 1,
    );
    final gain =
        MusicService.eqRange -
        (at.dy - _top) / (_bottom - _top) * 2 * MusicService.eqRange;
    unawaited(service.setEqBand(band, gain));
  }

  void _save() => unawaited(service.saveEqualizer());

  @override
  Widget build(BuildContext context) {
    final view = PlayerViewController.instance;
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) => Container(
        width: width,
        height: height,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: PlayerPalette.white,
          border: Border.all(color: PlayerPalette.black, width: 2),
        ),
        child: Column(
          children: [
            _titleBar(view),
            const SizedBox(height: 2),
            GestureDetector(
              key: const ValueKey<String>('equalizer-bands'),
              onTapDown: (details) => _move(details.localPosition),
              onTapUp: (_) => _save(),
              onPanUpdate: (details) => _move(details.localPosition),
              onPanEnd: (_) => _save(),
              child: CustomPaint(
                size: const Size(_screenWidth, _screenHeight),
                painter: _BandsPainter(service.eqGains, service.eqOn),
              ),
            ),
            SizedBox(
              height: 36,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final name in MusicService.eqPresets.keys)
                    PlayerKey(
                      key: ValueKey<String>('equalizer-$name'),
                      // As wide as its name.
                      width: name.length * 7.5 + 16,
                      height: 24,
                      shadedAll: true,
                      pressed: service.eqPreset == name,
                      face: service.eqPreset == name
                          ? PlayerPalette.orange
                          : PlayerPalette.keyFace,
                      onTap: () => unawaited(service.setEqPreset(name)),
                      child: PlayerWords(name, size: 11),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _titleBar(PlayerViewController view) {
    return Container(
      height: 20,
      color: PlayerPalette.titleBar,
      padding: const EdgeInsets.only(left: 6),
      child: Row(
        children: [
          Expanded(
            child: MouseRegion(
              cursor: SystemMouseCursors.move,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (details) => onDrag(details.delta),
                child: const SizedBox(
                  height: 20,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PlayerWords(
                      'Equalizer',
                      size: 12,
                      color: PlayerPalette.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
          PlayerKey(
            key: const ValueKey<String>('equalizer-on'),
            width: 52,
            height: 18,
            pressed: service.eqOn,
            face: service.eqOn ? PlayerPalette.green : PlayerPalette.keyFace,
            onTap: () => unawaited(service.toggleEq()),
            child: PlayerWords(service.eqOn ? 'EQ ON' : 'EQ OFF', size: 10),
          ),
          const SizedBox(width: 2),
          PlayerKey(
            key: const ValueKey<String>('equalizer-bass'),
            width: 40,
            height: 18,
            pressed: service.bass,
            face: service.bass ? PlayerPalette.orange : PlayerPalette.keyFace,
            onTap: () => unawaited(service.toggleBass()),
            child: const PlayerWords('BASS', size: 10),
          ),
          GestureDetector(
            key: const ValueKey<String>('equalizer-close'),
            behavior: HitTestBehavior.opaque,
            onTap: view.toggleEqualizer,
            child: const SizedBox(
              width: 22,
              height: 20,
              child: Icon(
                Icons.close_sharp,
                size: 14,
                color: PlayerPalette.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A column of lamps per band with a handle each, on black.
class _BandsPainter extends CustomPainter {
  _BandsPainter(this.gains, this.on);

  final List<double> gains;
  final bool on;

  static const double _zero =
      (EqualizerWindow._top + EqualizerWindow._bottom) / 2;
  static const double _perDb =
      (EqualizerWindow._bottom - EqualizerWindow._top) /
      (2 * MusicService.eqRange);

  void _text(Canvas canvas, String text, Offset centre, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'CMUTypewriter',
          fontSize: 12,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, centre - painter.size.center(Offset.zero));
    painter.dispose();
  }

  Color _lamp(int db) => db > 7
      ? PlayerPalette.red
      : db > 0
      ? PlayerPalette.orange
      : db == 0
      ? PlayerPalette.green
      : db > -8
      ? PlayerPalette.cyan
      : PlayerPalette.blue;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = PlayerPalette.black);
    for (final (db, color) in [
      (12, PlayerPalette.red),
      (0, PlayerPalette.green),
      (-12, PlayerPalette.cyan),
    ]) {
      final y = _zero - db * _perDb;
      _text(canvas, db > 0 ? '+$db' : '$db', Offset(17, y), color);
      for (var x = EqualizerWindow._left; x < size.width - 6; x += 9) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x + 4, y),
          Paint()..color = PlayerPalette.blue,
        );
      }
    }
    final curve = <Offset>[];
    for (var band = 0; band < gains.length; band++) {
      final x = EqualizerWindow._left + (band + 0.5) * EqualizerWindow._column;
      final value = gains[band].round();
      for (var db = -12; db <= 12; db++) {
        final lit = db == 0 || (db > 0 ? db <= value : db >= value);
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(x, _zero - db * _perDb),
            width: 16,
            height: 4,
          ),
          Paint()..color = _lamp(db).withValues(alpha: lit && on ? 1 : 0.14),
        );
      }
      curve.add(Offset(x, _zero - gains[band] * _perDb));
      _text(
        canvas,
        value > 0 ? '+$value' : '$value',
        Offset(x, 14),
        PlayerPalette.amber,
      );
      _text(
        canvas,
        MusicService.eqFrequencies[band],
        Offset(x, 196),
        PlayerPalette.green,
      );
    }
    canvas.drawPath(
      Path()..addPolygon(curve, false),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = PlayerPalette.green.withValues(alpha: on ? 1 : 0.3),
    );
    for (final point in curve) {
      final handle = Rect.fromCenter(center: point, width: 24, height: 10);
      canvas.drawRect(handle, Paint()..color = PlayerPalette.white);
      canvas.drawRect(
        Rect.fromCenter(center: point, width: 24, height: 2),
        Paint()..color = PlayerPalette.blue,
      );
    }
  }

  @override
  bool shouldRepaint(_BandsPainter old) => old.on != on || old.gains != gains;
}
