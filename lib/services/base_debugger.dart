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

  /// Index into [callStack] of the frame the Call Stack selected and the
  /// variables, watches and Bytes show. 0 is the paused top frame, where the
  /// paused arrow stays. -1 when the variables belong to a frame that is not
  /// listed (a C/C++ stop inside code without source).
  int selectedFrameIndex = 0;

  /// Whether [selectFrame] shows another frame's variables at a stop (C/C++).
  /// Other debuggers only jump the editor to a frame.
  bool get supportsFrameSelection => false;

  /// Selects frame [index] of the paused program. A no-op unless
  /// [supportsFrameSelection] is true.
  void selectFrame(int index) {}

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

  /// Names of the registers whose value differs from the previous stop.
  Set<String> get changedRegisters => const <String>{};

  /// The words at the top of the stack at a stop, lowest address first. Empty
  /// for every debugger that does not show registers.
  List<StackWord> get stackWords => const <StackWord>[];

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

  /// Whether this debugger can read raw memory for the Bytes view at a stop.
  ///
  /// Debuggers without a memory engine keep the default false.
  bool get supportsBytes => false;

  String _bytesExpression = '';
  int _bytesOffset = 0;
  MemoryBytes? _bytesResult;

  /// Bytes seen at the previous stop, keyed by absolute address.
  Map<int, int> _baselineBytes = <int, int>{};

  /// Bytes seen at this stop (all pages read so far), keyed by address.
  Map<int, int> _currentBytes = <int, int>{};

  Set<int> _changedByteIndexes = <int>{};

  /// The expression last given to [setBytesRequest], trimmed.
  String get bytesExpression => _bytesExpression;

  /// The byte offset last given to [setBytesRequest].
  int get bytesOffset => _bytesOffset;

  /// The bytes shown by the Bytes view, a refusal, or null when there is
  /// nothing to show yet.
  MemoryBytes? get bytesResult => _bytesResult;

  /// Indexes into [bytesResult].bytes whose value differs from the previous
  /// stop. Marks survive paging within one stop.
  Set<int> get changedByteIndexes => Set<int>.unmodifiable(_changedByteIndexes);

  /// Stores the Bytes view request and prepares its refusal, if any.
  ///
  /// The expression is trimmed. A refused expression keeps its refusal in
  /// [bytesResult]; an empty expression leaves [bytesResult] null. Then
  /// [onBytesRequestChanged] runs and listeners are notified.
  void setBytesRequest(String expression, int offset) {
    _bytesExpression = expression.trim();
    _bytesOffset = offset;
    _bytesResult = _refusedBytesResult();
    _changedByteIndexes = <int>{};
    onBytesRequestChanged();
    notifyListeners();
  }

  /// Called after [setBytesRequest] stored the new request.
  ///
  /// The default does nothing; concrete debuggers override it to send
  /// [encodeBytesRequest] to their runtime.
  @protected
  void onBytesRequestChanged() {}

  /// The Bytes view request as JSON, UTF-8 encoded and then written as
  /// lower-case hexadecimal.
  ///
  /// An empty or refused expression is encoded as `{"expr":"","offset":0}`.
  @protected
  String encodeBytesRequest() {
    final refused =
        _bytesExpression.isEmpty ||
        watchRefusal(_bytesExpression, watchLanguage) != null;
    final payload = refused
        ? <String, Object>{'expr': '', 'offset': 0}
        : <String, Object>{'expr': _bytesExpression, 'offset': _bytesOffset};
    final bytes = utf8.encode(jsonEncode(payload));
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  /// Publishes memory read by the engine for the Bytes view.
  ///
  /// When [newStop] is true, the bytes of the previous stop become the
  /// baseline for change marks and the Bytes view starts empty again. A
  /// [result] is used only when its expression and offset match the current
  /// request; stale results are ignored and a refused request keeps its
  /// refusal. Does not notify listeners.
  @protected
  void publishBytes(MemoryBytes? result, {required bool newStop}) {
    if (newStop) {
      _baselineBytes = _currentBytes;
      _currentBytes = <int, int>{};
      _bytesResult = _refusedBytesResult();
    }
    final refusal = _refusedBytesResult();
    if (result != null &&
        refusal == null &&
        _bytesExpression.isNotEmpty &&
        result.expression == _bytesExpression &&
        result.offset == _bytesOffset) {
      _bytesResult = result;
      final address = result.address;
      if (address != null) {
        for (var i = 0; i < result.bytes.length; i++) {
          _currentBytes[address + i] = result.bytes[i];
        }
      }
    }
    _changedByteIndexes = _computeChangedBytes();
  }

  /// Empties the byte history and resets [bytesResult] to the refusal or
  /// null. Does not notify listeners.
  @protected
  void clearBytes() {
    _baselineBytes = <int, int>{};
    _currentBytes = <int, int>{};
    _bytesResult = _refusedBytesResult();
    _changedByteIndexes = <int>{};
  }

  /// The refusal result for the current request, or null when the request is
  /// empty or allowed.
  MemoryBytes? _refusedBytesResult() {
    if (_bytesExpression.isEmpty) return null;
    final refusal = watchRefusal(_bytesExpression, watchLanguage);
    if (refusal == null) return null;
    return MemoryBytes(
      expression: _bytesExpression,
      offset: _bytesOffset,
      error: refusal,
    );
  }

  Set<int> _computeChangedBytes() {
    final result = _bytesResult;
    final address = result?.address;
    if (result == null || result.error != null || address == null) {
      return <int>{};
    }
    final changed = <int>{};
    for (var i = 0; i < result.bytes.length; i++) {
      final previous = _baselineBytes[address + i];
      if (previous != null && previous != result.bytes[i]) {
        changed.add(i);
      }
    }
    return changed;
  }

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

  /// The condition of the breakpoint at [filePath] and [line], or null when
  /// there is no breakpoint there or it has no condition.
  String? breakpointCondition(String filePath, int line) {
    for (final bp in breakpoints) {
      if (bp.filePath == filePath && bp.line == line) return bp.condition;
    }
    return null;
  }

  /// Whether this debugger accepts breakpoint conditions (Right click >
  /// Condition... in the gutter). ARM64 assembly keeps the default false.
  bool get supportsBreakpointConditions => true;

  /// Sets the condition of the breakpoint at [filePath] and [line].
  ///
  /// [condition] is trimmed; an empty value removes the condition. Matching
  /// breakpoints are replaced by copies in the same list position, each passed
  /// to [onBreakpointConditionChanged]. Does nothing when no breakpoint matches.
  void setBreakpointCondition(String filePath, int line, String? condition) {
    final trimmed = condition?.trim();
    final value = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    var changed = false;
    for (var i = 0; i < breakpoints.length; i++) {
      final bp = breakpoints[i];
      if (bp.filePath != filePath || bp.line != line) continue;
      final updated = Breakpoint(
        filePath: bp.filePath,
        line: bp.line,
        verified: bp.verified,
        condition: value,
      );
      breakpoints[i] = updated;
      onBreakpointConditionChanged(updated);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// Called after [setBreakpointCondition] replaced [bp] with its new copy.
  ///
  /// The default does nothing; concrete debuggers override it to push the
  /// condition to their engine.
  @protected
  void onBreakpointConditionChanged(Breakpoint bp) {}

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
