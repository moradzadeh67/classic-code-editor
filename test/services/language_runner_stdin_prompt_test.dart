import 'dart:async';
import 'dart:io';

import 'package:classic_code_editor/services/language_runner_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Run's C/C++ programs get a **pipe** for stdout, and C stdio fully buffers a
/// pipe, so `printf("Enter two numbers: ")` used to stay invisible until the
/// program exited. These tests use the real toolchain and the real binary
/// because only a real `scanf` can prove that the prompt reaches the Console
/// *before* the user's answer is written to stdin.
const String _promptProgram = '''
#include <stdio.h>

int main(void) {
  int a = 0;
  int b = 0;
  printf("Enter two numbers: ");
  if (scanf("%d %d", &a, &b) != 2) {
    return 1;
  }
  printf("%d\\n", a * b);
  return 0;
}
''';

/// The exact text the program prints *without* a trailing newline.
const String _prompt = 'Enter two numbers: ';

/// A source file with a deliberate syntax error on its **third** line. The
/// compiler must point at `main.c:3:` / `main.cpp:3:`; the extra helper
/// translation unit must never shift the user's line numbers.
const String _brokenProgram = '''
int main(void) {
  int value = 0;
  value = ;
  return value;
}
''';

/// The shape of a console menu: `print` lines, a prompt with `end=""`, then
/// `sys.stdin.readline()` - which, unlike `input()`, never flushes stdout. On
/// a pipe Python block-buffers all of it, so before `-u` the menu never showed
/// and the program looked hung.
const String _pythonMenuProgram = '''
import sys

print("===== Menu =====")
print("1. Multiply")
print("Choose: ", end="")
raw = sys.stdin.readline().strip()
a, b = (int(x) for x in raw.split())
print(a * b)
''';

bool _hasToolchain(String tool) {
  try {
    return Process.runSync(tool, ['--version']).exitCode == 0;
  } catch (_) {
    // Not installed: the group is skipped instead of failing.
    return false;
  }
}

void main() {
  final hasClang = _hasToolchain('clang');
  final hasClangCpp = _hasToolchain('clang++');
  final hasPython = _hasToolchain('python3');

  test('Run starts python3 unbuffered (-u before the script)', () {
    expect(pythonRunArguments('/tmp/a.py'), <String>['-u', '/tmp/a.py']);
  });

  late LanguageRunnerService runnerService;
  final StringBuffer output = StringBuffer();
  StreamSubscription<String>? subscription;

  /// The run currently in flight, so teardown can wait for it after the kill
  /// instead of closing the service under a live process.
  Future<void>? pendingRun;

  setUp(() {
    runnerService = LanguageRunnerService();
    output.clear();
    subscription = runnerService.outputStream.listen(output.write);
  });

  tearDown(() async {
    // A failing test must never leave a blocked `scanf` behind: kill first,
    // then let the run unwind, then close the service.
    runnerService.stopExecution();
    try {
      await pendingRun?.timeout(const Duration(seconds: 10));
    } catch (_) {
      // Expected when the process was killed by this teardown.
    }
    pendingRun = null;
    await subscription?.cancel();
    subscription = null;
    runnerService.dispose();
  });

  /// Starts [source], waits (with a timeout) for [prompt] on `outputStream`,
  /// then answers with [input].
  ///
  /// The prompt is awaited **before** `sendInput`, which is exactly the
  /// behaviour under test: with a buffered stdout the program is blocked in
  /// `scanf`, nothing is ever printed, and the wait times out.
  Future<void> runAndAnswerPrompt({
    required String filePath,
    required String source,
    required String language,
    required String prompt,
    required String input,
  }) async {
    final promptArrived = Completer<void>();
    final promptSubscription = runnerService.outputStream.listen((line) {
      if (!promptArrived.isCompleted && output.toString().contains(prompt)) {
        promptArrived.complete();
      }
    });
    addTearDown(promptSubscription.cancel);

    pendingRun = runnerService.runCode(filePath, source);

    try {
      await promptArrived.future.timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw TestFailure(
        '[$language] the program never printed its prompt before stdin was '
        'written. It prints "$prompt" without a newline, so this means stdout '
        'is still block-buffered. Console so far:\n$output',
      );
    }

    // Still waiting for input, not finished: the prompt really came first.
    expect(runnerService.isRunning, isTrue, reason: language);
    expect(output.toString(), contains(prompt));

    runnerService.sendInput(input);
    await pendingRun!.timeout(const Duration(seconds: 60));
    pendingRun = null;
    // `outputStream` is a broadcast stream, so the last chunks (the product and
    // the exit line) are still queued as microtasks when the run's future
    // completes.
    await pumpEventQueue();
  }

  group('Run unbuffers stdout for C', () {
    test(
      'the prompt reaches the Console before sendInput, then 4 x 5 = 20',
      () async {
        await runAndAnswerPrompt(
          filePath: '/tmp/ide_unbuffer_prompt.c',
          source: _promptProgram,
          language: 'C',
          prompt: _prompt,
          input: '4 5',
        );

        expect(output.toString(), contains('20'));
        expect(output.toString(), contains('> 4 5'));
        expect(runnerService.exitCode, 0);
        expect(runnerService.isRunning, isFalse);
      },
    );

    test('a compile error still reports the user line', () async {
      pendingRun = runnerService.runCode(
        '/tmp/ide_unbuffer_broken.c',
        _brokenProgram,
      );
      await pendingRun!.timeout(const Duration(seconds: 60));
      pendingRun = null;
      await pumpEventQueue();

      expect(output.toString(), contains('main.c:3:'));
      expect(output.toString(), contains('[Compilation failed'));
    });
  }, skip: hasClang ? null : 'clang is not installed');

  group('Run unbuffers stdout for C++', () {
    test(
      'the prompt reaches the Console before sendInput, then 4 x 5 = 20',
      () async {
        await runAndAnswerPrompt(
          filePath: '/tmp/ide_unbuffer_prompt.cpp',
          source: _promptProgram,
          language: 'C++',
          prompt: _prompt,
          input: '4 5',
        );

        expect(output.toString(), contains('20'));
        expect(output.toString(), contains('> 4 5'));
        expect(runnerService.exitCode, 0);
        expect(runnerService.isRunning, isFalse);
      },
    );

    test('a compile error still reports the user line', () async {
      pendingRun = runnerService.runCode(
        '/tmp/ide_unbuffer_broken.cpp',
        _brokenProgram,
      );
      await pendingRun!.timeout(const Duration(seconds: 60));
      pendingRun = null;
      await pumpEventQueue();

      expect(output.toString(), contains('main.cpp:3:'));
      expect(output.toString(), contains('[Compilation failed'));
    });
  }, skip: hasClangCpp ? null : 'clang++ is not installed');

  group('Run unbuffers stdout for Python', () {
    test(
      'a menu read with sys.stdin.readline shows before sendInput',
      () async {
        await runAndAnswerPrompt(
          filePath: '/tmp/ide_unbuffer_menu.py',
          source: _pythonMenuProgram,
          language: 'Python',
          prompt: 'Choose: ',
          input: '4 5',
        );

        expect(output.toString(), contains('===== Menu ====='));
        expect(output.toString(), contains('20'));
        expect(runnerService.exitCode, 0);
        expect(runnerService.isRunning, isFalse);
      },
    );
  }, skip: hasPython ? null : 'python3 is not installed');
}
