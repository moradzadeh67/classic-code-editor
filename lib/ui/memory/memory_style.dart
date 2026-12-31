import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import '../retro/panel_text.dart';

/// The Memory tab's own colors, one set per theme.
///
/// The theme's `highlight` is nearly white in most themes, so a bar filled with
/// it could not be seen. These colors are chosen to stand out: the bar against
/// its track, the button and the result box against the panel.
class MemoryStyle {
  const MemoryStyle._({
    required this.button,
    required this.box,
    required this.track,
    required this.fill,
    required this.heading,
  });

  /// Face of the Measure button; its text is always [buttonText].
  final Color button;

  /// Background of the chip picker and of the box holding the results.
  final Color box;

  /// The empty part of a memory bar.
  final Color track;

  /// The used part of a bar below the warning level.
  final Color fill;

  /// The headings of the results, so they stand apart from the numbers. Not a
  /// red: that stays for errors and warnings.
  final Color heading;

  /// Text of the Measure button, readable on every [button] color.
  static const Color buttonText = Color(0xFF000000);

  /// Height of the Measure button.
  static const double buttonHeight = 27;

  /// The colors of the current theme.
  static MemoryStyle get current => of(ThemeService.instance.currentTheme);

  /// The colors of [theme].
  static MemoryStyle of(ThemeType theme) => switch (theme) {
    ThemeType.vc6 => const MemoryStyle._(
      button: Color(0xFFA9C8F5),
      box: Color(0xFFFFFFFF),
      track: Color(0xFFE2E2E2),
      fill: Color(0xFF316AC5),
      heading: Color(0xFF0B3FBF),
    ),
    ThemeType.delphi => const MemoryStyle._(
      button: Color(0xFFC4A55C),
      box: Color(0xFFFFF8E3),
      track: Color(0xFFE8DCB8),
      fill: Color(0xFF1B3260),
      heading: Color(0xFF7A1F6B),
    ),
    ThemeType.vb6 => const MemoryStyle._(
      button: Color(0xFF9DB4DC),
      box: Color(0xFFFFFFFF),
      track: Color(0xFFDDDDDD),
      fill: Color(0xFF1B3260),
      heading: Color(0xFF005F8F),
    ),
    ThemeType.turboPascal => const MemoryStyle._(
      button: Color(0xFFF2E86B),
      box: Color(0xFFDCEEEE),
      track: Color(0xFFB9D6D6),
      fill: Color(0xFF000080),
      heading: Color(0xFF7A007A),
    ),
    ThemeType.sketchbook => const MemoryStyle._(
      button: Color(0xFFFFE867),
      box: Color(0xFFFFFFFF),
      track: Color(0xFFE1E6F3),
      fill: Color(0xFF2A4FB0),
      heading: Color(0xFF2A4FB0),
    ),
    ThemeType.handDrawn => const MemoryStyle._(
      button: Color(0xFFDDFF00),
      box: Color(0xFFFFF8E6),
      track: Color(0xFFEDE5CF),
      fill: Color(0xFF1A7F9E),
      heading: Color(0xFF0E6E8C),
    ),
    ThemeType.neonConcrete => const MemoryStyle._(
      button: Color(0xFFFFE500),
      box: Color(0xFFD1DBEE),
      track: Color(0xFFFFFFFF),
      fill: Color(0xFF4338CA),
      heading: Color(0xFF4338CA),
    ),
    ThemeType.chalkboard => const MemoryStyle._(
      button: Color(0xFFCCFF00),
      box: Color(0xFF232B27),
      track: Color(0xFF3A423E),
      fill: Color(0xFFCCFF00),
      heading: Color(0xFFFFD966),
    ),
    ThemeType.quest => const MemoryStyle._(
      button: Color(0xFFE0B54A),
      box: Color(0xFFFFFAEC),
      track: Color(0xFFE9DDB9),
      fill: Color(0xFF5A3418),
      heading: Color(0xFF0F6B5C),
    ),
  };

  /// [PanelText.columnHeader] in [heading]'s color.
  static TextStyle get headingText =>
      PanelText.columnHeader.copyWith(color: current.heading);
}
