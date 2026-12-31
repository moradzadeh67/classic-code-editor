import 'dart:async';
import 'dart:math';

import 'package:classic_code_editor/models/tux_state.dart';
import 'package:classic_code_editor/services/tux_activity_tracker.dart';
import 'package:classic_code_editor/services/tux_status_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late TuxStatusService status;
  late StreamController<String> runner;
  late TuxActivityTracker tracker;

  // testWidgets runs in a fake-async zone, so the idle timer can be driven
  // with tester.pump(duration).
  void setUpTracker() {
    status = TuxStatusService(random: Random(1));
    runner = StreamController<String>.broadcast(sync: true);
    tracker = TuxActivityTracker(status: status)
      ..attachRunnerOutput(runner.stream);
  }

  void tearDownTracker() {
    tracker.dispose();
    unawaited(runner.close());
  }

  void runC({required String result}) {
    runner.add('[Compiling C code with clang...]\n');
    runner.add(result);
  }

  group('runner output', () {
    setUp(setUpTracker);
    tearDown(tearDownTracker);

    test('a C program that compiles and exits 0 is a success', () {
      runC(result: '');
      runner.add('[Running C executable...]\n');
      runner.add('Hello, World!\n');
      runner.add('\n[Process exited with code: 0]\n');
      expect(status.state, TuxState.success);
    });

    test('a C++ program that exits 0 is a success', () {
      runner.add('[Compiling C++ code with clang++...]\n');
      runner.add('[Running C++ executable...]\n');
      runner.add('\n[Process exited with code: 0]\n');
      expect(status.state, TuxState.success);
    });

    test('a failed clang build without a parse error: compile error', () {
      runC(result: '\n[Compilation failed with code 1]\n');
      expect(status.state, TuxState.compileError);
    });

    test('Dart exit code 254 without a parse error: compile error', () {
      runner.add('[Running Dart...]\n');
      runner.add('\n[Process exited with code: 254]\n');
      expect(status.state, TuxState.compileError);
    });

    test('254 from C is a crash', () {
      runC(result: '[Running C executable...]\n');
      runner.add('\n[Process exited with code: 254]\n');
      expect(status.state, TuxState.runtimeCrash);
    });

    test('a non-zero exit or a signal is a runtime crash', () {
      runner.add('[Running Dart...]\n');
      runner.add('\n[Process exited with code: 1]\n');
      expect(status.state, TuxState.runtimeCrash);

      status.setTuxState(TuxState.idle);
      runC(result: '[Running C executable...]\n');
      runner.add('\n[Process exited with code: -11]\n');
      expect(status.state, TuxState.runtimeCrash);
    });

    test('Stop is not a crash: its exit line is ignored', () {
      runner.add('[Running Dart...]\n');
      runner.add('\n[Process stopped by user]\n');
      runner.add('\n[Process exited with code: -15]\n');
      expect(status.state, TuxState.idle);

      // The next run reports normally again.
      runner.add('[Running Dart...]\n');
      runner.add('\n[Process exited with code: 3]\n');
      expect(status.state, TuxState.runtimeCrash);
    });

    test('ARM64 runs are ignored', () {
      runner.add('[Compiling ARM64 assembly with clang...]\n');
      runner.add('\n[Compilation failed with code 1]\n');
      expect(status.state, TuxState.idle);

      runner.add('[Running ARM64 assembly executable...]\n');
      runner.add('\n[Process exited with code: 0]\n');
      expect(status.state, TuxState.idle);

      // A covered language afterwards reports again.
      runner.add('[Running Dart...]\n');
      runner.add('\n[Process exited with code: 0]\n');
      expect(status.state, TuxState.success);
    });

    test('program output that is not a banner changes nothing', () {
      runner.add('Hello, World!\n');
      expect(status.state, TuxState.idle);
    });
  });

  group('each language', () {
    setUp(setUpTracker);
    tearDown(tearDownTracker);

    TuxState after(List<String> chunks) {
      chunks.forEach(runner.add);
      return status.state;
    }

    String exit(int code) => '\n[Process exited with code: $code]\n';

    test('C: parse errors are syntax errors, the rest compile errors', () {
      const failed = '\n[Compilation failed with code 1]\n';
      const banner = '[Compiling C code with clang...]\n';
      expect(
        after([banner, "main.c:2:3: error: expected ';'\n", failed]),
        TuxState.syntaxError,
      );
      expect(
        after([banner, "main.c:2:3: error: undeclared 'x'\n", failed]),
        TuxState.compileError,
      );
    });

    test('C: build warnings and UBSan errors are not a success', () {
      const banner = '[Compiling C code with clang...]\n';
      const running = '[Running C executable...]\n';
      expect(
        after([banner, 'main.c:1:1: warning: odd\n', running, exit(0)]),
        TuxState.warning,
      );
      expect(TuxState.warning.messages, contains(status.message));
      expect(
        after([banner, running, 'main.c:3:5: runtime error: x\n', exit(0)]),
        TuxState.runtimeCrash,
      );
      expect(after([banner, running, exit(0)]), TuxState.success);
    });

    test('Dart: parse errors, and warnings from the Diagnostics panel', () {
      const banner = '[Running Dart...]\n';
      expect(
        after([banner, "m.dart:1:9: Error: Expected ';'.\n", exit(254)]),
        TuxState.syntaxError,
      );
      tracker.reportDiagnostics(warnings: 1);
      expect(status.state, TuxState.syntaxError);
      expect(after([banner, exit(0)]), TuxState.warning);
    });

    test('Python: syntax errors, crashes and success', () {
      const banner = '[Running Python 3...]\n';
      expect(
        after([banner, 'IndentationError: unexpected indent\n', exit(1)]),
        TuxState.syntaxError,
      );
      expect(
        after([banner, 'ZeroDivisionError: division\n', exit(1)]),
        TuxState.runtimeCrash,
      );
      expect(after([banner, exit(0)]), TuxState.success);
    });

    test('a debug session reports like a Run', () {
      expect(
        after([
          '[Compiling with clang...]',
          '[Debugging C: main.c]',
          '[C program exited with code 0]',
        ]),
        TuxState.success,
      );
      expect(
        after(['[Debugging C: main.c]', '[Paused at main.c:4 (6)]']),
        TuxState.runtimeCrash,
      );
      expect(after(['[C debugging stopped]']), TuxState.idle);
      expect(
        after([
          '[Debugging Python 3: a.py]',
          'SyntaxError: invalid syntax',
          '[Python debugging session ended (exit code 1)]',
        ]),
        TuxState.syntaxError,
      );
      expect(
        after([
          '[Debugging Dart: a.dart]',
          '[Dart debugging session ended (exit code 255)]',
        ]),
        TuxState.runtimeCrash,
      );
    });

    testWidgets('no idle warning while busy; 60 s after the result', (
      tester,
    ) async {
      tracker.reportBusy(true);
      await tester.pump(const Duration(minutes: 3));
      expect(status.state, TuxState.idle);

      runner.add('[Running Dart...]\n');
      runner.add(exit(0));
      tracker.reportBusy(false);
      await tester.pump(const Duration(seconds: 59));
      expect(status.state, TuxState.success);
      await tester.pump(const Duration(seconds: 1));
      expect(TuxState.idleTimeoutMessages, contains(status.message));
      tracker.dispose();
    });
  });

  group('typing and idle timeout', () {
    testWidgets('60 s without typing is a warning, typing ends it', (
      tester,
    ) async {
      setUpTracker();
      addTearDown(tearDownTracker);

      await tester.pump(const Duration(seconds: 59));
      expect(status.state, TuxState.idle);
      await tester.pump(const Duration(seconds: 1));
      expect(status.state, TuxState.warning);

      tracker.reportTyping();
      expect(status.state, TuxState.idle);
    });

    testWidgets('each keystroke restarts the timeout', (tester) async {
      setUpTracker();
      addTearDown(tearDownTracker);

      await tester.pump(const Duration(seconds: 50));
      tracker.reportTyping();
      await tester.pump(const Duration(seconds: 50));
      expect(status.state, TuxState.idle);
      await tester.pump(const Duration(seconds: 10));
      expect(status.state, TuxState.warning);
    });

    testWidgets('typing after any run result goes back to idle', (
      tester,
    ) async {
      setUpTracker();
      addTearDown(tearDownTracker);

      runC(result: '\n[Compilation failed with code 1]\n');
      tracker.reportTyping();
      expect(status.state, TuxState.idle);

      // A syntax error, too: the user is fixing it.
      runC(result: "error: expected ';'\n");
      runner.add('\n[Compilation failed with code 1]\n');
      expect(status.state, TuxState.syntaxError);
      tracker.reportTyping();
      expect(status.state, TuxState.idle);
    });

    testWidgets('waking up after more than 5 min idle: sarcasm, then idle', (
      tester,
    ) async {
      var now = DateTime(2026, 1, 1);
      final wakeStatus = TuxStatusService(random: Random(2));
      final wakeTracker = TuxActivityTracker(
        status: wakeStatus,
        now: () => now,
        random: Random(4),
      );
      addTearDown(wakeTracker.dispose);

      // Pumps fake timers and the fake clock together.
      Future<void> wait(Duration d) async {
        now = now.add(d);
        await tester.pump(d);
      }

      await wait(const Duration(seconds: 60));
      expect(wakeStatus.state, TuxState.warning);
      await wait(const Duration(minutes: 5, seconds: 1));

      wakeTracker.reportTyping();
      expect(wakeStatus.state, TuxState.idle);
      expect(TuxState.wakeUpMessages, contains(wakeStatus.message));

      // Typing on during the wake-up keeps the message.
      await wait(const Duration(seconds: 2));
      wakeTracker.reportTyping();
      expect(TuxState.wakeUpMessages, contains(wakeStatus.message));

      await wait(const Duration(seconds: 3));
      expect(wakeStatus.state, TuxState.idle);
      expect(TuxState.idle.messages, contains(wakeStatus.message));
    });

    testWidgets('a short idle (5 min or less) wakes up normally', (
      tester,
    ) async {
      var now = DateTime(2026, 1, 1);
      final shortStatus = TuxStatusService(random: Random(2));
      final shortTracker = TuxActivityTracker(
        status: shortStatus,
        now: () => now,
      );
      addTearDown(shortTracker.dispose);

      now = now.add(const Duration(seconds: 60));
      await tester.pump(const Duration(seconds: 60));
      expect(shortStatus.state, TuxState.warning);
      now = now.add(const Duration(minutes: 5));
      await tester.pump(const Duration(minutes: 5));

      shortTracker.reportTyping();
      expect(shortStatus.state, TuxState.idle);
      expect(TuxState.idle.messages, contains(shortStatus.message));
    });

    testWidgets('a run result during the wake-up is not overwritten', (
      tester,
    ) async {
      var now = DateTime(2026, 1, 1);
      final status2 = TuxStatusService(random: Random(2));
      final runner2 = StreamController<String>.broadcast(sync: true);
      final tracker2 = TuxActivityTracker(status: status2, now: () => now)
        ..attachRunnerOutput(runner2.stream);
      addTearDown(() {
        tracker2.dispose();
        unawaited(runner2.close());
      });

      now = now.add(const Duration(seconds: 60));
      await tester.pump(const Duration(seconds: 60));
      expect(status2.state, TuxState.warning);
      now = now.add(const Duration(minutes: 6));
      tracker2.reportTyping();
      expect(TuxState.wakeUpMessages, contains(status2.message));

      runner2.add('[Running Dart...]\n');
      runner2.add('\n[Process exited with code: 0]\n');
      await tester.pump(const Duration(seconds: 5));
      expect(status2.state, TuxState.success);
    });
  });
}
