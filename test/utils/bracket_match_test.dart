import 'package:classic_code_editor/utils/bracket_match.dart';
import 'package:flutter_test/flutter_test.dart';

/// The matched offsets as a record, or null.
(int, int)? pairAt(String text, int caret, [String language = 'cpp']) {
  final pair = findBracketPair(text: text, caret: caret, language: language);
  return pair == null ? null : (pair.open, pair.close);
}

void main() {
  group('findBracketPair', () {
    test('matches the bracket touching the caret, from either side', () {
      expect(pairAt('f(a[0])', 2), (1, 6));
      expect(pairAt('f(a[0])', 7), (1, 6));
      expect(pairAt('f(a[0])', 3), (3, 5));
    });

    test('falls back to the bracket the line leaves open', () {
      const code = 'int main() {\n  x(1);\n}';
      expect(pairAt(code, 0), (11, 21));
      expect(pairAt(code, 15), null);
    });

    test('ignores strings, character literals and comments', () {
      expect(pairAt('f(")", \')\') // )', 1), (1, 10));
      expect(pairAt('a(/* ) */ b)', 1), (1, 11));
      expect(pairAt('f(\n  # )\n)', 1, 'python'), (1, 9));
      expect(pairAt("g(1'000)", 1), (1, 7));
    });

    test('sees brackets inside a Dart interpolation only', () {
      expect(pairAt(r"'${f(x)}('", 4, 'dart'), (4, 6));
      expect(pairAt(r"'${f(x)}('", 9, 'dart'), null);
    });

    test('gives no pair to an unmatched bracket', () {
      expect(pairAt('f(', 2), null);
      expect(pairAt(')', 1), null);
    });
  });

  test('nested pairs of any kind count one level each', () {
    //          0123456789012
    const code = 'f([{x}]) ( ")"';
    expect(bracketDepths(code, 'dart'), {1: 0, 7: 0, 2: 1, 6: 1, 3: 2, 5: 2});
  });

  test('unclosed parentheses do not cost the outer blocks their pair', () {
    const text = 'for (;;) {\n  if ((a) {\n  }\n}\n';
    final open = text.indexOf('{');
    final pair = findBracketPair(text: text, caret: open + 1, language: 'cpp');
    expect(pair?.open, open);
    expect(pair?.close, text.lastIndexOf('}'));
  });
}
