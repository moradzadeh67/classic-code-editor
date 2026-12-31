import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/language_config.dart';
import '../utils/sanitizer_report.dart';
import 'file_service.dart';
import 'tool_path_resolver.dart';

/// Source of a tiny constructor-only translation unit that switches C stdio's
/// stdout to unbuffered mode.
///
/// `Process.start` hands the program a pipe, and C stdio is **fully buffered**
/// on a pipe, so `printf("Enter numbers: ")` without a newline sits in the
/// buffer until the program exits (or 4 KB fill up). The Console therefore
/// showed nothing while the program was blocked in `scanf`, and the user could
/// not tell that it was waiting for input.
///
/// The fix is compiled **alongside** the user's file, never prepended to it:
/// `__attribute__((constructor))` runs before `main`, so the prompt is flushed
/// the moment it is printed, and every error line still points at the user's
/// own line numbers.
/// Command-line arguments Run passes to `python3` for [scriptPath]: always
/// unbuffered (`-u`), so output reaches the Console as soon as it is printed.
List<String> pythonRunArguments(String scriptPath) => <String>[
  '-u',
  scriptPath,
];

/// Extra compiler flags of `Run with Memory Check`: AddressSanitizer and
/// UndefinedBehaviorSanitizer, with frame pointers and line numbers for the
/// report. Apple's ASan does not check leaks, so none are promised.
const List<String> kMemoryCheckFlags = <String>[
  '-g',
  '-O1',
  '-fno-omit-frame-pointer',
  '-fsanitize=address,undefined',
];

/// Most program output kept for the sanitizer report of a checked run.
const int kMemoryCaptureLimit = 200000;

/// How long a checked run waits for stdout and stderr to close after the
/// process has exited, so a stream that never closes cannot hang the Console.
const Duration kMemoryStreamGrace = Duration(seconds: 2);

const String kStdoutUnbufferSource = '''
#include <stdio.h>

__attribute__((constructor)) static void ide_unbuffer(void) {
  setvbuf(stdout, NULL, _IONBF, 0);
}
''';

/// A unified service responsible for executing code in multiple languages
/// (Dart, Python, C, C++) by determining the configuration based on file extension,
/// compiling if necessary, capturing stdout/stderr streams, and managing process lifecycle.
class LanguageRunnerService extends ChangeNotifier {
  Process? _process;
  final StreamController<String> _outputController =
      StreamController<String>.broadcast();

  /// Fires when the Console must drop everything it is showing. Kept apart from
  /// [outputStream] so a listener can never mistake it for program output.
  final StreamController<void> _clearController =
      StreamController<void>.broadcast();
  bool _isRunning = false;
  int? _exitCode;
  String _preferredLanguage = 'Auto';

  /// The sanitizer summary of the last `Run with Memory Check`, or null.
  SanitizerSummary? _memoryReport;
  String? _memoryReportPath;

  /// The name of the tab being run when it has no path yet, so the memory
  /// check link can still find it.
  String? _unsavedTabName;

  /// Set by [stopExecution]: a run the user stopped reports no memory check.
  bool _stoppedByUser = false;

  Stream<String> get outputStream => _outputController.stream;

  /// The summary of the last checked run, null when it was clean or not run.
  SanitizerSummary? get memoryReport => _memoryReport;

  /// The file that the checked run executed, for the Console's link.
  String? get memoryReportPath => _memoryReportPath;

  /// Emits whenever the Console should be emptied (before a new run starts).
  Stream<void> get clearStream => _clearController.stream;
  bool get isRunning => _isRunning;
  int? get exitCode => _exitCode;

  /// The language currently forced from the toolbar dropdown, or `'Auto'`.
  String get preferredLanguage => _preferredLanguage;

  void setPreferredLanguage(String language) {
    _preferredLanguage = language;
    notifyListeners();
  }

  /// Pushes a single line of externally produced text (for example a debugger
  /// tracing notice) onto the shared [outputStream] so the Console panel shows
  /// it alongside normal program output.
  ///
  /// This is an additive hook: the runner keeps owning its process, while other
  /// services can contribute to the same console stream without touching it.
  void emitOutput(String line) {
    if (!_outputController.isClosed) {
      _outputController.add(line);
    }
  }

  /// Empties the Console.
  ///
  /// Every run calls this first, so the previous program's output — and the blue
  /// `[Running C++ ...]` banner that belongs to it — can never sit above the new
  /// program's output, even when the language changed in between.
  void clearConsole() {
    final hadReport = _memoryReport != null;
    _memoryReport = null;
    _memoryReportPath = null;
    if (hadReport) notifyListeners();
    if (!_clearController.isClosed) {
      _clearController.add(null);
    }
  }

  /// Awaited by every Run entry point (toolbar, menu, F5) before the code is
  /// read, so the shell can save an edited Python file first.
  Future<void> Function()? beforeRun;

  Future<void> runActiveFile(
    FileService fileService, {
    bool memoryCheck = false,
  }) async {
    await beforeRun?.call();
    final tab = fileService.activeTab;
    final content = tab?.content ?? fileService.fileContent;
    _unsavedTabName = tab?.filePath == null ? tab?.fileName : null;
    if (content.isNotEmpty) {
      // The tab's own choice, not an app-wide one: another tab's dropdown
      // value can never be applied to this buffer.
      await runCode(
        tab?.filePath ?? fileService.currentFilePath,
        content,
        preferredLanguage: tab?.languageOverride ?? 'Auto',
        memoryCheck: memoryCheck,
      );
    }
  }

  LanguageResolution _resolve(
    String? filePath,
    String content, {
    String? preferredLanguage,
  }) => resolve(
    filePath,
    content,
    preferredLanguage: preferredLanguage ?? _preferredLanguage,
  );

  /// Resolves the [LanguageConfig] for [filePath]/[content].
  ///
  /// When [preferredLanguage] is not `'Auto'` the manual dropdown selection
  /// wins; otherwise the file extension is consulted and, for unsaved buffers,
  /// the content is sniffed. Exposed statically so the debugger dispatcher can
  /// reuse the exact same rules and Run/Debug never disagree about a file.
  static LanguageConfig resolveLanguage(
    String? filePath,
    String content, {
    String preferredLanguage = 'Auto',
  }) =>
      resolve(filePath, content, preferredLanguage: preferredLanguage).language;

  /// The one resolver: language **and** mismatch reason.
  ///
  /// The runner, `MultiLanguageHighlighter.createController` and
  /// `PanelLayout._detectLanguageExt` all call this, so Run/Debug, the colors
  /// and the logo can never disagree about a buffer.
  static LanguageResolution resolve(
    String? filePath,
    String content, {
    String preferredLanguage = 'Auto',
  }) => LanguageConfig.resolve(
    filePath,
    content,
    preferredLanguage: preferredLanguage,
  );

  /// Where Console input goes while no Run process owns stdin (a debug
  /// session). The shell wires it to the active debugger; returns whether the
  /// line was delivered.
  bool Function(String line)? debugInputSink;

  /// Whether [debugInputSink] can take a line right now.
  bool Function()? debugInputAvailable;

  /// Whether the Console input bar should be enabled: a Run process or a
  /// debug session is waiting for stdin.
  bool get acceptsInput =>
      (_process != null && _isRunning) ||
      (debugInputAvailable?.call() ?? false);

  /// Call when [debugInputAvailable] may have changed (a debugger started or
  /// stopped), so the Console re-reads [acceptsInput].
  void refreshInputAvailability() => notifyListeners();

  /// Sends user input to stdin of the active process, or to the debugged
  /// program when only a debug session is running.
  void sendInput(String input) {
    if (_process != null && _isRunning) {
      try {
        _process!.stdin.writeln(input);
        _outputController.add('> $input\n');
      } catch (e) {
        debugPrint('Error sending input to stdin: $e');
      }
      return;
    }
    debugInputSink?.call(input);
  }

  Future<String> _findExecutable(String name) async {
    // Same lookup the language servers use: absolute candidates, the user's
    // login-shell PATH, then the common install locations. An app opened from
    // Finder never inherits the shell PATH, so a bare `which` misses `dart`.
    final resolved = await ToolPathResolver.instance.find(name);
    if (resolved != null) return resolved;
    return name;
  }

  /// The PATH every child process gets, so `dart`, `clang` and `python3`
  /// resolve as they do in the user's terminal.
  Future<Map<String, String>> _childEnvironment() =>
      ToolPathResolver.instance.processEnvironment();

  /// Executes code for the given [filePath] and [content].
  /// Supports Dart, Python, C, and C++.
  ///
  /// With [memoryCheck] (C and C++ only) the program is built with
  /// AddressSanitizer and UBSan, and its output is parsed afterwards into
  /// [memoryReport]. A normal run is unchanged.
  Future<void> runCode(
    String? filePath,
    String content, {
    String? preferredLanguage,
    bool memoryCheck = false,
  }) async {
    debugPrint('=== LanguageRunnerService.runCode called ===');
    debugPrint('File path: $filePath, content length: ${content.length}');

    if (_isRunning) {
      debugPrint('Already running, returning');
      return;
    }

    // A new run starts from a clean Console (see [clearConsole]), which also
    // drops the previous memory report.
    clearConsole();
    _stoppedByUser = false;

    // A buffer whose content clearly belongs to another language is never
    // compiled or run: one line instead of a compiler shouting at foreign text.
    final resolution = _resolve(
      filePath,
      content,
      preferredLanguage: preferredLanguage,
    );
    if (resolution.hasMismatch) {
      _isRunning = false;
      _exitCode = null;
      notifyListeners();
      _outputController.add(
        resolution.mismatchMessage(
          fileName: filePath?.split(RegExp(r'[\\/]')).last ?? filePath,
        ),
      );
      return;
    }

    final config = resolution.language;
    final memory = _memoryRunFor(config, filePath, memoryCheck: memoryCheck);
    if (memoryCheck && memory == null) {
      _outputController.add('[Memory check is for C and C++ only.]\n');
      return;
    }

    _isRunning = true;
    _exitCode = null;
    notifyListeners();

    debugPrint('Using language config: ${config.displayName}');

    Directory? tempDir;
    try {
      tempDir = Directory.systemTemp.createTempSync('borland_runner_');

      switch (config.extension) {
        case '.dart':
          await _runDart(tempDir, content);
          break;
        case '.py':
          await _runPython(tempDir, filePath, content);
          break;
        case '.c':
          await _runC(tempDir, content, memory: memory);
          break;
        case '.cpp':
          await _runCpp(tempDir, content, memory: memory);
          break;
        case '.s':
          await _runAsm(tempDir, content);
          break;
        default:
          await _runDart(tempDir, content);
          break;
      }
    } catch (e) {
      debugPrint('Error in runCode: $e');
      _outputController.add('\n[Error: $e]\n');
    } finally {
      _isRunning = false;
      _process = null;
      notifyListeners();

      try {
        if (tempDir != null && tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      } catch (e) {
        // Ignore cleanup errors
      }
    }
  }

  Future<void> _runDart(Directory tempDir, String content) async {
    final tempFile = File('${tempDir.path}/main.dart');
    await tempFile.writeAsString(content);

    final dartExec = await _findExecutable('dart');
    _outputController.add('[Running Dart...]\n');

    _process = await Process.start(
      dartExec,
      ['run', tempFile.path],
      workingDirectory: tempDir.path,
      environment: await _childEnvironment(),
    );

    await _listenToProcess(_process!);
  }

  /// The Python 3 command: `python3` on macOS / Linux; on Windows the first of
  /// `python` and `py -3` that really runs (the Microsoft Store stub named
  /// `python` opens the Store and does not count). Null when none works.
  Future<(String, List<String>)?> _pythonCommand() async {
    final candidates = Platform.isWindows
        ? <(String, List<String>)>[
            ('python', <String>[]),
            ('py', <String>['-3']),
          ]
        : <(String, List<String>)>[
            (await _findExecutable('python3'), <String>[]),
          ];
    final environment = await _childEnvironment();
    for (final (exe, prefix) in candidates) {
      try {
        final check = await Process.run(exe, <String>[
          ...prefix,
          '--version',
        ], environment: environment);
        final text = '${check.stdout}${check.stderr}';
        if (check.exitCode == 0 && text.startsWith('Python')) {
          return (exe, prefix);
        }
      } on ProcessException {
        continue;
      }
    }
    return null;
  }

  Future<void> _runPython(
    Directory tempDir,
    String? filePath,
    String content,
  ) async {
    final python = await _pythonCommand();
    if (python == null) {
      _outputController.add(
        Platform.isWindows
            ? '\n[Error: Python not found. Install Python 3 from python.org and tick "Add Python to PATH".]\n'
            : '\n[Error: python3 not found. Please ensure Python 3 is installed and in your PATH.]\n',
      );
      return;
    }
    final pythonExec = python.$1;
    final pythonPrefix = python.$2;

    String scriptPath;
    final String runWorkDir;
    if (filePath != null && File(filePath).existsSync()) {
      scriptPath = filePath;
      runWorkDir = File(filePath).parent.path;
    } else {
      final tempFile = File('${tempDir.path}/main.py');
      await tempFile.writeAsString(content);
      scriptPath = tempFile.path;
      runWorkDir = tempDir.path;
    }

    _outputController.add('[Running Python 3...]\n');

    // `-u`: unbuffered stdout/stderr, as the Python debugger already does.
    // The Console is a pipe, so without it Python holds every `print` in a
    // block buffer: a menu printed before `sys.stdin.readline()` (or a prompt
    // with `end=""`) never appeared and the program looked hung. C/C++ get the
    // same guarantee from [kStdoutUnbufferSource].
    _process = await Process.start(
      pythonExec,
      <String>[...pythonPrefix, ...pythonRunArguments(scriptPath)],
      workingDirectory: runWorkDir,
      environment: await _childEnvironment(),
    );

    await _listenToProcess(_process!);
  }

  /// The checked run for [config], or null when no check applies (a normal run,
  /// or a language other than C and C++).
  _MemoryRun? _memoryRunFor(
    LanguageConfig config,
    String? filePath, {
    required bool memoryCheck,
  }) {
    if (!memoryCheck) return null;
    switch (config.extension) {
      case '.c':
        return _MemoryRun('main.c', filePath ?? _unsavedTabName);
      case '.cpp':
        return _MemoryRun('main.cpp', filePath ?? _unsavedTabName);
      default:
        return null;
    }
  }

  Future<void> _runC(
    Directory tempDir,
    String content, {
    _MemoryRun? memory,
  }) async {
    final clangExec = await _findExecutable('clang');

    final sourceFile = File('${tempDir.path}/main.c');
    await sourceFile.writeAsString(content);
    // Unbuffered stdout for the *program*, as a second compilation unit: the
    // user's file keeps its own bytes and line numbers (see
    // [kStdoutUnbufferSource]).
    final unbufferFile = File('${tempDir.path}/ide_unbuffer.c');
    await unbufferFile.writeAsString(kStdoutUnbufferSource);
    final execFile = '${tempDir.path}/main_c_exec';

    _outputController.add('[Compiling C code with clang...]\n');

    try {
      final compileProcess = await Process.run(
        clangExec,
        [
          if (memory != null) ...kMemoryCheckFlags,
          '-o',
          execFile,
          sourceFile.path,
          unbufferFile.path,
        ],
        workingDirectory: tempDir.path,
        environment: await _childEnvironment(),
      );

      if (compileProcess.stdout.toString().isNotEmpty) {
        _outputController.add(compileProcess.stdout.toString());
      }
      if (compileProcess.stderr.toString().isNotEmpty) {
        _outputController.add(compileProcess.stderr.toString());
      }

      if (compileProcess.exitCode != 0) {
        _outputController.add(
          '\n[Compilation failed with code ${compileProcess.exitCode}]\n',
        );
        return;
      }
    } catch (e) {
      _outputController.add(
        '\n[Error: clang compiler not found ($e). Please install clang/GCC.]\n',
      );
      return;
    }

    _outputController.add('[Running C executable...]\n');

    _process = await Process.start(
      execFile,
      [],
      workingDirectory: tempDir.path,
      environment: await _childEnvironment(),
      includeParentEnvironment: true,
    );

    await _listenToProcess(_process!, memory: memory);
  }

  Future<void> _runCpp(
    Directory tempDir,
    String content, {
    _MemoryRun? memory,
  }) async {
    final clangCppExec = await _findExecutable('clang++');

    final sourceFile = File('${tempDir.path}/main.cpp');
    await sourceFile.writeAsString(content);
    // Same helper as C, compiled with clang++ (see [kStdoutUnbufferSource]).
    final unbufferFile = File('${tempDir.path}/ide_unbuffer.cpp');
    await unbufferFile.writeAsString(kStdoutUnbufferSource);
    final execFile = '${tempDir.path}/main_cpp_exec';

    _outputController.add('[Compiling C++ code with clang++...]\n');

    try {
      final compileProcess = await Process.run(
        clangCppExec,
        [
          '-std=c++17',
          if (memory != null) ...kMemoryCheckFlags,
          '-o',
          execFile,
          sourceFile.path,
          unbufferFile.path,
        ],
        workingDirectory: tempDir.path,
        environment: await _childEnvironment(),
      );

      if (compileProcess.stdout.toString().isNotEmpty) {
        _outputController.add(compileProcess.stdout.toString());
      }
      if (compileProcess.stderr.toString().isNotEmpty) {
        _outputController.add(compileProcess.stderr.toString());
      }

      if (compileProcess.exitCode != 0) {
        _outputController.add(
          '\n[Compilation failed with code ${compileProcess.exitCode}]\n',
        );
        return;
      }
    } catch (e) {
      _outputController.add(
        '\n[Error: clang++ compiler not found ($e). Please install clang/GCC.]\n',
      );
      return;
    }

    _outputController.add('[Running C++ executable...]\n');

    _process = await Process.start(
      execFile,
      [],
      workingDirectory: tempDir.path,
      environment: await _childEnvironment(),
      includeParentEnvironment: true,
    );

    await _listenToProcess(_process!, memory: memory);
  }

  Future<bool> _isAppleSilicon() async {
    if (!Platform.isMacOS) return false;
    try {
      final res = await Process.run('uname', ['-m']);
      return res.stdout.toString().trim() == 'arm64';
    } catch (_) {
      return false;
    }
  }

  Future<void> _runAsm(Directory tempDir, String content) async {
    if (!await _isAppleSilicon()) {
      _outputController.add(
        '[ARM64 Assembly requires Apple Silicon macOS and clang.]\n',
      );
      return;
    }

    final clangExec = await _findExecutable('clang');
    if (clangExec.isEmpty) {
      _outputController.add(
        '[ARM64 Assembly requires clang. clang not found in PATH.]\n',
      );
      return;
    }

    final sourceFile = File('${tempDir.path}/main.s');
    await sourceFile.writeAsString(content);
    final execFile = '${tempDir.path}/main_asm_exec';

    _outputController.add('[Compiling ARM64 assembly with clang...]\n');

    try {
      final compileProcess = await Process.run(
        clangExec,
        ['-arch', 'arm64', '-g', '-o', execFile, sourceFile.path],
        workingDirectory: tempDir.path,
        environment: await _childEnvironment(),
      );

      if (compileProcess.stdout.toString().isNotEmpty) {
        _outputController.add(compileProcess.stdout.toString());
      }
      if (compileProcess.stderr.toString().isNotEmpty) {
        _outputController.add(compileProcess.stderr.toString());
      }

      if (compileProcess.exitCode != 0) {
        _outputController.add(
          '\n[Compilation failed with code ${compileProcess.exitCode}]\n',
        );
        return;
      }
    } catch (e) {
      _outputController.add('\n[Error: clang compiler failed ($e)]\n');
      return;
    }

    _outputController.add('[Running ARM64 assembly executable...]\n');

    _process = await Process.start(
      execFile,
      [],
      workingDirectory: tempDir.path,
      environment: await _childEnvironment(),
      includeParentEnvironment: true,
    );

    await _listenToProcess(_process!);
  }

  /// Streams the process to the Console. A checked run ([memory] set) also keeps
  /// a bounded copy of the output and parses it once both streams are closed.
  Future<int> _listenToProcess(Process process, {_MemoryRun? memory}) async {
    final captured = StringBuffer();
    final stdoutDone = Completer<void>();
    final stderrDone = Completer<void>();

    void capture(String output) {
      if (memory == null) return;
      final room = kMemoryCaptureLimit - captured.length;
      if (room <= 0) return;
      captured.write(output.length > room ? output.substring(0, room) : output);
    }

    process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(
          (output) {
            _outputController.add(output);
            capture(output);
          },
          onDone: () {
            if (!stdoutDone.isCompleted) stdoutDone.complete();
          },
        );

    process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(
          (output) {
            _outputController.add(output);
            capture(output);
          },
          onDone: () {
            if (!stderrDone.isCompleted) stderrDone.complete();
          },
        );

    final code = await process.exitCode;
    if (!_stoppedByUser) {
      // The last error lines may still be in the pipes, and the exit line must
      // come after them: wait for both to close, but never longer than the
      // grace period.
      await Future.wait<void>([stdoutDone.future, stderrDone.future])
          .timeout(kMemoryStreamGrace, onTimeout: () => const <void>[]);
    }
    _exitCode = code;
    _outputController.add('\n[Process exited with code: $_exitCode]\n');
    _isRunning = false;
    notifyListeners();
    if (memory != null && !_stoppedByUser) {
      _finishMemoryCheck(memory, captured.toString());
    }
    return code;
  }

  /// Parses the output of a checked run: a summary for the Console link, or
  /// the one clean line when the sanitizers reported nothing.
  void _finishMemoryCheck(_MemoryRun memory, String output) {
    final summary = parseSanitizerReport(
      output,
      sourceFileName: memory.sourceName,
    );
    if (summary == null) {
      _outputController.add('[Memory check: no errors found]\n');
      return;
    }
    _memoryReport = summary;
    _memoryReportPath = memory.path;
    notifyListeners();
  }

  /// Stops the currently running execution process if active.
  void stopExecution() {
    if (_process != null && _isRunning) {
      _stoppedByUser = true;
      _process!.kill();
      _isRunning = false;
      _outputController.add('\n[Process stopped by user]\n');
      notifyListeners();
    }
  }

  @override
  void dispose() {
    stopExecution();
    _outputController.close();
    _clearController.close();
    super.dispose();
  }
}

/// One checked run: the file name the sanitizer report cites (`main.c` or
/// `main.cpp`) and the file the user ran, for the Console's link.
class _MemoryRun {
  const _MemoryRun(this.sourceName, this.path);

  final String sourceName;
  final String? path;
}
