import 'dart:io';

import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/c_debugger.dart';
import 'package:classic_code_editor/services/debugger_environment.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opt-in end-to-end test: a conditional breakpoint is evaluated by lldb.
///
/// The condition `i == 5` must stop only on the fifth pass. A broken condition
/// (an undeclared name) must still stop the program and print one Console line
/// with the reason.
///
///     BORLAND_REAL_CONDITION_TEST=1 flutter test test/integration/c_condition_real_test.dart
void main() {
  final enabled = Platform.environment['BORLAND_REAL_CONDITION_TEST'] == '1';

  const source = '#include <stdio.h>\n'
      'int main(void) {\n'
      '  int total = 0;\n'
      '  for (int i = 0; i < 10; i++) {\n'
      '    total += i;\n'
      '  }\n'
      '  printf("%d\\n", total);\n'
      '  return 0;\n'
      '}\n';

  // The loop body is line 5.
  const bodyLine = 5;

  late bool previousAllowRealProcesses;
  late Directory tempDir;

  setUp(() async {
    previousAllowRealProcesses = DebuggerEnvironment.allowRealProcesses;
    DebuggerEnvironment.allowRealProcesses = true;
    tempDir = await Directory.systemTemp.createTemp('borland_c_condition_');
  });

  tearDown(() async {
    DebuggerEnvironment.allowRealProcesses = previousAllowRealProcesses;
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

  test(
    'a true condition stops on the matching pass only',
    skip: enabled ? false : 'set BORLAND_REAL_CONDITION_TEST=1 to run',
    () async {
      final path = '${tempDir.path}${Platform.pathSeparator}main.c';
      await File(path).writeAsString(source);

      final debugger = CDebugger();
      addTearDown(() async {
        await debugger.stopDebugging();
        debugger.dispose();
      });
      final console = <String>[];
      final subscription = debugger.output.listen(console.add);
      addTearDown(subscription.cancel);

      debugger.setBreakpoint(path, bodyLine);
      debugger.setBreakpointCondition(path, bodyLine, 'i == 5');
      await debugger.startDebugging(path, content: source);

      // The first stop is the entry at `main`; the body comes after Continue.
      expect(
        await waitFor(() => debugger.state == DebugState.paused),
        isTrue,
        reason: 'no entry stop\n${console.join('\n')}',
      );
      await debugger.continueExecution();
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
  );

  test(
    'a broken condition still stops and says why',
    skip: enabled ? false : 'set BORLAND_REAL_CONDITION_TEST=1 to run',
    () async {
      final path = '${tempDir.path}${Platform.pathSeparator}main.c';
      await File(path).writeAsString(source);

      final debugger = CDebugger();
      addTearDown(() async {
        await debugger.stopDebugging();
        debugger.dispose();
      });
      final console = <String>[];
      final subscription = debugger.output.listen(console.add);
      addTearDown(subscription.cancel);

      debugger.setBreakpoint(path, bodyLine);
      debugger.setBreakpointCondition(path, bodyLine, 'nosuch == 1');
      await debugger.startDebugging(path, content: source);

      // The first stop is the entry at `main`; the body comes after Continue.
      expect(
        await waitFor(() => debugger.state == DebugState.paused),
        isTrue,
        reason: 'no entry stop\n${console.join('\n')}',
      );
      await debugger.continueExecution();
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
        console,
        contains(
          '[C debugger: condition "nosuch == 1" could not be evaluated: '
          "use of undeclared identifier 'nosuch']",
        ),
      );
    },
  );
}
