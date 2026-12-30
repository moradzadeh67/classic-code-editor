import 'dart:io';

import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/c_debugger.dart';
import 'package:classic_code_editor/services/debugger_environment.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opt-in end-to-end test: Watch values are evaluated by lldb at a real stop.
///
/// Covers the configure path (watches set before Debug), the stop snapshot,
/// the `@@BORLAND_WATCH` path (watches changed while paused), a bad name and a
/// refused function call.
///
///     BORLAND_REAL_WATCH_TEST=1 flutter test test/integration/c_watch_real_test.dart
void main() {
  final enabled = Platform.environment['BORLAND_REAL_WATCH_TEST'] == '1';

  final source = [
    '#include <stdio.h>',
    '',
    'struct point {',
    '  int x;',
    '  int t;',
    '};',
    '',
    'int square(int v) {',
    '  return v * v;',
    '}',
    '',
    'int main(void) {',
    '  const char *str = "hello";',
    '  int i = 2;',
    '  struct point p = {3, 4};',
    '  unsigned reg = 5;',
    '  int total = square(i);',
    '  printf("%d\\n", total + p.x + reg);',
    '  return 0;',
    '}',
    '',
  ].join('\n');

  const expressions = <String>[
    'str[i]',
    'p.t',
    'reg & (1 << 2)',
    'nosuch',
    'square(i)',
  ];

  late bool previousAllowRealProcesses;
  late Directory tempDir;

  setUp(() async {
    previousAllowRealProcesses = DebuggerEnvironment.allowRealProcesses;
    DebuggerEnvironment.allowRealProcesses = true;
    tempDir = await Directory.systemTemp.createTemp('borland_c_watch_it_');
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

  void expectWatchValues(List<WatchResult> results) {
    expect(results, hasLength(expressions.length));
    expect(results[0].raw, '108', reason: "str[2] is 'l'");
    expect(results[0].size, 1);
    expect(results[1].raw, '4', reason: 'p.t');
    expect(results[2].raw, '4', reason: '5 & (1 << 2)');
    expect(results[3].error, contains('undeclared'));
    expect(results[4].error, isNotNull, reason: 'function calls are refused');
    expect(results[4].value, isEmpty);
  }

  test(
    'watches are evaluated at stops, by both paths',
    skip: enabled ? false : 'set BORLAND_REAL_WATCH_TEST=1 to run',
    () async {
      final path = '${tempDir.path}${Platform.pathSeparator}main.c';
      await File(path).writeAsString(source);
      final printfLine =
          source.split('\n').indexWhere((line) => line.contains('printf')) + 1;

      final debugger = CDebugger();
      addTearDown(() async {
        await debugger.stopDebugging();
        debugger.dispose();
      });
      final console = <String>[];
      final subscription = debugger.output.listen(console.add);
      addTearDown(subscription.cancel);

      // Configure path: the list is sent before `run`, the first stop (main)
      // already carries it in its snapshot.
      debugger.setWatchExpressions(expressions);
      debugger.setBreakpoint(path, printfLine);
      await debugger.startDebugging(path, content: source);
      expect(
        await waitFor(() => debugger.state == DebugState.paused),
        isTrue,
        reason: 'no entry stop\n${console.join('\n')}',
      );

      // Snapshot path: the stop at the breakpoint carries the values.
      await debugger.continueExecution();
      expect(
        await waitFor(
          () =>
              debugger.state == DebugState.paused &&
              debugger.currentPausedLine == printfLine,
        ),
        isTrue,
        reason: 'no stop at line $printfLine\n${console.join('\n')}',
      );
      expectWatchValues(debugger.watchResults);

      // Marker path: changing the list while paused prints the results at once.
      debugger.setWatchExpressions(expressions);
      expect(
        await waitFor(() => debugger.watchResults[0].raw != null),
        isTrue,
        reason: 'no @@BORLAND_WATCH result\n${console.join('\n')}',
      );
      expectWatchValues(debugger.watchResults);

      expect(
        console.any((line) => line.contains('@@BORLAND_')),
        isFalse,
        reason: 'protocol lines must not reach the Console',
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
