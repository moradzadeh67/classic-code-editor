import 'package:material_ui/material_ui.dart';

import '../../services/theme_service.dart';
import '../retro/retro_border.dart';
import '../retro/retro_button.dart';

/// Focus label of the bar's fields: the shell leaves keys typed in them alone.
const String kFindFieldLabel = 'find-replace-field';

/// The retro Find / Replace box at the top right of the editor.
///
/// It only shows state and reports presses; the editor panel searches.
class FindReplaceBar extends StatelessWidget {
  final TextEditingController queryController;
  final TextEditingController replaceController;
  final FocusNode queryFocus;
  final FocusNode replaceFocus;
  final bool showReplace;
  final bool caseSensitive;

  /// 1-based number of the selected match, 0 when none is selected.
  final int current;
  final int total;

  final VoidCallback onNext;
  final VoidCallback onPrevious;
  final VoidCallback onReplace;
  final VoidCallback onReplaceAll;
  final VoidCallback onToggleCase;
  final VoidCallback onToggleReplace;
  final VoidCallback onClose;

  const FindReplaceBar({
    super.key,
    required this.queryController,
    required this.replaceController,
    required this.queryFocus,
    required this.replaceFocus,
    required this.showReplace,
    required this.caseSensitive,
    required this.current,
    required this.total,
    required this.onNext,
    required this.onPrevious,
    required this.onReplace,
    required this.onReplaceAll,
    required this.onToggleCase,
    required this.onToggleReplace,
    required this.onClose,
  });

  static const double _fieldWidth = 180;

  @override
  Widget build(BuildContext context) {
    final colors = ThemeService.instance.colors;
    final textStyle = TextStyle(
      fontFamily: 'Arial',
      fontSize: 12,
      color: colors.text,
    );

    Widget field(
      Key key,
      TextEditingController controller,
      FocusNode focus,
      String hint,
    ) => Container(
      width: _fieldWidth,
      height: kRetroHeaderButtonHeight,
      alignment: Alignment.centerLeft,
      decoration: RetroBorder.sunken(backgroundColor: colors.editorBackground),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: TextField(
        key: key,
        controller: controller,
        focusNode: focus,
        style: textStyle.copyWith(color: colors.editorText),
        cursorColor: colors.editorText,
        decoration: InputDecoration.collapsed(
          hintText: hint,
          hintStyle: textStyle.copyWith(
            color: colors.editorText.withValues(alpha: 0.5),
          ),
        ),
      ),
    );

    Widget button(
      String label,
      VoidCallback onPressed, {
      String? tooltip,
      bool pressed = false,
    }) {
      final child = RetroButton(
        onPressed: onPressed,
        isPressed: pressed,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(label, style: textStyle),
      );
      return Padding(
        padding: const EdgeInsets.only(left: 4),
        child: tooltip == null
            ? child
            : Tooltip(message: tooltip, child: child),
      );
    }

    // A click on a button must not take the focus out of the field.
    return TextFieldTapRegion(
      child: Container(
        decoration: RetroBorder.popup(backgroundColor: colors.panel),
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                button(
                  showReplace ? '▼' : '▶',
                  onToggleReplace,
                  tooltip: 'Show / hide Replace',
                ),
                const SizedBox(width: 4),
                field(
                  const ValueKey('find-field'),
                  queryController,
                  queryFocus,
                  'Find',
                ),
                SizedBox(
                  width: 62,
                  child: Text(
                    queryController.text.isEmpty
                        ? ''
                        : total == 0
                        ? 'No results'
                        : '${current == 0 ? '-' : current} / $total',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: textStyle,
                  ),
                ),
                button('↑', onPrevious, tooltip: 'Previous (Shift + Enter)'),
                button('↓', onNext, tooltip: 'Next (Enter)'),
                button(
                  'Aa',
                  onToggleCase,
                  tooltip: 'Match case',
                  pressed: caseSensitive,
                ),
                button('×', onClose, tooltip: 'Close (Esc)'),
              ],
            ),
            if (showReplace) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Lines the field up under the Find field.
                  const SizedBox(width: 30),
                  field(
                    const ValueKey('replace-field'),
                    replaceController,
                    replaceFocus,
                    'Replace',
                  ),
                  button('Replace', onReplace),
                  button('Replace All', onReplaceAll),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
