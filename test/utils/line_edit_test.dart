import 'package:classic_code_editor/utils/line_edit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('lineEndOffset', () {
    test('returns the end of the caret line', () {
      expect(lineEndOffset(text: 'foo(1)\nbar()', caret: 2), 6);
      expect(lineEndOffset(text: 'foo(1)\nbar()', caret: 8), 12);
    });

    test('works at the very start, at a line end and on a blank line', () {
      expect(lineEndOffset(text: 'x = 1', caret: 0), 5);
      expect(lineEndOffset(text: 'a\nb', caret: 1), 1);
      expect(lineEndOffset(text: 'a\n\nb', caret: 2), 2);
      expect(lineEndOffset(text: '', caret: 0), 0);
    });
  });

  group('goToNextLine (J+L)', () {
    test('lands on the code of the next line', () {
      final r = goToNextLine(text: 'a {\n  b;\n}', caret: 1);
      expect((r.text, r.caret), ('a {\n  b;\n}', 6));
    });

    test('indents a blank line and opens one after the last line', () {
      final blank = goToNextLine(text: 'f() {\n\n}', caret: 0);
      expect((blank.text, blank.caret), ('f() {\n  \n}', 8));

      final last = goToNextLine(text: '  if (x) {', caret: 0);
      expect((last.text, last.caret), ('  if (x) {\n    ', 15));
    });
  });

  group('lineCodeStartOffset (J+H)', () {
    test('skips the indentation', () {
      expect(lineCodeStartOffset(text: 'a\n  b();', caret: 7), 4);
      expect(lineCodeStartOffset(text: 'x = 1', caret: 0), 0);
      expect(lineCodeStartOffset(text: 'a\n  ', caret: 2), 4);
    });
  });

  group('moveLines', () {
    LineEditResult move(String text, int from, int to, {required bool up}) =>
        moveLines(text: text, selectionStart: from, selectionEnd: to, up: up);

    test('moves the caret line and keeps the caret on it', () {
      final up = move('a\nbb\nc', 3, 3, up: true);
      expect((up.text, up.selectionStart), ('bb\na\nc', 1));

      final down = move('a\nbb\nc', 3, 3, up: false);
      expect((down.text, down.selectionStart), ('a\nc\nbb', 5));
    });

    test('moves a selection and stops at the edges', () {
      final block = move('a\nb\nc', 0, 3, up: false);
      expect(block.text, 'c\na\nb');
      expect((block.selectionStart, block.selectionEnd), (2, 5));

      expect(move('a\nb', 0, 0, up: true).text, 'a\nb');
      expect(move('a\nb', 2, 2, up: false).text, 'a\nb');
    });
  });

  group('deleteLines', () {
    LineEditResult delete(String text, int from, [int? to]) =>
        deleteLines(text: text, selectionStart: from, selectionEnd: to ?? from);

    test('removes the line and keeps the column', () {
      final r = delete('ab\ncd\nef', 4);
      expect((r.text, r.selectionStart), ('ab\nef', 4));
    });

    test('handles the last line, several lines and the only line', () {
      expect(delete('ab\ncd', 4).text, 'ab');
      expect(delete('a\nb\nc', 0, 3).text, 'c');
      expect(delete('only', 2).text, '');
    });
  });
}
