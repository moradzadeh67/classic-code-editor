import 'dart:async';
import 'dart:io';

import 'package:classic_code_editor/models/debugger_models.dart';
import 'package:classic_code_editor/services/base_debugger.dart';
import 'package:classic_code_editor/services/c_debugger.dart';
import 'package:classic_code_editor/services/dart_debugger.dart';
import 'package:classic_code_editor/services/debug_animator.dart';
import 'package:classic_code_editor/services/debugger_environment.dart';
import 'package:classic_code_editor/services/python_debugger.dart';
import 'package:flutter_test/flutter_test.dart';

/// `Run > Animate` against the real debuggers: the arrow must visit a called
/// function's body, come back to the caller and the animation must stop by
/// itself when the program ends.
///
/// Opt-in (spawns dart / python3 / clang + lldb):
///
///     BORLAND_REAL_ANIMATE_TEST=1 flutter test test/integration/debug_animator_real_test.dart
void main() {
  final enabled = Platform.environment['BORLAND_REAL_ANIMATE_TEST'] == '1';

  late Directory tempDir;
  late bool previousAllow;

  setUp(() async {
    previousAllow = DebuggerEnvironment.allowRealProcesses;
    DebuggerEnvironment.allowRealProcesses = true;
    tempDir = await Directory.systemTemp.createTemp('borland_animate_it_');
  });

  tearDown(() async {
    DebuggerEnvironment.allowRealProcesses = previousAllow;
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  /// Animates [debugger] over [source] and returns the paused lines in order.
  Future<List<int>> animate(
    BaseDebugger debugger,
    String fileName,
    String source,
  ) async {
    final path = '${tempDir.path}/$fileName';
    await File(path).writeAsString(source);
    final console = <String>[];
    final subscription = debugger.output.listen(console.add);
    final animator = DebugAnimator()..setSpeed(AnimationSpeed.fast);

    final visited = <int>[];
    var waitingForPause = false;
    void record() {
      // One entry per pause: a paused debugger may notify more than once.
      final line = debugger.currentPausedLine;
      if (debugger.state == DebugState.paused &&
          line != null &&
          !waitingForPause) {
        visited.add(line);
        waitingForPause = true;
      } else if (debugger.state == DebugState.running) {
        waitingForPause = false;
      }
    }

    debugger.addListener(record);
    animator.start(
      debugger,
      startSession: () {
        unawaited(debugger.startDebugging(path, content: source));
        return true;
      },
    );

    final deadline = DateTime.now().add(const Duration(seconds: 60));
    while (animator.isAnimating && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    final stillAnimating = animator.isAnimating;

    debugger.removeListener(record);
    animator.dispose();
    await debugger.stopDebugging();
    await subscription.cancel();
    debugger.dispose();

    // ignore: avoid_print
    print('$fileName order: $visited\n${console.join('\n')}');
    expect(stillAnimating, isFalse, reason: 'the animation must end itself');
    return visited;
  }

  group('Animate on real debuggers', () {
    test('Dart', () async {
      final visited = await animate(
        DartDebugger(),
        'main.dart',
        'void main() {\n'
            '  var a = 1;\n'
            '  greet(a);\n'
            '  print("done");\n'
            '}\n'
            'void greet(int n) {\n'
            '  print("hi \$n");\n'
            '}\n',
      );
      expect(visited, containsAllInOrder(<int>[2, 3, 7, 4]));
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('Python', () async {
      final visited = await animate(
        PythonDebugger(),
        'main.py',
        'def greet(n):\n'
            '    print("hi", n)\n'
            '\n'
            'a = 1\n'
            'greet(a)\n'
            'print("done")\n',
      );
      expect(visited, containsAllInOrder(<int>[4, 5, 2, 6]));
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('C', () async {
      final visited = await animate(
        CDebugger(),
        'main.c',
        '#include <stdio.h>\n'
            '\n'
            'void greet(int n) {\n'
            '    printf("hi %d\\n", n);\n'
            '}\n'
            '\n'
            'int main(void) {\n'
            '    int a = 1;\n'
            '    greet(a);\n'
            '    printf("done\\n");\n'
            '    return 0;\n'
            '}\n',
      );
      expect(visited, containsAllInOrder(<int>[8, 9, 4, 10]));
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('C++', () async {
      // `std::cout <<` must be stepped over (lldb avoids `std::`), not entered.
      final visited = await animate(
        CDebugger(),
        'main.cpp',
        '#include <iostream>\n'
            '\n'
            'void greet(int n) {\n'
            '    std::cout << "hi " << n << std::endl;\n'
            '}\n'
            '\n'
            'int main() {\n'
            '    int a = 1;\n'
            '    greet(a);\n'
            '    std::cout << "done" << std::endl;\n'
            '    return 0;\n'
            '}\n',
      );
      expect(visited, containsAllInOrder(<int>[8, 9, 4, 10]));
      expect(visited.every((line) => line <= 12), isTrue, reason: '$visited');
    }, timeout: const Timeout(Duration(minutes: 2)));

    test(
      'C: quiet Console, struct/array values and the return value',
      () async {
        final path = '${tempDir.path}/main.c';
        const source =
            '#include <stdio.h>\n'
            '\n'
            'struct Point {\n'
            '    int x;\n'
            '    int y;\n'
            '};\n'
            '\n'
            'int add(int a, int b) {\n'
            '    return a + b;\n'
            '}\n'
            '\n'
            'int main(void) {\n'
            '    struct Point p = {1, 2};\n'
            '    int arr[3] = {10, 20, 30};\n'
            '    printf("%d\\n", add(p.x, arr[1]));\n'
            '    return 0;\n'
            '}\n';
        await File(path).writeAsString(source);

        final debugger = CDebugger()..animatedSession = true;
        final console = <String>[];
        final subscription = debugger.output.listen(console.add);
        final animator = DebugAnimator()..setSpeed(AnimationSpeed.fast);

        // The values panel shows the variables of the *last* stop, so remember
        // them at every stop, and any return value ever reported.
        final seen = <String, String>{};
        ReturnValue? returned;
        void record() {
          if (debugger.state != DebugState.paused) return;
          for (final v in debugger.variables) {
            seen[v.name] = v.value;
          }
          returned = debugger.lastReturn ?? returned;
        }

        debugger.addListener(record);
        animator.start(
          debugger,
          startSession: () {
            unawaited(debugger.startDebugging(path, content: source));
            return true;
          },
        );
        final deadline = DateTime.now().add(const Duration(seconds: 60));
        while (animator.isAnimating && DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        final stillAnimating = animator.isAnimating;
        debugger.removeListener(record);
        animator.dispose();
        await debugger.stopDebugging();
        await subscription.cancel();
        debugger.dispose();

        // ignore: avoid_print
        print(
          'Console:\n${console.join('\n')}\nvalues: $seen\nreturned: $returned',
        );
        expect(stillAnimating, isFalse);
        expect(console, <String>[
          '[Compiling C code with clang...]',
          '[Running C executable...]',
          '21',
          '\n[Process exited with code: 0]',
        ]);
        expect(seen['p'], '{x = 1, y = 2}');
        expect(seen['arr'], '{10, 20, 30}');
        expect(returned?.function, 'add');
        expect(returned?.value, '21');
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
  }, skip: enabled ? null : 'set BORLAND_REAL_ANIMATE_TEST=1 to run this test');
}
