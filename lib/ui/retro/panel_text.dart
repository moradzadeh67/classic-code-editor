import 'package:material_ui/material_ui.dart';

import '../../services/editor_settings_service.dart';
import '../../services/theme_service.dart';

/// The text styles and sizes shared by every panel.
///
/// Every member reads the active theme (and, for [code], the Console font size)
/// at call time, so nothing here is cached or `const`.
abstract final class PanelText {
  /// Smallest row height of a panel list.
  static const double minRowHeight = 22;

  /// Height of a panel's title bar.
  static const double titleBarHeight = 24;

  /// Code and values never shrink below this many points.
  static const double minCodeSize = 12;

  /// Color behind a panel title.
  static Color get titleBarFill => ThemeService.instance.colors.highlight;

  /// Color behind the title of a panel inside the debugger sidebar.
  static Color get debuggerTitleFill =>
      ThemeService.instance.colors.debuggerTitle ?? titleBarFill;

  /// Panel title lettering.
  static Color get titleColor => ThemeService.instance.colors.text;

  /// List rows, labels and buttons.
  static Color get bodyColor => ThemeService.instance.colors.text;

  /// The debugger sidebar's frame and tab row.
  static Color get debuggerFrame =>
      ThemeService.instance.colors.debuggerFrame ?? debuggerBackground;

  /// Ground of the lists inside the debugger sidebar; the panel color when the
  /// theme has none.
  static Color get debuggerBackground =>
      ThemeService.instance.colors.debuggerPanel ??
      ThemeService.instance.colors.panel;

  /// Fill of the debugger's text fields, white in Neon Concrete.
  static Color get debuggerField =>
      ThemeService.instance.colors.debuggerField ??
      ThemeService.instance.colors.panel;

  /// Band behind the DEBUGGER title and its lettering; the panel title band
  /// and color when the theme has none.
  static Color get debuggerHeader =>
      ThemeService.instance.colors.debuggerHeader ?? titleBarFill;
  static Color get debuggerHeaderText =>
      ThemeService.instance.colors.debuggerHeaderText ?? titleColor;

  /// Dimmer text for hints and secondary information.
  static Color get secondaryColor => ThemeService.instance.colors.secondaryText;

  /// Error text on a panel's own background.
  static Color get errorColor =>
      ThemeService.instance.colors.panelError ??
      ThemeService.instance.colors.error;

  /// Code and value text.
  static Color get codeColor => ThemeService.instance.colors.text;

  /// Size of [code]: the Console font size setting, never under
  /// [minCodeSize].
  static double get codeSize {
    final size = EditorSettingsService.instance.consoleFontSize;
    return size < minCodeSize ? minCodeSize : size;
  }

  /// Panel title: Arial bold, 13.
  static TextStyle get title => TextStyle(
    fontFamily: 'Arial',
    fontSize: 13,
    fontWeight: FontWeight.bold,
    color: titleColor,
  );

  /// List row, label or button: Arial, 13.
  static TextStyle get body =>
      TextStyle(fontFamily: 'Arial', fontSize: 13, color: bodyColor);

  /// Column header: Arial bold, 12.
  static TextStyle get columnHeader => TextStyle(
    fontFamily: 'Arial',
    fontSize: 12,
    fontWeight: FontWeight.bold,
    color: bodyColor,
  );

  /// Secondary text and hints: Arial, 12.
  static TextStyle get secondary =>
      TextStyle(fontFamily: 'Arial', fontSize: 12, color: secondaryColor);

  /// Code and values: Menlo, [codeSize].
  static TextStyle get code =>
      TextStyle(fontFamily: 'Menlo', fontSize: codeSize, color: codeColor);

  /// Panel error text: the body style in the theme's panel error color.
  static TextStyle get error => body.copyWith(color: errorColor);
}
