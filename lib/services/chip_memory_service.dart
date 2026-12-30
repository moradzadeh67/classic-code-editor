import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/chip_profile.dart';
import '../utils/chip_output_parser.dart';
import '../utils/struct_layout.dart';
import 'debugger_environment.dart';
import 'tool_path_resolver.dart';

/// One struct of an ARM buffer: its layout and, when it could be computed, the
/// size it would have with the members sorted by alignment.
class StructReport {
  /// Creates a struct report.
  const StructReport({required this.layout, this.sortedSize});

  /// Members, offsets and holes read from `ptype /o`.
  final StructLayout layout;

  /// Size in bytes with the members ordered by size, or `null` when the
  /// alignment could not be measured.
  final int? sortedSize;
}

/// Outcome of one memory measurement of a C or C++ buffer for a chip.
///
/// On success [sizes] is set and [errorText] is `null`. On failure [sizes] is
/// `null` and [errorText] holds the message for the user (compiler output with
/// the temp folder removed, a missing tool with its install command, or a
/// time-limit notice).
class ChipMeasurement {
  /// Creates a measurement result. Use [isSuccess] to tell the two apart.
  const ChipMeasurement({
    required this.chip,
    this.sizes,
    this.symbols = const <ChipSymbol>[],
    this.stack = const <StackUsage>[],
    this.structs = const <StructReport>[],
    this.structNote,
    this.errorText,
    this.sourceName,
  });

  /// Struct layouts (ARM only; empty elsewhere or when none were found).
  final List<StructReport> structs;

  /// Why [structs] could not be read, or `null`. Never fails the measurement.
  final String? structNote;

  /// The chip the buffer was measured for.
  final ChipProfile chip;

  /// File name the buffer had in the temp folder; a symbol whose
  /// [ChipSymbol.file] equals it comes from the user's code. `null` when the
  /// measurement failed or had no source name.
  final String? sourceName;

  /// Section sizes of the output, or `null` on failure.
  final SectionSizes? sizes;

  /// Symbols from `nm -S --size-sort -l -C`, largest first.
  final List<ChipSymbol> symbols;

  /// Per-function stack usage read from the `.su` files.
  final List<StackUsage> stack;

  /// Message for the user when the measurement failed, otherwise `null`.
  final String? errorText;

  /// Whether the measurement produced section sizes.
  bool get isSuccess => sizes != null && errorText == null;
}

/// Measures flash and static RAM of a C or C++ buffer for a small chip.
///
/// The buffer is written to a temporary folder (never next to the user's file),
/// compiled with the chip's GNU toolchain and inspected with `size`, `nm` and
/// the `.su` stack files. The folder is removed when the measurement ends.
///
/// AVR links into `out.elf` with `--gc-sections`, so the size is the whole
/// program. ARM and ESP32 compile with `-c` only into `out.o`, so the size is the user's
/// code alone (no startup file, no linker script, no libraries).
///
/// Tools are found through [ToolPathResolver] and started with its
/// `processEnvironment()`. Nothing is installed; a missing tool gives the
/// `brew` command to run instead. Under `FLUTTER_TEST` no real process starts.
class ChipMemoryService {
  ChipMemoryService._();

  /// The shared service used by the app.
  static final ChipMemoryService instance = ChipMemoryService._();

  /// Longest a single compiler or inspection process may run.
  static const Duration processTimeout = Duration(seconds: 20);

  static const Set<String> _cppExtensions = <String>{'cpp', 'cc', 'cxx', 'c++'};

  static const String _gdbName = 'arm-none-eabi-gdb';

  static const String _missingGdbText =
      'Struct layout is off: "$_gdbName" was not found. '
      'Install it in Terminal with:\nbrew install --cask gcc-arm-embedded';

  /// Measures [source] (the editor buffer, not the file on disk) for [chip].
  ///
  /// [languageExt] is `c` or a C++ extension (`cpp`, `cc`, `cxx`). [sourcePath]
  /// is the user's file, when it has one: its name is kept in the temp folder
  /// and its folder is added with `-I` so local headers still resolve.
  Future<ChipMeasurement> measure({
    required ChipProfile chip,
    required String source,
    required String languageExt,
    String? sourcePath,
  }) async {
    if (DebuggerEnvironment.shouldShortCircuit) {
      return ChipMeasurement(
        chip: chip,
        errorText:
            'Chip measurement is off under the unit test runner (FLUTTER_TEST): '
            'no compiler was started.',
      );
    }
    if (source.trim().isEmpty) {
      return ChipMeasurement(
        chip: chip,
        errorText: 'The buffer is empty; there is nothing to measure.',
      );
    }

    final isCpp = _cppExtensions.contains(languageExt.toLowerCase());
    final prefix = chip.toolPrefix;
    final compilerName = '$prefix${isCpp ? 'g++' : 'gcc'}';
    final sizeName = '${prefix}size';
    final nmName = '${prefix}nm';

    final resolver = ToolPathResolver.instance;
    final tools = <String, String>{};
    for (final name in <String>[compilerName, sizeName, nmName]) {
      final path =
          await resolver.find(name) ??
          (chip.arch == ChipArch.xtensa ? await _findInArduino(name) : null);
      if (path == null) {
        return ChipMeasurement(
          chip: chip,
          errorText: _missingToolText(chip, name),
        );
      }
      tools[name] = path;
    }

    final environment = await resolver.processEnvironment();
    final fileName = _fileNameFor(sourcePath, isCpp);
    final outName = chip.arch == ChipArch.avr ? 'out.elf' : 'out.o';
    final includeDir = _includeDirFor(sourcePath);

    final temp = await Directory.systemTemp.createTemp('classic_chip_');
    try {
      final tempPaths = await _pathsOf(temp);
      final sourceFile = File('${temp.path}/$fileName');
      await sourceFile.writeAsString(source);

      final commonFlags = <String>[
        ...chip.machineFlags,
        '-Os',
        '-g',
        '-fstack-usage',
        '-ffunction-sections',
        '-fdata-sections',
        if (isCpp) ...<String>['-fno-exceptions', '-fno-rtti'],
        if (includeDir != null) ...<String>['-I', includeDir],
      ];
      final compileArgs = <String>[
        ...commonFlags,
        if (chip.arch == ChipArch.avr) ...<String>[
          '-o',
          outName,
          fileName,
          '-Wl,--gc-sections',
        ] else ...<String>['-c', '-o', outName, fileName],
      ];

      final compile = await _run(
        tools[compilerName]!,
        compileArgs,
        workingDirectory: temp.path,
        environment: environment,
      );
      if (compile.timedOut) {
        return _timeout(chip, 'The compiler');
      }
      if (compile.exitCode != 0) {
        return ChipMeasurement(
          chip: chip,
          errorText: _compileFailureText(
            output: '${compile.stdout}\n${compile.stderr}',
            fileName: fileName,
            tempPaths: tempPaths,
          ),
        );
      }

      final sizeRun = await _run(
        tools[sizeName]!,
        <String>[outName],
        workingDirectory: temp.path,
        environment: environment,
      );
      if (sizeRun.timedOut) {
        return _timeout(chip, 'The size tool');
      }
      final sizes = parseSizeOutput(sizeRun.stdout);
      if (sizeRun.exitCode != 0 || sizes == null) {
        return ChipMeasurement(
          chip: chip,
          errorText:
              'Could not read the section sizes of $outName.\n'
              '${sizeRun.stderr.trim()}',
        );
      }

      final nmRun = await _run(
        tools[nmName]!,
        <String>['-S', '--size-sort', '-l', '-C', outName],
        workingDirectory: temp.path,
        environment: environment,
      );
      if (nmRun.timedOut) {
        return _timeout(chip, 'The symbol tool');
      }
      if (nmRun.exitCode != 0) {
        return ChipMeasurement(
          chip: chip,
          errorText:
              'Could not read the symbols of $outName.\n'
              '${nmRun.stderr.trim()}',
        );
      }
      final symbols = parseNmOutput(nmRun.stdout)
          // Linker address markers such as `__eeprom_end` carry a huge "size"
          // that no symbol on the chip can have.
          .where((symbol) => symbol.size <= chip.flashBytes)
          .map(
            (symbol) => ChipSymbol(
              name: symbol.name,
              size: symbol.size,
              type: symbol.type,
              file: _cleanPath(symbol.file, tempPaths),
              line: symbol.line,
            ),
          )
          .toList();

      final stackText = await _readStackFiles(temp);
      final stack = parseStackUsage(stackText)
          .map(
            (usage) => StackUsage(
              file: _cleanPath(usage.file, tempPaths) ?? usage.file,
              line: usage.line,
              function: usage.function,
              bytes: usage.bytes,
              kind: usage.kind,
            ),
          )
          .toList();

      final structScan = chip.arch == ChipArch.arm
          ? await _scanStructs(
              compiler: tools[compilerName]!,
              source: source,
              fileName: fileName,
              flags: commonFlags,
              environment: environment,
              temp: temp,
            )
          : const _StructScan();

      return ChipMeasurement(
        chip: chip,
        sizes: sizes,
        symbols: symbols,
        stack: stack,
        structs: structScan.structs,
        structNote: structScan.note,
        sourceName: fileName,
      );
    } on Exception catch (error) {
      return ChipMeasurement(
        chip: chip,
        errorText: 'The measurement could not run: $error',
      );
    } finally {
      await _deleteTemp(temp);
    }
  }

  /// Struct layouts of an ARM buffer. A second build keeps the unused debug
  /// types, so `arm-none-eabi-gdb` can list them; the alignments come from a
  /// probe build. Never fails the measurement: a problem becomes the note.
  Future<_StructScan> _scanStructs({
    required String compiler,
    required String source,
    required String fileName,
    required List<String> flags,
    required Map<String, String> environment,
    required Directory temp,
  }) async {
    Future<_RunResult> run(String executable, List<String> arguments) => _run(
      executable,
      arguments,
      workingDirectory: temp.path,
      environment: environment,
    );

    try {
      final gdb = await ToolPathResolver.instance.find(_gdbName);
      if (gdb == null) return const _StructScan(note: _missingGdbText);

      const typesName = 'types.o';
      final build = await run(compiler, <String>[
        ...flags,
        '-c',
        '-fno-eliminate-unused-debug-types',
        '-o',
        typesName,
        fileName,
      ]);
      if (build.timedOut || build.exitCode != 0) {
        return const _StructScan(note: 'The struct build failed.');
      }
      final info = await run(gdb, <String>[
        '-nx',
        '-batch',
        '-ex',
        'info types',
        typesName,
      ]);
      if (info.timedOut || info.exitCode != 0) {
        return const _StructScan(note: 'Could not list the types with gdb.');
      }

      final layouts = <StructLayout>[];
      for (final name in parseStructNames(info.stdout, fileName).take(20)) {
        final ptype = await run(gdb, <String>[
          '-nx',
          '-batch',
          '-ex',
          'ptype /o $name',
          typesName,
        ]);
        if (ptype.timedOut || ptype.exitCode != 0) continue;
        final layout = parsePtypeLayout(name, ptype.stdout);
        // A type that is only declared has no size; `__alignof__` of it would
        // fail the probe build for every other struct.
        if (layout != null && layout.size > 0) layouts.add(layout);
      }
      if (layouts.isEmpty) return const _StructScan();

      // The probe is skipped when the source sets its own alignment: the
      // sorted size would then be a guess.
      final ownAlignment =
          source.contains('aligned') ||
          source.contains('_Alignas') ||
          source.contains('alignas');
      List<int>? alignments;
      if (!ownAlignment) {
        final probe = StringBuffer(source)..writeln();
        for (var i = 0; i < layouts.length; i++) {
          probe.writeln(
            '__attribute__((used)) const unsigned char cce_align_$i = '
            '__alignof__(${layouts[i].name});',
          );
        }
        await File('${temp.path}/$fileName').writeAsString(probe.toString());
        final probeBuild = await run(compiler, <String>[
          ...flags,
          '-c',
          '-o',
          'probe.o',
          fileName,
        ]);
        if (!probeBuild.timedOut && probeBuild.exitCode == 0) {
          final values = await run(gdb, <String>[
            '-nx',
            '-batch',
            for (var i = 0; i < layouts.length; i++) ...<String>[
              '-ex',
              'print /d cce_align_$i',
            ],
            'probe.o',
          ]);
          final found = RegExp(r'^\$\d+ = (\d+)', multiLine: true)
              .allMatches(values.stdout)
              .map((match) => int.parse(match.group(1)!))
              .toList();
          if (!values.timedOut && found.length == layouts.length) {
            alignments = found;
          }
        }
      }

      return _StructScan(
        structs: <StructReport>[
          for (var i = 0; i < layouts.length; i++)
            StructReport(
              layout: layouts[i],
              sortedSize: alignments == null
                  ? null
                  : sortedStructSize(layouts[i], alignments[i]),
            ),
        ],
      );
    } on Exception catch (error) {
      return _StructScan(note: 'The struct layout could not be read: $error');
    }
  }

  /// Runs [executable] with a [processTimeout] limit; kills it on timeout.
  Future<_RunResult> _run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    required Map<String, String> environment,
  }) async {
    final process = await Process.start(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      environment: environment,
    );
    final stdoutFuture = process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .join();
    final stderrFuture = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .join();

    var timedOut = false;
    final exitCode = await process.exitCode.timeout(
      processTimeout,
      onTimeout: () {
        timedOut = true;
        process.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
    // A killed driver can leave `cc1` holding the pipes open, so do not wait
    // for the output of a run that timed out.
    if (timedOut) {
      stdoutFuture.ignore();
      stderrFuture.ignore();
      return const _RunResult(
        exitCode: -1,
        stdout: '',
        stderr: '',
        timedOut: true,
      );
    }
    return _RunResult(
      exitCode: exitCode,
      stdout: await stdoutFuture,
      stderr: await stderrFuture,
      timedOut: false,
    );
  }

  /// The ESP32 toolchain that the Arduino IDE installs is not on the PATH:
  /// looks for [name] under the newest version of its `esp-x32` package.
  static Future<String?> _findInArduino(String name) async {
    final home = Platform.environment['HOME'];
    if (home == null || home.isEmpty) return null;
    final root = Directory(
      '$home/Library/Arduino15/packages/esp32/tools/esp-x32',
    );
    try {
      if (!await root.exists()) return null;
      final versions = await root.list().toList()
        ..sort((a, b) => b.path.compareTo(a.path));
      for (final version in versions) {
        final path = '${version.path}/bin/$name';
        if (await File(path).exists()) return path;
      }
    } on FileSystemException catch (error) {
      debugPrint('[ChipMemory] Could not search ${root.path}: $error');
    }
    return null;
  }

  /// Name of the source file inside the temp folder.
  static String _fileNameFor(String? sourcePath, bool isCpp) {
    if (sourcePath != null && sourcePath.isNotEmpty) {
      // gcc picks the language from the extension: a name without a matching
      // one would be handed to the linker instead of compiled.
      final name = _basename(sourcePath);
      final dot = name.lastIndexOf('.');
      final extension = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
      final matches = isCpp
          ? _cppExtensions.contains(extension)
          : extension == 'c';
      if (matches) return name;
    }
    return isCpp ? 'main.cpp' : 'main.c';
  }

  /// Folder of the user's file, for `-I`; `null` for an unsaved buffer.
  static String? _includeDirFor(String? sourcePath) {
    if (sourcePath == null || sourcePath.isEmpty) return null;
    return File(sourcePath).absolute.parent.path;
  }

  /// The temp folder under both its given and its resolved path, because the
  /// compiler may print either one.
  static Future<List<String>> _pathsOf(Directory temp) async {
    final paths = <String>{temp.path};
    try {
      paths.add(await temp.resolveSymbolicLinks());
    } on FileSystemException catch (error) {
      debugPrint('[ChipMemory] Could not resolve ${temp.path}: $error');
    }
    // Longest first: on macOS `/var/...` is a part of `/private/var/...`, and
    // replacing the short one first would leave `/private` behind.
    return paths.toList()..sort((a, b) => b.length.compareTo(a.length));
  }

  /// Removes the temp folder with everything the build wrote into it.
  static Future<void> _deleteTemp(Directory temp) async {
    try {
      if (await temp.exists()) await temp.delete(recursive: true);
    } on FileSystemException catch (error) {
      debugPrint('[ChipMemory] Failed to clean temp dir ${temp.path}: $error');
    }
  }

  /// Concatenated text of every `.su` file in [temp] (compile and link runs
  /// name them differently).
  static Future<String> _readStackFiles(Directory temp) async {
    final buffer = StringBuffer();
    await for (final entity in temp.list()) {
      if (entity is File && entity.path.endsWith('.su')) {
        buffer.writeln(await entity.readAsString());
      }
    }
    return buffer.toString();
  }

  /// Replaces the temp folder in [path] with nothing, leaving the file name.
  static String? _cleanPath(String? path, List<String> tempPaths) {
    if (path == null) return null;
    var result = path;
    for (final tempPath in tempPaths) {
      result = result.replaceAll('$tempPath/', '');
    }
    return result;
  }

  static String _compileFailureText({
    required String output,
    required String fileName,
    required List<String> tempPaths,
  }) {
    var text = output.trim();
    for (final tempPath in tempPaths) {
      text = text.replaceAll('$tempPath/', '');
    }
    if (text.isEmpty) text = 'The compiler failed without a message.';
    return 'Compilation of $fileName failed:\n$text\n'
        'Mac-only headers cannot build for a chip.';
  }

  static ChipMeasurement _timeout(ChipProfile chip, String who) {
    return ChipMeasurement(
      chip: chip,
      errorText:
          '$who was stopped after ${ChipMemoryService.processTimeout.inSeconds} s '
          '(time limit).',
    );
  }

  static String _missingToolText(ChipProfile chip, String name) {
    final install = switch (chip.arch) {
      ChipArch.avr =>
        'Install it in Terminal with:\n'
            'brew tap osx-cross/avr && brew install avr-gcc',
      ChipArch.arm =>
        'Install it in Terminal with:\nbrew install --cask gcc-arm-embedded',
      ChipArch.xtensa =>
        'Install the "esp32" board package in the Arduino IDE '
            '(Boards Manager).',
    };
    return 'Tool "$name" was not found. $install';
  }

  static String _basename(String path) {
    final index = path.lastIndexOf(RegExp(r'[/\\]'));
    return index < 0 ? path : path.substring(index + 1);
  }
}

/// Structs read from an ARM buffer, or the reason they could not be read.
class _StructScan {
  const _StructScan({this.structs = const <StructReport>[], this.note});

  final List<StructReport> structs;
  final String? note;
}

/// Captured result of one finished (or killed) process.
class _RunResult {
  const _RunResult({
    required this.exitCode,
    required this.stdout,
    required this.stderr,
    required this.timedOut,
  });

  final int exitCode;
  final String stdout;
  final String stderr;
  final bool timedOut;
}
