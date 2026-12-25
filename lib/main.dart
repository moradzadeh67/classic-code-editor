import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'services/theme_service.dart';
import 'ui/retro/pencil_textures.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeService.instance.load();
  await PencilTextures.load();
  runApp(const RetroDartApp());
}
