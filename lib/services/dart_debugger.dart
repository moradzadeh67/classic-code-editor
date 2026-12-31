import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' hide StackFrame;

import '../models/debugger_models.dart';
import '../utils/breakpoint_condition.dart';
import '../utils/dart_value_format.dart';
import '../utils/vm_service_client.dart';
import '../utils/watch_expression.dart';
import 'base_debugger.dart';
import 'tool_path_resolver.dart';
import 'debugger_environment.dart';

/// Signature of the VM Service `getObject` call used to expand variables.
///
/// [count] bounds the returned elements for collections so a huge list is not
/// transferred over the wire.
typedef DartGetObject = Future<Map<String, dynamic>?> Function(
  String isolateId,
  String objectId, {
  int? count,
});

/// Signature of the VM Service `evaluateInFrame` call used by watch
/// expressions. The frame is always the top one, the frame whose variables are
/// shown.
typedef DartEvaluateInFrame = Future<VmCallResult> Function(
  String isolateId,
  String expression,
);

/// How long a pause waits for variable contents before publishing what is
/// already there.
const Duration _kDartValueFetchTimeout = Duration(milliseconds: 300);

/// How long a pause waits for the watch expressions. Expressions still pending
/// at the deadline show "no answer" and the pause is published without them.
const Duration _kDartWatchTimeout = Duration(seconds: 1);

/// Longest error line shown for a watch expression, in characters.
const int _kDartWatchErrorMaxLength = 160;

/// The outcome of a breakpoint condition at a Dart pause.
enum DartConditionOutcome { stop, resume, error }

/// A [DartConditionOutcome] with the reason an error shows on the Console.
class DartConditionVerdict {
  const DartConditionVerdict.stop()
    : outcome = DartConditionOutcome.stop,
      message = null;
  const DartConditionVerdict.resume()
    : outcome = DartConditionOutcome.resume,
      message = null;
  const DartConditionVerdict.error(String this.message)
    : outcome = DartConditionOutcome.error;

  final DartConditionOutcome outcome;
  final String? message;
}

/// A debugger for Dart programs, driven by the official Dart VM Service
/// protocol.
///
/// The program is launched with the VM service enabled and the isolate paused
/// on start. As soon as the service endpoint is printed, the debugger attaches
/// to it over its WebSocket API (see [VmServiceClient]), mirrors the user's
/// breakpoints into the running isolate, and translates VM pause events
/// (breakpoints, stepping, uncaught exceptions) into [DebugState] transitions,
/// populating [variables] and [callStack] from the real isolate state.
///
/// All process management lives in the services layer, honouring the project's
/// architecture rule that UI widgets never touch `Process` directly.
class DartDebugger extends BaseDebugger {
  DartDebugger({
    String executablePath = 'dart',
    @visibleForTesting DartGetObject? getObject,
    @visibleForTesting DartEvaluateInFrame? evaluateInFrame,
  }) : _dartExecutable = executablePath,
       _injectedGetObject = getObject,
       _injectedEvaluate = evaluateInFrame;

  final String _dartExecutable;

  /// Test seam replacing the real VM Service `getObject` call.
  final DartGetObject? _injectedGetObject;

  /// Test seam replacing the real VM Service `evaluateInFrame` call.
  final DartEvaluateInFrame? _injectedEvaluate;

  /// Sequence number of the newest stop. Answers and fetches belonging to an
  /// older stop are dropped once this moves on.
  int _stopSequence = 0;

  /// The step of the last resume (`None` for Continue, or null before any
  /// resume). A conditional breakpoint is only checked after a Continue: a
  /// stop reached by stepping is always shown.
  String? _lastResumeStep;

  /// Sequence number of the newest watch evaluation. An evaluation answering
  /// after a newer one started, or for an older list of expressions, is
  /// dropped so it never overwrites the newer result.
  int _watchSequence = 0;

  @override
  bool get supportsWatch => true;

  @override
  WatchLanguage get watchLanguage => WatchLanguage.dart;

  @override
  void onWatchExpressionsChanged() => _refreshWatches();

  /// Fetch in flight for the current stop, if any.
  _ActiveFetch? _activeFetch;

  Process? _process;
  VmServiceClient? _client;
  StreamSubscription<Map<String, dynamic>>? _eventSubscription;
  String? _isolateId;
  String? _tempDirectory;
  bool _disposed = false;

  /// VM breakpoint ids keyed by `<filePath>:<line>` so they can be removed.
  final Map<String, String> _vmBreakpointIds = {};

  /// Absolute path of the script handed to the VM, used to pick the entry
  /// script out of the root library's script list while attaching.
  String? _debuggedScriptPath;

  /// VM breakpoint id of the implicit `main` entry breakpoint that makes Debug
  /// pause inside the user's program. Tracked apart from [_vmBreakpointIds] so
  /// that editing or clearing the gutter breakpoints mid-session cannot delete
  /// it - mirroring the C/C++ debugger's entry-breakpoint handling.
  String? _entryBreakpointId;

  @override
  Future<void> startDebugging(String filePath, {String? content}) async {
    if (state != DebugState.inactive) return;
    _lastResumeStep = null;

    // Unit tests must never spawn a real process.
    if (DebuggerEnvironment.shouldShortCircuit) {
      state = DebugState.running;
      emitOutput('[Debugging Dart: ${_basename(filePath)}]');
      notifyListeners();
      return;
    }

    try {
      final scriptPath = await _prepareScript(filePath, content);
      if (scriptPath == null) {
        debugPrint('[DartDebugger] No debuggable script for "$filePath"');
        emitOutput(
          '[Dart debugging failed: no debuggable script for "$filePath"]',
        );
        state = DebugState.stopped;
        notifyListeners();
        return;
      }

      _debuggedScriptPath = File(scriptPath).absolute.path;

      final process = await Process.start(_dartExecutable, <String>[
        '--enable-vm-service=0',
        '--disable-service-auth-codes',
        '--pause-isolates-on-start',
        '--enable-asserts',
        scriptPath,
      ], environment: await ToolPathResolver.instance.processEnvironment());
      _process = process;

      state = DebugState.running;
      currentPausedLine = null;
      emitOutput('[Debugging Dart: ${_basename(scriptPath)}]');
      notifyListeners();

      _watchOutput(process);
      _watchExit(process);
    } catch (e) {
      debugPrint('[DartDebugger] Error starting debug session: $e');
      emitOutput('[Failed to start Dart debug session: $e]');
      state = DebugState.stopped;
      notifyListeners();
    }
  }

  /// Resolves the script to debug: the file on disk when it exists, otherwise
  /// a temporary copy of the in-memory [content] (unsaved / untitled buffers).
  Future<String?> _prepareScript(String filePath, String? content) async {
    final file = File(filePath);
    if (await file.exists()) return filePath;
    if (content == null || content.trim().isEmpty) return null;

    final dir = await Directory.systemTemp.createTemp(
      'classic_code_editor_debug_',
    );
    _tempDirectory = dir.path;
    // Untitled buffers carry no extension, but the VM expects a .dart path.
    final name = _basename(filePath);
    final fileName = name.endsWith('.dart') ? name : '$name.dart';
    final target = File('${dir.path}${Platform.pathSeparator}$fileName');
    await target.writeAsString(content);
    return target.path;
  }

  void _watchOutput(Process process) {
    process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
          (line) {
            debugPrint('[DartDebugger] $line');
            if (line.trim().isNotEmpty) emitOutput(line);
            final uri = _extractServiceUri(line);
            if (uri != null && _client == null && !_disposed) {
              unawaited(_attach(uri));
            }
          },
          onError: (Object e) {
            debugPrint('[DartDebugger] stdout error: $e');
            emitOutput('[Dart debugger stdout error: $e]');
          },
        );

    process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
          (line) {
            if (line.trim().isNotEmpty) {
              debugPrint('[DartDebugger] $line');
              emitOutput(line);
            }
          },
          onError: (Object e) {
            debugPrint('[DartDebugger] stderr error: $e');
            emitOutput('[Dart debugger stderr error: $e]');
          },
        );
  }

  void _watchExit(Process process) {
    process.exitCode.then((code) {
      // Stop drops the process first: its kill is not the program's result.
      if (_disposed || _process != process) return;
      _invalidateStops();
      _process = null;
      if (state != DebugState.inactive) {
        state = DebugState.inactive;
        currentPausedLine = null;
        variables.clear();
        callStack.clear();
        notifyListeners();
      }
      // Printed even when the VM's exit event already ended the session: it is
      // the only line that carries the program's exit code.
      emitOutput('[Dart debugging session ended (exit code $code)]');
    });
  }

  /// Extracts the VM Service HTTP URI from a VM stdout line. Handles both the
  /// modern ("The Dart VM service is listening on ...") and legacy
  /// ("Observatory listening on ...") wording.
  String? _extractServiceUri(String line) {
    final match = RegExp(r'listening on (https?://\S+)').firstMatch(line);
    return match?.group(1);
  }

  Future<void> _attach(String httpUri) async {
    try {
      final client = await VmServiceClient.connect(httpUri);
      if (_disposed) {
        await client.dispose();
        return;
      }
      _client = client;
      _eventSubscription = client.events.listen(_onDebugEvent);
      emitOutput('[Attached to the Dart VM service]');

      await client.call('streamListen', <String, dynamic>{'streamId': 'Debug'});
      await client.call('streamListen', <String, dynamic>{
        'streamId': 'Isolate',
      });

      final vm = await client.call('getVM');
      final isolates = vm?['isolates'];
      if (isolates is List && isolates.isNotEmpty) {
        final first = isolates.first;
        if (first is Map && first['id'] is String) {
          _isolateId = first['id'] as String;
        }
      }
      if (_isolateId == null) {
        debugPrint('[DartDebugger] No isolate found in VM service');
        emitOutput('[No Dart isolate found in the VM service]');
        return;
      }

      // `addBreakpointWithScriptUri` rejects an isolate that is not runnable
      // yet ("Isolate must be runnable"), so wait for it before mirroring the
      // breakpoints that were set before the session started.
      await _awaitIsolateReady(client, _isolateId!);
      if (_disposed) return;

      // Mirror breakpoints that were set before the session started. A rejected
      // breakpoint is reported by `_registerBreakpoint` and must not abort the
      // attach: the entry breakpoint and the resume still have to happen.
      for (final bp in List<Breakpoint>.from(breakpoints)) {
        await _registerBreakpoint(bp);
      }

      // The isolate is paused *before* its Dart entrypoint
      // (--pause-isolates-on-start), so its stack holds only VM-internal
      // `dart:` frames - there is no user frame to surface yet. Install a
      // breakpoint on the root script's top-level `main` and let the isolate
      // run into it, mirroring the C/C++ debugger's implicit
      // `breakpoint set --name main`. The id is tracked separately so clearing
      // gutter breakpoints mid-session cannot delete it.
      await _installEntryBreakpointAndResume();
    } catch (e) {
      debugPrint('[DartDebugger] Failed to attach to the VM service: $e');
      emitOutput('[Failed to attach to the Dart VM service: $e]');
    }
  }

  /// Resolves the isolate's root script, sets a breakpoint on its top-level
  /// `main`, then resumes the isolate so it runs into that breakpoint.
  ///
  /// Best-effort throughout: if the script or `main` cannot be found we log to
  /// the Console and still resume, so the program runs to completion instead of
  /// hanging forever paused before its entrypoint.
  Future<void> _installEntryBreakpointAndResume() async {
    final client = _client;
    final isolateId = _isolateId;
    if (client == null || isolateId == null || _disposed) return;

    await _installEntryBreakpoint();
    if (_disposed) return;
    await client.call('resume', <String, dynamic>{'isolateId': isolateId});
  }

  /// Installs (and remembers) the implicit `main` entry breakpoint.
  Future<void> _installEntryBreakpoint() async {
    final client = _client;
    final isolateId = _isolateId;
    final target = _debuggedScriptPath;
    if (client == null || isolateId == null || target == null) return;

    // 1. The root library lists every script reachable from the entrypoint.
    //    `getVM` can hand back the isolate before it has finished being created,
    //    in which case `getIsolate` reports a null `rootLib` and no entry
    //    breakpoint can be resolved. Wait for the isolate to reach its
    //    `--pause-isolates-on-start` stop before reading it.
    final isolate = await _awaitIsolateReady(client, isolateId);
    final rootLib = isolate?['rootLib'];
    final rootLibId = rootLib is Map ? rootLib['id'] : null;
    if (rootLibId is! String) {
      _reportNoEntryBreakpoint('the isolate has no root library');
      return;
    }

    final library = await client.call('getObject', <String, dynamic>{
      'isolateId': isolateId,
      'objectId': rootLibId,
    });
    final scripts = library?['scripts'];
    if (scripts is! List) {
      _reportNoEntryBreakpoint('the root library exposes no scripts');
      return;
    }

    // 2. Pick the script that is the file being debugged.
    Map<String, dynamic>? script;
    for (final candidate in scripts) {
      if (candidate is! Map<String, dynamic>) continue;
      final uri = candidate['uri'];
      if (uri is String && _scriptMatches(uri, target)) {
        script = candidate;
        break;
      }
    }
    final scriptId = script?['id'];
    final scriptUri = script?['uri'];
    if (scriptId is! String || scriptUri is! String) {
      _reportNoEntryBreakpoint('no loaded script matches "$target"');
      return;
    }

    // 3. Read its source to locate the top-level `main` declaration.
    final sourceObject = await client.call('getObject', <String, dynamic>{
      'isolateId': isolateId,
      'objectId': scriptId,
    });
    final source = sourceObject?['source'];
    if (source is! String) {
      _reportNoEntryBreakpoint('the entry script has no source');
      return;
    }
    final mainLine = findMainLine(source);
    if (mainLine == null) {
      _reportNoEntryBreakpoint('no `main` declaration in ${_basename(target)}');
      return;
    }

    // 4. Install the entry breakpoint and remember its id out of band.
    final result = await client.call(
      'addBreakpointWithScriptUri',
      <String, dynamic>{
        'isolateId': isolateId,
        'scriptUri': scriptUri,
        'line': mainLine,
      },
    );
    final id = result?['id'];
    if (id is String) {
      _entryBreakpointId = id;
    } else {
      _reportNoEntryBreakpoint('the VM rejected the `main` breakpoint');
    }
  }

  void _reportNoEntryBreakpoint(String reason) {
    debugPrint('[DartDebugger] No entry breakpoint: $reason');
    emitOutput(
      '[Dart debugger could not pause at main ($reason); '
      'the program will run to completion]',
    );
  }

  /// Waits until the isolate is runnable and has reached its startup pause,
  /// then returns its `getIsolate` record.
  ///
  /// `getVM` can report the isolate before it has been fully created, so an
  /// immediate `getIsolate` returns `runnable: false`, a null `rootLib` and no
  /// `pauseEvent`. A populated `rootLib` alone does not mean the isolate is
  /// runnable, and `addBreakpointWithScriptUri` needs `runnable: true`; without
  /// it the VM rejects the request with "Isolate must be runnable". The isolate
  /// is launched with `--pause-isolates-on-start`, so it stays stopped until we
  /// resume it: poll until it is runnable *and* exposes its root library (or
  /// has reached its `PauseStart` stop) instead of racing the start-up, which
  /// would leave no entry breakpoint and let the program run to completion
  /// without a pause.
  ///
  /// Best-effort: after the retries it returns the last observed record (which
  /// the caller validates), never throwing.
  Future<Map<String, dynamic>?> _awaitIsolateReady(
    VmServiceClient client,
    String isolateId,
  ) async {
    Map<String, dynamic>? isolate;
    for (var attempt = 0; attempt < 100; attempt++) {
      if (_disposed) return null;
      isolate = await client.call('getIsolate', <String, dynamic>{
        'isolateId': isolateId,
      });
      final runnable = isolate?['runnable'] == true;
      final rootLib = isolate?['rootLib'];
      final hasRootLib = rootLib is Map && rootLib['id'] is String;
      final pauseEvent = isolate?['pauseEvent'];
      final pausedOnStart =
          pauseEvent is Map && pauseEvent['kind'] == 'PauseStart';
      final ready = runnable && (hasRootLib || pausedOnStart);
      if (ready) return isolate;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return isolate;
  }

  /// Whether a VM script [uri] refers to the file being debugged at [target].
  bool _scriptMatches(String uri, String target) {
    final path = _uriToPath(uri);
    if (path.isEmpty) return false;
    final candidate = File(path).absolute.path;
    final wanted = File(target).absolute.path;
    return candidate == wanted || _basename(candidate) == _basename(wanted);
  }

  void _onDebugEvent(Map<String, dynamic> event) {
    if (_disposed) return;

    final isolate = event['isolate'];
    if (isolate is Map && isolate['id'] is String) {
      _isolateId = isolate['id'] as String;
    }

    final kind = event['kind'] as String? ?? '';
    switch (kind) {
      case 'PauseBreakpoint':
        unawaited(_onBreakpointPause(event));
      case 'PauseInterrupted':
      case 'PauseException':
      case 'PausePostRequest':
        unawaited(_refreshPausedState());
      case 'PauseExit':
      case 'IsolateExit':
        _invalidateStops();
        _clearWatches();
        state = DebugState.inactive;
        currentPausedLine = null;
        variables.clear();
        callStack.clear();
        notifyListeners();
      case 'Resume':
        _invalidateStops();
        state = DebugState.running;
        currentPausedLine = null;
        notifyListeners();
      case 'IsolateStart':
        break;
    }
  }

  /// A breakpoint pause. After a Continue, a breakpoint with a condition is
  /// evaluated in the top frame first: a false result resumes silently (the
  /// UI never shows that stop), a true, failing or non-bool result publishes
  /// the pause, and a failing one says why on the Console.
  Future<void> _onBreakpointPause(Map<String, dynamic> event) async {
    final client = _client;
    final isolateId = _isolateId;
    final bp = _conditionalBreakpointAt(event);
    final step = _lastResumeStep;
    if (bp == null ||
        client == null ||
        isolateId == null ||
        (step != null && step != 'None')) {
      return _refreshPausedState();
    }

    final condition = bp.condition!;
    final refusal = conditionRefusal(condition, watchLanguage);
    if (refusal != null) {
      _announceConditionError(condition, refusal);
      return _refreshPausedState();
    }

    final stopId = _beginStop();
    VmCallResult reply;
    try {
      reply = await _evaluateInFrame(isolateId, condition);
    } catch (e) {
      reply = VmCallResult.failure('$e');
    }
    // A Stop, a resume or a newer stop makes this answer stale: nothing is
    // resumed or published then.
    if (_disposed || stopId != _stopSequence) return;

    final verdict = dartConditionVerdict(
      reply.result,
      reply.errorDetails ?? reply.errorMessage,
    );
    switch (verdict.outcome) {
      case DartConditionOutcome.stop:
        return _refreshPausedState();
      case DartConditionOutcome.resume:
        if (_disposed || _client == null) return;
        await client.call('resume', <String, dynamic>{
          'isolateId': isolateId,
          'step': 'None',
        });
      case DartConditionOutcome.error:
        _announceConditionError(condition, verdict.message!);
        return _refreshPausedState();
    }
  }

  void _announceConditionError(String condition, String reason) {
    emitOutput(
      '[Dart debugger: condition "$condition" could not be evaluated: '
      '$reason]',
    );
  }

  /// The breakpoint with a condition that caused the pause in [event], or
  /// null (the VM breakpoint ids are mapped back through [_vmBreakpointIds]).
  Breakpoint? _conditionalBreakpointAt(Map<String, dynamic> event) {
    final pause = event['pauseBreakpoints'];
    if (pause is! List) return null;
    for (final entry in pause) {
      if (entry is! Map || entry['id'] is! String) continue;
      final id = entry['id'] as String;
      for (final key in _vmBreakpointIds.keys) {
        if (_vmBreakpointIds[key] != id) continue;
        for (final bp in breakpoints) {
          if (bp.condition != null &&
              _breakpointKey(bp.filePath, bp.line) == key) {
            return bp;
          }
        }
      }
    }
    return null;
  }

  /// Moves to a new stop, cancelling any fetch still in flight for the old
  /// one, and returns the new stop sequence number.
  int _beginStop() {
    _stopSequence++;
    _activeFetch?.cancel();
    _activeFetch = null;
    return _stopSequence;
  }

  /// Makes pending fetch answers stale (resume, stop, exit, dispose, or a
  /// synchronous snapshot replacing the pause).
  void _invalidateStops() {
    _beginStop();
  }

  /// Pulls the current top-of-stack frame, variables and call stack from the
  /// paused isolate, expands collection/object values and publishes them as
  /// [DebugState.paused] in one notification.
  Future<void> _refreshPausedState() async {
    final client = _client;
    final isolateId = _isolateId;
    if (client == null || isolateId == null || _disposed) return;

    final stopId = _beginStop();
    Map<String, dynamic>? stack;
    try {
      stack = await client.call('getStack', <String, dynamic>{
        'isolateId': isolateId,
      });
    } catch (e) {
      debugPrint('[DartDebugger] getStack failed: $e');
      return;
    }
    if (_disposed || stopId != _stopSequence) return;

    await _fetchAndPublish(stack, isolateId, stopId);
  }

  /// Parses [stack] into the pause state, fetches the content of expandable
  /// variables in parallel (bounded by [_kDartValueFetchTimeout]) and
  /// publishes the pause once.
  Future<void> _fetchAndPublish(
    Map<String, dynamic>? stack,
    String isolateId,
    int stopId,
  ) async {
    final parsed = _parseStack(stack);
    if (parsed == null) {
      if (_disposed || stopId != _stopSequence) return;
      _publishNoPause();
      return;
    }

    // The watch expressions run alongside the variable contents, so the pause
    // waits for the slower of the two and only one notification is sent.
    final watchSequence = ++_watchSequence;
    final expressions = watchExpressions;
    final watchesFuture = _canEvaluate
        ? _evaluateWatches(isolateId, expressions)
        : Future<List<WatchResult>>.value(const <WatchResult>[]);

    final fetchable = parsed.variables
        .where((slot) => slot.objectId != null)
        .toList();
    if (fetchable.isNotEmpty) {
      final active = _ActiveFetch();
      _activeFetch = active;
      active.remaining = fetchable.length;
      active.timer = Timer(_kDartValueFetchTimeout, active.complete);
      for (final slot in fetchable) {
        unawaited(_fetchSlot(slot, isolateId, stopId, active));
      }

      await active.settled.future;
      active.timer?.cancel();
      if (identical(_activeFetch, active)) _activeFetch = null;
    }

    final watches = await watchesFuture;
    if (_disposed || stopId != _stopSequence) return;
    // A newer evaluation owns the watch results; keep its answers.
    _publishParsedStop(
      parsed,
      watches: watchSequence == _watchSequence ? watches : null,
    );
    // Expressions edited while this pause was being evaluated.
    if (!listEquals(expressions, watchExpressions)) _refreshWatches();
  }

  /// Whether this debugger can send expressions to the isolate right now.
  bool get _canEvaluate => _injectedEvaluate != null || _client != null;

  /// Re-evaluates the watch expressions against the paused top frame and
  /// publishes them. Does nothing unless the isolate is paused.
  void _refreshWatches() {
    final isolateId = _isolateId;
    if (_disposed ||
        state != DebugState.paused ||
        isolateId == null ||
        !_canEvaluate) {
      return;
    }
    final stopId = _stopSequence;
    final sequence = ++_watchSequence;
    final expressions = watchExpressions;
    unawaited(
      _evaluateWatches(isolateId, expressions).then((results) {
        if (_disposed ||
            stopId != _stopSequence ||
            sequence != _watchSequence) {
          return;
        }
        publishWatchResults(results);
        notifyListeners();
      }),
    );
  }

  /// Drops the watch results and makes any evaluation still running stale.
  void _clearWatches() {
    _watchSequence++;
    clearWatchResults();
  }

  /// Evaluates [expressions] in the top frame, all at once, and returns one
  /// result per expression in the same order.
  ///
  /// Refused expressions are never sent. Expressions still pending when
  /// [_kDartWatchTimeout] elapses get a "no answer" error; their late answers
  /// are ignored. Never throws.
  Future<List<WatchResult>> _evaluateWatches(
    String isolateId,
    List<String> expressions,
  ) async {
    final answers = List<WatchResult?>.filled(expressions.length, null);
    final pending = <Future<void>>[];
    for (var i = 0; i < expressions.length; i++) {
      final expression = expressions[i];
      final refusal = watchRefusal(expression, watchLanguage);
      if (refusal != null) {
        answers[i] = WatchResult(expression: expression, error: refusal);
        continue;
      }
      pending.add(
        _evaluateWatch(isolateId, expression).then((result) {
          answers[i] = result;
        }),
      );
    }
    await Future.wait(pending)
        .timeout(_kDartWatchTimeout, onTimeout: () => const <void>[]);
    return <WatchResult>[
      for (var i = 0; i < expressions.length; i++)
        answers[i] ??
            WatchResult(
              expression: expressions[i],
              error: 'No answer from the program in time.',
            ),
    ];
  }

  /// Evaluates one allowed [expression] and formats its value the way the
  /// variables are shown. A failing expression yields its error only. Never
  /// throws.
  Future<WatchResult> _evaluateWatch(
    String isolateId,
    String expression,
  ) async {
    try {
      final reply = await _evaluateInFrame(isolateId, expression);
      final ref = reply.result;
      if (ref == null) {
        return WatchResult(
          expression: expression,
          error: shortWatchError(reply.errorDetails ?? reply.errorMessage),
        );
      }
      // A runtime exception comes back as an error object, not a value.
      if (ref['type'] == '@Error' || ref['type'] == 'Error') {
        return WatchResult(
          expression: expression,
          error: shortWatchError(ref['message'] as String?),
        );
      }

      final kind = ref['kind'] as String?;
      final type = dartTypeName(
        dartRefName(ref['class']) ?? (kind ?? 'dynamic'),
      );
      final className = dartTypeName(
        dartRefName(ref['class']) ?? (kind ?? '…'),
      );
      var value = formatDartRef(ref);
      final id = ref['id'];
      if (needsDartObjectFetch(ref) && id is String) {
        final object = await _fetchObject(
          isolateId,
          id,
          count: isDartCollectionRef(ref) ? kDartMaxEntries : null,
        );
        value = formatDartObject(object, fallbackClassName: className) ?? value;
      }
      final raw = dartIntRaw(ref);
      return WatchResult(
        expression: expression,
        value: value,
        type: type,
        raw: raw,
        signed: raw != null ? true : null,
      );
    } catch (e) {
      debugPrint('[DartDebugger] watch "$expression" failed: $e');
      return WatchResult(expression: expression, error: 'Evaluation failed.');
    }
  }

  Future<VmCallResult> _evaluateInFrame(String isolateId, String expression) {
    final injected = _injectedEvaluate;
    if (injected != null) return injected(isolateId, expression);
    final client = _client;
    if (client == null) {
      return Future<VmCallResult>.value(
        VmCallResult.failure('No VM Service connection.'),
      );
    }
    return client.callResult('evaluateInFrame', <String, dynamic>{
      'isolateId': isolateId,
      'frameIndex': 0,
      'expression': expression,
      'disableBreakpoints': true,
    }, _kDartWatchTimeout);
  }

  /// What a condition's answer means at a breakpoint pause.
  @visibleForTesting
  static DartConditionVerdict dartConditionVerdict(
    Map<String, dynamic>? ref,
    String? errorText,
  ) {
    if (ref == null) {
      return DartConditionVerdict.error(
        shortWatchError(errorText ?? 'No answer from the program.'),
      );
    }
    if (ref['type'] == '@Error' || ref['type'] == 'Error') {
      return DartConditionVerdict.error(
        shortWatchError(ref['message'] as String?),
      );
    }
    if (ref['kind'] != 'Bool') {
      return const DartConditionVerdict.error('it is not a bool');
    }
    return ref['valueAsString'] == 'false'
        ? const DartConditionVerdict.resume()
        : const DartConditionVerdict.stop();
  }

  /// The one line of a compile or runtime error that a watch shows: the first
  /// line naming an `XxxError:` or `XxxException:`, else the first non-empty
  /// line, cut to [_kDartWatchErrorMaxLength] characters.
  @visibleForTesting
  static String shortWatchError(String? text) {
    final lines = (text ?? '')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (lines.isEmpty) return 'Evaluation failed.';
    final line = lines
        .firstWhere(
          (candidate) => _watchErrorLine.hasMatch(candidate),
          orElse: () => lines.first,
        )
        .replaceFirst(_watchErrorLocation, '');
    if (line.length <= _kDartWatchErrorMaxLength) return line;
    return '${line.substring(0, _kDartWatchErrorMaxLength - 3)}...';
  }

  static final RegExp _watchErrorLine = RegExp(r'\w*(?:Error|Exception):');

  /// The `file:line:column: ` prefix the compiler puts before a message.
  static final RegExp _watchErrorLocation = RegExp(r'^\S+:\d+:\d+:\s*');

  /// Fetches one variable's object content. Never throws and never prevents
  /// the pause from being published.
  Future<void> _fetchSlot(
    _VariableSlot slot,
    String isolateId,
    int stopId,
    _ActiveFetch active,
  ) async {
    try {
      final object = await _fetchObject(
        isolateId,
        slot.objectId!,
        count: slot.fetchCount,
      );
      if (_disposed || stopId != _stopSequence || active.settled.isCompleted) {
        return;
      }
      final text = formatDartObject(object, fallbackClassName: slot.className);
      if (text != null) slot.value = text;
      if (object != null && slot.raw == null) {
        final raw = dartIntRaw(object);
        if (raw != null) {
          slot.raw = raw;
          slot.signed = true;
        }
      }
    } catch (e) {
      debugPrint('[DartDebugger] getObject(${slot.objectId}) failed: $e');
    } finally {
      active.remaining--;
      if (active.remaining <= 0) active.complete();
    }
  }

  Future<Map<String, dynamic>?> _fetchObject(
    String isolateId,
    String objectId, {
    int? count,
  }) {
    final injected = _injectedGetObject;
    if (injected != null) {
      return injected(isolateId, objectId, count: count);
    }
    final client = _client;
    if (client == null) return Future<Map<String, dynamic>?>.value();
    return client.call('getObject', <String, dynamic>{
      'isolateId': isolateId,
      'objectId': objectId,
      'count': ?count,
    });
  }

  /// Maps a `getStack` response onto [callStack], [variables],
  /// [currentPausedLine] and [DebugState.paused].
  ///
  /// A pause is only published when the *top* frame points at real user code:
  /// frames with an empty path (no source information) or a `dart:` URI
  /// (`dart:isolate-patch/...`, `dart:core`, ...) are VM/runtime internals. The
  /// isolate reports such a stack when it is paused on start, before the Dart
  /// entrypoint runs - publishing that would make the gutter highlight a line
  /// that does not exist. In that case we stay running and emit nothing.
  ///
  /// This synchronous variant does not fetch collection/object contents with
  /// `getObject`; it remains usable by tests without a VM Service.
  @visibleForTesting
  void applyStackSnapshot(Map<String, dynamic>? stack) {
    _invalidateStops();
    _clearWatches();
    final parsed = _parseStack(stack);
    if (parsed == null) {
      _publishNoPause();
      return;
    }
    _publishParsedStop(parsed);
  }

  /// Async counterpart of [applyStackSnapshot]: parses [stack], expands
  /// collection and object variables through the injected/real `getObject`
  /// call, then publishes the pause in a single notification. Exposed so the
  /// fetching pipeline can be unit tested without a live VM Service.
  @visibleForTesting
  Future<void> applyStackSnapshotFetched(
    Map<String, dynamic>? stack, {
    String isolateId = 'isolates/1',
  }) async {
    _isolateId = isolateId;
    final stopId = _beginStop();
    await _fetchAndPublish(stack, isolateId, stopId);
  }

  _ParsedStack? _parseStack(Map<String, dynamic>? stack) {
    final frames = stack?['frames'];
    final newStack = <StackFrame>[];
    Map<String, dynamic>? topRaw;

    if (frames is List) {
      for (final raw in frames) {
        if (raw is! Map<String, dynamic>) continue;

        final location = raw['location'];
        var line = 0;
        var column = 0;
        var filePath = '';
        if (location is Map<String, dynamic>) {
          line = location['line'] as int? ?? 0;
          column = location['column'] as int? ?? 0;
          filePath = _scriptPath(location['script']);
        }

        newStack.add(
          StackFrame(
            name: dartRefName(raw['function']) ?? '<anonymous>',
            filePath: filePath,
            line: line,
            column: column,
          ),
        );
        topRaw ??= raw;
      }
    }

    final top = newStack.isEmpty ? null : newStack.first;
    if (top == null || !_isUserFrame(top)) return null;

    // Keep only real user frames, in order, so the call stack the UI shows is
    // never polluted by `dart:` internals.
    final userFrames = newStack.where(_isUserFrame).toList();
    final slots = <_VariableSlot>[];
    if (topRaw != null) {
      final vars = topRaw['vars'];
      if (vars is List) {
        for (final v in vars) {
          if (v is Map<String, dynamic>) slots.add(_toSlot(v));
        }
      }
    }

    return _ParsedStack(
      userFrames: userFrames,
      variables: slots,
      line: top.line,
      filePath: top.filePath,
    );
  }

  void _publishNoPause() {
    // No usable user frame: never fabricate a pause. Stay running and make
    // sure no stale gutter arrow survives.
    debugPrint('[DartDebugger] Ignoring stack with no user frame');
    _clearWatches();
    callStack.clear();
    variables.clear();
    currentPausedLine = null;
    state = DebugState.running;
    notifyListeners();
  }

  /// Marks a frame in the debugged script as openable at its line; frames of
  /// other scripts and packages stay inert.
  StackFrame _withOpenPath(StackFrame frame) {
    final script = _debuggedScriptPath;
    final openPath = script != null && frame.filePath == script ? script : null;
    return StackFrame(
      name: frame.name,
      filePath: frame.filePath,
      line: frame.line,
      column: frame.column,
      openPath: openPath,
    );
  }

  /// Publishes a pause. [watches] are the evaluated expressions, or null to
  /// keep the watch results already shown.
  void _publishParsedStop(_ParsedStack parsed, {List<WatchResult>? watches}) {
    if (watches != null) publishWatchResults(watches);
    callStack
      ..clear()
      ..addAll(parsed.userFrames.map(_withOpenPath));
    variables
      ..clear()
      ..addAll(
        parsed.variables.map(
          (slot) => Variable(
            name: slot.name,
            value: slot.value,
            type: slot.type,
            raw: slot.raw,
            signed: slot.signed,
          ),
        ),
      );
    currentPausedLine = parsed.line;
    state = DebugState.paused;
    emitOutput('[Paused at ${_basename(parsed.filePath)}:${parsed.line}]');
    notifyListeners();
  }

  _VariableSlot _toSlot(Map<String, dynamic> bound) {
    final name = bound['name'] as String? ?? '?';
    final value = bound['value'];
    if (value is Map<String, dynamic>) {
      final type = dartTypeName(
        dartRefName(value['class']) ?? (value['kind'] as String? ?? 'dynamic'),
      );
      final id = value['id'];
      final fetchable = needsDartObjectFetch(value);
      final raw = dartIntRaw(value);
      return _VariableSlot(
        name: name,
        type: type,
        value: formatDartRef(value),
        className: dartTypeName(
          dartRefName(value['class']) ?? (value['kind'] as String? ?? '…'),
        ),
        objectId: fetchable && id is String ? id : null,
        fetchCount: fetchable && isDartCollectionRef(value)
            ? kDartMaxEntries
            : null,
        raw: raw,
        signed: raw != null ? true : null,
      );
    }
    return _VariableSlot(
      name: name,
      type: 'dynamic',
      value: value?.toString() ?? 'null',
      className: 'dynamic',
    );
  }

  String _scriptPath(Object? script) {
    if (script is Map && script['uri'] is String) {
      return _uriToPath(script['uri'] as String);
    }
    return '';
  }

  /// Converts a VM script URI to a filesystem path, leaving non-file URIs
  /// (`dart:core`, `package:foo/bar.dart`) untouched.
  String _uriToPath(String uri) {
    if (uri.startsWith('file://')) {
      try {
        return Uri.parse(uri).toFilePath();
      } catch (_) {
        return uri;
      }
    }
    return uri;
  }

  Future<void> _resume({required String step}) async {
    final client = _client;
    final isolateId = _isolateId;
    if (client == null || isolateId == null || _disposed) return;

    _lastResumeStep = step;
    _invalidateStops();
    state = DebugState.running;
    currentPausedLine = null;
    notifyListeners();

    await client.call('resume', <String, dynamic>{
      'isolateId': isolateId,
      'step': step,
    });
  }

  @override
  Future<void> stepOver() => _resume(step: 'Over');

  @override
  Future<void> stepInto() => _resume(step: 'Into');

  @override
  Future<void> stepOut() => _resume(step: 'Out');

  @override
  Future<void> continueExecution() => _resume(step: 'None');

  @override
  void setBreakpoint(String filePath, int line) {
    super.setBreakpoint(filePath, line);
    final bp = breakpoints.isEmpty ? null : breakpoints.last;
    if (bp != null) unawaited(_registerBreakpoint(bp));
  }

  @override
  void removeBreakpoint(String filePath, int line) {
    super.removeBreakpoint(filePath, line);
    _detachVmBreakpoint(_breakpointKey(filePath, line));
  }

  @override
  void clearBreakpoints() {
    final keys = _vmBreakpointIds.keys.toList();
    super.clearBreakpoints();
    for (final key in keys) {
      _detachVmBreakpoint(key);
    }
  }

  @override
  void clearBreakpointsForFile(String filePath) {
    final keys = breakpoints
        .where(
          (bp) =>
              bp.filePath == filePath ||
              bp.filePath.endsWith(filePath) ||
              filePath.endsWith(bp.filePath),
        )
        .map((bp) => _breakpointKey(bp.filePath, bp.line))
        .toList();
    super.clearBreakpointsForFile(filePath);
    for (final key in keys) {
      _detachVmBreakpoint(key);
    }
  }

  Future<void> _registerBreakpoint(Breakpoint bp) async {
    final client = _client;
    final isolateId = _isolateId;
    if (client == null || isolateId == null || _disposed) return;

    final location = '${_basename(bp.filePath)}:${bp.line}';
    final scriptUri = Uri.file(File(bp.filePath).absolute.path).toString();
    try {
      final result = await client.call(
        'addBreakpointWithScriptUri',
        <String, dynamic>{
          'isolateId': isolateId,
          'scriptUri': scriptUri,
          'line': bp.line,
        },
      );
      final id = result?['id'];
      if (id is String) {
        _vmBreakpointIds[_breakpointKey(bp.filePath, bp.line)] = id;
      } else {
        debugPrint('[DartDebugger] VM rejected breakpoint at $location');
        emitOutput('[Dart debugger could not set a breakpoint at $location]');
      }
    } catch (e) {
      debugPrint('[DartDebugger] Failed to set breakpoint at $location: $e');
      emitOutput('[Dart debugger could not set a breakpoint at $location: $e]');
    }
  }

  void _detachVmBreakpoint(String key) {
    final id = _vmBreakpointIds.remove(key);
    final client = _client;
    final isolateId = _isolateId;
    if (id == null || client == null || isolateId == null) return;
    unawaited(
      client.call('removeBreakpoint', <String, dynamic>{
        'isolateId': isolateId,
        'breakpointId': id,
      }),
    );
  }

  String _breakpointKey(String filePath, int line) => '$filePath:$line';

  /// Matches a top-level `main` declaration on a Dart source line:
  /// `void main() {`, `Future<void> main() async {`, `main() {`,
  /// `void main() => ...` and the same forms with the body on the next line.
  static final RegExp _mainDeclaration = RegExp(
    r'^[ \t]*(?:[\w<>,?\[\]\s]+\s+)?main\s*\([^)]*\)\s*(?:async\s*)?(?:=>|\{|$)',
  );

  /// Returns the 1-based line of the first top-level `main` declaration in
  /// [source], or `null` when there is none.
  ///
  /// This is a best-effort textual heuristic (no Dart parser is available
  /// without new dependencies): it recognises the common declaration shapes and
  /// rejects indented calls such as `x.main()` or `runApp(main)`. A `main`
  /// declared in an unusual layout (e.g. the `{` on its own line, or extra
  /// annotations) can be missed, in which case no entry breakpoint is installed
  /// and the program simply runs to completion.
  @visibleForTesting
  static int? findMainLine(String source) {
    final lines = source.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (_mainDeclaration.hasMatch(lines[i])) return i + 1;
    }
    return null;
  }

  /// Whether [frame] points at real user code rather than a VM/runtime internal
  /// (`dart:` URIs such as `dart:isolate-patch/...`) or a location the VM could
  /// not resolve (no source path, or line 0).
  static bool _isUserFrame(StackFrame frame) {
    final path = frame.filePath;
    return path.isNotEmpty && !path.startsWith('dart:') && frame.line > 0;
  }

  /// VM id of the implicit `main` entry breakpoint, or `null` when none is
  /// installed. Exposed so tests can verify it survives gutter edits/clears.
  @visibleForTesting
  String? get entryBreakpointId => _entryBreakpointId;

  @visibleForTesting
  set entryBreakpointId(String? id) => _entryBreakpointId = id;

  /// Last path segment of [path], used for compact Console banners.
  static String _basename(String path) {
    final normalized = path.replaceAll(r'\', '/');
    final index = normalized.lastIndexOf('/');
    return index == -1 ? normalized : normalized.substring(index + 1);
  }

  @override
  Future<void> stopDebugging() async {
    _invalidateStops();
    _lastResumeStep = null;
    await _eventSubscription?.cancel();
    _eventSubscription = null;

    await _client?.dispose();
    _client = null;
    _isolateId = null;
    _vmBreakpointIds.clear();
    _entryBreakpointId = null;
    _debuggedScriptPath = null;

    final process = _process;
    _process = null;
    process?.kill(ProcessSignal.sigkill);

    await _cleanupTemp();

    final wasActive = state != DebugState.inactive;
    _clearWatches();
    state = DebugState.inactive;
    currentPausedLine = null;
    variables.clear();
    callStack.clear();
    if (wasActive) emitOutput('[Dart debugging stopped]');
    if (!_disposed) notifyListeners();
  }

  Future<void> _cleanupTemp() async {
    final dir = _tempDirectory;
    _tempDirectory = null;
    if (dir == null) return;
    try {
      final directory = Directory(dir);
      if (await directory.exists()) await directory.delete(recursive: true);
    } catch (e) {
      debugPrint('[DartDebugger] Failed to clean temp dir: $e');
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _invalidateStops();
    unawaited(stopDebugging());
    super.dispose();
  }
}

/// One `getObject` fetch session belonging to the current stop.
class _ActiveFetch {
  final Completer<void> settled = Completer<void>();
  Timer? timer;
  int remaining = 0;

  void complete() {
    if (!settled.isCompleted) settled.complete();
  }

  void cancel() {
    timer?.cancel();
    complete();
  }
}

/// A parsed stack snapshot, before variable contents are fetched.
class _ParsedStack {
  _ParsedStack({
    required this.userFrames,
    required this.variables,
    required this.line,
    required this.filePath,
  });

  final List<StackFrame> userFrames;
  final List<_VariableSlot> variables;
  final int line;
  final String filePath;
}

/// A variable whose display text may still be filled in by `getObject`.
class _VariableSlot {
  _VariableSlot({
    required this.name,
    required this.type,
    required this.value,
    required this.className,
    this.objectId,
    this.fetchCount,
    this.raw,
    this.signed,
  });

  final String name;
  final String type;
  String value;
  final String className;
  final String? objectId;
  final int? fetchCount;
  String? raw;
  bool? signed;
}
