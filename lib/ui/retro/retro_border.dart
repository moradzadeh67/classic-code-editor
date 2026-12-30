import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import 'retro_colors.dart';
import 'theme_frame.dart';

/// The edges of every retro widget. The active theme's [ThemeFrame] decides
/// between the classic 3D bevel and a flat brutalist frame.
///
/// The classic themes only know raised and sunken; the other names say what a
/// widget *is*, because a brutalist theme draws a panel, a text field and a
/// pressed button differently.
class RetroBorder {
  static ThemeFrame get _frame => ThemeService.instance.colors.frame;

  static Decoration _brutalist(
    BrutalistShape shape,
    Color fill, {
    bool shadow = false,
    Color? shadowColor,
  }) => BrutalistDecoration(
    frame: _frame,
    fill: fill,
    shape: shape,
    shadow: shadow || !_frame.shadowsOnRequest,
    shadowColor: shadowColor,
  );

  /// Panels and bars let the paper of a textured theme shine through.
  /// Bars also take the window's own color, where a theme has one.
  static Color _paperOr(Color? color, {bool bar = false}) {
    final fill = color ?? RetroColors.panel;
    final through = bar || ThemeService.instance.colors.paper;
    return through && fill == RetroColors.panel ? RetroColors.chrome : fill;
  }

  static Color _buttonOr(Color? color) {
    final fill = color ?? RetroColors.panel;
    return fill == RetroColors.panel ? RetroColors.button : fill;
  }

  /// A button at rest. [shadow] only matters where shadows are on request.
  static Decoration raised({
    Color? backgroundColor,
    bool shadow = false,
    Color? shadowColor,
  }) => _frame.isBrutalist
      ? _brutalist(
          BrutalistShape.raised,
          _buttonOr(backgroundColor),
          shadow: shadow,
          shadowColor: shadowColor,
        )
      : _bevel(backgroundColor, raised: true);

  /// A button that is held down or stays on.
  static Decoration pressed({
    Color? backgroundColor,
    bool shadow = false,
    Color? shadowColor,
  }) {
    if (!_frame.isBrutalist) return _bevel(backgroundColor, raised: false);
    // A flat button cannot sink into a shadow, so it is marked with color.
    final flat = _frame.shadowsOnRequest && !shadow;
    return _brutalist(
      BrutalistShape.pressed,
      flat && backgroundColor == null
          ? ThemeService.instance.colors.highlight
          : _buttonOr(backgroundColor),
      shadow: shadow,
      shadowColor: shadowColor,
    );
  }

  /// A text field, list or readout.
  static Decoration sunken({Color? backgroundColor}) => _frame.isBrutalist
      ? _brutalist(BrutalistShape.field, backgroundColor ?? RetroColors.panel)
      : _bevel(backgroundColor, raised: false);

  /// A block of the main window. [raised] is its classic look only.
  static Decoration panel({
    Color? backgroundColor,
    bool raised = false,
    bool flat = false,
  }) {
    if (!_frame.isBrutalist) return _bevel(backgroundColor, raised: raised);
    // [flat] leaves out the panel's shadow.
    if (flat) {
      return BrutalistDecoration(
        frame: _frame,
        fill: _paperOr(backgroundColor),
        shape: BrutalistShape.panel,
        shadow: false,
      );
    }
    return _brutalist(BrutalistShape.panel, _paperOr(backgroundColor));
  }

  /// A strip across the window: the menu bar and the status bar.
  static Decoration bar({Color? backgroundColor}) => _frame.isBrutalist
      ? _brutalist(BrutalistShape.bar, _paperOr(backgroundColor, bar: true))
      : _bevel(backgroundColor, raised: true);

  /// A dialog or tooltip.
  static Decoration popup({Color? backgroundColor}) => _frame.isBrutalist
      ? _brutalist(BrutalistShape.popup, backgroundColor ?? RetroColors.panel)
      : _bevel(backgroundColor, raised: true);

  /// One tab of a strip.
  static Decoration tab({required bool active, bool shadow = false}) =>
      _frame.isBrutalist
      ? _brutalist(
          BrutalistShape.raised,
          active ? RetroColors.activeTab : RetroColors.button,
          shadow: shadow,
        )
      : _bevel(null, raised: !active);

  /// How far the content of a button moves to stay in the middle of its face.
  /// [classicPressed] is the shift a pressed button has in the classic themes.
  static Offset contentShift({
    bool pressed = false,
    Offset classicPressed = Offset.zero,
    bool shadow = false,
  }) {
    if (!_frame.isBrutalist) return pressed ? classicPressed : Offset.zero;
    if (_frame.shadowsOnRequest && !shadow) return Offset.zero;
    final half = _frame.shadowOffset / 2;
    return pressed ? Offset(half, half) : Offset(-half, -half);
  }

  static BoxDecoration _bevel(Color? backgroundColor, {required bool raised}) {
    final light = BorderSide(color: RetroColors.borderLight, width: 2);
    final dark = BorderSide(color: RetroColors.borderDark, width: 2);
    return BoxDecoration(
      color: backgroundColor ?? RetroColors.panel,
      borderRadius: BorderRadius.zero,
      border: Border(
        top: raised ? light : dark,
        left: raised ? light : dark,
        right: raised ? dark : light,
        bottom: raised ? dark : light,
      ),
    );
  }

  static BoxDecoration flat({Color? backgroundColor, Color? borderColor}) {
    return BoxDecoration(
      color: backgroundColor ?? RetroColors.panel,
      borderRadius: BorderRadius.zero,
      border: Border.all(
        color: borderColor ?? RetroColors.borderDark,
        width: 2,
      ),
    );
  }
}

/// How long a button takes to sink when it is pressed.
const Duration kRetroPressDown = Duration(milliseconds: 130);

/// How long a button takes to come back up after release.
const Duration kRetroPressUp = Duration(milliseconds: 240);

const Curve _kRetroPressCurve = Curves.easeOutCubic;

/// The press animation shared by the retro buttons.
///
/// The state keeps one amount, 0 (raised) to 1 (sunk), and the widget draws
/// its raised and sunk looks blended at that amount. A press starts at once and
/// runs for [kRetroPressDown]; a release that comes before the press has landed
/// lets it land, then comes back over [kRetroPressUp]. Nothing waits on a timer,
/// and the looks are read from the theme on every frame, so a theme change
/// shows at once.
mixin RetroPressMixin<T extends StatefulWidget>
    on SingleTickerProviderStateMixin<T> {
  /// Whether the widget is held down by its own state (a toggle or a tab that
  /// stays on), besides a pointer on it.
  bool get latchedDown;

  bool _held = false;

  /// Which way the face is heading. The controller's status cannot tell: it
  /// reports `forward` for the way back up too.
  bool _goingDown = false;

  late final AnimationController _press = _createPress();

  AnimationController _createPress() {
    _goingDown = _wantsDown;
    return AnimationController(vsync: this, value: _wantsDown ? 1 : 0)
      ..addStatusListener(_onPressStatus);
  }

  bool get _wantsDown => _held || latchedDown;

  /// The amount of the press, 0 raised to 1 sunk, for an [AnimatedBuilder].
  Animation<double> get pressAnimation => _press;

  /// A pointer went down on the face.
  void pressDown() {
    _held = true;
    _sync();
  }

  /// The pointer came up or left the face.
  void pressUp() {
    _held = false;
    _sync();
  }

  void _sync() {
    // Created first: its initializer sets [_goingDown].
    final press = _press;
    if (_wantsDown) {
      if (!_goingDown) _sink();
      return;
    }
    // A press still landing comes back from [_onPressStatus] once it is down.
    if (_goingDown && !press.isAnimating) _rise();
  }

  void _sink() {
    _goingDown = true;
    _press.animateTo(1, duration: kRetroPressDown, curve: _kRetroPressCurve);
  }

  void _rise() {
    _goingDown = false;
    _press.animateTo(0, duration: kRetroPressUp, curve: _kRetroPressCurve);
  }

  void _onPressStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _goingDown && !_wantsDown) {
      _rise();
    }
  }

  /// The decoration at the current amount: [raised] at rest, [sunk] held. The
  /// ends are returned as they are, so a resting button paints exactly as before.
  Decoration pressDecoration(Decoration raised, Decoration sunk) {
    final t = _press.value;
    if (t <= 0) return raised;
    if (t >= 1) return sunk;
    return Decoration.lerp(raised, sunk, t) ?? (t < 0.5 ? raised : sunk);
  }

  /// The content offset at the current amount, from [raised] to [sunk].
  Offset pressOffset(Offset raised, Offset sunk) {
    final t = _press.value;
    if (t <= 0) return raised;
    if (t >= 1) return sunk;
    return Offset.lerp(raised, sunk, t)!;
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }
}
