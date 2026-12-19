import 'package:classic_code_editor/ui/console/console_panel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('IDE messages are status lines (blue)', () {
    for (final line in [
      '[Running Dart...]',
      '[Compiling C code with clang...]',
      '[Process exited with code: 0]',
      '[C++ program exited with code 0]',
      '[ARM64 Assembly debugging stopped]',
      '[Paused at main.c:8 (3)]',
      '[lldb session ended (exit code 0)]',
    ]) {
      expect(ConsolePanel.isIdeStatusLine(line), isTrue, reason: line);
    }
  });

  test('bracketed program output stays program output (green)', () {
    for (final line in [
      '[4, 16, 36, 64, 100, 144]',
      '[Apple, Banana]',
      '[]',
      '[1]',
      '[true, false]',
      "['a', 'b']",
      '[x=1]',
    ]) {
      expect(ConsolePanel.isIdeStatusLine(line), isFalse, reason: line);
    }
  });
}
