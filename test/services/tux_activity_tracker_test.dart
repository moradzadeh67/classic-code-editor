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

    test('a failed clang build without diagnostic errors: compile error', () {
      runC(result: '\n[Compilation failed with code 1]\n');
      expect(status.state, TuxState.compileError);
    });

    test('Dart exit code 254 without diagnostic errors: compile error', () {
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

    test('Python and ARM64 runs are ignored', () {
      runner.add('[Running Python 3...]\n');
      runner.add('\n[Process exited with code: 1]\n');
      expect(status.state, TuxState.idle);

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

  group('diagnostics only count on Run', () {
    setUp(setUpTracker);
    tearDown(tearDownTracker);

    test('errors while typing change nothing', () {
      tracker.reportDiagnostics(errors: 2, warnings: 3);
      expect(status.state, TuxState.idle);
      tracker.reportDiagnostics(errors: 0, warnings: 1);
      expect(status.state, TuxState.idle);
      tracker.reportDiagnostics(errors: 0, warnings: 0);
      expect(status.state, TuxState.idle);
    });

    test('a failed build with diagnostic errors is a syntax error', () {
      tracker.reportDiagnostics(errors: 1, warnings: 0);
      runC(result: '\n[Compilation failed with code 1]\n');
      expect(status.state, TuxState.syntaxError);
    });

    test('Dart 254 with diagnostic errors is a syntax error', () {
      tracker.reportDiagnostics(errors: 3, warnings: 0);
      runner.add('[Running Dart...]\n');
      runner.add('\n[Process exited with code: 254]\n');
      expect(status.state, TuxState.syntaxError);
    });

    test('a later diagnostics update never overrides a run result', () {
      tracker.reportDiagnostics(errors: 0, warnings: 0);
      runC(result: '[Running C executable...]\n');
      runner.add('\n[Process exited with code: 0]\n');
      expect(status.state, TuxState.success);

      // The server republishes after Run flushes the document.
      tracker.reportDiagnostics(errors: 2, warnings: 1);
      expect(status.state, TuxState.success);
    });

    test('a program that runs is a success even with stale errors', () {
      tracker.reportDiagnostics(errors: 1, warnings: 0);
      runC(result: '[Running C executable...]\n');
      runner.add('\n[Process exited with code: 0]\n');
      expect(status.state, TuxState.success);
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
      tracker.reportDiagnostics(errors: 1, warnings: 0);
      runC(result: '\n[Compilation failed with code 1]\n');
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
