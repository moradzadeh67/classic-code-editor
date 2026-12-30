import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import '../retro/base_converter_dialog.dart';

/// The Base Converter's dashboard gauge, pinned at the end of the bottom tab
/// row: a square raised bezel with two screws, and a recessed black screen
/// with lit green digits (`0xA5`) over unlit ghost digits, labelled `BASE`.
///
/// A click opens [showBaseConverterDialog] (or [onPressed] when given). While
/// the mouse is down the bezel's edges swap and the face sinks 1px, like a
/// pushed button. Every color comes from [ThemeService]; the widget has no
/// rounded corners and no shadows, only bordered layers.
class BaseConverterGauge extends StatefulWidget {
  /// Overrides the default action (opening the base converter dialog).
  final VoidCallback? onPressed;

  const BaseConverterGauge({super.key, this.onPressed});

  @override
  State<BaseConverterGauge> createState() => _BaseConverterGaugeState();
}

class _BaseConverterGaugeState extends State<BaseConverterGauge> {
  /// Outer size of the bezel. The bottom tab row is 44 px, so 40 px fits.
  static const double _width = 96;
  static const double _height = 40;

  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  void _open() {
    final onPressed = widget.onPressed;
    if (onPressed != null) {
      onPressed();
    } else {
      showBaseConverterDialog(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Rule 8: the theme is read inside the builder, never captured by a const
    // widget, so a theme switch repaints the gauge.
    return Tooltip(
      message: 'Base Converter',
      child: GestureDetector(
        key: const ValueKey<String>('base-converter-gauge'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: _open,
        child: ListenableBuilder(
          listenable: ThemeService.instance,
          builder: (context, _) => _buildBezel(ThemeService.instance.colors),
        ),
      ),
    );
  }

  Widget _buildBezel(ThemeColorsData colors) {
    // Raised: light from the top left. Pressed: the same two edges swap, so
    // the bezel reads as sunk.
    final light = colors.borderLight;
    final dark = colors.borderDark;
    final topLeft = _pressed ? dark : light;
    final bottomRight = _pressed ? light : dark;
    return Container(
      width: _width,
      height: _height,
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border(
          top: BorderSide(color: topLeft, width: 2),
          left: BorderSide(color: topLeft, width: 2),
          bottom: BorderSide(color: bottomRight, width: 2),
          right: BorderSide(color: bottomRight, width: 2),
        ),
      ),
      padding: const EdgeInsets.all(2),
      // Second layer: a 1px shadow line just inside the bezel edge.
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: colors.shadow, width: 1),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
        child: Transform.translate(
          offset: _pressed ? const Offset(1, 1) : Offset.zero,
          child: Row(
            children: [
              _screw(colors),
              const SizedBox(width: 3),
              Expanded(child: _screen(colors)),
              const SizedBox(width: 3),
              _screw(colors),
            ],
          ),
        ),
      ),
    );
  }

  /// A small square screw head holding the bezel to the panel.
  Widget _screw(ThemeColorsData colors) {
    return Center(
      child: Container(
        width: 4,
        height: 4,
        decoration: BoxDecoration(
          color: colors.shadow,
          border: Border(
            top: BorderSide(color: colors.borderDark, width: 1),
            left: BorderSide(color: colors.borderDark, width: 1),
            bottom: BorderSide(color: colors.borderLight, width: 1),
            right: BorderSide(color: colors.borderLight, width: 1),
          ),
        ),
      ),
    );
  }

  /// The recessed screen: a sunken frame, a black glass with a dark inner
  /// edge, then the label and the digits.
  Widget _screen(ThemeColorsData colors) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colors.borderDark, width: 2),
          left: BorderSide(color: colors.borderDark, width: 2),
          bottom: BorderSide(color: colors.borderLight, width: 1),
          right: BorderSide(color: colors.borderLight, width: 1),
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: colors.gaugeScreen,
          border: Border(
            top: BorderSide(color: colors.shadow, width: 1),
            left: BorderSide(color: colors.shadow, width: 1),
          ),
        ),
        padding: const EdgeInsets.only(left: 4, right: 3),
        alignment: Alignment.centerLeft,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Fixed line boxes: the glyphs may use a fallback face with taller
            // metrics, and the screen must not overflow because of it.
            SizedBox(
              height: 8,
              child: Text(
                'BASE',
                style: TextStyle(
                  fontFamily: 'Arial',
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                  height: 1.0,
                  color: colors.gaugeDigits.withValues(alpha: 0.8),
                ),
              ),
            ),
            // The unlit ghost digits sit behind the lit ones, like the dim
            // segments of a real LED display.
            SizedBox(
              height: 14,
              child: Stack(
                children: [
                  Text('0xFF', style: _digitStyle(colors.gaugeDim)),
                  Text('0xA5', style: _digitStyle(colors.gaugeDigits)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  TextStyle _digitStyle(Color color) => TextStyle(
    fontFamily: 'FiraCode',
    fontSize: 14,
    height: 1.0,
    color: color,
    // Fira Code draws "0x" as "0×" with its contextual ligature.
    fontFeatures: const [FontFeature.disable('calt')],
  );
}
