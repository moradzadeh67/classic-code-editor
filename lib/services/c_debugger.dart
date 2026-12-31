import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' hide StackFrame;

import '../models/debugger_models.dart';
import '../utils/breakpoint_condition.dart';
import '../utils/partial_line_splitter.dart';
import '../utils/watch_expression.dart';
import 'base_debugger.dart';
import 'tool_path_resolver.dart';
import 'debugger_environment.dart';
import 'debugger_snapshot.dart';
import 'language_runner_service.dart';
import 'lldb_command_queue.dart';

/// A debugger for C and C++ programs.
///
/// Technique: compile with `clang -g -O0` and drive `lldb` over stdio. This is
/// the native-debugger route (as opposed to source instrumentation) because it
/// yields real variable values and call stacks instead of printf breadcrumbs.
///
/// Rather than scraping lldb's interactive output - whose prompt and framing
/// are unstable across versions - the debugger installs its own small lldb
/// command which a target stop-hook runs after *every* stop:
///
///     lldb <- command script import <helper>     (registers `borland_snapshot`)
///     lldb <- target stop-hook add -o borland_snapshot
///     lldb -> @@BORLAND_SNAP <json>              (stopped: file/line/vars/stack)
///
/// That JSON uses the same shape [DebugSnapshot] already understands, so the
/// parse path is shared with the Python debugger and is unit-testable without
/// launching anything.
///
/// Known limitations, documented deliberately:
///  * requires `clang`/`clang++` and `lldb` on the PATH (the same toolchain the
///    runner already relies on for compiling);
///  * the program reads stdin from its own FIFO (`target.input-path`), fed by
///    [sendProgramInput]; without `mkfifo` it falls back to sharing lldb's
///    command pipe, where `scanf` reads lldb commands instead of the user's
///    input;
///  * breakpoints are set by source basename + line, matching how lldb resolves
///    locations from debug info.
class CDebugger extends BaseDebugger {
  CDebugger({
    this.clangPath = 'clang',
    this.clangPlusPlusPath = 'clang++',
    this.lldbPath = 'lldb',
  });

  /// Prefix the lldb helper uses for its structured stop notifications.
  static const String snapshotMarker = '@@BORLAND_SNAP ';

  /// Prefix of the line `borland_watch` prints when the watch results are
  /// evaluated while the program is stopped.
  static const String watchMarker = '@@BORLAND_WATCH ';

  /// Prefix of the line `borland_bytes` prints when the Bytes view memory is
  /// read while the program is stopped.
  static const String bytesMarker = '@@BORLAND_BYTES ';

  /// `@@BORLAND_FRAME <json>`: the locals, watches and Bytes of a frame the user
  /// selected in the Call Stack. Not a stop, so the stop state is left alone.
  static const String frameMarker = '@@BORLAND_FRAME ';

  /// Compilers and debugger used for a session (overridable for tests).
  final String clangPath;
  final String clangPlusPlusPath;
  final String lldbPath;

  // ---------------------------------------------------------------------
  // Command queue and readiness gate.
  //
  // lldb's stdin is a *pipe*, so its line editor reads whatever arrives and
  // splits it wherever it happens to be. Writing while lldb is still printing
  // the stop report cuts the command in two (`breakpoint set -a 0x…` reached
  // lldb as `b` + `reakpoint set -a 0x…`, i.e. "resync the breakpoints" silently
  // lost one) - measured with a byte-level trace of stdin and of the raw stdout
  // chunks. Every command therefore goes through one queue and is only written
  // when lldb is provably idle, is verified with an acknowledgement sentinel,
  // and the whole unit is retried once (idempotently) when the ack is lost.
  // ---------------------------------------------------------------------

  /// How long lldb must be silent before a command may be written.
  static const Duration lldbQuietWindow = Duration(milliseconds: 40);

  /// How long to wait for lldb to become idle before giving up on a command.
  static const Duration lldbGateTimeout = Duration(seconds: 5);

  /// How long to wait for the acknowledgement sentinel of a command.
  static const Duration lldbAckTimeout = Duration(seconds: 5);

  static const Duration _lldbExitGrace = Duration(seconds: 2);

  /// Serialises every write to lldb's stdin (see [LldbCommandQueue]).
  ///
  /// Recreated for every session: [LldbCommandQueue.close] is final, so a new
  /// session must not inherit the queue that Stop closed.
  late LldbCommandQueue _lldbQueue = _newLldbQueue();

  /// Starts a fresh command queue. Called when a session starts.
  @protected
  void resetLldbQueue() {
    _lldbQueue = _newLldbQueue();
  }

  LldbCommandQueue _newLldbQueue() => LldbCommandQueue(
    write: _rawWrite,
    log: (line) => emitOutput('[$debuggerLabel debugger: $line]'),
    quietWindow: lldbQuietWindow,
    gateTimeout: lldbGateTimeout,
    ackTimeout: lldbAckTimeout,
  );

  Process? _lldb;
  final List<String> _tempDirectories = [];
  StreamSubscription<String>? _stdoutSubscription;
  StreamSubscription<String>? _stderrSubscription;
  final List<int> _lldbBreakpointIds = [];
  bool _disposed = false;
  bool _exitHandled = false;

  /// True once the configure unit (which imports the helper and sends the
  /// watch list) has been queued. A watch change before that point is covered
  /// by the configure unit, and must not reach lldb before the helper exists.
  bool _watchEngineReady = false;

  /// lldb's `LLDB_INVALID_LINE_NUMBER`. Stops with no debug information report
  /// this instead of a real line, and such a stop happens at the dynamic-loader
  /// entry (`_dyld_start`) at the start of *every* session, before `main`.
  static const int invalidLineNumber = 0xFFFFFFFF;

  /// Breakpoint id of the implicit `main` breakpoint that makes Debug pause
  /// immediately. Tracked apart from [_lldbBreakpointIds] so that editing the
  /// gutter breakpoints mid-session cannot delete it.
  int? _entryBreakpointId;
  bool _awaitingEntryBreakpointId = false;

  /// The last resume was a user step (`step` / `next` / `finish`) and no
  /// source-level stop has been published since.
  bool _steppingFromUser = false;

  /// The path the caller supplied, used to match gutter breakpoints.
  String? _sourcePath;

  /// The source file actually compiled (a temp copy for unsaved buffers).
  String? _compiledSource;

  bool _isCpp = false;

  /// Whether this session is compiling/debugging C++ (as opposed to C).
  bool get isCpp => _isCpp;

  @protected
  Process? get lldbProcess => _lldb;
  @protected
  set lldbProcess(Process? p) => _lldb = p;

  @protected
  bool get isDisposed => _disposed;

  @protected
  bool get exitHandled => _exitHandled;
  @protected
  set exitHandled(bool v) => _exitHandled = v;

  @protected
  int? get entryBreakpointId => _entryBreakpointId;
  @protected
  set entryBreakpointId(int? v) => _entryBreakpointId = v;

  @protected
  List<int> get lldbBreakpointIds => _lldbBreakpointIds;

  @protected
  bool get awaitingEntryBreakpointId => _awaitingEntryBreakpointId;
  @protected
  set awaitingEntryBreakpointId(bool v) => _awaitingEntryBreakpointId = v;

  @protected
  String? get compiledSource => _compiledSource;
  @protected
  set compiledSource(String? v) => _compiledSource = v;

  @protected
  String? get sourcePath => _sourcePath;
  @protected
  set sourcePath(String? v) => _sourcePath = v;

  /// Human-readable name of this engine, used in Console messages.
  @protected
  String get debuggerLabel => isCpp ? 'C++' : 'C';

  /// Queues a single lldb command (kept for subclasses that used to write
  /// directly; it now always goes through the gated queue).
  @protected
  void writeLldb(String command) => enqueueLldbUnit(command, <String>[command]);

  @protected
  void resyncBreakpoints() => _resyncBreakpoints();

  /// Breakpoint conditions are sent to lldb as `--condition`.
  @override
  bool get supportsBreakpointConditions => true;

  @protected
  void watchStreams(Process process) => _watchStreams(process);

  @protected
  void watchExit(Process process) => _watchExit(process);

  @protected
  Future<Directory> newTempDirectory(String prefix) =>
      _newTempDirectory(prefix);

  @protected
  void emitBlock(String block) => _emitBlock(block);

  @protected
  void resumeWithLldb(String command) => _resumeWith(command);

  @override
  Future<void> startDebugging(String filePath, {String? content}) async {
    if (state != DebugState.inactive) return;

    // Tests never shell out to clang or lldb.
    if (DebuggerEnvironment.shouldShortCircuit) {
      state = DebugState.running;
      emitOutput('[Debugging ${_basename(filePath)}]');
      notifyListeners();
      return;
    }

    _sourcePath = filePath;
    lastReturn = null;
    _isCpp =
        LanguageRunnerService.resolveLanguage(
          filePath,
          content ?? '',
        ).extension ==
        '.cpp';

    try {
      final source = await _prepareSource(filePath, content);
      if (source == null) {
        emitOutput('[C debugging failed: no source available for "$filePath"]');
        state = DebugState.stopped;
        notifyListeners();
        return;
      }
      _compiledSource = source;

      final executable = await _compile(source);
      if (executable == null) {
        state = DebugState.stopped;
        notifyListeners();
        return;
      }

      final process = await Process.start(lldbPath, <String>[
        executable,
      ], environment: await ToolPathResolver.instance.processEnvironment());
      _lldb = process;
      resetLldbQueue();
      _exitHandled = false;
      state = DebugState.running;
      currentPausedLine = null;
      emitOutput('[Debugging ${_isCpp ? 'C++' : 'C'}: ${_basename(source)}]');
      notifyListeners();

      _watchStreams(process);
      _watchExit(process);
      await _configure(source);
    } catch (e) {
      emitOutput('[Failed to start C debug session: $e]');
      state = DebugState.stopped;
      notifyListeners();
    }
  }

  Future<String?> _prepareSource(String filePath, String? content) async {
    final file = File(filePath);
    if (await file.exists()) return file.absolute.path;
    if (content == null || content.trim().isEmpty) return null;

    final dir = await _newTempDirectory('borland_c_source_');
    final name = _isCpp ? 'main.cpp' : 'main.c';
    final source = File('${dir.path}${Platform.pathSeparator}$name');
    await source.writeAsString(content);
    return source.path;
  }

  Future<String?> _compile(String source) async {
    final dir = await _newTempDirectory('borland_c_build_');
    final executable = '${dir.path}${Platform.pathSeparator}borland_c_exec';
    final compiler = _isCpp ? clangPlusPlusPath : clangPath;
    // The same unbuffered-stdout helper Run compiles (a second translation
    // unit, so the user's line numbers and breakpoints are untouched): a
    // prompt without a newline must show before the program blocks in scanf.
    final unbuffer = File(
      '${dir.path}${Platform.pathSeparator}'
      '${_isCpp ? 'ide_unbuffer.cpp' : 'ide_unbuffer.c'}',
    );
    await unbuffer.writeAsString(kStdoutUnbufferSource);
    final arguments = <String>[
      '-g',
      '-O0',
      if (_isCpp) '-std=c++17',
      '-o',
      executable,
      source,
      unbuffer.path,
    ];

    emitOutput('[Compiling with ${_basename(compiler)}...]');

    final ProcessResult result;
    try {
      result = await Process.run(
        compiler,
        arguments,
        environment: await ToolPathResolver.instance.processEnvironment(),
      );
    } catch (e) {
      emitOutput('[Compiler not found ($e). Please install clang/GCC.]');
      return null;
    }

    _emitBlock(result.stdout is String ? result.stdout as String : '');
    _emitBlock(result.stderr is String ? result.stderr as String : '');

    if (result.exitCode != 0) {
      emitOutput('[Compilation failed with code ${result.exitCode}]');
      return null;
    }
    return executable;
  }

  Future<void> _configure(String source) async {
    final scriptDir = await _newTempDirectory('borland_lldb_');
    final scriptFile = File(
      '${scriptDir.path}${Platform.pathSeparator}borland_lldb.py',
    );
    await scriptFile.writeAsString(_lldbHelperSource);

    final commands = <String>[
      'command script import "${scriptFile.path}"',
      'command script add -f borland_lldb.borland_snapshot borland_snapshot',
      'command script add -f borland_lldb.borland_watch borland_watch',
      'command script add -f borland_lldb.borland_bytes borland_bytes',
      'command script add -f borland_lldb.borland_frame borland_frame',
      'target stop-hook add -o borland_snapshot',
      ..._resyncCommands(),
      // The watch list set before the session; evaluated at the first stop.
      'borland_watch ${encodeWatches()}',
      // The Bytes request set before the session; read at the first stop.
      'borland_bytes ${encodeBytesRequest()}',
    ];
    // Stop at `main` so pressing Debug pauses immediately, the same way the
    // Dart VM (`--pause-isolates-on-start`) and the Python tracer do. Without
    // it lldb only stops at the loader entry - which carries no source line -
    // and then runs the program straight to completion, so no marker appears.
    _awaitingEntryBreakpointId = true;
    final stdinPath = await _openStdinFifo();
    if (stdinPath != null) {
      commands.add('settings set target.input-path "$stdinPath"');
    }
    commands
      ..add('breakpoint set --name main')
      ..add('run');
    // `run` must never be sent twice, so the setup unit is not retried; the
    // gate and the ack still apply to every command.
    enqueueLldbUnit('configure', commands, retryOnTimeout: false);
    _watchEngineReady = true;
  }

  void _watchStreams(Process process) {
    _stdoutSubscription = process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        // Raw chunks first: the readiness gate and the ack sentinel live in the
        // chunk boundaries, which line splitting would hide.
        .map(_handleRawChunk)
        // Releases a prompt without a newline while the program waits.
        .transform(const PartialLineSplitter())
        .listen(
          // Route through the virtual [handleStdoutLine] so a subclass can take
          // over the stop protocol. For this class it is a plain delegate to
          // [_onStdoutLine], so the C/C++ behaviour is unchanged.
          handleStdoutLine,
          onError: (Object error) =>
              debugPrint('[CDebugger] stdout error: $error'),
        );

    _stderrSubscription = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
          (line) {
            _noteConditionLine(line);
            // The shutdown's `process kill` finds no process once the program
            // has ended; lldb's complaint about it is not the user's error.
            if (exitHandled &&
                line.startsWith('error: Process must be launched')) {
              return;
            }
            if (line.trim().isNotEmpty) emitOutput(line);
          },
          onError: (Object error) =>
              debugPrint('[CDebugger] stderr error: $error'),
        );
  }

  /// Feeds a raw lldb stdout [line] through the stop/console handler.
  ///
  /// Exposed so the stop protocol can be exercised without launching lldb.
  void handleStdoutLine(String line) => _onStdoutLine(line);

  void _onStdoutLine(String line) {
    final marker = line.indexOf(snapshotMarker);
    if (marker != -1) {
      if (marker > 0) _handleOutputLine(line.substring(0, marker));
      _handleSnapshot(line.substring(marker + snapshotMarker.length));
      return;
    }
    // Protocol lines are consumed here, so they never reach the Console (and
    // so never reach the Animate filter either).
    final watchAt = line.indexOf(watchMarker);
    if (watchAt != -1) {
      if (watchAt > 0) _handleOutputLine(line.substring(0, watchAt));
      _handleWatchResults(line.substring(watchAt + watchMarker.length));
      return;
    }
    final bytesAt = line.indexOf(bytesMarker);
    if (bytesAt != -1) {
      if (bytesAt > 0) _handleOutputLine(line.substring(0, bytesAt));
      _handleBytesResult(line.substring(bytesAt + bytesMarker.length));
      return;
    }
    final frameAt = line.indexOf(frameMarker);
    if (frameAt != -1) {
      if (frameAt > 0) _handleOutputLine(line.substring(0, frameAt));
      _handleFramePayload(line.substring(frameAt + frameMarker.length));
      return;
    }
    _handleOutputLine(line);
  }

  /// Publishes the variables, watches and Bytes of the frame the user selected.
  /// The paused line, the stack, the returned value and the change baselines
  /// belong to the stop and are not touched, so going back to frame 0 shows
  /// what it showed before. A reply for an older selection is dropped.
  void _handleFramePayload(String jsonPayload) {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonPayload);
    } on FormatException {
      emitOutput('[C debugger received a malformed frame payload]');
      return;
    }
    final snapshot = DebugSnapshot.tryParse(jsonPayload);
    if (decoded is! Map || snapshot == null) {
      emitOutput('[C debugger received a malformed frame payload]');
      return;
    }
    // A resume can overtake the reply: the stop is then gone, nothing to show.
    if (state != DebugState.paused) return;
    if (decoded['index'] != _selectedNativeFrame) return;
    variables
      ..clear()
      ..addAll(snapshot.variables);
    publishWatchResults(snapshot.watches ?? const <WatchResult>[]);
    publishBytes(snapshot.bytes, newStop: false);
    notifyListeners();
  }

  /// Publishes the Bytes view memory of one `@@BORLAND_BYTES` payload. It
  /// belongs to the current stop, so the change marks stay as they are.
  void _handleBytesResult(String jsonPayload) {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonPayload);
    } on FormatException {
      emitOutput('[C debugger received a malformed bytes payload]');
      return;
    }
    final bytes = DebugSnapshot.parseBytes(decoded);
    if (bytes == null) {
      emitOutput('[C debugger received a malformed bytes payload]');
      return;
    }
    publishBytes(bytes, newStop: false);
    notifyListeners();
  }

  /// Publishes the watch results of one `@@BORLAND_WATCH` payload.
  void _handleWatchResults(String jsonPayload) {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonPayload);
    } on FormatException {
      emitOutput('[C debugger received a malformed watch payload]');
      return;
    }
    final watches = DebugSnapshot.parseWatches(decoded);
    if (watches == null) {
      emitOutput('[C debugger received a malformed watch payload]');
      return;
    }
    publishWatchResults(watches);
    notifyListeners();
  }

  /// Handles one ordinary lldb stdout line (everything but the stop marker).
  void _handleOutputLine(String line) {
    _noteConditionLine(line);
    final breakpointId = parseBreakpointId(line);
    if (breakpointId != null) {
      if (_awaitingEntryBreakpointId) {
        _entryBreakpointId = breakpointId;
        _awaitingEntryBreakpointId = false;
      } else {
        _lldbBreakpointIds.add(breakpointId);
      }
      emitOutput(line);
      return;
    }

    final exitCode = parseExitCode(line);
    if (exitCode != null) {
      emitOutput(line);
      unawaited(handleInferiorExit(exitCode));
      return;
    }

    if (line.trim().isEmpty) return;
    if (_isLldbChatter(line)) return;
    emitOutput(line);
  }

  /// lldb echoes every command it is fed and prints a thread/frame/source block
  /// on each stop. Our own `[Paused at ...]` report already covers that, so the
  /// raw block is dropped to keep the Console readable.
  static bool _isLldbChatter(String line) {
    final trimmed = line.trimLeft();
    if (trimmed.startsWith('(lldb)')) return true;
    if (trimmed.startsWith('* thread #')) return true;
    if (trimmed.startsWith('frame #')) return true;
    // lldb's source listing and its caret marker, e.g. "   9  \t  int x = 1;"
    // and "      ^".
    if (RegExp(r'^\d+\s+\t').hasMatch(trimmed)) return true;
    if (trimmed.startsWith('^')) return true;
    if (RegExp(r'^Target \d+: \(.*\) stopped\.$').hasMatch(trimmed)) {
      return true;
    }
    if (RegExp(r'^Process \d+ stopped$').hasMatch(trimmed)) return true;
    return false;
  }

  /// Parses the numeric id from an lldb `Breakpoint 3: ...` line.
  ///
  /// Returns `null` for any other line so the caller can keep forwarding output.
  @protected
  @visibleForTesting
  static int? parseBreakpointId(String line) {
    final match = RegExp(r'^Breakpoint (\d+):').firstMatch(line.trim());
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  /// Parses the exit code from an lldb `exited with status = 0` line.
  ///
  /// Returns `null` when the line is not an inferior-exit notification.
  @protected
  @visibleForTesting
  static int? parseExitCode(String line) {
    final match = RegExp(r'exited with status = (-?\d+)').firstMatch(line);
    if (match == null) return null;
    return int.tryParse(match.group(1)!);
  }

  void _handleSnapshot(String jsonPayload) {
    final snapshot = DebugSnapshot.tryParse(jsonPayload);
    if (snapshot == null) {
      emitOutput('[C debugger received a malformed stop payload]');
      return;
    }
    var filePath = snapshot.filePath;
    var stopLine = snapshot.line;
    bool usable(String file, int line) =>
        file.isNotEmpty && line > 0 && line != invalidLineNumber;
    // A crash inside a library (`abort`, `assert`): the stop itself has no
    // source, so it is shown on the innermost line of the user's code.
    if (!usable(filePath, stopLine) &&
        const {'5', '6'}.contains(snapshot.reason)) {
      for (final frame in snapshot.stack) {
        if (usable(frame.filePath, frame.line)) {
          filePath = frame.filePath;
          stopLine = frame.line;
          break;
        }
      }
    }
    // Stops without debug info - the dynamic-loader entry and shared-library
    // events - report LLDB_INVALID_LINE_NUMBER and no file. They fire at the
    // start of every session, so skipping them is what keeps the gutter from
    // being asked to highlight a line that does not exist.
    if (!usable(filePath, stopLine)) {
      // A user step can also land here: Step Into/Over on `main`'s last line
      // returns into `dyld`start`. The process is really stopped, but nothing
      // is published, so the session hung with the toolbar saying "running".
      // There is no user code left to show, so let the program finish.
      if (_steppingFromUser) {
        _steppingFromUser = false;
        enqueueLldbUnit(
          'continue',
          const <String>['continue'],
          userAction: true,
          retryOnTimeout: false,
        );
      }
      return;
    }
    _steppingFromUser = false;

    // The same bogus location also shows up as an outer frame (the C runtime's
    // `start`), so drop any frame that has no usable source location.
    // Each kept frame remembers its lldb number: dropping frames (a `qsort`
    // between a comparator and `main`) must not renumber the ones below.
    final frames = <StackFrame>[
      for (final (index, frame) in snapshot.stack.indexed)
        if (frame.filePath.isNotEmpty &&
            frame.line > 0 &&
            frame.line != invalidLineNumber)
          nativeFrame(frame, index),
    ];
    // A new stop shows lldb's frame 0, which may be one of the dropped frames.
    selectedFrameIndex = frames.isEmpty || frames.first.nativeIndex == 0
        ? 0
        : -1;

    callStack
      ..clear()
      ..addAll(frames);
    variables
      ..clear()
      ..addAll(snapshot.variables);
    // Sticky: the last returned value stays visible until another function
    // returns (the next line usually is not a return).
    if (snapshot.returned != null) lastReturn = snapshot.returned;
    publishWatchResults(snapshot.watches ?? const <WatchResult>[]);
    // Always, even when the payload has no bytes: a new stop starts the Bytes
    // view empty and makes the previous stop's bytes the change baseline.
    publishBytes(snapshot.bytes, newStop: true);
    currentPausedLine = stopLine;
    state = DebugState.paused;
    emitOutput(
      '[Paused at ${_basename(filePath)}:$stopLine'
      ' (${snapshot.reason})]',
    );
    notifyListeners();
  }

  @override
  bool get supportsWatch => true;

  @override
  WatchLanguage get watchLanguage => WatchLanguage.c;

  /// Sends the new list to the helper while a session is running. While it is
  /// paused, `borland_watch` prints the results at once; otherwise they arrive
  /// with the next stop.
  @override
  void onWatchExpressionsChanged() {
    // ARM64 (a subclass) has no expression engine and no helper.
    if (!supportsWatch || !_watchEngineReady) return;
    enqueueLldbUnit('watch', <String>['borland_watch ${encodeWatches()}']);
  }

  @override
  bool get supportsBytes => true;

  /// Sends the Bytes request to the helper while a session runs, through the
  /// command queue (AGENTS rule 11). While paused, `borland_bytes` prints the
  /// memory at once; otherwise it arrives with the next stop.
  @override
  void onBytesRequestChanged() {
    // ARM64 (a subclass) has no memory engine and no helper.
    if (!supportsBytes || !_watchEngineReady) return;
    enqueueLldbUnit('bytes', <String>['borland_bytes ${encodeBytesRequest()}']);
  }

  @override
  bool get supportsFrameSelection => true;

  /// The lldb number of the selected frame; 0 when no listed row is selected.
  int get _selectedNativeFrame {
    final row = selectedFrameIndex;
    if (row < 0 || row >= callStack.length) return 0;
    return callStack[row].nativeIndex ?? row;
  }

  /// Selects frame [index] of the paused program: the helper prints that
  /// frame's locals, watches and Bytes. The paused arrow stays on frame 0.
  /// `borland_frame` only selects and prints, so a repeat is harmless.
  @override
  void selectFrame(int index) {
    if (state != DebugState.paused || _lldb == null) return;
    if (index < 0 || index >= callStack.length) return;
    if (index == selectedFrameIndex) return;
    selectedFrameIndex = index;
    final frame = _selectedNativeFrame;
    enqueueLldbUnit('frame $frame', <String>['borland_frame $frame']);
    notifyListeners();
  }

  /// Maps a native frame to the editor: [StackFrame.openPath] is the debugged
  /// tab when the frame is the compiled file (a temp copy for untitled buffers),
  /// otherwise null and the frame is inert.
  @protected
  StackFrame nativeFrame(StackFrame frame, [int? nativeIndex]) {
    final openPath = openPathForFrame(frame.filePath);
    return StackFrame(
      name: frame.name,
      filePath: openPath ?? frame.filePath,
      line: frame.line,
      column: frame.column,
      openPath: openPath,
      nativeIndex: nativeIndex,
    );
  }

  @protected
  String? openPathForFrame(String framePath) {
    final compiled = _compiledSource;
    final source = _sourcePath;
    if (compiled == null || source == null || framePath.isEmpty) return null;
    if (framePath == compiled || _sameFile(framePath, compiled)) return source;
    return null;
  }

  /// Same base name and the same file on disk (macOS reports `/private/var`
  /// for the `/var` temp directory).
  static bool _sameFile(String a, String b) =>
      _basename(a) == _basename(b) && _resolvedPath(a) == _resolvedPath(b);

  static String _resolvedPath(String path) {
    try {
      return File(path).resolveSymbolicLinksSync();
    } on FileSystemException {
      return path;
    }
  }

  @override
  Future<void> continueExecution() async {
    _resumeWith('continue');
  }

  @override
  Future<void> stepOver() async {
    _resumeWith('next');
  }

  @override
  Future<void> stepInto() async {
    _resumeWith('step');
  }

  @override
  Future<void> stepOut() async {
    _resumeWith('finish');
  }

  void _resumeWith(String command) {
    // Only meaningful while paused; queuing a command while lldb is already
    // running would fire it at the *next* unrelated stop.
    if (state != DebugState.paused || _lldb == null) return;
    // lldb acts on the *selected* frame (`thread step-out` finishes it), so a
    // step from another frame first selects frame 0 again, in the same unit.
    final commands = <String>[
      if (_selectedNativeFrame != 0) 'borland_frame 0',
      command,
    ];
    selectedFrameIndex = 0;
    // Jumps the queue so a pending breakpoint resync cannot delay a Continue,
    // and is never retried: sending `continue` twice would skip a stop.
    enqueueLldbUnit(command, commands, userAction: true, retryOnTimeout: false);
    _steppingFromUser = command != 'continue';
    state = DebugState.running;
    currentPausedLine = null;
    notifyListeners();
  }

  /// Writes [data] verbatim. Only the kill path uses this: everything else must
  /// go through [enqueueLldbUnit] so it cannot land in the middle of lldb's
  /// output.
  void _rawWrite(String data) {
    final process = _lldb;
    if (process == null) return;
    try {
      process.stdin.write(data);
    } catch (e) {
      debugPrint('[CDebugger] Failed to send "$data": $e');
    }
  }

  /// Queues [commands] as one unit of work (see [LldbUnit] and
  /// [LldbCommandQueue]).
  @protected
  void enqueueLldbUnit(
    String label,
    List<String> commands, {
    bool userAction = false,
    bool retryOnTimeout = true,
  }) {
    if (_lldb == null || commands.isEmpty || _lldbQueue.isClosed) return;
    unawaited(
      _lldbQueue.enqueue(
        LldbUnit(
          label,
          commands,
          userAction: userAction,
          retryOnTimeout: retryOnTimeout,
        ),
      ),
    );
  }

  /// Feeds a raw stdout chunk through the protocol state machine.
  ///
  /// Runs **before** `LineSplitter`, because the acknowledgement knowledge
  /// lives in the line boundaries, and it strips the marker so it can never
  /// reach the Console.
  String _handleRawChunk(String chunk) => _lldbQueue.handleStdoutChunk(chunk);

  /// The commands that make the gutter breakpoints match [breakpoints].
  ///
  /// Deletes the ids this debugger owns (except the implicit `main` one) before
  /// installing them, so a retry can never leave duplicates behind.
  List<String> _resyncCommands() {
    if (_lldb == null) return const <String>[];
    return _buildResyncCommands();
  }

  /// The resync commands without the "lldb is running" guard, so the
  /// command text can be checked without a process.
  @visibleForTesting
  List<String> resyncCommandsForTesting() => _buildResyncCommands();

  List<String> _buildResyncCommands() {
    final commands = <String>[];
    final entryId = _entryBreakpointId;
    for (final id in _lldbBreakpointIds) {
      if (id == entryId) continue;
      commands.add('breakpoint delete $id');
    }
    _lldbBreakpointIds.clear();

    final source = _compiledSource;
    if (source == null) return commands;
    for (final line in _linesFor(source)) {
      final condition = supportsBreakpointConditions
          ? _conditionForLine(source, line)
          : null;
      if (condition == null) {
        commands.add(
          'breakpoint set --file "${_basename(source)}" --line $line',
        );
      } else if (conditionRefusal(condition, watchLanguage) == null) {
        commands.add(
          'breakpoint set --file "${_basename(source)}" --line $line'
          ' --condition ${quoteLldbCondition(condition)}',
        );
      }
      // A refused condition is not installed: the line is left without a
      // breakpoint, and [onBreakpointConditionChanged] says why once.
    }
    return commands;
  }

  /// The condition of the gutter breakpoint on [line] of [source], or null.
  String? _conditionForLine(String source, int line) {
    final path = _sourcePath;
    for (final bp in breakpoints) {
      if (bp.line != line) continue;
      if (path != null && !pathsMatch(bp.filePath, path)) continue;
      if (bp.condition != null) return bp.condition;
    }
    return null;
  }

  void _resyncBreakpoints() {
    enqueueLldbUnit('breakpoints', _resyncCommands());
  }

  @override
  void onBreakpointConditionChanged(Breakpoint bp) {
    final condition = bp.condition;
    if (condition != null && supportsBreakpointConditions) {
      final refusal = conditionRefusal(condition, watchLanguage);
      if (refusal != null) {
        emitOutput(
          '[$debuggerLabel debugger: condition "$condition" was not set: '
          '$refusal]',
        );
      }
    }
    resyncBreakpoints();
  }

  /// lldb prints a stop with "error evaluating condition of breakpoint N.M"
  /// followed by the quoted expression, and on the next line the reason. The pair is turned
  /// into one Console line. The program stays paused as for any stop.
  static final RegExp _conditionStopLine = RegExp(
    r'error: stopped due to an error evaluating condition of breakpoint '
    r'[\d.]+: "(.*)"$',
  );
  static final RegExp _conditionReasonLine = RegExp(
    r'^error: <user expression \d+>:\d+:\d+: (.*)$',
  );

  String? _pendingConditionError;

  void _noteConditionLine(String line) {
    final trimmed = line.trim();
    final stop = _conditionStopLine.firstMatch(trimmed);
    if (stop != null) {
      _pendingConditionError = stop.group(1);
      return;
    }
    final pending = _pendingConditionError;
    if (pending == null) return;
    final reason = _conditionReasonLine.firstMatch(trimmed);
    if (reason != null) {
      _pendingConditionError = null;
      emitOutput(
        '[$debuggerLabel debugger: condition "$pending" could not be '
        'evaluated: ${reason.group(1)}]',
      );
    }
  }

  @override
  void setBreakpoint(String filePath, int line) {
    super.setBreakpoint(filePath, line);
    resyncBreakpoints();
  }

  @override
  void removeBreakpoint(String filePath, int line) {
    super.removeBreakpoint(filePath, line);
    resyncBreakpoints();
  }

  @override
  void clearBreakpoints() {
    super.clearBreakpoints();
    resyncBreakpoints();
  }

  @override
  void clearBreakpointsForFile(String filePath) {
    super.clearBreakpointsForFile(filePath);
    resyncBreakpoints();
  }

  List<int> _linesFor(String source) {
    final path = _sourcePath;
    final lines =
        breakpoints
            .where((bp) => path == null || pathsMatch(bp.filePath, path))
            .map((bp) => bp.line)
            .toSet()
            .toList()
          ..sort();
    return lines;
  }

  @protected
  Future<void> handleInferiorExit(int exitCode) async {
    if (exitHandled) return;
    exitHandled = true;
    emitOutput('[$debuggerLabel program exited with code $exitCode]');
    await _finalize();
  }

  void _watchExit(Process process) {
    unawaited(
      process.exitCode.then((int code) async {
        if (_disposed || _lldb != process) return;
        emitOutput('[lldb session ended (exit code $code)]');
        await _finalize();
      }),
    );
  }

  @override
  Future<void> stopDebugging() async {
    final wasActive = state != DebugState.inactive;
    // The exit status of the kill below is not a result of the program.
    exitHandled = true;
    await _finalize();
    if (wasActive) {
      emitOutput('[$debuggerLabel debugging stopped]');
    }
  }

  Future<void> _finalize() async {
    // Stop owns the kill sequence: whatever was queued is dropped immediately,
    // so a Stop never waits for a command that is stuck behind the gate.
    _lldbQueue.close();

    final process = _lldb;
    _lldb = null;
    final inferior = _lldbQueue.inferiorPid;
    _lldbQueue.inferiorPid = null;

    if (process != null) {
      // Ask lldb to take the inferior down *first*: SIGKILLing lldb alone leaves
      // `borland_*_exec` running forever.
      try {
        process.stdin.write('process kill\nquit\n');
      } catch (e) {
        debugPrint('[CDebugger] Failed to send the kill sequence: $e');
      }
      final exited = await process.exitCode.timeout(
        _lldbExitGrace,
        onTimeout: () => -1,
      );
      if (exited == -1) {
        process.kill(ProcessSignal.sigkill);
      }
      // Belt and braces: if lldb is gone but the program is not, kill it by pid.
      if (inferior != null) {
        try {
          Process.killPid(inferior, ProcessSignal.sigkill);
        } catch (_) {
          // Already gone - the normal case.
        }
      }
    }

    await _stdoutSubscription?.cancel();
    await _stderrSubscription?.cancel();
    _stdoutSubscription = null;
    _stderrSubscription = null;

    final fifo = _stdinFifo;
    _stdinFifo = null;
    if (fifo != null) {
      try {
        await fifo.close();
      } on FileSystemException catch (e) {
        debugPrint('[CDebugger] Failed to close the stdin FIFO: $e');
      }
    }

    await _cleanupTemp();

    state = DebugState.inactive;
    currentPausedLine = null;
    variables.clear();
    callStack.clear();
    selectedFrameIndex = 0;
    _entryBreakpointId = null;
    _awaitingEntryBreakpointId = false;
    // Drop the ids of the session that just ended: they belong to an lldb
    // process that is gone, so a later `breakpoint delete <id>` on a fresh
    // session only produces "No breakpoints exist to be deleted".
    _lldbBreakpointIds.clear();
    // The watch values belong to the stop that just ended: blank them, never
    // leave the last stop's numbers in the Watch panel.
    _watchEngineReady = false;
    clearWatchResults();
    // The Bytes view memory belongs to the stop that just ended too.
    clearBytes();
    if (!_disposed) notifyListeners();
  }

  /// The write end of the program's stdin FIFO, while a session runs.
  RandomAccessFile? _stdinFifo;

  /// Creates the FIFO the program reads as stdin and keeps a write end open.
  ///
  /// Opened read/write (`FileMode.write`), so the open never blocks waiting
  /// for a reader, and the program sees no EOF while the session is alive.
  /// Not `FileMode.append`: it seeks to the end, and a FIFO cannot seek
  /// (`Illegal seek`, caught by `debug_animator_real_test`).
  /// Returns null (and the old shared-pipe behaviour) when `mkfifo` fails.
  Future<String?> _openStdinFifo() async {
    try {
      final dir = await _newTempDirectory('borland_c_stdin_');
      final path = '${dir.path}${Platform.pathSeparator}stdin';
      final result = await Process.run('mkfifo', <String>[path]);
      if (result.exitCode != 0) {
        emitOutput('[Program input unavailable: mkfifo failed]');
        return null;
      }
      _stdinFifo = await File(path).open(mode: FileMode.write);
      return path;
    } on Exception catch (e) {
      emitOutput('[Program input unavailable: $e]');
      return null;
    }
  }

  @override
  bool get acceptsProgramInput =>
      _stdinFifo != null &&
      (state == DebugState.running || state == DebugState.paused);

  @override
  bool sendProgramInput(String line) {
    final fifo = _stdinFifo;
    if (fifo == null) return false;
    try {
      fifo.writeStringSync('$line\n');
      emitOutput('> $line');
      return true;
    } on FileSystemException catch (e) {
      emitOutput('[Could not send input to the program: ${e.message}]');
      return false;
    }
  }

  Future<Directory> _newTempDirectory(String prefix) async {
    final dir = await Directory.systemTemp.createTemp(prefix);
    _tempDirectories.add(dir.path);
    return dir;
  }

  Future<void> _cleanupTemp() async {
    final directories = List<String>.from(_tempDirectories);
    _tempDirectories.clear();
    for (final path in directories) {
      try {
        final dir = Directory(path);
        if (await dir.exists()) await dir.delete(recursive: true);
      } catch (e) {
        debugPrint('[CDebugger] Failed to clean temp dir $path: $e');
      }
    }
  }

  /// Lines lldb prints around every stop; hidden in an animated session so the
  /// Console reads like Run's.
  static final List<RegExp> _lldbChatter = <RegExp>[
    RegExp(r'^Current executable set'),
    RegExp(r'^Stop hook #'),
    RegExp(r'^Breakpoint \d+:'),
    RegExp(r'^Process \d+ (launched|resuming|exited)'),
    RegExp(r'^error: Process must be launched'),
    // A stop on a signal or memory fault stays: it is why Animate ended.
    RegExp(r'^\[Paused at (?!.*\([56]\)\]$)'),
    RegExp(r'^-> \d+'),
    RegExp(r'^\S+`\S+:$'), // dyld`start:
    RegExp(r'^\s*(->)?\s+0x[0-9a-fA-F]+ <\+\d+>:'), // disassembly
    RegExp(r'^\[lldb session ended'),
    RegExp(r'^\[(C|C\+\+) debugging stopped\]$'),
  ];

  @override
  @protected
  String? quietLine(String line) {
    final language = isCpp ? 'C++' : 'C';
    final compiler = isCpp ? 'clang++' : 'clang';
    if (line.startsWith('[Compiling with ')) {
      return '[Compiling $language code with $compiler...]';
    }
    if (line.startsWith('[Debugging ')) {
      return '[Running $language executable...]';
    }
    final exited = RegExp(r'^\[(C|C\+\+) program exited with code (-?\d+)\]$')
        .firstMatch(line);
    if (exited != null) {
      return '\n[Process exited with code: ${exited.group(2)}]';
    }
    for (final pattern in _lldbChatter) {
      if (pattern.hasMatch(line)) return null;
    }
    return line;
  }

  void _emitBlock(String block) {
    for (final line in const LineSplitter().convert(block)) {
      if (line.trim().isNotEmpty) emitOutput(line);
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_finalize());
    super.dispose();
  }

  @protected
  static bool pathsMatch(String a, String b) =>
      a == b || a.endsWith(b) || b.endsWith(a);

  static String _basename(String path) {
    final normalized = path.replaceAll(r'\', '/');
    final index = normalized.lastIndexOf('/');
    return index == -1 ? normalized : normalized.substring(index + 1);
  }
}

/// The lldb helper script the debugger writes before starting a session.
///
/// It defines the `borland_snapshot` command that a target stop-hook runs after
/// every stop, printing one `@@BORLAND_SNAP <json>` line the Dart side decodes.
const String _lldbHelperSource = r'''import json
import os
import resource
import sys

import lldb

# Depth and function of the previous stop: when the depth shrinks after a step,
# the function we just left has returned and its value is still in the return
# register (lldb only reports it for step-out/finish, not for step-in).
_previous = {"depth": 0, "function": None}

_MAX_CHILDREN = 16
_SIGNED = (
    lldb.eBasicTypeSignedChar,
    lldb.eBasicTypeChar,
    lldb.eBasicTypeShort,
    lldb.eBasicTypeInt,
    lldb.eBasicTypeLong,
    lldb.eBasicTypeLongLong,
)
# Signedness of the integer basic types, plus bool and the character types
# when the lldb build knows them. An enum resolves to its underlying type.
_INTEGER_SIGNED = {
    lldb.eBasicTypeChar: True,
    lldb.eBasicTypeSignedChar: True,
    lldb.eBasicTypeUnsignedChar: False,
    lldb.eBasicTypeShort: True,
    lldb.eBasicTypeUnsignedShort: False,
    lldb.eBasicTypeInt: True,
    lldb.eBasicTypeUnsignedInt: False,
    lldb.eBasicTypeLong: True,
    lldb.eBasicTypeUnsignedLong: False,
    lldb.eBasicTypeLongLong: True,
    lldb.eBasicTypeUnsignedLongLong: False,
    lldb.eBasicTypeBool: False,
}
for _name, _is_signed in (
    ("eBasicTypeSignedWChar", True),
    ("eBasicTypeUnsignedWChar", False),
    ("eBasicTypeWChar", True),
    ("eBasicTypeChar8", False),
    ("eBasicTypeChar16", False),
    ("eBasicTypeChar32", False),
):
    _basic = getattr(lldb, _name, None)
    if _basic is not None:
        _INTEGER_SIGNED[_basic] = _is_signed


def _location(entity):
    entry = entity.GetLineEntry()
    return {
        "file": entry.GetFileSpec().GetFilename(),
        "line": entry.GetLine(),
    }


def _format_pointer(value, summary):
    # A char* shows its text next to the address; NULL stays NULL and every
    # other pointer shows only the address, without leading zeros. A pointer
    # lldb could not read (GetValue() is None) keeps the old fallback.
    text = value.GetValue()
    if text is None:
        return summary or ""
    try:
        address = value.GetValueAsUnsigned()
        if address == 0:
            return "NULL"
        if summary and summary.startswith('"'):
            return "%s (0x%x)" % (summary, address)
        return "0x%x" % address
    except Exception:
        return text or summary or ""


def _format(value, depth=0):
    # Structs and arrays have no value of their own, only children: show them
    # as {x = 1, y = 2} / {10, 20, 30}. Pointers show their address (or the
    # string a char* points at) instead of being followed.
    summary = value.GetSummary()
    count = value.GetNumChildren()
    if value.GetType().IsPointerType():
        return _format_pointer(value, summary)
    if count == 0 or depth > 2:
        return value.GetValue() or summary or ""
    if summary:
        return summary
    is_array = value.GetType().IsArrayType()
    parts = []
    for index in range(min(count, _MAX_CHILDREN)):
        child = value.GetChildAtIndex(index)
        text = _format(child, depth + 1)
        parts.append(text if is_array else "%s = %s" % (child.GetName(), text))
    if count > _MAX_CHILDREN:
        parts.append("...")
    return "{" + ", ".join(parts) + "}"


def _raw_fields(value):
    # Integer, char, bool, enum and pointer values get an exact decimal string
    # (pointers: unsigned address) plus their byte size and signedness. Floats,
    # aggregates, optimized-out and unreadable values get none. Never raises, so
    # a wild pointer cannot break the snapshot.
    try:
        if value.GetValue() is None:
            return {}
        kind = value.GetType().GetCanonicalType()
        if kind.IsPointerType():
            signed = False
        elif kind.GetTypeClass() == lldb.eTypeClassEnumeration:
            # An enum's value is read as its underlying integer type.
            underlying = kind.GetEnumerationIntegerType().GetCanonicalType()
            signed = _INTEGER_SIGNED.get(underlying.GetBasicType(), False)
        else:
            signed = _INTEGER_SIGNED.get(kind.GetBasicType())
            if signed is None:
                return {}
        size = kind.GetByteSize()
        if size <= 0 or size > 8:
            return {}
        error = lldb.SBError()
        number = value.GetValueAsUnsigned(error, 0)
        if error.Fail():
            return {}
        bits = size * 8
        number &= (1 << bits) - 1
        if signed and number >= (1 << (bits - 1)):
            number -= 1 << bits
        return {"raw": str(number), "size": size, "signed": signed}
    except Exception:
        return {}


def _plain_name(name):
    return (name or "").split("(")[0]


def _returned(target, thread, frame, depth):
    # Only right after a finished step; a breakpoint hit in the caller leaves
    # garbage in the register.
    previous = _previous["function"]
    if (
        previous is None
        or depth >= _previous["depth"]
        or thread.GetStopReason() != lldb.eStopReasonPlanComplete
    ):
        return None
    contexts = target.FindFunctions(_plain_name(previous))
    if contexts.GetSize() == 0:
        return None
    function = contexts.GetContextAtIndex(0).GetFunction()
    if not function.IsValid():
        return None
    kind = function.GetType().GetFunctionReturnType()
    if not kind.IsValid():
        return None
    arm = "arm64" in target.GetTriple() or "aarch64" in target.GetTriple()
    basic = kind.GetCanonicalType().GetBasicType()
    size = kind.GetByteSize()
    text = None
    if kind.IsPointerType():
        reg = frame.FindRegister("x0" if arm else "rax")
        text = "0x%x" % reg.GetValueAsUnsigned() if reg.IsValid() else None
    elif basic == lldb.eBasicTypeBool:
        reg = frame.FindRegister("x0" if arm else "rax")
        if reg.IsValid():
            text = "true" if reg.GetValueAsUnsigned() & 1 else "false"
    elif basic in (lldb.eBasicTypeFloat, lldb.eBasicTypeDouble) and arm:
        reg = frame.FindRegister("s0" if basic == lldb.eBasicTypeFloat else "d0")
        text = reg.GetValue() if reg.IsValid() else None
    elif basic != lldb.eBasicTypeInvalid and basic != lldb.eBasicTypeVoid and size:
        reg = frame.FindRegister("x0" if arm else "rax")
        if reg.IsValid():
            bits = size * 8
            number = reg.GetValueAsUnsigned() & ((1 << bits) - 1)
            if basic in _SIGNED and number >= (1 << (bits - 1)):
                number -= 1 << bits
            text = str(number)
    if text is None:
        return None
    return {"function": _plain_name(previous), "value": text}


# The watch expressions last sent by the IDE through `borland_watch`.
_watches = []
_WATCH_TIMEOUT_US = 200000


def _short_error(text):
    # lldb reports `error: <text>` followed by notes (the ISO C++ note, for one).
    # Only the first error line is shown, without its `error:` prefix.
    lines = (text or "").splitlines()
    for line in lines:
        at = line.find("error:")
        if at != -1:
            return line[at + len("error:"):].strip()
    for line in lines:
        if line.strip():
            return line.strip()
    return "not available"


def _expression_options():
    # No JIT, no breakpoints, no persistent $-variables, a short timeout and
    # unwinding on error: a watch or a Bytes address must never run code or
    # stop the program.
    options = lldb.SBExpressionOptions()
    options.SetAllowJIT(False)
    options.SetIgnoreBreakpoints(True)
    options.SetSuppressPersistentResult(True)
    options.SetTimeoutInMicroSeconds(_WATCH_TIMEOUT_US)
    options.SetUnwindOnError(True)
    return options


def _evaluate_watch(frame, expression):
    try:
        value = frame.EvaluateExpression(expression, _expression_options())
        error = value.GetError()
        if error.Fail() or not value.IsValid():
            return {"expr": expression, "error": _short_error(error.GetCString())}
        entry = {
            "expr": expression,
            "value": _format(value),
            "type": value.GetTypeName() or "",
        }
        entry.update(_raw_fields(value))
        return entry
    except Exception as exc:
        return {"expr": expression, "error": str(exc) or "not available"}


def _watch_results(frame):
    return [_evaluate_watch(frame, expression) for expression in _watches]


def borland_watch(debugger, command, result, internal_dict):
    # `borland_watch <hex>`: the hex is the UTF-8 JSON array of expressions, so
    # quotes and spaces never reach the lldb command line.
    global _watches
    try:
        decoded = json.loads(bytes.fromhex(command.strip()).decode("utf-8") or "[]")
        _watches = [item for item in decoded if isinstance(item, str)]
    except (ValueError, TypeError):
        _watches = []
    target = debugger.GetSelectedTarget()
    process = target.GetProcess() if target else None
    if process is None or process.GetState() != lldb.eStateStopped:
        return
    thread = process.GetSelectedThread()
    frame = thread.GetSelectedFrame() if thread is not None else None
    if frame is None:
        return
    payload = {"watches": _watch_results(frame)}
    sys.stdout.write("@@BORLAND_WATCH " + json.dumps(payload) + "\n")
    sys.stdout.flush()


# The Bytes request last sent by the IDE through `borland_bytes`: the expression
# and its byte offset, or None when the Bytes view is empty.
_bytes_request = None
_BYTES_COUNT = 64
_PAGE_SIZE = resource.getpagesize()
_ADDRESS_LIMIT = 1 << 64
_REGISTER_VALUE_TYPES = tuple(
    getattr(lldb, _name)
    for _name in ("eValueTypeRegister", "eValueTypeRegisterSet")
    if hasattr(lldb, _name)
)


class _BytesError(Exception):
    pass


def _is_integer(value):
    kind = value.GetType().GetCanonicalType()
    if kind.GetTypeClass() == lldb.eTypeClassEnumeration:
        return True
    return kind.GetBasicType() in _INTEGER_SIGNED


def _address_of(frame, expression):
    # The address the expression names, before the Bytes offset is added:
    # a pointer gives its value, an object (variable, array, struct, member,
    # *p) gives its own address, and a plain integer gives itself.
    value = frame.EvaluateExpression(expression, _expression_options())
    error = value.GetError()
    if error.Fail() or not value.IsValid():
        raise _BytesError(_short_error(error.GetCString()))
    if value.GetType().GetCanonicalType().IsPointerType():
        return value.GetValueAsUnsigned()
    load = value.GetLoadAddress()
    if load != lldb.LLDB_INVALID_ADDRESS:
        return load
    if value.GetValueType() in _REGISTER_VALUE_TYPES:
        raise _BytesError(
            "'%s' is kept in a CPU register and has no memory address" % expression
        )
    if _is_integer(value):
        number_error = lldb.SBError()
        number = value.GetValueAsSigned(number_error)
        if number_error.Fail():
            raise _BytesError(_short_error(number_error.GetCString()))
        return number
    raise _BytesError("'%s' does not name a memory address" % expression)


def _read_run(process, address, size):
    # The readable bytes of [address, address + size): all of them, or the
    # readable prefix. A failed run is halved, so the prefix is found quickly.
    error = lldb.SBError()
    data = process.ReadMemory(address, size, error)
    if error.Success() and data is not None and len(data) == size:
        return bytes(data)
    if size == 1:
        return b""
    half = size // 2
    first = _read_run(process, address, half)
    if len(first) < half:
        return first
    return first + _read_run(process, address + half, size - half)


def _read_readable(process, address, size):
    # Reads up to `size` bytes one memory page at a time and stops at the first
    # unreadable page, so the result is always a readable prefix.
    data = b""
    cursor = address
    end = address + size
    while cursor < end:
        stop = min(end, (cursor // _PAGE_SIZE + 1) * _PAGE_SIZE)
        run = _read_run(process, cursor, stop - cursor)
        data += run
        if len(run) < stop - cursor:
            break
        cursor = stop
    return data


def _read_failure(process, address):
    # lldb's own reason for an unreadable address, from a one-byte read.
    error = lldb.SBError()
    process.ReadMemory(address, 1, error)
    if error.Fail():
        return _short_error(error.GetCString())
    return "cannot read memory at this address"


def _bytes_entry(frame, request):
    # One Bytes result: {"expr", "offset", "address", "data"} or {"expr",
    # "offset", "error"}. Never raises, so a bad expression cannot break a stop.
    expression = request["expr"]
    offset = request["offset"]
    try:
        address = _address_of(frame, expression) + offset
        if address <= 0:
            raise _BytesError("address is 0 or negative")
        if address >= _ADDRESS_LIMIT:
            raise _BytesError("address is out of range")
        process = frame.GetThread().GetProcess()
        data = _read_readable(process, address, _BYTES_COUNT)
        if not data:
            raise _BytesError(_read_failure(process, address))
        return {
            "expr": expression,
            "offset": offset,
            "address": str(address),
            "data": data.hex(),
        }
    except _BytesError as exc:
        return {"expr": expression, "offset": offset, "error": str(exc)}
    except Exception as exc:
        return {
            "expr": expression,
            "offset": offset,
            "error": str(exc) or "not available",
        }


def borland_bytes(debugger, command, result, internal_dict):
    # `borland_bytes <hex>`: the hex is the UTF-8 JSON {"expr", "offset"}, so
    # quotes and spaces never reach the lldb command line. An empty expression
    # stores nothing and prints nothing.
    global _bytes_request
    _bytes_request = None
    try:
        decoded = json.loads(bytes.fromhex(command.strip()).decode("utf-8") or "{}")
    except (ValueError, TypeError):
        return
    if not isinstance(decoded, dict):
        return
    expression = decoded.get("expr")
    offset = decoded.get("offset", 0)
    if not isinstance(expression, str) or not expression.strip():
        return
    if not isinstance(offset, int) or isinstance(offset, bool):
        offset = 0
    _bytes_request = {"expr": expression.strip(), "offset": offset}
    target = debugger.GetSelectedTarget()
    process = target.GetProcess() if target else None
    if process is None or process.GetState() != lldb.eStateStopped:
        return
    thread = process.GetSelectedThread()
    frame = thread.GetSelectedFrame() if thread is not None else None
    if frame is None:
        return
    payload = {"bytes": _bytes_entry(frame, _bytes_request)}
    sys.stdout.write("@@BORLAND_BYTES " + json.dumps(payload) + "\n")
    sys.stdout.flush()


def _full_path(spec):
    # The directory and name lldb recorded for a line, for the IDE to match.
    return os.path.join(spec.GetDirectory() or "", spec.GetFilename() or "")


def _variable_entries(frame):
    # The locals of one frame, as the Variables panel shows them.
    variables = []
    if frame is None:
        return variables
    current_line = frame.GetLineEntry().GetLine()
    for var in frame.GetVariables(True, True, False, True):
        name = var.GetName()
        if not name or name.startswith("__"):
            continue
        # C reserves every local's stack slot at function entry, so a local
        # declared on (or below) the line about to run holds stack garbage
        # (h = 4294967297). Report it as not set instead of a fake number.
        declared = var.GetDeclaration().GetLine()
        entry = {
            "name": name,
            "value": "",
            "type": var.GetTypeName() or "",
        }
        if declared and current_line and declared >= current_line:
            entry["value"] = "(not set yet)"
        else:
            entry["value"] = _format(var)
            entry.update(_raw_fields(var))
        variables.append(entry)
    return variables


def borland_frame(debugger, command, result, internal_dict):
    # `borland_frame <index>`: selects that frame of the paused thread and prints
    # its locals, watches and Bytes. Only the selection changes: the stop-hook
    # still reads frame 0 at the next real stop, and the return register and
    # `_previous` are left alone.
    try:
        index = int(command.strip())
    except ValueError:
        return
    target = debugger.GetSelectedTarget()
    process = target.GetProcess() if target else None
    if process is None or process.GetState() != lldb.eStateStopped:
        return
    thread = process.GetSelectedThread()
    if thread is None or index < 0 or index >= thread.GetNumFrames():
        return
    thread.SetSelectedFrame(index)
    frame = thread.GetSelectedFrame()
    if frame is None:
        return
    payload = {
        "index": index,
        "vars": _variable_entries(frame),
        "watches": _watch_results(frame),
    }
    if _bytes_request is not None:
        payload["bytes"] = _bytes_entry(frame, _bytes_request)
    sys.stdout.write("@@BORLAND_FRAME " + json.dumps(payload) + "\n")
    sys.stdout.flush()


def borland_snapshot(debugger, command, result, internal_dict):
    target = debugger.GetSelectedTarget()
    process = target.GetProcess() if target else None
    if process is None:
        return
    thread = process.GetSelectedThread()
    if thread is None:
        return
    frame = thread.GetSelectedFrame()

    variables = _variable_entries(frame)

    stack = []
    for index in range(thread.GetNumFrames()):
        item = thread.GetFrameAtIndex(index)
        entry = item.GetLineEntry()
        stack.append({
            "name": item.GetFunctionName() or "<unknown>",
            "file": entry.GetFileSpec().GetFilename(),
            "path": _full_path(entry.GetFileSpec()),
            "line": entry.GetLine(),
        })

    location = _location(frame) if frame is not None else {"file": "", "line": 0}
    depth = thread.GetNumFrames()
    returned = None
    watches = []
    bytes_entry = None
    if frame is not None:
        try:
            returned = _returned(target, thread, frame, depth)
        except Exception:
            returned = None
        _previous["depth"] = depth
        _previous["function"] = frame.GetFunctionName()
        # Evaluated after the return register was read (see `_returned`).
        watches = _watch_results(frame)
        if _bytes_request is not None:
            bytes_entry = _bytes_entry(frame, _bytes_request)
    payload = {
        "file": location["file"],
        "line": location["line"],
        "reason": str(thread.GetStopReason()),
        "vars": variables,
        "stack": stack,
        "watches": watches,
    }
    if bytes_entry is not None:
        payload["bytes"] = bytes_entry
    if returned is not None:
        payload["returned"] = returned
    sys.stdout.write("@@BORLAND_SNAP " + json.dumps(payload) + "\n")
    sys.stdout.flush()
''';
