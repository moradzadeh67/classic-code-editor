import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;

import '../models/debugger_models.dart';
import 'arm64_asm_parser.dart';
import 'c_debugger.dart';
import 'tool_path_resolver.dart';
import 'debugger_environment.dart';
import 'debugger_snapshot.dart';

/// A debugger implementation for ARM64 Assembly (`.s` files) on Apple Silicon macOS.
///
/// Drives LLDB for Assembly code, extracting CPU registers (`x0`..`x28`, `fp`, `lr`,
/// `sp`, `pc`, `cpsr`) and single-instruction disassembly at PC, providing
/// instruction-level stepping (`thread step-inst`, `thread step-inst-over`),
/// and resolving line breakpoints and pause locations via source address mapping.
///
/// # Why we map addresses ourselves
///
/// Apple's toolchain cannot emit a DWARF line table for a hand-written `.s`
/// file, so LLDB has no source lines for it and `breakpoint set --line` never
/// resolves. [Arm64AsmParser] therefore computes the byte offset of every
/// instruction relative to the entry symbol (`_main`/`main`), and this class
/// translates those offsets into absolute addresses once the program is
/// running:
///
/// ```text
/// entry stop (breakpoint on `main`)   ->  base = <load address of main>
/// gutter breakpoint on line N         ->  breakpoint set -a <base + offset(N)>
/// reached stop with pc                ->  line = offsetToLine(pc - base)
/// ```
///
/// `-a` (absolute address) is used instead of `-R` (address slide) because
/// `-R` only accepts an *unsigned* slide: a breakpoint on a helper assembled
/// before `_main` needs a negative delta, which `-R` mangles into an unrelated
/// address.
class AsmDebugger extends CDebugger {
  AsmDebugger({super.clangPath = 'clang', super.lldbPath = 'lldb'});

  /// Assembly is stepped one instruction at a time, not one source line, so
  /// `Run > Animate` is not offered for it.
  @override
  bool get supportsAnimation => false;

  /// The `variables` collected at a stop are CPU registers (`x0`..`x28`, `fp`,
  /// `lr`, `sp`, `pc`, `cpsr`), so the sidebar shows them in a Registers tab.
  @override
  bool get showsRegisters => true;

  /// Assembly statements are not expressions, so Watch is not offered.
  @override
  bool get supportsWatch => false;

  /// ARM64 breakpoints are not conditional: no `--condition` is sent to lldb,
  /// and the gutter offers no Condition... entry.
  @override
  bool get supportsBreakpointConditions => false;

  /// The Bytes view takes a register, a label or an address, with an optional
  /// `+N` / `-N`. No expression is evaluated.
  @override
  bool get supportsBytes => true;

  @override
  void onBytesRequestChanged() {
    if (lldbProcess == null) return;
    enqueueLldbUnit('bytes', <String>['borland_bytes ${encodeBytesRequest()}']);
  }

  Set<String> _changedRegisters = <String>{};
  List<StackWord> _stackWords = const <StackWord>[];

  /// Registers and stack words of the previous stop, to mark what changed.
  Map<String, String> _previousRegisters = <String, String>{};
  Map<int, String> _previousStack = <int, String>{};
  int? _previousSp;

  @override
  Set<String> get changedRegisters =>
      Set<String>.unmodifiable(_changedRegisters);

  @override
  List<StackWord> get stackWords => List<StackWord>.unmodifiable(_stackWords);

  Arm64AsmMap? _asmMap;
  int? _baseAddress;
  int? _entryLine;
  int? _minOffset;
  int? _maxOffset;

  /// Source line -> lldb breakpoint id, for the breakpoints this session owns.
  ///
  /// Only these ids are ever deleted, so a resync can never hit lldb's
  /// "No breakpoints exist to be deleted" path or remove the entry breakpoint.
  final Map<int, int> _lineBreakpointIds = <int, int>{};

  /// Lines whose `breakpoint set` reply has not arrived yet, in issue order.
  final List<int> _pendingBreakpointLines = <int>[];

  /// Absolute addresses the current gutter breakpoints resolve to.
  ///
  /// Exposed so a test can prove the offset base without driving lldb.
  @visibleForTesting
  final List<int> plannedBreakpointAddresses = <int>[];

  /// Parsed address map for the active assembly source.
  @visibleForTesting
  Arm64AsmMap? get asmMap => _asmMap;

  /// Load address of `main` in the running process, known after the entry stop.
  @visibleForTesting
  int? get mainAddress => _baseAddress;

  /// lldb id of the implicit entry breakpoint, null until lldb reports it.
  @visibleForTesting
  int? get entryBreakpointLldbId => entryBreakpointId;

  @override
  String get debuggerLabel => 'ARM64 Assembly';

  bool _isAppleSiliconSync() {
    if (!Platform.isMacOS) return false;
    try {
      final res = Process.runSync('uname', ['-m']);
      return res.stdout.toString().trim() == 'arm64';
    } catch (_) {
      return false;
    }
  }

  /// ARM64 frames are jump-only: no variables of another frame are shown.
  @override
  bool get supportsFrameSelection => false;

  @override
  Future<void> startDebugging(String filePath, {String? content}) async {
    if (state == DebugState.running || state == DebugState.paused) {
      debugPrint('AsmDebugger: already $state, ignoring start');
      return;
    }
    debugPrint('AsmDebugger: start ($state) for $filePath');

    _resetSessionBookkeeping();

    try {
      sourcePath = filePath;
      final source = await _prepareSourceAsm(filePath, content);
      if (source != null) {
        compiledSource = source;
        try {
          final fileContent = await File(source).readAsString();
          _loadAsmMap(fileContent);
        } catch (e) {
          debugPrint('AsmDebugger: error parsing asm source: $e');
        }
      }
    } catch (e) {
      debugPrint('AsmDebugger: error preparing source: $e');
    }

    if (DebuggerEnvironment.shouldShortCircuit) {
      currentPausedLine = null;
      state = DebugState.running;
      emitOutput('[Debugging ARM64 Assembly: ${_basename(filePath)}]');
      notifyListeners();
      return;
    }

    if (!_isAppleSiliconSync()) {
      emitOutput(
        '[ARM64 Assembly requires Apple Silicon macOS and clang/lldb.]',
      );
      state = DebugState.stopped;
      notifyListeners();
      return;
    }

    try {
      final source = compiledSource;
      if (source == null) {
        emitOutput(
          '[Assembly debugging failed: no source available for "$filePath"]',
        );
        state = DebugState.stopped;
        notifyListeners();
        return;
      }

      final executable = await _compileAsm(source);
      if (executable == null) {
        state = DebugState.stopped;
        notifyListeners();
        return;
      }

      final process = await Process.start(lldbPath, <String>[
        executable,
      ], environment: await ToolPathResolver.instance.processEnvironment());
      lldbProcess = process;
      resetLldbQueue();
      exitHandled = false;
      state = DebugState.running;
      currentPausedLine = null;
      emitOutput('[Debugging ARM64 Assembly: ${_basename(source)}]');
      notifyListeners();

      watchStreams(process);
      watchExit(process);
      await configureAsm(source);
    } catch (e) {
      emitOutput('[Failed to start ARM64 Assembly debug session: $e]');
      state = DebugState.stopped;
      notifyListeners();
    }
  }

  /// Clears everything that describes a *previous* lldb process.
  ///
  /// Without this a second Debug session tries to delete the first session's
  /// breakpoint ids, and lldb answers with one `error: No breakpoints exist to
  /// be deleted.` per id.
  void _resetSessionBookkeeping() {
    _baseAddress = null;
    _mnemonic = '';
    _inSource = false;
    _leaving = false;
    _changedRegisters = <String>{};
    _stackWords = const <StackWord>[];
    _previousRegisters = <String, String>{};
    _previousStack = <int, String>{};
    _previousSp = null;
    _lineBreakpointIds.clear();
    _pendingBreakpointLines.clear();
    entryBreakpointId = null;
    awaitingEntryBreakpointId = false;
    lldbBreakpointIds.clear();
  }

  void _loadAsmMap(String source) {
    _sourceLines = const LineSplitter().convert(source);
    final map = Arm64AsmParser.parse(source);
    _asmMap = map;
    _entryLine = map.entryLine;
    if (map.offsetToLineMap.isEmpty) {
      _minOffset = null;
      _maxOffset = null;
    } else {
      final offsets = map.offsetToLineMap.keys;
      _minOffset = offsets.reduce((a, b) => a < b ? a : b);
      _maxOffset = offsets.reduce((a, b) => a > b ? a : b);
    }
  }

  Future<String?> _prepareSourceAsm(String filePath, String? content) async {
    final file = File(filePath);
    if (await file.exists()) return file.absolute.path;
    if (content == null || content.trim().isEmpty) return null;

    final dir = await newTempDirectory('borland_asm_source_');
    final source = File('${dir.path}${Platform.pathSeparator}main.s');
    await source.writeAsString(content);
    return source.path;
  }

  Future<String?> _compileAsm(String source) async {
    final dir = await newTempDirectory('borland_asm_build_');
    final executable = '${dir.path}${Platform.pathSeparator}borland_asm_exec';
    final arguments = <String>[
      '-g',
      '-arch',
      'arm64',
      '-o',
      executable,
      source,
    ];

    emitOutput('[Compiling ARM64 assembly with ${_basename(clangPath)}...]');

    final ProcessResult result;
    try {
      result = await Process.run(
        clangPath,
        arguments,
        environment: await ToolPathResolver.instance.processEnvironment(),
      );
    } catch (e) {
      emitOutput('[ARM64 Assembly requires clang ($e).]');
      return null;
    }

    emitBlock(result.stdout is String ? result.stdout as String : '');
    emitBlock(result.stderr is String ? result.stderr as String : '');

    if (result.exitCode != 0) {
      emitOutput('[Compilation failed with code ${result.exitCode}]');
      return null;
    }
    return executable;
  }

  Future<void> configureAsm(String source) async {
    final scriptDir = await newTempDirectory('borland_asm_lldb_');
    final scriptFile = File(
      '${scriptDir.path}${Platform.pathSeparator}borland_lldb_asm.py',
    );
    await scriptFile.writeAsString(_asmLldbHelperSource);

    // One queued unit: every command waits for lldb to be idle and is verified
    // with an acknowledgement, so `run` can never be written while lldb is
    // still printing its start-up banner. Not retried - a second `run` would
    // restart the program.
    awaitingEntryBreakpointId = true;
    enqueueLldbUnit('configure', <String>[
      'command script import "${scriptFile.path}"',
      'command script add -f borland_lldb_asm.borland_snapshot borland_snapshot',
      'command script add -f borland_lldb_asm.borland_bytes borland_bytes',
      // The Bytes request set before the session; read at the first stop.
      'borland_bytes ${encodeBytesRequest()}',
      'target stop-hook add -o borland_snapshot',
      // Only one entry breakpoint: lldb already knows the symbol as `main`, and
      // a second `--name _main` breakpoint could only report "no locations".
      'breakpoint set --name main',
      'run',
    ], retryOnTimeout: false);
  }

  /// Re-installs every gutter breakpoint at its absolute address.
  ///
  /// Does nothing until the entry stop has told us where `main` was loaded;
  /// [_handleAsmSnapshot] calls it again at that moment.
  @override
  void resyncBreakpoints() {
    final plan = _planBreakpoints();
    plannedBreakpointAddresses
      ..clear()
      ..addAll(plan.keys);

    final lldb = lldbProcess;
    if (lldb == null) return;

    // The whole resync is one unit, so the retry after a lost acknowledgement
    // repeats the deletes too: it can never leave a duplicate breakpoint.
    final commands = <String>[];
    final entryId = entryBreakpointId;
    for (final id in _lineBreakpointIds.values) {
      if (id == entryId) continue;
      commands.add('breakpoint delete $id');
    }
    _lineBreakpointIds.clear();
    _pendingBreakpointLines.clear();

    plan.forEach((address, line) {
      _pendingBreakpointLines.add(line);
      commands.add('breakpoint set -a 0x${address.toRadixString(16)}');
    });

    enqueueLldbUnit('breakpoints', commands);
  }

  /// Absolute address -> source line for every gutter breakpoint.
  ///
  /// Empty until the entry stop has reported where `main` was loaded, because
  /// the address of an instruction can only be computed from that base.
  Map<int, int> _planBreakpoints() {
    final base = _baseAddress;
    final map = _asmMap;
    if (base == null || map == null) return const <int, int>{};

    final path = sourcePath;
    final lines =
        breakpoints
            .where(
              (bp) => path == null || CDebugger.pathsMatch(bp.filePath, path),
            )
            .map((bp) => bp.line)
            .toSet()
            .toList()
          ..sort();

    // Several source lines can resolve to one instruction (a label plus the
    // instruction on the same line, or a label followed by its body). Dedupe by
    // address so a single location never gets two breakpoints.
    final planned = <int, int>{};
    for (final line in lines) {
      final offset = map.lineToOffset(line);
      if (offset == null) continue;
      planned.putIfAbsent(base + offset, () => line);
    }
    return planned;
  }

  /// The instruction at `pc` of the current stop, and whether that stop is in
  /// the assembled source (not in a library or the system's start-up code).
  String _mnemonic = '';
  bool _inSource = false;

  /// Set while a step is on its way that returns from the source, so a stop
  /// outside it means the program is leaving `main`.
  bool _leaving = false;

  static final RegExp _call = RegExp(r'^bl(r(aa|ab)?z?)?$');
  static final RegExp _return = RegExp(r'^ret(aa|ab)?$');

  void _step(String command) {
    _leaving = _inSource && _return.hasMatch(_mnemonic);
    resumeWithLldb(command);
  }

  @override
  Future<void> stepInto() async => _step('thread step-inst');

  /// Steps *over* only a call. lldb takes every local label (`loop:`) for the
  /// start of a function, so `step-inst-over` on the instruction before one
  /// would run the whole program.
  @override
  Future<void> stepOver() async => _step(
    _call.hasMatch(_mnemonic) ? 'thread step-inst-over' : 'thread step-inst',
  );

  /// `main` has no caller of the user's to return to (lldb refuses the step
  /// and nothing would stop again), so stepping out of it just continues.
  @override
  Future<void> stepOut() async =>
      resumeWithLldb(_inMain ? 'continue' : 'thread step-out');

  /// Whether the paused line belongs to `main`: the last function label above
  /// it is `_main`. Function labels start with `_`; local ones (`loop:`) do not.
  bool get _inMain {
    final line = currentPausedLine;
    if (line == null) return true;
    for (var i = line - 1; i >= 0 && i < _sourceLines.length; i--) {
      final label = _functionLabel.firstMatch(_sourceLines[i]);
      if (label != null) return label.group(1) == '_main';
    }
    return true;
  }

  static final RegExp _functionLabel = RegExp(r'^\s*(_[A-Za-z0-9_$.]*):');
  List<String> _sourceLines = const <String>[];

  @override
  void handleStdoutLine(String line) {
    final bytesAt = line.indexOf(CDebugger.bytesMarker);
    if (bytesAt != -1) {
      if (bytesAt > 0) _handleOutputLine(line.substring(0, bytesAt));
      _handleAsmBytes(line.substring(bytesAt + CDebugger.bytesMarker.length));
      return;
    }
    final marker = line.indexOf(CDebugger.snapshotMarker);
    if (marker != -1) {
      if (marker > 0) _handleOutputLine(line.substring(0, marker));
      _handleAsmSnapshot(
        line.substring(marker + CDebugger.snapshotMarker.length),
      );
      return;
    }
    _handleOutputLine(line);
  }

  /// Publishes a Bytes request made while paused.
  void _handleAsmBytes(String jsonPayload) {
    MemoryBytes? bytes;
    try {
      bytes = DebugSnapshot.parseBytes(json.decode(jsonPayload));
    } on FormatException {
      bytes = null;
    }
    if (bytes == null) {
      emitOutput(
        '[ARM64 Assembly debugger received a malformed bytes payload]',
      );
      return;
    }
    publishBytes(bytes, newStop: false);
    notifyListeners();
  }

  /// Handles one ordinary lldb stdout line (everything but the stop marker).
  void _handleOutputLine(String line) {
    final breakpointId = CDebugger.parseBreakpointId(line);
    if (breakpointId != null) {
      if (awaitingEntryBreakpointId) {
        entryBreakpointId = breakpointId;
        awaitingEntryBreakpointId = false;
      } else if (_pendingBreakpointLines.isNotEmpty) {
        final bpLine = _pendingBreakpointLines.removeAt(0);
        _lineBreakpointIds[bpLine] = breakpointId;
      }
      // "no locations (pending)" and its WARNING are noise: the address is
      // resolved by us, so a pending breakpoint can only be a mistake.
      if (line.contains('where = ')) emitOutput(line);
      return;
    }

    final exitCode = CDebugger.parseExitCode(line);
    if (exitCode != null) {
      emitOutput(line);
      unawaited(_handleAsmExit(exitCode));
      return;
    }

    if (line.trim().isEmpty) return;
    if (_isLldbChatter(line)) return;
    emitOutput(line);
  }

  /// Commands this class feeds to lldb's stdin, as lldb echoes them back.
  static final RegExp _commandEcho = RegExp(
    r'^(breakpoint (set|delete)\s|borland_bytes\s|thread step-inst|thread step-out|continue$|run$|quit$)',
  );

  static bool _isLldbChatter(String line) {
    final trimmed = line.trimLeft();
    if (trimmed.startsWith('(lldb)')) return true;
    if (trimmed.startsWith('* thread #')) return true;
    if (trimmed.startsWith('frame #')) return true;
    // lldb's own disassembly at the stop: "->  0x1000004d0 <+0>: stp ...",
    // the following "0x1000004d4 <+4>: ..." lines and the "exe`main:" header.
    // The stop-hook already prints a single `pc=0x…  <instruction>` line.
    if (trimmed.startsWith('->')) return true;
    if (RegExp(r'^0x[0-9a-fA-F]+\s').hasMatch(trimmed)) return true;
    if (RegExp(r'^[\w.$]+`.+:$').hasMatch(trimmed)) return true;
    if (RegExp(r'^\d+\s+\t').hasMatch(trimmed)) return true;
    if (trimmed.startsWith('^')) return true;
    if (trimmed.toLowerCase().startsWith('warning:')) return true;
    if (trimmed.contains('no locations')) return true;
    // `breakpoint delete` acknowledgement produced by every resync.
    if (RegExp(r'^\d+ breakpoints? deleted').hasMatch(trimmed)) return true;
    // lldb echoes any command that arrives while the inferior is running, so a
    // resync fired from a paused session would print `breakpoint set -a 0x…`.
    if (_commandEcho.hasMatch(trimmed)) return true;
    if (RegExp(r'^Target \d+: \(.*\) stopped\.$').hasMatch(trimmed)) {
      return true;
    }
    if (RegExp(r'^Process \d+ stopped$').hasMatch(trimmed)) return true;
    return false;
  }

  void _handleAsmSnapshot(String jsonPayload) {
    final int? pc;
    final List<StackFrame> frames;
    final List<Variable> registers;
    final String disasm;
    final String reason;
    final String file;
    final int? sp;
    final List<String> words;
    final MemoryBytes? bytes;

    try {
      final decoded = json.decode(jsonPayload) as Map<String, dynamic>;
      pc = _parseHex(decoded['pc'] as String?);
      frames = (decoded['stack'] as List<dynamic>? ?? const []).map((s) {
        final m = s as Map<String, dynamic>;
        return nativeFrame(
          StackFrame(
            name: m['name'] as String? ?? '<unknown>',
            filePath: m['file'] as String? ?? '',
            line: (m['line'] as num?)?.toInt() ?? 0,
            column: 0,
          ),
        );
      }).toList();
      registers = (decoded['vars'] as List<dynamic>? ?? const []).map((v) {
        final m = v as Map<String, dynamic>;
        return Variable(
          name: m['name'] as String? ?? '',
          value: m['value'] as String? ?? '',
          type: m['type'] as String? ?? 'register',
        );
      }).toList();
      disasm = decoded['disasm'] as String? ?? '';
      reason = decoded['reason'] as String? ?? 'stop';
      file = decoded['file'] as String? ?? '';
      sp = _parseHex(decoded['sp'] as String?);
      words = (decoded['words'] as List<dynamic>? ?? const []).cast<String>();
      bytes = DebugSnapshot.parseBytes(decoded);
    } catch (e) {
      emitOutput(
        '[ARM64 Assembly debugger received a malformed stop payload: $e]',
      );
      return;
    }

    // Before `main` is located we only accept the entry stop. Every session
    // first stops in the dynamic loader (`_dyld_start`, stop reason
    // "signal SIGSTOP"); reporting it would flash the arrow onto line 1 and
    // point the address base at an address that is not a symbol.
    if (_baseAddress == null) {
      if (pc == null || frames.isEmpty || !_isEntryFrame(frames.first.name)) {
        return;
      }
      _baseAddress = pc;
      // The slide is known now, so the gutter breakpoints can finally be
      // translated into absolute addresses - still before the user continues.
      resyncBreakpoints();
    }

    _inSource = _isInSource(pc);
    final leftMain = _leaving && !_inSource;
    _leaving = false;
    if (leftMain) {
      // Nothing of the user's is left to step through: let the program end.
      state = DebugState.paused;
      resumeWithLldb('continue');
      return;
    }
    // "pc=0x…  mnemonic operands"
    final parts = disasm.split(RegExp(r'\s+'));
    _mnemonic = parts.length > 1 ? parts[1] : '';

    _markChanges(registers, sp, words);
    publishBytes(bytes, newStop: true);

    currentPausedLine = _lineForPc(pc);
    state = DebugState.paused;

    variables
      ..clear()
      ..addAll(registers);
    callStack
      ..clear()
      ..addAll(frames);

    if (disasm.isNotEmpty) emitOutput(disasm);

    final displayFile = _displaySourceName(file);
    final where = currentPausedLine == null
        ? displayFile
        : '$displayFile:$currentPausedLine';
    emitOutput('[Paused at $where ($reason)]');

    notifyListeners();
  }

  /// Compares this stop's registers and stack with the previous stop's.
  void _markChanges(List<Variable> registers, int? sp, List<String> words) {
    final current = <String, String>{
      for (final register in registers) register.name: register.value,
    };
    // `pc` moves at every step, so marking it would say nothing. Of `cpsr` only
    // the condition flags count: its low bits also move with the stepping.
    Object? shown(String name, String? value) =>
        name == 'cpsr' ? (_parseHex(value) ?? 0) >> 28 : value;
    _changedRegisters = <String>{
      for (final entry in current.entries)
        if (entry.key != 'pc' &&
            _previousRegisters.containsKey(entry.key) &&
            shown(entry.key, _previousRegisters[entry.key]) !=
                shown(entry.key, entry.value))
          entry.key,
    };

    final stack = <int, String>{
      if (sp != null)
        for (var i = 0; i < words.length; i++) sp + 8 * i: words[i],
    };
    final previousSp = _previousSp;
    _stackWords = <StackWord>[
      for (final entry in stack.entries)
        StackWord(
          offset: entry.key - sp!,
          value: entry.value,
          changed: _previousStack.containsKey(entry.key)
              ? _previousStack[entry.key] != entry.value
              : previousSp != null && entry.key < previousSp,
        ),
    ];

    _previousRegisters = current;
    _previousStack = stack;
    _previousSp = sp;
  }

  /// Maps a stopped program counter back to a 1-indexed source line.
  int? _lineForPc(int? pc) {
    final base = _baseAddress;
    final map = _asmMap;
    if (pc == null || base == null || map == null) return _entryLine;

    // Stops outside the assembled unit (stepping into `printf`, a signal, the
    // process epilogue) carry no source line; keep the arrow on the entry.
    if (!_isInSource(pc)) return _entryLine;
    return map.offsetToLine(pc - base) ?? _entryLine;
  }

  bool _isInSource(int? pc) {
    final base = _baseAddress;
    final min = _minOffset;
    final max = _maxOffset;
    if (pc == null || base == null || min == null || max == null) return false;
    return pc - base >= min && pc - base <= max;
  }

  /// Console-facing file name for a stop.
  ///
  /// lldb reports no file for `.s` stops, so the source is named after the buffer
  /// the user is editing. An unsaved buffer has a *label* as its path
  /// ("Untitled"), which reads badly in the Console, so the temp copy that was
  /// actually compiled ("main.s") is preferred in that case.
  String _displaySourceName(String fromSnapshot) {
    if (fromSnapshot.isNotEmpty) return _basename(fromSnapshot);
    final path = sourcePath;
    if (path != null && (path.contains('/') || path.contains(r'\'))) {
      return _basename(path);
    }
    final compiled = compiledSource;
    if (compiled != null) return _basename(compiled);
    if (path != null && path.isNotEmpty) return _basename(path);
    return 'main.s';
  }

  static bool _isEntryFrame(String name) => name == 'main' || name == '_main';

  static int? _parseHex(String? value) {
    if (value == null) return null;
    final cleaned = value.trim().toLowerCase().replaceFirst('0x', '');
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned, radix: 16);
  }

  Future<void> _handleAsmExit(int exitCode) async {
    if (exitHandled) return;
    exitHandled = true;
    emitOutput('[ARM64 Assembly program exited with code $exitCode]');
    await stopDebugging();
  }

  static String _basename(String path) {
    final normalized = path.replaceAll(r'\', '/');
    final index = normalized.lastIndexOf('/');
    return index == -1 ? normalized : normalized.substring(index + 1);
  }
}

const String _asmLldbHelperSource = r'''import json
import re
import sys

import lldb

REGISTER_NAMES = set(
    [f"x{i}" for i in range(29)] + ["fp", "lr", "sp", "pc", "cpsr"]
)


def _path_of(entry):
    spec = entry.GetFileSpec()
    full = getattr(spec, "fullpath", None)
    if not full:
        directory = spec.GetDirectory() or ""
        name = spec.GetFilename() or ""
        full = f"{directory}/{name}" if directory else name
    return full or ""


def _location(entity):
    entry = entity.GetLineEntry() if entity else None
    if entry and entry.IsValid():
        return {
            "file": _path_of(entry),
            "line": entry.GetLine(),
        }
    return {"file": "", "line": 0}


# The Bytes request last sent by the IDE, or None when the view is empty.
_bytes_request = None
_BYTES_COUNT = 64


def _address_of(frame, text):
    # A register, a number or a label, each with an optional +N / -N.
    name = text.strip().lstrip("&$")
    moved = re.match(r"^(.*?\S)\s*([+-])\s*(0x[0-9a-fA-F]+|\d+)$", name)
    if moved:
        step = int(moved.group(3), 0)
        base = _address_of(frame, moved.group(1))
        return base + step if moved.group(2) == "+" else base - step
    register = frame.FindRegister(name)
    if register.IsValid():
        return register.GetValueAsUnsigned()
    try:
        return int(name, 0)
    except ValueError:
        pass
    target = frame.GetThread().GetProcess().GetTarget()
    for found in target.FindSymbols(name):
        address = found.GetSymbol().GetStartAddress().GetLoadAddress(target)
        if address != lldb.LLDB_INVALID_ADDRESS:
            return address
    raise ValueError(f"'{text}' is not a register, a label or an address")


def _bytes_entry(frame):
    # Never raises, so a bad request cannot break a stop.
    expression = _bytes_request["expr"]
    offset = _bytes_request["offset"]
    entry = {"expr": expression, "offset": offset}
    try:
        address = _address_of(frame, expression) + offset
        if not 0 < address < (1 << 64):
            raise ValueError("address is out of range")
        process = frame.GetThread().GetProcess()
        error = lldb.SBError()
        data = b""
        # Byte by byte at the end of a mapping: the readable prefix is shown.
        chunk = process.ReadMemory(address, _BYTES_COUNT, error)
        if error.Success() and chunk is not None:
            data = bytes(chunk)
        else:
            for index in range(_BYTES_COUNT):
                one = process.ReadMemory(address + index, 1, error)
                if not error.Success() or one is None:
                    break
                data += bytes(one)
        if not data:
            raise ValueError("cannot read memory at this address")
        entry["address"] = str(address)
        entry["data"] = data.hex()
    except Exception as failure:  # noqa: BLE001 - shown in the Bytes view
        entry["error"] = str(failure) or "not available"
    return entry


def borland_bytes(debugger, command, result, internal_dict):
    # `borland_bytes <hex>`: the hex is the UTF-8 JSON {"expr", "offset"}.
    global _bytes_request
    _bytes_request = None
    try:
        decoded = json.loads(bytes.fromhex(command.strip()).decode("utf-8"))
        expression = decoded["expr"].strip()
        offset = int(decoded.get("offset", 0))
    except (ValueError, TypeError, KeyError, AttributeError):
        return
    if not expression:
        return
    _bytes_request = {"expr": expression, "offset": offset}
    target = debugger.GetSelectedTarget()
    process = target.GetProcess() if target else None
    if process is None or process.GetState() != lldb.eStateStopped:
        return
    frame = process.GetSelectedThread().GetSelectedFrame()
    payload = {"bytes": _bytes_entry(frame)}
    sys.stdout.write("@@BORLAND_BYTES " + json.dumps(payload) + "\n")
    sys.stdout.flush()


def borland_snapshot(debugger, command, result, internal_dict):
    try:
        _emit_snapshot(debugger)
    except Exception as error:  # noqa: BLE001 - diagnostic path
        sys.stdout.write(f"@@BORLAND_SNAP_ERR {error}\n")
        sys.stdout.flush()


def _stop_reason(thread):
    """Human text for the stop, e.g. "breakpoint 1.1" or "instruction step"."""
    try:
        description = thread.GetStopDescription(256)
    except Exception:  # noqa: BLE001 - older/newer SB API
        description = None
    if description:
        return description
    return f"stop reason {thread.GetStopReason()}"


def _emit_snapshot(debugger):
    target = debugger.GetSelectedTarget()
    process = target.GetProcess() if target else None
    if process is None:
        return
    thread = process.GetSelectedThread()
    if thread is None:
        return
    frame = thread.GetSelectedFrame()

    variables = []
    if frame is not None:
        for reg_set in frame.GetRegisters():
            for reg in reg_set:
                rname = reg.GetName()
                if rname in REGISTER_NAMES:
                    variables.append({
                        "name": rname,
                        "value": reg.GetValue() or "",
                        "type": "register",
                    })

    pc_disasm = ""
    pc_hex = ""
    if frame is not None:
        addr = frame.GetPCAddress()
        if addr and addr.IsValid():
            pc_hex = f"0x{addr.GetLoadAddress(target):x}"
            insts = target.ReadInstructions(addr, 1)
            if insts and len(insts) > 0:
                ins = insts[0]
                mnemonic = ins.GetMnemonic(target) or ""
                operands = ins.GetOperands(target) or ""
                pc_disasm = f"pc={pc_hex}  {mnemonic} {operands}".strip()

    stack = []
    for index in range(thread.GetNumFrames()):
        item = thread.GetFrameAtIndex(index)
        entry = item.GetLineEntry() if item else None
        stack.append({
            "name": (item.GetFunctionName() if item else None) or "<unknown>",
            "file": _path_of(entry) if entry and entry.IsValid() else "",
            "line": entry.GetLine() if entry and entry.IsValid() else 0,
        })

    sp = frame.GetSP() if frame is not None else 0
    words = []
    for index in range(8):
        error = lldb.SBError()
        data = process.ReadMemory(sp + 8 * index, 8, error)
        if not error.Success() or data is None or len(data) != 8:
            break
        words.append(f"0x{int.from_bytes(data, 'little'):016x}")

    location = _location(frame)
    payload = {
        "bytes": _bytes_entry(frame) if _bytes_request else None,
        "sp": f"0x{sp:x}",
        "words": words,
        "file": location["file"],
        "line": location["line"],
        "pc": pc_hex,
        "reason": _stop_reason(thread),
        "vars": variables,
        "stack": stack,
        "disasm": pc_disasm,
    }
    line = "@@BORLAND_SNAP " + json.dumps(payload)
    written = False
    try:
        out = debugger.GetOutputFile() if debugger is not None else None
        if out is not None and out.IsValid():
            out.Write(line + "\n")
            out.Flush()
            written = True
    except Exception:  # noqa: BLE001 - fall back to stdout below
        written = False
    if not written:
        sys.stdout.write(line + "\n")
        sys.stdout.flush()
''';
