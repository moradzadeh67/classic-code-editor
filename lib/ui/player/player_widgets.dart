import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import 'pencil_player.dart';

/// Typewriter lettering of the player, sitting in the middle of its line: the
/// face draws high, so it is nudged down.
class PlayerWords extends StatelessWidget {
  const PlayerWords(
    this.text, {
    super.key,
    this.size = 11,
    this.color = PlayerPalette.black,
    this.centered = false,
  });

  final String text;
  final double size;
  final Color color;

  /// Without the drop below the line's middle, for lettering that has to sit
  /// in the middle of a key or a bar.
  final bool centered;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: Offset(0, centered ? 0 : size * 0.13),
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(
          fontFamily: 'CMUTypewriter',
          fontSize: size,
          height: 1,
          leadingDistribution: TextLeadingDistribution.even,
          color: color,
        ),
      ),
    );
  }
}

/// A raised key of the player. It goes in while the mouse holds it; a
/// [pressed] one stays in.
class PlayerKey extends StatefulWidget {
  const PlayerKey({
    super.key,
    required this.child,
    required this.onTap,
    this.width = 28,
    this.height = 22,
    this.face = PlayerPalette.keyFace,
    this.pressed = false,
    this.shadedAll = false,
    this.pencil = false,
    this.dropShadow = false,
  });

  final Widget child;
  final VoidCallback onTap;
  final double width;
  final double height;
  final Color face;
  final bool pressed;

  /// Shaded on all four edges, to stand out on a white ground.
  final bool shadedAll;

  /// Drawn by hand, on a panel of a hand-made theme.
  final bool pencil;

  /// A solid black shadow below and to the right; the key drops onto it.
  final bool dropShadow;

  @override
  State<PlayerKey> createState() => _PlayerKeyState();
}

class _PlayerKeyState extends State<PlayerKey> {
  /// Long enough to be seen after a quick click.
  static const Duration _flash = Duration(milliseconds: 120);

  bool _down = false;
  Timer? _release;

  Widget _sketched(bool sunken) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => _press(),
    onTapUp: (_) => _let(),
    onTapCancel: _let,
    onTap: widget.onTap,
    child: Container(
      width: widget.width,
      height: widget.height,
      decoration: PencilPlayer.key(widget.face, pressed: sunken),
      child: Center(child: widget.child),
    ),
  );

  @override
  void dispose() {
    _release?.cancel();
    super.dispose();
  }

  void _press() {
    _release?.cancel();
    setState(() => _down = true);
  }

  void _let() {
    _release?.cancel();
    _release = Timer(_flash, () => setState(() => _down = false));
  }

  @override
  Widget build(BuildContext context) {
    final sunken = _down || widget.pressed;
    if (widget.pencil) return _sketched(sunken);
    final face = _down
        ? Color.lerp(widget.face, PlayerPalette.black, 0.18)!
        : widget.face;
    final light = BorderSide(
      color: Color.lerp(face, PlayerPalette.white, 0.7)!,
      width: 2,
    );
    final shade = BorderSide(
      color: Color.lerp(face, PlayerPalette.black, 0.45)!,
      width: 2,
    );
    final shadedAll = widget.shadedAll;
    final key = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _press(),
      onTapUp: (_) => _let(),
      onTapCancel: _let,
      onTap: widget.onTap,
      child: Container(
        width: widget.width,
        height: widget.height,
        padding: const EdgeInsets.all(1),
        color: PlayerPalette.black,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: face,
            border: Border(
              top: sunken || shadedAll ? shade : light,
              left: sunken || shadedAll ? shade : light,
              right: sunken && !shadedAll ? light : shade,
              bottom: sunken && !shadedAll ? light : shade,
            ),
          ),
          // What is on the key goes in with it.
          child: Transform.translate(
            offset: _down ? const Offset(1, 1) : Offset.zero,
            child: Center(child: widget.child),
          ),
        ),
      ),
    );
    if (!widget.dropShadow) return key;
    // Painted outside the key, so the layout stays as it was.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned(
          left: 2,
          top: 2,
          right: -2,
          bottom: -2,
          child: ColoredBox(color: PlayerPalette.black),
        ),
        Transform.translate(
          offset: sunken ? const Offset(2, 2) : Offset.zero,
          child: key,
        ),
      ],
    );
  }
}

/// A line with a round knob that slides left and right. A [capsule] one is
/// the big kind: white up to a flat handle of [knobColor], dark after it.
class VolumeSlider extends StatelessWidget {
  const VolumeSlider({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onChangeEnd,
    required this.color,
    required this.knobColor,
    this.width = 70,
    this.capsule = false,
    this.label,
    this.pencil = false,
  });

  /// 0..1.
  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback onChangeEnd;
  final Color color;
  final Color knobColor;
  final double width;
  final bool capsule;

  /// The tooltip; the volume in percent when null.
  final String? label;

  /// Drawn by hand, on a panel of a hand-made theme.
  final bool pencil;

  double get _knob => capsule ? 10 : 12;

  /// Neon Concrete's sliders are square; the other themes round them by
  /// [radius].
  static BorderRadius _corners(double radius) =>
      ThemeService.instance.currentTheme == ThemeType.neonConcrete
      ? BorderRadius.zero
      : BorderRadius.circular(radius);

  void _set(double x) =>
      onChanged(((x - _knob / 2) / (width - _knob)).clamp(0.0, 1.0));

  Widget _track() {
    if (pencil) {
      return Container(
        height: 10,
        decoration: PencilPlayer.part(PencilPlayer.keyFace),
        alignment: Alignment.centerLeft,
        child: Container(
          width: value * (width - _knob),
          height: 6,
          color: PencilPlayer.accent,
        ),
      );
    }
    if (!capsule) {
      return Container(
        margin: EdgeInsets.symmetric(horizontal: _knob / 2),
        height: 3,
        color: color,
      );
    }
    return Container(
      height: 10,
      decoration: BoxDecoration(
        color: PlayerPalette.trackDark,
        border: Border.all(color: color, width: 2),
        borderRadius: _corners(5),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.centerLeft,
      child: Container(
        width: value * (width - _knob) + _knob / 2,
        color: PlayerPalette.white,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label ?? 'Volume ${(value * 100).round()}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) => _set(details.localPosition.dx),
        onTapUp: (_) => onChangeEnd(),
        onHorizontalDragUpdate: (details) => _set(details.localPosition.dx),
        onHorizontalDragEnd: (_) => onChangeEnd(),
        child: SizedBox(
          width: width,
          height: 20,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              _track(),
              Positioned(
                left: value * (width - _knob),
                // Rounded like the player's knobs.
                child: Container(
                  width: _knob,
                  height: capsule ? 18 : _knob,
                  decoration: pencil
                      ? PencilPlayer.part(PencilPlayer.accent)
                      : BoxDecoration(
                          color: knobColor,
                          border: Border.all(color: color, width: 2),
                          borderRadius: _corners(capsule ? 3 : _knob),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The song's position as a [VolumeSlider]. It seeks when the knob is let go,
/// so dragging does not restart the sound at every step.
class SeekSlider extends StatefulWidget {
  const SeekSlider({
    super.key,
    required this.position,
    required this.duration,
    required this.onSeek,
    required this.width,
    this.label = 'Song position',
    this.pencil = false,
  });

  final bool pencil;

  /// The tooltip.
  final String label;

  final Duration position;
  final Duration duration;

  /// Called with the fraction (0..1) of the song to go to.
  final ValueChanged<double> onSeek;
  final double width;

  @override
  State<SeekSlider> createState() => _SeekSliderState();
}

class _SeekSliderState extends State<SeekSlider> {
  double? _dragged;

  @override
  Widget build(BuildContext context) {
    final length = widget.duration.inMilliseconds;
    final played = length == 0
        ? 0.0
        : (widget.position.inMilliseconds / length).clamp(0.0, 1.0);
    return VolumeSlider(
      width: widget.width,
      value: _dragged ?? played,
      color: PlayerPalette.black,
      knobColor: PlayerPalette.pink,
      capsule: true,
      pencil: widget.pencil,
      label: widget.label,
      onChanged: (value) => setState(() => _dragged = value),
      onChangeEnd: () {
        final target = _dragged;
        if (target == null) return;
        widget.onSeek(target);
        setState(() => _dragged = null);
      },
    );
  }
}
