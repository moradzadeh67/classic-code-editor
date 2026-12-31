import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/shortcut_service.dart';
import '../../services/theme_service.dart';
import '../../utils/shortcut_registry.dart';
import 'retro_border.dart';
import 'retro_button.dart';
import 'retro_confirm_dialog.dart';

/// Shows the window where the user gives commands their own shortcuts.
Future<void> showShortcutsDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => const _ShortcutsDialog(),
);

class _ShortcutsDialog extends StatefulWidget {
  const _ShortcutsDialog();

  @override
  State<_ShortcutsDialog> createState() => _ShortcutsDialogState();
}

class _ShortcutsDialogState extends State<_ShortcutsDialog> {
  final ShortcutService _shortcuts = ShortcutService.instance;
  final FocusNode _focus = FocusNode();

  /// The command waiting for its new keys, or null.
  AppCommand? _recording;

  /// Why the last key press was refused.
  String? _error;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _record(AppCommand? command) {
    setState(() {
      _recording = command;
      _error = null;
    });
    _focus.requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final command = _recording;
    if (command == null) return KeyEventResult.ignored;
    if (event is! KeyDownEvent) return KeyEventResult.handled;
    final combo = KeyCombo.fromEvent(event, HardwareKeyboard.instance);
    if (combo == null) return KeyEventResult.handled;
    if (combo == const KeyCombo('escape')) {
      _record(null);
      return KeyEventResult.handled;
    }
    final refusal = shortcutRefusal(combo);
    if (refusal != null) {
      setState(() => _error = refusal);
    } else {
      _record(null);
      _assign(command, combo);
    }
    return KeyEventResult.handled;
  }

  Future<void> _assign(AppCommand command, KeyCombo combo) async {
    if (!await _mayTake(command, [combo])) return;
    _shortcuts.assign(command, combo);
  }

  Future<void> _reset(AppCommand command) async {
    if (!await _mayTake(command, command.defaults)) return;
    _shortcuts.reset(command);
  }

  /// Asks before [command] takes a key from another command.
  Future<bool> _mayTake(AppCommand command, List<KeyCombo> combos) async {
    final others = _shortcuts.conflicts(command, combos);
    if (others.isEmpty) return true;
    final taken = others
        .expand(_shortcuts.combosFor)
        .firstWhere(combos.contains);
    final names = others.map((other) => other.title).join(', ');
    return showRetroConfirmDialog(
      context,
      message: '${taken.label} is used by $names.',
      detail: 'Move it to ${command.title}?',
      confirmLabel: 'Move',
    );
  }

  Widget _row(AppCommand command, TextStyle style) {
    final colors = ThemeService.instance.colors;
    final recording = command == _recording;
    final label = _shortcuts.label(command);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          Expanded(child: Text(command.title, style: style)),
          SizedBox(
            width: 150,
            child: Text(
              recording
                  ? 'Press keys...'
                  : label.isEmpty
                  ? 'None'
                  : label,
              style: style.copyWith(
                fontWeight: recording || _shortcuts.isChanged(command)
                    ? FontWeight.bold
                    : null,
                color: recording ? colors.error : null,
              ),
            ),
          ),
          RetroButton(
            key: ValueKey('change-${command.id}'),
            onPressed: () => _record(recording ? null : command),
            isPressed: recording,
            child: Text(recording ? 'Cancel' : 'Change', style: style),
          ),
          const SizedBox(width: 4),
          SizedBox(
            width: 56,
            child: _shortcuts.isChanged(command)
                ? RetroButton(
                    key: ValueKey('reset-${command.id}'),
                    onPressed: () => _reset(command),
                    child: Text('Reset', style: style),
                  )
                : null,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: ListenableBuilder(
        listenable: _shortcuts,
        builder: (context, _) {
          final colors = ThemeService.instance.colors;
          final style = TextStyle(
            fontFamily: 'Arial',
            fontSize: 12,
            color: colors.text,
          );
          String? group;
          return Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            insetPadding: const EdgeInsets.all(24),
            child: Container(
              width: 460,
              height: 520,
              decoration: RetroBorder.popup(backgroundColor: colors.panel),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Customize Shortcuts',
                    style: style.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Container(
                      decoration: RetroBorder.sunken(
                        backgroundColor: colors.panel,
                      ),
                      padding: const EdgeInsets.all(4),
                      child: ListView(
                        padding: const EdgeInsets.only(right: 12),
                        children: [
                          for (final command in AppCommand.values) ...[
                            if (command.group != group)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 6,
                                  bottom: 2,
                                ),
                                child: Text(
                                  group = command.group,
                                  style: style.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            _row(command, style),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _error ??
                        (_recording == null
                            ? 'Undo, Redo, clipboard keys and letter pairs '
                                  'such as J + K are fixed.'
                            : 'Esc cancels.'),
                    style: style.copyWith(
                      color: _error == null ? colors.shadow : colors.error,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      RetroButton(
                        onPressed: _shortcuts.hasChanges
                            ? _shortcuts.resetAll
                            : null,
                        child: Text('Reset All', style: style),
                      ),
                      const SizedBox(width: 6),
                      RetroButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text('Close', style: style),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
