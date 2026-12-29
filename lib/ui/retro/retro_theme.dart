import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import 'retro_colors.dart';

class RetroTheme {
  /// [style] for a tab or a panel title, in the theme's heading font.
  static TextStyle heading(TextStyle style) {
    final font = ThemeService.instance.colors.headingFont;
    return font == null ? style : style.copyWith(fontFamily: font);
  }

  /// How far to move a line of chrome text down so its capitals sit midway in
  /// the line box. These two faces leave more room below the letters than above
  /// them; the others are within half a pixel.
  static Offset centring(String? family, double size) =>
      Offset(0, switch (family) {
        'CMUTypewriter' => size * 0.09,
        'LigaComicMono' => size * 0.1,
        _ => 0,
      });

  /// Every theme names the color behind selected text. A brutalist theme also
  /// names its caret, which would otherwise take a color that is invisible on
  /// its canvas; a null cursor color keeps the classic behavior.
  static TextSelectionThemeData get _textSelection {
    final colors = ThemeService.instance.colors;
    return TextSelectionThemeData(
      cursorColor: colors.frame.isBrutalist ? colors.editorCursor : null,
      selectionColor: colors.textSelection,
    );
  }

  static ThemeData get theme {
    // Classic Windows 9x / Delphi UI typography: Tahoma / MS Sans Serif.
    final font = ThemeService.instance.colors.uiFont ?? 'Tahoma';
    final dark = ThemeService.instance.colors.dark;
    final ink = dark ? RetroColors.text : const Color(0xFF000000);
    final scheme = dark ? const ColorScheme.dark() : const ColorScheme.light();
    return ThemeData(
      useMaterial3: false,
      scaffoldBackgroundColor: RetroColors.background,
      primaryColor: RetroColors.selection,
      textSelectionTheme: _textSelection,
      fontFamily: font,
      textTheme: TextTheme(
        labelLarge: TextStyle(
          fontSize: 12.0,
          fontWeight: FontWeight.w500,
          fontFamily: font,
          color: ink,
        ),
        labelMedium: TextStyle(
          fontSize: 11.0,
          fontWeight: FontWeight.w400,
          fontFamily: font,
          color: ink,
        ),
        bodyMedium: TextStyle(fontSize: 11.0, fontFamily: font, color: ink),
      ),
      colorScheme: scheme.copyWith(
        primary: RetroColors.selection,
        surface: RetroColors.panel,
        error: RetroColors.error,
        onSurface: RetroColors.text,
      ),
    );
  }
}
