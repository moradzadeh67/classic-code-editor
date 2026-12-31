import 'package:material_ui/material_ui.dart';

import '../../utils/breakpoint_condition.dart';
import '../../utils/watch_expression.dart';
import '../retro/retro_colors.dart';
import '../retro/retro_input_dialog.dart';
import '../shell/retro_menu_item.dart';

/// Opens the gutter's Right click menu at [position] with one entry,
/// `Condition...`, and then the condition prompt for the breakpoint.
///
/// [current] prefills the prompt. Returns the typed text (empty means
/// "remove the condition"), or null when the menu or the prompt was cancelled.
/// A refused condition keeps the prompt open and shows the reason inside it.
Future<String?> showBreakpointConditionEditor(
  BuildContext context, {
  required RelativeRect position,
  required String current,
  required WatchLanguage language,
}) async {
  final rowWidth = RetroMenuMetrics.menuWidth(const <String>[
    'Condition...',
  ], 0);
  final picked = await showMenu<bool>(
    context: context,
    position: position,
    items: [
      RetroMenuItem<bool>(
        value: true,
        label: 'Condition...',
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
  if (picked != true || !context.mounted) return null;

  return showRetroInputDialog(
    context,
    title: 'Breakpoint Condition',
    label: 'Stop here only when this is true (empty removes it):',
    initialValue: current,
    validator: (value) {
      final text = value.trim();
      // Empty is allowed: it removes the condition.
      if (text.isEmpty) return null;
      return conditionRefusal(text, language);
    },
  );
}
