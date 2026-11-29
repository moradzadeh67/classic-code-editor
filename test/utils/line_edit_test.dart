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
}
