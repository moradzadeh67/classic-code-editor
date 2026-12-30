import 'dart:io';

import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/debugger_environment.dart';
import 'package:classic_code_editor/services/python_debugger.dart';
import 'package:classic_code_editor/utils/watch_expression.dart';
import 'package:flutter_test/flutter_test.dart';

/// Watch expressions on [PythonDebugger]: the driver's answer to `WATCH` is
/// published as results and never reaches the Console.
///
/// The unit group drives the stdout protocol through
/// [PythonDebugger.handleStdoutLine] without spawning Python. The real group is
/// opt-in (it runs `python3` through the tracer driver):
///
///     BORLAND_REAL_PYTHON_WATCH_TEST=1 flutter test test/services/python_debugger_watch_test.dart
void main() {
  group('PythonDebugger watches (protocol)', () {
    late PythonDebugger debugger;

    setUp(() => debugger = PythonDebugger());
    tearDown(() => debugger.dispose());

    test('supports watches and evaluates them as Python', () {
      expect(debugger.supportsWatch, isTrue);
      expect(debugger.watchLanguage, WatchLanguage.python);
    });

    test(
      'a WATCH answer fills the results and never reaches the Console',
      () async {
        debugger.setWatchExpressions(['x', 'missing']);
        final output = <String>[];
        final subscription = debugger.output.listen(output.add);
        addTearDown(subscription.cancel);

        debugger.handleStdoutLine(
          '${PythonDebugger.watchMarker}'
          '{"watches":['
          '{"expr":"x","value":"3","type":"int","raw":"3","signed":true},'
          '{"expr":"missing","error":"NameError: name \'missing\' is not defined"}'
          ']}',
        );
        await Future<void>.delayed(Duration.zero);

        expect(debugger.watchResults[0].value, '3');
        expect(debugger.watchResults[0].type, 'int');
        expect(debugger.watchResults[0].raw, '3');
        expect(debugger.watchResults[0].signed, isTrue);
        expect(debugger.watchResults[1].error, contains('NameError'));
        expect(output, isEmpty);
      },
    );

    test('a pause payload publishes its watches', () async {
      debugger.setWatchExpressions(['x']);
      await debugger.startDebugging('/tmp/main.py', content: 'x = 1');

      debugger.handleStdoutLine(
        '${PythonDebugger.pauseMarker}'
        '{"file":"/tmp/main.py","line":2,"reason":"breakpoint","vars":[],'
        '"stack":[],"watches":[{"expr":"x","value":"1","type":"int"}]}',
      );

      expect(debugger.state, DebugState.paused);
      expect(debugger.watchResults.single.value, '1');
    });

    test('stopping the session clears the watch values', () async {
      debugger.setWatchExpressions(['x']);
      debugger.handleStdoutLine(
        '${PythonDebugger.watchMarker}'
        '{"watches":[{"expr":"x","value":"7","type":"int"}]}',
      );

      await debugger.stopDebugging();

      expect(debugger.watchResults.single.expression, 'x');
      expect(debugger.watchResults.single.value, isEmpty);
    });
  });

  group('PythonDebugger watches (real driver)', () {
    late Directory tempDir;
    late bool previousAllow;

    setUp(() async {
      previousAllow = DebuggerEnvironment.allowRealProcesses;
      DebuggerEnvironment.allowRealProcesses = true;
      tempDir = await Directory.systemTemp.createTemp('borland_py_watch_');
    });

    tearDown(() async {
      DebuggerEnvironment.allowRealProcesses = previousAllow;
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test(
      'watches are evaluated at entry, at pauses and after edits',
      () async {
        const source =
            'x = 1\n'
            'y = [x, 2]\n'
            'def f(a):\n'
            '    return a * 2\n'
            'z = f(x)\n'
            'print("done", z)\n';
        final path = '${tempDir.path}/main.py';
        await File(path).writeAsString(source);

        final debugger = PythonDebugger();
        addTearDown(debugger.dispose);
        final output = <String>[];
        final subscription = debugger.output.listen(output.add);
        addTearDown(subscription.cancel);

        debugger.setWatchExpressions(['x', 'f(3)']);
        debugger.setBreakpoint(path, 5);
        debugger.setBreakpoint(path, 6);
        await debugger.startDebugging(path, content: source);

        // Entry pause: nothing is defined yet, so both watches fail softly.
        await _waitUntil(() => debugger.state == DebugState.paused);
        expect(debugger.watchResults[0].error, contains('NameError'));
        expect(debugger.watchResults[1].error, contains('NameError'));

        // Breakpoint on line 5: the payload carries the values.
        debugger.continueExecution();
        await _waitUntil(
          () =>
              debugger.state == DebugState.paused &&
              debugger.currentPausedLine == 5,
        );
        expect(debugger.watchResults[0].value, '1');
        expect(debugger.watchResults[0].raw, '1');
        expect(debugger.watchResults[1].value, '6');

        // Edit while paused: sent at once, with non-ASCII text on the wire.
        debugger.setWatchExpressions(['x * 10', '"سلام" + str(x)']);
        await _waitUntil(() => debugger.watchResults[0].value == '10');
        expect(debugger.watchResults[1].value, contains('سلام1'));

        // Edit while running: remembered, and sent at the next pause.
        debugger.continueExecution();
        debugger.setWatchExpressions(['y']);
        await _waitUntil(
          () =>
              debugger.state == DebugState.paused &&
              debugger.currentPausedLine == 6,
        );
        expect(debugger.watchResults.single.value, '[1, 2]');
        expect(debugger.watchResults.single.type, 'list');

        debugger.continueExecution();
        await _waitUntil(() => debugger.state == DebugState.inactive);
        expect(output, contains('done 2'));
        expect(
          output.where((line) => line.contains('@@BORLAND')),
          isEmpty,
          reason: 'driver markers must never reach the Console',
        );
        expect(debugger.watchResults.single.value, isEmpty);
      },
      skip: Platform.environment['BORLAND_REAL_PYTHON_WATCH_TEST'] != '1'
          ? 'opt-in: set BORLAND_REAL_PYTHON_WATCH_TEST=1'
          : false,
      timeout: const Timeout(Duration(minutes: 2)),
    );
  });
}

/// Polls [condition] until it holds, failing the test after 20 seconds.
Future<void> _waitUntil(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('timed out waiting for the debugger');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}
