import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import '../retro/retro_colors.dart';
import 'retro_menu_item.dart';

/// The list of themes, opened by View > "Theme..." and by the toolbar.
Future<void> showThemeMenu(BuildContext context, RelativeRect position) async {
  final current = ThemeService.instance.currentTheme;
  final rowWidth = RetroMenuMetrics.menuWidth(
    ThemeType.values.map((type) => 'Theme: ${type.label}'),
    0,
  );
  final picked = await showMenu<ThemeType>(
    context: context,
    position: position,
    items: [
      for (final type in ThemeType.values)
        RetroMenuItem<ThemeType>(
          value: type,
          label: 'Theme: ${type.label}',
          checked: type == current,
          rowWidth: rowWidth,
        ),
    ],
    color: RetroColors.panel,
    elevation: 0,
    shape: const RetroPopupShape(),
    menuPadding: const EdgeInsets.symmetric(vertical: 2),
    constraints: const BoxConstraints(
      minWidth: RetroMenuMetrics.minMenuWidth,
      maxWidth: RetroMenuMetrics.maxMenuWidth,
    ),
  );
  if (picked != null) ThemeService.instance.switchTheme(picked);
}
