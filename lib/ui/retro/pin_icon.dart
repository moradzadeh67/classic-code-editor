import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';

/// The push pin of the toolbar's pin button, drawn differently per theme
/// family: the pictures the user chose, with their backgrounds removed.
class PinIcon extends StatelessWidget {
  /// Creates the pin for the current theme, [size] logical pixels square.
  // Not const: the build reads the theme (Rule 8).
  // ignore: prefer_const_constructors_in_immutables
  PinIcon({super.key, this.size = 20});

  /// Width and height of the picture.
  final double size;

  /// The picture used by [theme].
  static String assetFor(ThemeType theme) => switch (theme) {
    ThemeType.vc6 ||
    ThemeType.delphi ||
    ThemeType.vb6 ||
    ThemeType.turboPascal => 'assets/icons/pin_pixel.png',
    ThemeType.sketchbook ||
    ThemeType.handDrawn => 'assets/icons/pin_pencil.png',
    ThemeType.chalkboard => 'assets/icons/pin_chalk.png',
    ThemeType.neonConcrete => 'assets/icons/pin_solid.png',
    ThemeType.quest => 'assets/icons/pin_cartoon.png',
  };

  @override
  Widget build(BuildContext context) {
    final theme = ThemeService.instance.currentTheme;
    return Image.asset(
      assetFor(theme),
      width: size,
      height: size,
      // The silhouette takes the text color, so it shows on any background.
      color: theme == ThemeType.neonConcrete
          ? ThemeService.instance.colors.text
          : null,
      filterQuality: FilterQuality.medium,
    );
  }
}
