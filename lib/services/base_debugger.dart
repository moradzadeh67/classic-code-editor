import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' hide StackFrame;

import '../models/debugger_models.dart';
import '../utils/watch_expression.dart';

/// Shared base class for every language-specific debugger.
///
/// Each concrete debugger (Dart, Python, C/C++) drives a different runtime but
/// exposes the same surface to the IDE: a [state], the [breakpoints] the user
/// toggled in the gutter, the [variables]/[callStack] captured while paused and
/// a stream of human-readable [output] lines.
///
/// [output] is the single channel through which debugging activity becomes
/// visible in the Console panel. Concrete debuggers only describe *what*
/// happened; they never touch the UI or the runner service directly.
abstract class BaseDebugger extends ChangeNotifier {
  DebugState state = DebugState.inactive;
  int? currentPausedLine;
  final List<Breakpoint> breakpoints = [];
  final List<Variable> variables = [];
  final List<StackFrame> callStack = [];

  /// True for a session started by `Run > Animate` (false for a normal Debug).
  ///
  /// Such a session is a "watch it run" view: the Console shows only what Run
  /// would show (see [quietLine]), the debugger sidebar stays closed, and the
  /// Live Values panel next to the Console shows [variables] and [lastReturn].
  /// Set before [startDebugging]; the toolbar and the Run menu do that.
  bool animatedSession = false;

  /// The function that returned just before the current stop and what it
  /// returned, or null. Only debuggers that can read it fill this in (C/C++).
  ReturnValue? lastReturn;

  /// Whether [sendProgramInput] can deliver a line to the debugged program
  /// right now. Debuggers without a stdin channel of their own keep `false`.
  bool get acceptsProgramInput => false;

  /// Writes [line] (plus a newline) to the debugged program's stdin.
  ///
  /// Returns false when the debugger has no such channel.
  bool sendProgramInput(String line) => false;

  final StreamController<String> _outputController =
      StreamController<String>.broadcast();

  /// Broadcast stream of debugger output lines (session banners, pause
  /// notices, compiler/runtime errors and exit codes).
  ///
  /// Consumers such as the IDE shell subscribe once and forward every line to
  /// the Console so debugging is no longer silent.
  Stream<String> get output => _outputController.stream;

  /// Publishes a single line of debugger output to [output].
  ///
  /// Lines sent after [dispose] are dropped, so debuggers may call this from
  /// asynchronous callbacks without extra lifetime checks. Callers are expected
  /// to pass plain single-line text (no trailing newline).
  @protected
  void emitOutput(String line) {
    if (_outputController.isClosed) return;
    final shown = animatedSession ? quietLine(line) : line;
    if (shown != null) _outputController.add(shown);
  }

  /// How an output [line] reads in an [animatedSession]: the line itself, a
  /// replacement (e.g. a Run-style banner), or null to hide debugger chatter.
  /// The default keeps everything; debuggers with noisy output override it.
  @protected
  String? quietLine(String line) => line;

  /// Whether `Run > Animate` may drive this debugger with repeated Step Into.
  ///
  /// True for the line-level debuggers (Dart, Python, C/C++). A debugger whose
  /// step is not a source line (ARM64 assembly steps one instruction) opts out.
  bool get supportsAnimation => true;

  /// Whether [variables] holds CPU registers instead of program variables.
  ///
  /// When true the debugger sidebar offers a Registers tab and makes it the
  /// default, and Live Values does not open by itself at session start.
  bool get showsRegisters => false;

  /// Whether this debugger can evaluate watch expressions at a stop.
  ///
  /// Debuggers without an expression engine (for example ARM64 assembly) keep
  /// the default false.
  bool get supportsWatch => false;

  /// The expression syntax [watchRefusal] checks for this debugger.
  WatchLanguage get watchLanguage => WatchLanguage.c;

  List<String> _watchExpressions = const <String>[];
  List<WatchResult> _watchResults = const <WatchResult>[];

  /// The watch expressions last given to [setWatchExpressions], in order.
  List<String> get watchExpressions => List.unmodifiable(_watchExpressions);

  /// One result per expression in [watchExpressions], in the same order.
  List<WatchResult> get watchResults => List.unmodifiable(_watchResults);

  /// Replaces the watch expressions and prepares empty results for them.
  ///
  /// A refused expression carries its refusal in [WatchResult.error]; the
  /// others stay empty until the engine answers. Subclasses are notified
  /// through [onWatchExpressionsChanged] so they can update the engine.
  void setWatchExpressions(List<String> expressions) {
    _watchExpressions = List<String>.of(expressions);
    _watchResults = _emptyWatchResults();
    onWatchExpressionsChanged();
    notifyListeners();
  }

  /// Called after [setWatchExpressions] stored the new list and results.
  ///
  /// The default does nothing; concrete debuggers override it to send
  /// [encodeWatches] to their runtime.
  @protected
  void onWatchExpressionsChanged() {}

  /// The allowed watch expressions as JSON, UTF-8 encoded and then written as
  /// lower-case hexadecimal.
  ///
  /// Refused expressions are left out so they never reach the debugger.
  @protected
  String encodeWatches() {
    final allowed = <String>[];
    for (final expression in _watchExpressions) {
      if (watchRefusal(expression, watchLanguage) == null) {
        allowed.add(expression);
      }
    }
    final bytes = utf8.encode(jsonEncode(allowed));
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  /// Publishes the results returned by the engine.
  ///
  /// [watchResults] is rebuilt in [watchExpressions] order, matching entries
  /// by expression text; refused expressions keep their refusal and expressions
  /// the engine did not answer for stay empty. Does not notify listeners.
  @protected
  void publishWatchResults(List<WatchResult> fromEngine) {
    final byExpression = <String, WatchResult>{
      for (final result in fromEngine) result.expression: result,
    };
    _watchResults = <WatchResult>[];
    for (final expression in _watchExpressions) {
      final refusal = watchRefusal(expression, watchLanguage);
      if (refusal != null) {
        _watchResults.add(WatchResult(expression: expression, error: refusal));
      } else {
        _watchResults.add(
          byExpression[expression] ?? WatchResult(expression: expression),
        );
      }
    }
  }

  /// Clears every watch result back to its empty state, keeping refusals.
  ///
  /// Does not notify listeners.
  @protected
  void clearWatchResults() {
    _watchResults = _emptyWatchResults();
  }

  List<WatchResult> _emptyWatchResults() => <WatchResult>[
    for (final expression in _watchExpressions)
      WatchResult(
        expression: expression,
        error: watchRefusal(expression, watchLanguage),
      ),
  ];

  // Abstract methods that each language debugger must implement
  Future<void> startDebugging(String filePath, {String? content});
  Future<void> stopDebugging();
  Future<void> stepOver();
  Future<void> stepInto();
  Future<void> stepOut();
  Future<void> continueExecution();

  // Common methods
  void setBreakpoint(String filePath, int line) {
    final bp = Breakpoint(filePath: filePath, line: line, verified: true);
    breakpoints.add(bp);
    notifyListeners();
  }

  void removeBreakpoint(String filePath, int line) {
    breakpoints.removeWhere((bp) => bp.filePath == filePath && bp.line == line);
    notifyListeners();
  }

  void clearBreakpoints() {
    breakpoints.clear();
    notifyListeners();
  }

  void clearBreakpointsForFile(String filePath) {
    breakpoints.removeWhere(
      (bp) =>
          bp.filePath == filePath ||
          bp.filePath.endsWith(filePath) ||
          filePath.endsWith(bp.filePath),
    );
    notifyListeners();
  }

  @override
  void dispose() {
    _outputController.close();
    super.dispose();
  }
}
