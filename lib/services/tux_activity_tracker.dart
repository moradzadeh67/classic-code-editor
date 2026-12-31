import 'dart:async';
import 'dart:math';

import '../models/tux_state.dart';
import 'tux_status_service.dart';

/// Turns real editor events into Tux states.
///
/// The shell forwards four kinds of events and nothing else; every rule about
/// *which* state they mean lives here. **Only a Run or a debug session decides
/// a result**: while the user is still writing, an unfinished line is not an
/// error yet.
///
/// * **Console output** ([attachRunnerOutput]) - the banners and compiler or
///   interpreter messages of `LanguageRunnerService` and the debuggers:
///   * C / C++: a failed build is [TuxState.syntaxError] when clang reports a
///     parse error, else [TuxState.compileError]. A program that ends with 0
///     is [TuxState.success], or [TuxState.warning] when the build printed
///     warnings, or [TuxState.runtimeCrash] when UBSan reported an error;
///   * Dart: exit code 254 means it did not compile (syntax or compile error,
///     from the compiler's message). A clean run is a warning when the
///     Diagnostics panel lists warnings ([reportDiagnostics]);
///   * Python: `SyntaxError`, `IndentationError` and `TabError` are syntax
///     errors, every other failure a crash;
///   * any other exit code, or a debug stop on a signal or memory fault, is
///     [TuxState.runtimeCrash];
///   * Stop is [TuxState.idle]; it is not a crash;
///   * ARM64 runs are ignored: the monitor is not shown for assembly.
/// * **Busy** ([reportBusy]) - a program is running or being debugged: the
///   idle timer is off until it ends.
/// * **Typing** ([reportTyping]) - restarts the [idleTimeout]; when it fires
///   the state becomes [TuxState.warning] with one of
///   [TuxState.idleTimeoutMessages]. Typing again goes back to
///   [TuxState.idle] from any other state: the user is working on it.
/// * **Waking up** - when the idle-timeout warning has lasted more than
///   [longIdle], the first keystroke shows [TuxState.idle] with one of
///   [TuxState.wakeUpMessages] for [wakeUpDuration], then a normal idle
///   message.
class TuxActivityTracker {
  /// Creates a tracker that drives [status].
  ///
  /// The idle timer starts right away, so a user who never types also gets
  /// the timeout. Tests pass a fake [now] and a seeded [random].
  TuxActivityTracker({
    required this.status,
    this.idleTimeout = const Duration(seconds: 60),
    this.longIdle = const Duration(minutes: 5),
    this.wakeUpDuration = const Duration(seconds: 5),
    DateTime Function()? now,
    Random? random,
  }) : _now = now ?? DateTime.now,
       _random = random ?? Random() {
    _restartIdleTimer();
  }

  /// Where the resulting states go.
  final TuxStatusService status;

  /// How long without typing before Tux gets bored.
  final Duration idleTimeout;

  /// How long the idle-timeout warning must have lasted (counted from the
  /// moment it appeared) for the next keystroke to get a wake-up message.
  final Duration longIdle;

  /// How long a wake-up message stays before a normal idle message.
  final Duration wakeUpDuration;

  final DateTime Function() _now;
  final Random _random;

  /// The end of a run (`Process exited`) or of a debug session.
  static final RegExp _exitLine = RegExp(
    r'^\[(?:Process exited with code:|(?:C|C\+\+) program exited with code|'
    r'(?:Dart|Python) debugging session ended \(exit code) (-?\d+)\)?\]',
  );

  static final RegExp _debugStopped = RegExp(
    r'^\[(?:C|C\+\+|Dart|Python) debugging stopped\]',
  );

  /// lldb stop reasons 5 (signal) and 6 (memory or other exception).
  static final RegExp _debugCrash = RegExp(r'^\[Paused at .*:\d+ \([56]\)\]');

  static final RegExp _clangSyntax = RegExp(
    r'error: (?:expected |extraneous |missing terminating|unterminated )',
  );
  static final RegExp _clangWarning = RegExp(r'\bwarning: ');
  static final RegExp _dartSyntax = RegExp(
    r"Error: (?:Expected |Can't find '|String starting with|Unterminated|"
    r'Unexpected token)',
  );
  static final RegExp _pythonSyntax = RegExp(
    r'^(?:SyntaxError|IndentationError|TabError):',
    multiLine: true,
  );

  /// An UBSan report in a checked run, which still ends with exit code 0.
  static final RegExp _ubsanError = RegExp(
    r'main\.c(?:pp)?:\d+:\d+: runtime error: ',
  );

  /// `dart run` exit code for a program that failed to compile.
  static const int dartCompileErrorExitCode = 254;

  /// Most output kept to classify one run; the end of it matters most.
  static const int _outputLimit = 100000;

  StreamSubscription<String>? _runnerSubscription;
  Timer? _idleTimer;
  Timer? _wakeUpTimer;

  /// When the current idle-timeout warning appeared.
  DateTime? _idleWarningSince;

  _RunKind _run = _RunKind.ignored;
  bool _debugRun = false;
  bool _stoppedByUser = false;
  bool _busy = false;

  /// Compiler or program output since the last banner.
  String _output = '';

  /// Whether the build of the current C / C++ run printed warnings.
  bool _buildWarnings = false;

  /// Whether the current [TuxState.warning] came from the idle timer.
  bool _idleWarning = false;

  /// Warning count of the active document, as the Diagnostics panel shows it.
  int _warnings = 0;

  /// Listens to the runner's Console stream. Replaces any earlier stream.
  void attachRunnerOutput(Stream<String> output) {
    unawaited(_runnerSubscription?.cancel());
    _runnerSubscription = output.listen(_onRunnerOutput);
  }

  void _onRunnerOutput(String chunk) {
    final line = chunk.trimLeft();
    if (_readStartBanner(line)) return;
    if (_run == _RunKind.ignored) return;

    if (line.startsWith('[Process stopped by user]')) {
      _stoppedByUser = true;
      _finish(TuxState.idle);
      return;
    }
    if (_debugStopped.hasMatch(line)) {
      _finish(TuxState.idle);
      return;
    }
    if (line.startsWith('[Compilation failed with code')) {
      _finish(
        _clangSyntax.hasMatch(_output)
            ? TuxState.syntaxError
            : TuxState.compileError,
      );
      return;
    }
    if (_debugCrash.hasMatch(line)) {
      _finish(TuxState.runtimeCrash);
      return;
    }

    final exit = _exitLine.firstMatch(line);
    if (exit != null) {
      if (_stoppedByUser) {
        // The exit code of the kill Stop just sent.
        _stoppedByUser = false;
        return;
      }
      _finish(_resultOf(int.parse(exit.group(1)!)));
      return;
    }

    // Debuggers send single lines without the newline.
    _output += _debugRun ? '$chunk\n' : chunk;
    if (_output.length > _outputLimit) {
      _output = _output.substring(_output.length - _outputLimit);
    }
  }

  /// Handles the banner that opens a build, a run or a debug session.
  bool _readStartBanner(String line) {
    final compiling = line.startsWith('[Compiling ');
    final running = line.startsWith('[Running ');
    final debugging = line.startsWith('[Debugging ');
    if (!compiling && !running && !debugging) return false;

    if (line.contains('ARM64')) {
      _run = _RunKind.ignored;
    } else if (line.contains('Dart')) {
      _run = _RunKind.dart;
    } else if (line.contains('Python')) {
      _run = _RunKind.python;
    } else {
      // C and C++, including the debugger's `[Compiling with clang...]`,
      // which the assembly debugger prints too.
      _run = status.enabled ? _RunKind.c : _RunKind.ignored;
    }
    // What the build printed decides the warnings of the run that follows.
    _buildWarnings = !compiling && _clangWarning.hasMatch(_output);
    _output = '';
    _stoppedByUser = false;
    _debugRun = debugging || line.startsWith('[Compiling with ');
    if (_run != _RunKind.ignored) _idleTimer?.cancel();
    return true;
  }

  /// What a program that ended with [code] means.
  TuxState _resultOf(int code) {
    if (code == 0) {
      if (_run == _RunKind.c && _ubsanError.hasMatch(_output)) {
        return TuxState.runtimeCrash;
      }
      final warned =
          (_run == _RunKind.c && _buildWarnings) ||
          (_run == _RunKind.dart && _warnings > 0);
      return warned ? TuxState.warning : TuxState.success;
    }
    if (_run == _RunKind.dart && code == dartCompileErrorExitCode) {
      return _dartSyntax.hasMatch(_output)
          ? TuxState.syntaxError
          : TuxState.compileError;
    }
    if (_run == _RunKind.python && _pythonSyntax.hasMatch(_output)) {
      return TuxState.syntaxError;
    }
    return TuxState.runtimeCrash;
  }

  /// Shows the result of a run; the idle timeout counts from here.
  void _finish(TuxState state) {
    _set(state);
    _restartIdleTimer();
  }

  /// Reports the active document's warning count. It is remembered for the next
  /// Dart run and never changes the state by itself.
  void reportDiagnostics({required int warnings}) {
    _warnings = warnings;
  }

  /// Reports whether a program is running or being debugged. Nobody is idle
  /// while waiting for, or stepping through, their own program.
  void reportBusy(bool busy) {
    if (busy == _busy) return;
    _busy = busy;
    if (busy && _idleWarning) _set(TuxState.idle);
    _restartIdleTimer();
  }

  /// Reports a keystroke in the editor.
  void reportTyping() {
    _restartIdleTimer();
    final state = status.state;
    if (state == TuxState.idle) return;
    final fromIdle = state == TuxState.warning && _idleWarning;
    if (fromIdle && _now().difference(_idleWarningSince!) > longIdle) {
      _wakeUp();
      return;
    }
    _set(TuxState.idle);
  }

  /// Back from a long idle: a sarcastic idle message first, a normal one
  /// after [wakeUpDuration] (unless something else changed the state).
  void _wakeUp() {
    const pool = TuxState.wakeUpMessages;
    _set(TuxState.idle, message: pool[_random.nextInt(pool.length)]);
    _wakeUpTimer = Timer(wakeUpDuration, () {
      _wakeUpTimer = null;
      if (status.state == TuxState.idle) status.showNextMessage();
    });
  }

  void _restartIdleTimer() {
    _idleTimer?.cancel();
    if (_busy) return;
    _idleTimer = Timer(idleTimeout, _onIdleTimeout);
  }

  void _onIdleTimeout() {
    const pool = TuxState.idleTimeoutMessages;
    _set(TuxState.warning, message: pool[_random.nextInt(pool.length)]);
    _idleWarning = true;
    _idleWarningSince = _now();
  }

  void _set(TuxState state, {String? message}) {
    _idleWarning = false;
    _idleWarningSince = null;
    // Any new state ends a wake-up message early.
    _wakeUpTimer?.cancel();
    _wakeUpTimer = null;
    status.setTuxState(state, message: message);
  }

  /// Stops listening and cancels the timers.
  void dispose() {
    _idleTimer?.cancel();
    _wakeUpTimer?.cancel();
    unawaited(_runnerSubscription?.cancel());
  }
}

/// The language of the run being reported; [ignored] is not covered.
enum _RunKind { c, dart, python, ignored }
