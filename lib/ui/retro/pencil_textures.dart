import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Tileable colored-pencil hatching, used in place of a few flat fill colors by
/// themes whose frame has `pencilFill`.
abstract final class PencilTextures {
  static const String yellowAsset = 'assets/textures/pencil_yellow.png';

  static const String cyanAsset = 'assets/textures/pencil_cyan.png';
  static const String blackAsset = 'assets/textures/pencil_black.png';

  /// How large one texture pixel is drawn.
  static const double _scale = 0.75;

  static final Map<Color, String> _assets = {
    Color(0xFFDDFF00): yellowAsset,
    Color(0xFF7FDBF5): cyanAsset,
    Color(0xFF000000): blackAsset,
  };

  static final Map<Color, ui.Shader> _shaders = {};

  /// Decodes the textures; `main` awaits it before the first frame. Never
  /// throws: a color without a texture is painted flat.
  static Future<void> load() async {
    for (final entry in _assets.entries) {
      try {
        final data = await rootBundle.load(entry.value);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        final frame = await codec.getNextFrame();
        _shaders[entry.key] = ui.ImageShader(
          frame.image,
          TileMode.repeated,
          TileMode.repeated,
          Matrix4.diagonal3Values(_scale, _scale, 1).storage,
        );
        codec.dispose();
      } catch (e) {
        debugPrint('PencilTextures load error: $e');
      }
    }
  }

  /// A box filled with [color], hatched when there is a texture for it.
  static BoxDecoration box(Color color) {
    final asset = _assets[color];
    return BoxDecoration(
      color: color,
      image: asset == null
          ? null
          : DecorationImage(
              image: AssetImage(asset),
              repeat: ImageRepeat.repeat,
              // The same size as [paintFor] draws it.
              scale: 1 / _scale,
            ),
    );
  }

  /// The paint for a shape filled with [color].
  static Paint paintFor(Color color) => Paint()
    ..color = color
    ..shader = _shaders[color];
}
