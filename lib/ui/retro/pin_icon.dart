import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';

/// The push pin of the toolbar's pin button.
///
/// Unpinned it lies tilted, one picture per theme family (the ones the user
/// chose, backgrounds removed). Pinned it stands upright, pushed in, with a
/// picture of its own in every theme.
class PinIcon extends StatelessWidget {
  /// Creates the pin for the current theme, [size] logical pixels square.
  // Not const: the build reads the theme (Rule 8).
  // ignore: prefer_const_constructors_in_immutables
  PinIcon({super.key, this.pinned = false, this.size = 20});

  /// Whether the window is pinned (the locked picture).
  final bool pinned;

  /// Width and height of the picture.
  final double size;

  /// The picture used by [theme] while the window is [pinned] or not.
  static String assetFor(ThemeType theme, {bool pinned = false}) =>
      pinned ? 'assets/icons/pin_locked_${theme.id}.png' : _tilted(theme);

  static String _tilted(ThemeType theme) => switch (theme) {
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
      assetFor(theme, pinned: pinned),
      width: size,
      height: size,
      // The silhouette takes the text color, so it shows on any background.
      color: !pinned && theme == ThemeType.neonConcrete
          ? ThemeService.instance.colors.text
          : null,
      filterQuality: FilterQuality.medium,
    );
  }
}
