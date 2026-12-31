import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import 'canvas_pattern.dart';

/// The etched `|` between groups of the menu bar and the toolbar: two 2px
/// lines, dark then light, or both in the theme's [ThemeColorsData.separator].
/// A notebook theme stands a piece of its red header rule there instead.
class RetroSeparator extends StatelessWidget {
  // Not const (Rule 8): the colors follow the theme.
  // ignore: prefer_const_constructors_in_immutables
  RetroSeparator({super.key, this.height, this.scale = 1});

  /// Null stretches to the height of the parent.
  final double? height;

  /// How much the parent magnifies its content; the line is drawn that much
  /// thinner so it lands at the same 4px everywhere.
  final double scale;

  @override
  Widget build(BuildContext context) {
    final colors = ThemeService.instance.colors;
    final line = 2 / scale;
    final rule = colors.headerRuleColor;
    if (colors.notebookDetails && rule != null) {
      return SizedBox(
        width: 2 * line,
        height: height,
        child: CustomPaint(
          painter: _RulePainter(rule, colors.headerHaloColor, scale),
        ),
      );
    }
    return Container(
      width: 2 * line,
      height: height,
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: colors.separator ?? colors.borderDark,
            width: line,
          ),
          right: BorderSide(
            color: colors.separator ?? colors.borderLight,
            width: line,
          ),
        ),
      ),
    );
  }
}

/// A piece of the red rule under the tabs, stood upright.
class _RulePainter extends CustomPainter {
  _RulePainter(this.color, this.halo, this.scale);

  final Color color;
  final Color? halo;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn in screen pixels, so a magnified parent does not thicken it.
    canvas.scale(1 / scale);
    final box = size * scale;
    // Room for the round ends.
    paintHeaderRule(
      canvas,
      Offset(box.width / 2, 1.2),
      Offset(box.width / 2, box.height - 1.2),
      color,
      halo,
    );
  }

  @override
  bool shouldRepaint(_RulePainter old) =>
      old.color != color || old.halo != halo || old.scale != scale;
}
