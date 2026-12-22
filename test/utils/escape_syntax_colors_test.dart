import 'package:flutter_test/flutter_test.dart';
import 'package:highlight/highlight.dart' show Node, highlight;

import 'package:classic_code_editor/models/syntax_scheme.dart';
import 'package:classic_code_editor/utils/multi_language_highlighter.dart';

/// The text of every node the grammar tagged [className], in source order.
List<String> tagged(String language, String source, String className) {
  highlight.registerLanguage(
    language,
    MultiLanguageHighlighter.getModeForLanguage(language),
  );
  final found = <String>[];

  String textOf(Node node) =>
      node.value ?? (node.children ?? const <Node>[]).map(textOf).join();

  void walk(List<Node>? nodes) {
    for (final node in nodes ?? const <Node>[]) {
      if (node.className == className) {
        found.add(textOf(node));
      } else {
        walk(node.children);
      }
    }
  }

  walk(highlight.parse(source, language: language).nodes);
  return found;
}

void main() {
  test('C: every escape of a printf format gets its own class', () {
    const source = r'''
int main() {
  printf("%d\n %d\t \x41\\ \"q\"\n", e, f, g);
  return 0;
}
''';
    expect(tagged('cpp', source, 'escape'), [
      r'\n',
      r'\t',
      r'\x41',
      r'\\',
      r'\"',
      r'\"',
      r'\n',
    ]);
  });

  test('C: character literals, and the lines after them', () {
    const source = r'''
char a = '\n';
char b = 'x';
char c = '\'';
int done = 1;
''';
    expect(tagged('cpp', source, 'escape'), [r'\n', r"\'"]);
    expect(tagged('cpp', source, 'string'), [r"'\n'", "'x'", r"'\''"]);
    expect(tagged('cpp', source, 'keyword'), ['char', 'char', 'char', 'int']);
  });

  test('Dart: cooked strings only', () {
    const source = r'''
var a = "x\n$y";
var b = 'x\t';
var c = r'\d\n';
var d = """x\u{1F600}""";
''';
    expect(tagged('dart', source, 'escape'), [r'\n', r'\t', r'\u{1F600}']);
    expect(tagged('dart', source, 'subst'), [r'$y']);
  });

  test('Python: cooked strings only', () {
    const source = r'''
a = "x\n"
b = 'x\t'
c = f"{a}\n"
d = r"\d"
e = rb'\d'
f = br"\d"
g = fr"{a}\d"
h = R"""\d"""
i = b"\x00"
done = True
''';
    expect(tagged('python', source, 'escape'), [r'\n', r'\t', r'\n', r'\x00']);
    expect(tagged('python', source, 'subst'), ['{a}', '{a}']);
    expect(tagged('python', source, 'literal'), ['True']);
  });

  test('every scheme paints escapes apart from strings', () {
    for (final scheme in SyntaxScheme.values) {
      final styles = MultiLanguageHighlighter.getThemeStyles(scheme);
      expect(styles['escape']?.color, isNotNull, reason: scheme.id);
      expect(
        styles['escape']?.color,
        isNot(styles['string']?.color),
        reason: scheme.id,
      );
      expect(styles['escape']?.fontWeight, isNull, reason: scheme.id);
    }
  });
}
