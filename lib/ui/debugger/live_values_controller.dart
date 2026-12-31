import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/foundation.dart';

import '../../models/debugger_models.dart';
import '../../services/base_debugger.dart';

/// Shared state of the Live Values pane: whether it is open, whether it is
/// docked or floating, the values captured at the last debug stop, and the
/// floating window's position and size.
///
/// One instance is shared by the toolbar button, the View menu, the panel
/// layout and the floating dock, so every one of them shows and changes the
/// same state.
class LiveValuesController extends ChangeNotifier {
  /// Size of the floating window before the user resizes it.
  static const Size defaultFloatSize = Size(300, 240);

  /// Smallest size the floating window can be resized to.
  static const Size minFloatSize = Size(220, 140);

  bool _open = false;
  bool _docked = true;

  BaseDebugger? _debugger;
  DebugState _previousState = DebugState.inactive;
  List<Variable> _variables = const <Variable>[];
  ReturnValue? _returned;
  Map<String, String> _previousValues = <String, String>{};
  Map<String, BigInt> _previousRawValues = <String, BigInt>{};
  Map<String, BigInt> _lastRawValues = <String, BigInt>{};
  Set<String> _changedNames = <String>{};
  Set<String> _openBitRows = <String>{};
  bool _hasStop = false;

  Size _floatSize = defaultFloatSize;
  Offset? _floatAt;
  Rect? _editorRect;

  /// Clamps a floating window size to the current shell: at least
  /// [minFloatSize] and at most 80 % of the window. Set by `LiveValuesDock`.
  Size Function(Size size) clampFloatSize = (size) => size;

  /// Clamps a floating window position inside the current shell. Set by
  /// `LiveValuesDock`.
  Offset Function(Offset position) keepInside = (position) => position;

  /// Whether the area the pane docks into is collapsed. Set by the shell and
  /// read on demand, so the answer is right in the very frame the Console
  /// opens or closes.
  bool Function() bottomHidden = () => false;

  /// Whether the pane is currently shown.
  bool get isOpen => _open;

  /// Whether the pane is docked next to the Console instead of floating: the
  /// bottom area is on screen and wide enough.
  bool get isDocked => _docked && !bottomHidden();

  /// Whether the bottom area is wide enough to hold the pane, shown or not.
  bool get fitsDocked => _docked;

  /// The debugger whose stops are captured, or null when none is attached.
  BaseDebugger? get debugger => _debugger;

  /// Variables captured at the last paused stop.
  List<Variable> get variables => _variables;

  /// Return value captured at the last stop that reported one.
  ReturnValue? get returned => _returned;

  /// Whether the variable [name] has a value different from the value of the
  /// same name at the previous stop. New variables and the first stop of a
  /// session are not changed.
  bool isChanged(String name) =>
      !_showsOtherFrame && _changedNames.contains(name);

  /// The exact integer value of [name] at the previous stop, or null when the
  /// variable had no raw value there or this is the first stop of the session.
  BigInt? previousRaw(String name) =>
      _showsOtherFrame ? null : _previousRawValues[name];

  /// The marks belong to the top frame: in another frame the same name is a
  /// different variable, so nothing is compared.
  bool get _showsOtherFrame => (_debugger?.selectedFrameIndex ?? 0) != 0;

  /// Whether the bit view below the integer row [name] is open.
  bool isBitViewOpen(String name) => _openBitRows.contains(name);

  /// Opens or closes the bit view below the integer row [name].
  void toggleBitView(String name) {
    if (!_openBitRows.remove(name)) _openBitRows.add(name);
    notifyListeners();
  }

  /// Size of the floating window, clamped to the current shell.
  Size get floatSize => clampFloatSize(_floatSize);

  /// Top-left of the floating window in shell coordinates, or null before it
  /// was placed for the first time.
  Offset? get floatAt => _floatAt;

  /// Global rectangle of the editor area, reported by `PanelLayout`; the
  /// floating window opens at its lower right.
  Rect? get editorRect => _editorRect;

  /// Shows the pane (no-op when it is already open).
  void show() => _set(true);

  /// Hides the pane (no-op when it is already closed).
  void hide() => _set(false);

  /// Opens a closed pane and closes an open one.
  void toggle() => _set(!_open);

  /// Stores whether the pane is docked. Called from a post-frame callback so
  /// the layout never changes state during build.
  void setDocked(bool docked) {
    if (_docked == docked) return;
    _docked = docked;
    notifyListeners();
  }

  /// Listens to [debugger] and keeps the captured values. Another debugger
  /// empties them. Never notifies synchronously: it is called during build
  /// (from `PanelLayout.initState` / `didUpdateWidget`).
  void attach(BaseDebugger? debugger) {
    if (identical(_debugger, debugger)) return;
    _debugger?.removeListener(_onDebuggerChanged);
    _debugger = debugger;
    _previousState = debugger?.state ?? DebugState.inactive;
    _variables = const <Variable>[];
    _returned = null;
    _resetStopState();
    debugger?.addListener(_onDebuggerChanged);
  }

  /// Forgets the values of the previous session (a plain Run started, so they
  /// no longer describe the program on screen).
  void clearValues() {
    if (_variables.isEmpty &&
        _returned == null &&
        _changedNames.isEmpty &&
        _previousValues.isEmpty &&
        _previousRawValues.isEmpty &&
        _lastRawValues.isEmpty &&
        _openBitRows.isEmpty) {
      return;
    }
    _variables = const <Variable>[];
    _returned = null;
    _resetStopState();
    notifyListeners();
  }

  void _resetStopState() {
    _previousValues = <String, String>{};
    _previousRawValues = <String, BigInt>{};
    _lastRawValues = <String, BigInt>{};
    _changedNames = <String>{};
    _openBitRows = <String>{};
    _hasStop = false;
  }

  /// Records the global rectangle of the editor area.
  void setEditorRect(Rect rect) {
    if (_editorRect == rect) return;
    _editorRect = rect;
    if (_open && !isDocked && _floatAt == null) notifyListeners();
  }

  /// Moves the floating window, clamped inside the shell.
  void moveFloatTo(Offset position) {
    final next = keepInside(position);
    if (_floatAt == next) return;
    _floatAt = next;
    notifyListeners();
  }

  /// Stores the clamped position the dock painted without notifying listeners.
  void rememberFloatPosition(Offset position) {
    _floatAt = position;
  }

  /// Resizes the floating window by [delta], clamped to the shell's bounds.
  void resizeFloat(Size delta) {
    final current = floatSize;
    final next = clampFloatSize(
      Size(current.width + delta.width, current.height + delta.height),
    );
    if (next == _floatSize) return;
    _floatSize = next;
    final at = _floatAt;
    if (at != null) _floatAt = keepInside(at);
    notifyListeners();
  }

  /// Stores the clamped size the dock painted without notifying listeners.
  void syncFloatSize() {
    final clamped = floatSize;
    if (clamped != _floatSize) _floatSize = clamped;
  }

  /// Copies what the debugger shows at a stop. When the session ends the
  /// debugger empties its lists; this copy is what stays on screen.
  void _onDebuggerChanged() {
    final debugger = _debugger;
    if (debugger == null) return;
    final previous = _previousState;
    final state = debugger.state;
    var changed = false;

    if (previous == DebugState.inactive &&
        (state == DebugState.running || state == DebugState.paused) &&
        !debugger.showsRegisters &&
        !_open) {
      // Every new session opens the pane, even after the user closed it,
      // except for register debuggers (ARM64): the toolbar and View menu
      // still open it on demand.
      _open = true;
      changed = true;
    }
    if (previous == DebugState.inactive &&
        (state == DebugState.running || state == DebugState.paused)) {
      // A new session: the old values and marks no longer apply.
      if (_variables.isNotEmpty ||
          _returned != null ||
          _changedNames.isNotEmpty ||
          _previousRawValues.isNotEmpty ||
          _lastRawValues.isNotEmpty ||
          _openBitRows.isNotEmpty) {
        changed = true;
      }
      _variables = const <Variable>[];
      _returned = null;
      _resetStopState();
    }
    if (state == DebugState.paused) {
      final enteringPaused = previous != DebugState.paused;
      if (enteringPaused) {
        final nextChanged = <String>{};
        if (_hasStop) {
          for (final v in debugger.variables) {
            final old = _previousValues[v.name];
            if (old != null && old != v.value) nextChanged.add(v.name);
          }
        }
        _changedNames = nextChanged;
        _hasStop = true;
        _previousValues = <String, String>{
          for (final v in debugger.variables) v.name: v.value,
        };
        final rawValues = <String, BigInt>{};
        for (final v in debugger.variables) {
          final raw = v.raw;
          if (raw == null) continue;
          final parsed = BigInt.tryParse(raw.trim());
          if (parsed != null) rawValues[v.name] = parsed;
        }
        _previousRawValues = _lastRawValues;
        _lastRawValues = rawValues;
      }
      _variables = List<Variable>.of(debugger.variables);
      _returned = debugger.lastReturn ?? _returned;
      changed = true;
    }
    _previousState = state;
    if (changed) notifyListeners();
  }

  void _set(bool open) {
    if (_open == open) return;
    _open = open;
    notifyListeners();
  }
}
