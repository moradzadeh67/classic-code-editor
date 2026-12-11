import 'package:flutter/foundation.dart';

/// Whether the Live Values pane next to the Console is open.
///
/// One instance is shared by the toolbar button, the View menu and the panel
/// layout, so every one of them shows and changes the same state. Starting an
/// Animate session also opens it; only the user (the button, the menu or the
/// pane's ×) closes it.
class LiveValuesController extends ChangeNotifier {
  bool _open = false;

  /// Whether the pane is currently shown.
  bool get isOpen => _open;

  /// Shows the pane (no-op when it is already open).
  void show() => _set(true);

  /// Hides the pane (no-op when it is already closed).
  void hide() => _set(false);

  /// Opens a closed pane and closes an open one.
  void toggle() => _set(!_open);

  void _set(bool open) {
    if (_open == open) return;
    _open = open;
    notifyListeners();
  }
}
