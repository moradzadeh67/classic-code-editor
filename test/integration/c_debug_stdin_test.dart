import 'dart:io';

import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/c_debugger.dart';
import 'package:classic_code_editor/services/debugger_environment.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opt-in end-to-end test: during a C Debug session, Console input reaches the
/// program's `scanf` through its own stdin FIFO.
///
/// Before the FIFO the program shared lldb's command pipe, `scanf` read lldb
/// commands, and Live Values showed stack garbage (`a = 95453400`).
///
///     BORLAND_REAL_ASM_TEST=1 flutter test test/integration/c_debug_stdin_test.dart
void main() {
  final enabled = Platform.environment['BORLAND_REAL_ASM_TEST'] == '1';

  const source =
      '#include <stdio.h>\n'
      '\n'
      'int main(void) {\n'
      '  int a, b, c;\n'
      '  printf("Enter numbers\\n");\n'
      '  scanf("%d %d", &a, &b);\n'
      '  c = a*b;\n'
      '  printf("%d", c);\n'
      '  return 0;\n'
      '}\n';

  late bool previousAllowRealProcesses;
  late Directory tempDir;

  setUp(() async {
    previousAllowRealProcesses = DebuggerEnvironment.allowRealProcesses;
    DebuggerEnvironment.allowRealProcesses = true;
    tempDir = await Directory.systemTemp.createTemp('borland_c_stdin_it_');
  });

  tearDown(() async {
    DebuggerEnvironment.allowRealProcesses = previousAllowRealProcesses;
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<bool> waitFor(CDebugger debugger, bool Function() done) async {
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (DateTime.now().isBefore(deadline)) {
      if (done()) return true;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return done();
  }

  test(
    'scanf reads Console input; Live Values sees it',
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

      debugger.setBreakpoint(path, 7); // c = a*b;
      await debugger.startDebugging(path, content: source);
      expect(
        await waitFor(debugger, () => debugger.state == DebugState.paused),
        isTrue,
        reason: 'no entry stop\n${console.join('\n')}',
      );
      expect(debugger.acceptsProgramInput, isTrue);

      // Run into scanf, then answer it the way the Console does.
      await debugger.continueExecution();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(debugger.sendProgramInput('7 6'), isTrue);
      expect(
        await waitFor(debugger, () => debugger.currentPausedLine == 7),
        isTrue,
        reason: 'breakpoint on line 7 never hit\n${console.join('\n')}',
      );
      final values = {for (final v in debugger.variables) v.name: v.value};
      expect(values['a'], '7');
      expect(values['b'], '6');

      await debugger.continueExecution();
      expect(
        await waitFor(
          debugger,
          () => console.any((line) => line.contains('42')),
        ),
        isTrue,
        reason: 'program output missing\n${console.join('\n')}',
      );
    },
    skip: enabled ? false : 'set BORLAND_REAL_ASM_TEST=1 to run this test',
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
