import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Keeps the app window above other apps: the toolbar's pin button.
///
/// The native side (`macos/Runner/MainFlutterWindow.swift`) sets the window
/// level. The state is not saved, so the app always starts unpinned. The state
/// changes only after the native call succeeds.
class WindowPinService extends ChangeNotifier {
  static final WindowPinService instance = WindowPinService._internal();

  WindowPinService._internal();

  static const MethodChannel _channel = MethodChannel(
    'classic_code_editor/window',
  );

  bool _isPinned = false;
  bool _busy = false;

  /// Whether the window is kept on top of other apps.
  bool get isPinned => _isPinned;

  /// Switches the window between pinned and normal. A press during a change
  /// already in progress is ignored. If the native side fails, the state stays
  /// as it was.
  Future<void> toggle() async {
    if (_busy) return;
    _busy = true;
    final target = !_isPinned;
    try {
      await _channel.invokeMethod<void>('setPinned', target);
      _isPinned = target;
      notifyListeners();
    } on PlatformException catch (e) {
      debugPrint('WindowPinService: could not set pinned: ${e.message}');
    } on MissingPluginException {
      debugPrint('WindowPinService: no window channel in this build');
    } finally {
      _busy = false;
    }
  }
}
