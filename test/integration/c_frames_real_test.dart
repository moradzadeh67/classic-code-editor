import 'dart:io';

import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/c_debugger.dart';
import 'package:classic_code_editor/services/debugger_environment.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opt-in end-to-end test: selecting a Call Stack frame shows that frame's
/// variables while the paused line stays on the top frame.
///
/// Stops inside `inner`, selects `main` (frame 1), checks `main`'s local and
/// that the paused line did not move, returns to frame 0, then steps out from
/// frame 1 and checks that the program left `inner`. No lldb or inferior may
/// survive the session.
///
///     BORLAND_REAL_FRAMES_TEST=1 flutter test test/integration/c_frames_real_test.dart
void main() {
  final enabled = Platform.environment['BORLAND_REAL_FRAMES_TEST'] == '1';

  final source = [
    '#include <stdio.h>',
    '',
    'int inner(int x) {',
    '  int local = x * 2;',
    '  return local; // stop inner',
    '}',
    '',
    'int main(void) {',
    '  int outer_value = 41;',
    '  int result = inner(outer_value);',
    '  printf("%d\\n", result);',
    '  return 0;',
    '}',
    '',
  ].join('\n');

  late bool previousAllowRealProcesses;
  late Directory tempDir;

  setUp(() async {
    previousAllowRealProcesses = DebuggerEnvironment.allowRealProcesses;
    DebuggerEnvironment.allowRealProcesses = true;
    tempDir = await Directory.systemTemp.createTemp('borland_c_frames_it_');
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

  /// No lldb and no inferior may survive a finished session.
  Future<void> expectNoOrphans() async {
    for (var attempt = 0; attempt < 40; attempt++) {
      final lldb = Process.runSync('pgrep', <String>['-x', 'lldb']);
      final inferior = Process.runSync('pgrep', <String>[
        '-f',
        'borland_(c|asm)_exec',
      ]);
      if ((lldb.stdout as String).trim().isEmpty &&
          (inferior.stdout as String).trim().isEmpty) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    fail('lldb or the inferior survived the session');
  }

  test(
    'a selected frame shows its own locals and steps stay on the top frame',
    skip: enabled ? false : 'set BORLAND_REAL_FRAMES_TEST=1 to run',
    () async {
      final path = '${tempDir.path}${Platform.pathSeparator}main.c';
      await File(path).writeAsString(source);
      final stopLine =
          source
              .split('\n')
              .indexWhere((line) => line.contains('// stop inner')) +
          1;

      final debugger = CDebugger();
      addTearDown(() async {
        await debugger.stopDebugging();
        debugger.dispose();
      });
      final console = <String>[];
      final subscription = debugger.output.listen(console.add);
      addTearDown(subscription.cancel);

      expect(debugger.supportsFrameSelection, isTrue);
      debugger.setBreakpoint(path, stopLine);
      await debugger.startDebugging(path, content: source);
      // The first stop is the implicit one at the entry of main.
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
              debugger.currentPausedLine == stopLine,
        ),
        isTrue,
        reason: 'no stop at line $stopLine\n${console.join('\n')}',
      );
      expect(debugger.callStack.first.name, 'inner');
      expect(debugger.callStack.length, greaterThanOrEqualTo(2));
      expect(debugger.callStack[1].name, 'main');
      expect(debugger.callStack[1].openPath, path);
      expect(debugger.variables.map((v) => v.name), contains('local'));
      expect(
        debugger.variables.map((v) => v.name),
        isNot(contains('outer_value')),
      );

      // Select main: its local is shown, the paused line does not move.
      debugger.selectFrame(1);
      expect(debugger.selectedFrameIndex, 1);
      expect(
        await waitFor(
          () => debugger.variables.any((v) => v.name == 'outer_value'),
        ),
        isTrue,
        reason: 'main locals not shown\n${console.join('\n')}',
      );
      expect(debugger.currentPausedLine, stopLine);
      expect(debugger.state, DebugState.paused);

      // Back to the top frame: inner's locals return, main's are gone.
      debugger.selectFrame(0);
      expect(debugger.selectedFrameIndex, 0);
      expect(
        await waitFor(
          () =>
              debugger.variables.any((v) => v.name == 'local') &&
              !debugger.variables.any((v) => v.name == 'outer_value'),
        ),
        isTrue,
        reason: 'top frame locals not restored\n${console.join('\n')}',
      );
      expect(debugger.currentPausedLine, stopLine);

      // Select main again and step out from it: the program leaves inner.
      debugger.selectFrame(1);
      expect(
        await waitFor(
          () => debugger.variables.any((v) => v.name == 'outer_value'),
        ),
        isTrue,
      );
      await debugger.stepOut();
      expect(
        await waitFor(
          () =>
              debugger.state == DebugState.paused &&
              debugger.callStack.isNotEmpty &&
              debugger.callStack.first.name == 'main',
        ),
        isTrue,
        reason: 'step out did not leave inner\n${console.join('\n')}',
      );
      expect(debugger.selectedFrameIndex, 0);

      await debugger.stopDebugging();
      await expectNoOrphans();
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'a frame below a dropped library frame still shows its own locals',
    skip: enabled ? false : 'set BORLAND_REAL_FRAMES_TEST=1 to run',
    () async {
      // `qsort` has no source, so it is left out of the Call Stack.
      final sorting = [
        '#include <stdlib.h>',
        'static int compare(const void *a, const void *b) {',
        '  return *(const int *)a - *(const int *)b; // stop compare',
        '}',
        'int main(void) {',
        '  int marker = 77;',
        '  int values[4] = {4, 3, 2, 1};',
        '  qsort(values, 4, sizeof values[0], compare);',
        '  return marker;',
        '}',
        '',
      ].join('\n');
      final path = '${tempDir.path}${Platform.pathSeparator}main.c';
      await File(path).writeAsString(sorting);
      final stopLine =
          sorting
              .split('\n')
              .indexWhere((line) => line.contains('// stop compare')) +
          1;

      final debugger = CDebugger();
      addTearDown(() async {
        await debugger.stopDebugging();
        debugger.dispose();
      });
      debugger.setBreakpoint(path, stopLine);
      await debugger.startDebugging(path, content: sorting);
      expect(await waitFor(() => debugger.state == DebugState.paused), isTrue);
      await debugger.continueExecution();
      expect(
        await waitFor(() => debugger.currentPausedLine == stopLine),
        isTrue,
      );

      final row = debugger.callStack.indexWhere((f) => f.name == 'main');
      expect(row, greaterThan(0));
      expect(debugger.callStack[row].nativeIndex, greaterThan(row));
      debugger.selectFrame(row);
      expect(
        await waitFor(
          () => debugger.variables.any(
            (v) => v.name == 'marker' && v.value == '77',
          ),
        ),
        isTrue,
      );
      expect(debugger.currentPausedLine, stopLine);
      await debugger.stopDebugging();
      await expectNoOrphans();
    },
  );

  test(
    'abort() is shown on the line of the user that called it',
    skip: enabled ? false : 'set BORLAND_REAL_FRAMES_TEST=1 to run',
    () async {
      const source = '#include <stdlib.h>\nint main(void) {\n  abort();\n}\n';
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
      await debugger.startDebugging(path, content: source);
      expect(await waitFor(() => debugger.state == DebugState.paused), isTrue);
      await debugger.continueExecution();
      expect(
        await waitFor(() => console.any((l) => l.contains('main.c:3 (5)'))),
        isTrue,
        reason: console.join('\n'),
      );
      expect(debugger.state, DebugState.paused);
      expect(debugger.currentPausedLine, 3);
      await debugger.stopDebugging();
      await expectNoOrphans();
    },
  );
}
