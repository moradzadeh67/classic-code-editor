import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/debugger_models.dart';
import 'base_debugger.dart';

/// How long `Run > Animate` stays on each line before the next Step Into.
enum AnimationSpeed {
  slow('slow', 'Slow', Duration(milliseconds: 3600)),
  normal('normal', 'Normal', Duration(milliseconds: 2100)),
  fast('fast', 'Fast', Duration(milliseconds: 900));

  const AnimationSpeed(this.id, this.label, this.delay);

  /// Stable id (menu values).
  final String id;

  /// Label shown in the Run menu.
  final String label;

  /// Pause on each line before stepping on.
  final Duration delay;
}

/// Drives a debugger in "slow motion": while animating, every time the
/// debugger pauses it waits [AnimationSpeed.delay] and then issues a Step Into,
/// so the gutter arrow and the paused-line band walk through the program in
/// execution order (1 -> 4 -> 5 -> 2 ...).
///
/// It only calls the [BaseDebugger] API; it never touches the UI or a process
/// (Rule 11). The arrow and the Watch values update through the debugger's own
/// notifications, exactly as with a manual Step Into.
///
/// Animation stops by itself when the program ends (the debugger goes
/// inactive). [pause] leaves the debugger paused on the current line, so the
/// user can inspect it, step by hand, or [start] again.
class DebugAnimator extends ChangeNotifier {
  /// Creates an animator; [timerFactory] lets tests run the clock by hand.
  DebugAnimator({Timer Function(Duration, void Function())? timerFactory})
    : _timerFactory = timerFactory ?? Timer.new;

  final Timer Function(Duration, void Function()) _timerFactory;

  BaseDebugger? _debugger;
  Timer? _timer;
  bool _animating = false;
  bool _disposed = false;
  AnimationSpeed _speed = AnimationSpeed.normal;

  /// Whether the animation is currently stepping.
  bool get isAnimating => _animating;

  /// The debugger being animated, if any.
  BaseDebugger? get debugger => _debugger;

  /// Delay between two steps.
  AnimationSpeed get speed => _speed;

  /// Changes the speed; the next step already uses it.
  void setSpeed(AnimationSpeed speed) {
    if (speed == _speed) return;
    _speed = speed;
    if (_timer != null) {
      _cancelTimer();
      _scheduleStepIfPaused();
    }
    notifyListeners();
  }

  /// Starts animating [debugger].
  ///
  /// When no session is running, [startSession] is called to begin one (it is
  /// the toolbar's Debug action and returns false when there is nothing to
  /// debug). Every supported debugger pauses on entry, and the first step
  /// follows that pause. Does nothing for a debugger that does not
  /// [BaseDebugger.supportsAnimation].
  void start(BaseDebugger debugger, {required bool Function() startSession}) {
    if (_disposed || !debugger.supportsAnimation) return;
    if (_animating && identical(debugger, _debugger)) return;
    _detach();

    if (debugger.state == DebugState.inactive ||
        debugger.state == DebugState.stopped) {
      if (!startSession()) return;
    }

    _debugger = debugger;
    _animating = true;
    debugger.addListener(_onDebuggerChanged);
    _scheduleStepIfPaused();
    notifyListeners();
  }

  /// Stops stepping; the debugger stays where it is.
  void pause() {
    if (!_animating) return;
    _detach();
    notifyListeners();
  }

  void _onDebuggerChanged() {
    final debugger = _debugger;
    if (!_animating || debugger == null) return;
    switch (debugger.state) {
      case DebugState.paused:
        _scheduleStepIfPaused();
      case DebugState.running:
        // Between two stops; a pending step would fire at the wrong time.
        _cancelTimer();
      case DebugState.inactive:
      case DebugState.stopped:
        // The program ended or was stopped.
        pause();
    }
  }

  void _scheduleStepIfPaused() {
    final debugger = _debugger;
    if (!_animating || debugger == null || _timer != null) return;
    if (debugger.state != DebugState.paused) return;
    _timer = _timerFactory(_speed.delay, () {
      _timer = null;
      if (!_animating || !identical(_debugger, debugger)) return;
      if (debugger.state != DebugState.paused) return;
      unawaited(debugger.stepInto());
    });
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _detach() {
    _cancelTimer();
    _debugger?.removeListener(_onDebuggerChanged);
    _debugger = null;
    _animating = false;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _detach();
    super.dispose();
  }
}
