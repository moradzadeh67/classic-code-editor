import 'dart:io';

import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/debugger_environment.dart';
import 'package:classic_code_editor/services/dart_debugger.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opt-in end-to-end test of conditional breakpoints in the Dart debugger.
///
/// A real `dart` VM runs a loop. The condition `i == 5` must stop only on the
/// fifth pass, and a broken condition must still stop the program and print
/// the reason on the Console. Same gate as `dart_vm_pause_test.dart`:
///
///     BORLAND_REAL_VM_TEST=1 flutter test test/integration/dart_condition_real_test.dart
void main() {
  final enabled = Platform.environment['BORLAND_REAL_VM_TEST'] == '1';

  // `total += i;` is line 4.
  const source =
      'void main() {\n'
      '  int total = 0;\n'
      '  for (var i = 0; i < 10; i++) {\n'
      '    total += i;\n'
      '  }\n'
      '  print("total \$total");\n'
      '}\n';
  const bodyLine = 4;

  group('DartDebugger real VM conditional breakpoints', () {
    late Directory tempDir;
    late String scriptPath;

    setUp(() async {
      DebuggerEnvironment.allowRealProcesses = true;
      tempDir = await Directory.systemTemp.createTemp(
        'classic_code_editor_it_',
      );
      scriptPath = '${tempDir.path}${Platform.pathSeparator}main.dart';
      await File(scriptPath).writeAsString(source);
    });

    tearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    Future<bool> waitFor(bool Function() done) async {
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while (DateTime.now().isBefore(deadline)) {
        if (done()) return true;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      return done();
    }

    /// Starts a session whose gutter breakpoint on [bodyLine] has [condition],
    /// runs past the entry pause and returns once it is paused on the body.
    Future<DartDebugger> startWithCondition(
      String condition,
      List<String> console,
    ) async {
      final debugger = DartDebugger();
      addTearDown(debugger.dispose);
      addTearDown(() => debugger.stopDebugging());
      debugger.output.listen(console.add);

      debugger.setBreakpoint(scriptPath, bodyLine);
      debugger.setBreakpointCondition(scriptPath, bodyLine, condition);
      await debugger.startDebugging(scriptPath);
      expect(
        await waitFor(() => debugger.state == DebugState.paused),
        isTrue,
        reason: 'no entry pause\n${console.join('\n')}',
      );
      await debugger.continueExecution();
      return debugger;
    }

    test(
      'a true condition stops only on the matching pass',
      skip: enabled ? null : 'set BORLAND_REAL_VM_TEST=1 to run this test',
      () async {
        final console = <String>[];
        final debugger = await startWithCondition('i == 5', console);

        expect(
          await waitFor(
            () =>
                debugger.state == DebugState.paused &&
                debugger.currentPausedLine == bodyLine,
          ),
          isTrue,
          reason: 'no stop at line $bodyLine\n${console.join('\n')}',
        );
        final i = debugger.variables.where((v) => v.name == 'i');
        expect(i, isNotEmpty, reason: 'i is not in scope at the stop');
        expect(i.first.value, contains('5'));
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'a broken condition still stops and says why',
      skip: enabled ? null : 'set BORLAND_REAL_VM_TEST=1 to run this test',
      () async {
        final console = <String>[];
        final debugger = await startWithCondition('nosuch == 1', console);

        expect(
          await waitFor(
            () =>
                debugger.state == DebugState.paused &&
                debugger.currentPausedLine == bodyLine,
          ),
          isTrue,
          reason: 'no stop at line $bodyLine\n${console.join('\n')}',
        );
        expect(
          console.any(
            (line) => line.startsWith(
              '[Dart debugger: condition "nosuch == 1" '
              'could not be evaluated: ',
            ),
          ),
          isTrue,
          reason: 'no condition message\n${console.join('\n')}',
        );
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
  });
}
