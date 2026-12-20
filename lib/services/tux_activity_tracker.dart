import 'dart:async';
import 'dart:math';

import '../models/tux_state.dart';
import 'tux_status_service.dart';

/// Turns real editor events into Tux states.
///
/// The shell forwards three kinds of events and nothing else; every rule about
/// *which* state they mean lives here. **Only a Run decides a result**: while
/// the user is still writing, an unfinished line is not an error yet.
///
/// * **Runner output** ([attachRunnerOutput]) - the banners
///   `LanguageRunnerService` already prints:
///   * `[Compilation failed with code N]` (C, C++), or
///     `[Process exited with code: 254]` after `[Running Dart...]` (`dart run`
///     exits 254 when the program does not compile) -> [TuxState.syntaxError]
///     when the Diagnostics panel lists errors for the document, else
///     [TuxState.compileError];
///   * `[Process exited with code: 0]` -> [TuxState.success];
///   * any other exit code (an exception, `exit(1)`, a signal such as
///     SIGSEGV) -> [TuxState.runtimeCrash];
///   * `[Process stopped by user]` -> [TuxState.idle], and the exit line the
///     kill produces right after it is ignored: Stop is not a crash.
///   * Python and ARM64 runs are ignored: the monitor is not shown for those
///     languages.
/// * **Diagnostics** ([reportDiagnostics]) - only *remembered*, never shown on
///   their own; a failed run reads them to tell a syntax error from another
///   build failure.
/// * **Typing** ([reportTyping]) - restarts the [idleTimeout]; when it fires
///   the state becomes [TuxState.warning]. Typing again goes back to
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

  static final RegExp _exitLine = RegExp(
    r'\[Process exited with code: (-?\d+)\]',
  );

  /// `dart run` exit code for a program that failed to compile.
  static const int dartCompileErrorExitCode = 254;

  StreamSubscription<String>? _runnerSubscription;
  Timer? _idleTimer;
  Timer? _wakeUpTimer;

  /// When the current idle-timeout warning appeared.
  DateTime? _idleWarningSince;

  bool _runIsDart = false;
  bool _stoppedByUser = false;

  /// Whether the current run is in a language the monitor does not cover.
  bool _ignoredRun = false;

  /// Whether the current [TuxState.warning] came from the idle timer.
  bool _idleWarning = false;

  /// Error count of the active document, as the Diagnostics panel shows it.
  int _errors = 0;

  /// Listens to the runner's Console stream. Replaces any earlier stream.
  void attachRunnerOutput(Stream<String> output) {
    unawaited(_runnerSubscription?.cancel());
    _runnerSubscription = output.listen(_onRunnerOutput);
  }

  void _onRunnerOutput(String chunk) {
    if (chunk.contains('[Running Python') ||
        chunk.contains('[Compiling ARM64') ||
        chunk.contains('[Running ARM64')) {
      _ignoredRun = true;
      _stoppedByUser = false;
      return;
    }
    if (chunk.contains('[Running Dart...]')) {
      _ignoredRun = false;
      _runIsDart = true;
      _stoppedByUser = false;
    } else if (chunk.contains('[Running ') || chunk.contains('[Compiling ')) {
      _ignoredRun = false;
      _runIsDart = false;
      _stoppedByUser = false;
    }
    if (_ignoredRun) return;

    if (chunk.contains('[Process stopped by user]')) {
      _stoppedByUser = true;
      _set(TuxState.idle);
      return;
    }

    if (chunk.contains('[Compilation failed with code')) {
      _set(_buildFailure());
      return;
    }

    final exit = _exitLine.firstMatch(chunk);
    if (exit == null) return;
    if (_stoppedByUser) {
      // The exit code of the kill Stop just sent.
      _stoppedByUser = false;
      return;
    }
    final code = int.parse(exit.group(1)!);
    if (code == 0) {
      _set(TuxState.success);
    } else if (_runIsDart && code == dartCompileErrorExitCode) {
      _set(_buildFailure());
    } else {
      _set(TuxState.runtimeCrash);
    }
  }

  /// A build that failed: a syntax error when the document has diagnostic
  /// errors, any other build failure otherwise.
  TuxState _buildFailure() =>
      _errors > 0 ? TuxState.syntaxError : TuxState.compileError;

  /// Reports the active document's diagnostic counts. They are remembered for
  /// the next run and never change the state by themselves.
  void reportDiagnostics({required int errors, required int warnings}) {
    _errors = errors;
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
    _idleTimer = Timer(idleTimeout, _onIdleTimeout);
  }

  void _onIdleTimeout() {
    _set(TuxState.warning);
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
