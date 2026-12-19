import 'package:classic_code_editor/utils/angle_pair.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('shouldPairAngle', () {
    test('opening angle brackets are paired', () {
      for (final (text, language) in [
        ('#include ', 'c'),
        ('  #  include', 'cpp'),
        ('template ', 'cpp'),
        ('std::vector', 'cpp'),
        ('unique_ptr', 'cpp'),
        ('static_cast', 'cpp'),
        ('Box', 'cpp'),
        ('List', 'dart'),
        ('final m = Map', 'dart'),
        ('Future', 'dart'),
      ]) {
        expect(
          shouldPairAngle(text, text.length, language),
          isTrue,
          reason: '$language: "$text<"',
        );
      }
    });

    test('comparisons and shifts are typed as usual', () {
      for (final (text, language) in [
        ('if (a ', 'c'),
        ('for (int i = 0; i', 'c'),
        ('cout <', 'cpp'),
        ('x ', 'dart'),
        ('count', 'dart'),
        ('List', 'python'),
        ('List', 'armasm'),
      ]) {
        expect(
          shouldPairAngle(text, text.length, language),
          isFalse,
          reason: '$language: "$text<"',
        );
      }
    });

    test('never in front of a word being edited', () {
      const text = 'Listvalue';
      expect(shouldPairAngle(text, 4, 'dart'), isFalse);
    });
  });

  test('pairAngle inserts <> with the caret inside', () {
    final edit = pairAngle('List', 4, 'dart')!;
    expect(edit.text, 'List<>');
    expect(edit.caret, 5);
    expect(pairAngle('a ', 2, 'dart'), isNull);
  });

  test('typing > steps over the inserted closer, nested too', () {
    // Map<String, List<|>>  ->  type `>` twice.
    const text = 'Map<String, List<int>>';
    final first = stepOverAngle(text, 20)!;
    expect(first.text, text);
    expect(first.caret, 21);
    final second = stepOverAngle(text, 21)!;
    expect(second.caret, 22);
  });

  test('a > with no open < before it is typed normally', () {
    expect(stepOverAngle('a >> b', 3), isNull);
    expect(stepOverAngle('x', 0), isNull);
  });

  test('Backspace in an empty <> removes both', () {
    final edit = deleteEmptyAngle('List<>', 5)!;
    expect(edit.text, 'List');
    expect(edit.caret, 4);
    expect(deleteEmptyAngle('List<int>', 5), isNull);
  });
}
