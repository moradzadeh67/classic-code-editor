import 'dart:async';

import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/asm_debugger.dart';
import 'package:classic_code_editor/services/base_debugger.dart';
import 'package:classic_code_editor/services/c_debugger.dart';
import 'package:classic_code_editor/services/dart_debugger.dart';
import 'package:classic_code_editor/services/debug_animator.dart';
import 'package:classic_code_editor/services/python_debugger.dart';
import 'package:flutter_test/flutter_test.dart';

/// A debugger that walks a fixed list of lines: every Step Into goes to
/// `running` and the test decides when the next pause arrives.
class _FakeDebugger extends BaseDebugger {
  _FakeDebugger({this.animatable = true});

  final bool animatable;
  int stepIntoCalls = 0;
  int startCalls = 0;

  @override
  bool get supportsAnimation => animatable;

  void pauseAt(int line) {
    state = DebugState.paused;
    currentPausedLine = line;
    notifyListeners();
  }

  void end() {
    state = DebugState.inactive;
    currentPausedLine = null;
    notifyListeners();
  }

  @override
  Future<void> startDebugging(String filePath, {String? content}) async {
    startCalls++;
    state = DebugState.running;
    notifyListeners();
  }

  @override
  Future<void> stepInto() async {
    if (state != DebugState.paused) return;
    stepIntoCalls++;
    state = DebugState.running;
    currentPausedLine = null;
    notifyListeners();
  }

  @override
  Future<void> stepOver() async {}

  @override
  Future<void> stepOut() async {}

  @override
  Future<void> continueExecution() async {}

  @override
  Future<void> stopDebugging() async => end();
}

/// A timer the test fires by hand.
class _ManualTimer implements Timer {
  _ManualTimer(this.duration, this.callback);

  final Duration duration;
  final void Function() callback;
  bool _active = true;

  void fire() {
    if (!_active) return;
    _active = false;
    callback();
  }

  @override
  void cancel() => _active = false;

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;
}

void main() {
  late List<_ManualTimer> timers;
  late DebugAnimator animator;

  _ManualTimer? pendingTimer() {
    final live = timers.where((t) => t.isActive).toList();
    expect(live.length, lessThanOrEqualTo(1), reason: 'never two steps queued');
    return live.isEmpty ? null : live.single;
  }

  setUp(() {
    timers = <_ManualTimer>[];
    animator = DebugAnimator(
      timerFactory: (duration, callback) {
        final timer = _ManualTimer(duration, callback);
        timers.add(timer);
        return timer;
      },
    );
  });

  tearDown(() => animator.dispose());

  test('starts a session, then steps after every pause until the end', () {
    final debugger = _FakeDebugger();
    var sessions = 0;
    animator.start(
      debugger,
      startSession: () {
        sessions++;
        unawaited(debugger.startDebugging('main.dart'));
        return true;
      },
    );
    expect(sessions, 1);
    expect(animator.isAnimating, isTrue);
    expect(pendingTimer(), isNull, reason: 'no step before the entry pause');

    final visited = <int>[];
    for (final line in <int>[1, 4, 5, 2]) {
      debugger.pauseAt(line);
      visited.add(debugger.currentPausedLine!);
      final timer = pendingTimer()!;
      expect(timer.duration, AnimationSpeed.normal.delay);
      timer.fire();
      expect(debugger.state, DebugState.running);
    }
    expect(visited, <int>[1, 4, 5, 2]);
    expect(debugger.stepIntoCalls, 4);

    debugger.end();
    expect(animator.isAnimating, isFalse, reason: 'program ended');
    expect(pendingTimer(), isNull);
  });

  test('an already paused session is animated without a new session', () {
    final debugger = _FakeDebugger()..pauseAt(3);
    animator.start(debugger, startSession: () => fail('must not restart'));
    pendingTimer()!.fire();
    expect(debugger.stepIntoCalls, 1);
  });

  test('pause stops stepping and leaves the debugger paused', () {
    final debugger = _FakeDebugger()..pauseAt(3);
    animator.start(debugger, startSession: () => true);
    final timer = pendingTimer()!;

    animator.pause();
    timer.fire();
    expect(animator.isAnimating, isFalse);
    expect(debugger.stepIntoCalls, 0);
    expect(debugger.state, DebugState.paused);

    // Later pauses (manual steps) are left alone.
    debugger.pauseAt(4);
    expect(pendingTimer(), isNull);
  });

  test('repeated pause notifications never queue a second step', () {
    final debugger = _FakeDebugger()..pauseAt(3);
    animator.start(debugger, startSession: () => true);
    debugger.notifyListeners();
    debugger.notifyListeners();
    expect(timers.where((t) => t.isActive), hasLength(1));
  });

  test('a running debugger cancels a step scheduled for an older pause', () {
    final debugger = _FakeDebugger()..pauseAt(3);
    animator.start(debugger, startSession: () => true);
    final timer = pendingTimer()!;

    // e.g. the user pressed Continue in the meantime.
    debugger.state = DebugState.running;
    debugger.notifyListeners();
    expect(timer.isActive, isFalse);
    expect(debugger.stepIntoCalls, 0);
  });

  test('the speed sets the delay, also for a step already waiting', () {
    final debugger = _FakeDebugger()..pauseAt(1);
    animator.start(debugger, startSession: () => true);
    expect(pendingTimer()!.duration, AnimationSpeed.normal.delay);

    animator.setSpeed(AnimationSpeed.fast);
    expect(pendingTimer()!.duration, AnimationSpeed.fast.delay);

    pendingTimer()!.fire();
    debugger.pauseAt(2);
    expect(pendingTimer()!.duration, AnimationSpeed.fast.delay);
    expect(AnimationSpeed.slow.delay, greaterThan(AnimationSpeed.normal.delay));
  });

  test('nothing to debug leaves the animation off', () {
    final debugger = _FakeDebugger();
    animator.start(debugger, startSession: () => false);
    expect(animator.isAnimating, isFalse);
    expect(animator.debugger, isNull);
  });

  test('a debugger that does not support animation is ignored', () {
    final debugger = _FakeDebugger(animatable: false)..pauseAt(1);
    animator.start(debugger, startSession: () => fail('not started'));
    expect(animator.isAnimating, isFalse);
    expect(pendingTimer(), isNull);
  });

  test('assembly opts out, the four line-level languages stay in', () {
    final debuggers = <BaseDebugger>[
      DartDebugger(),
      PythonDebugger(),
      CDebugger(),
      AsmDebugger(),
    ];
    addTearDown(() {
      for (final debugger in debuggers) {
        debugger.dispose();
      }
    });
    expect(debuggers[0].supportsAnimation, isTrue, reason: 'Dart');
    expect(debuggers[1].supportsAnimation, isTrue, reason: 'Python');
    expect(debuggers[2].supportsAnimation, isTrue, reason: 'C and C++');
    expect(debuggers[3].supportsAnimation, isFalse, reason: 'ARM64');
  });
}
