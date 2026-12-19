import 'package:classic_code_editor/models/syntax_scheme.dart';
import 'package:classic_code_editor/utils/multi_language_highlighter.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';
import 'package:flutter_code_editor/src/code_field/span_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Color _text = Color(0xFF000000);

/// `(word, effective style)` for every painted span, through the same
/// `SpanBuilder` + `CodeThemeData` path the editor uses.
List<({String text, TextStyle? style})> _painted(
  String source,
  String filePath,
  SyntaxScheme scheme,
) {
  final controller = MultiLanguageHighlighter.createController(
    text: source,
    filePath: filePath,
  );
  addTearDown(controller.dispose);
  final root = SpanBuilder(
    code: controller.code,
    theme: CodeThemeData(
      styles: MultiLanguageHighlighter.getThemeStyles(scheme),
    ),
    rootStyle: const TextStyle(color: _text),
  ).build();
  final out = <({String text, TextStyle? style})>[];
  void walk(InlineSpan span, TextStyle? inherited) {
    if (span is! TextSpan) return;
    final effective = inherited?.merge(span.style) ?? span.style;
    final text = span.text;
    if (text != null && text.trim().isNotEmpty) {
      out.add((text: text, style: effective));
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      walk(child, effective);
    }
  }

  walk(root, const TextStyle(color: _text));
  return out;
}

/// The style of the span holding [word] (its [n]-th occurrence).
TextStyle? _styleOf(
  List<({String text, TextStyle? style})> painted,
  String word, [
  int n = 0,
]) {
  var seen = 0;
  for (final entry in painted) {
    if (RegExp('\\b${RegExp.escape(word)}\\b').hasMatch(entry.text)) {
      if (seen == n) return entry.style;
      seen++;
    }
  }
  return null;
}

/// `main`, its two parentheses and its two braces, the same in every scheme.
const Color _entryColor = Color(0xFF00B6BD);

const _sources = <String, String>{
  'demo.c':
      '#include <stdio.h>\n'
      '\n'
      'int add(int a, int b) {\n'
      '  return a + b;\n'
      '}\n'
      '\n'
      'int main(void) {\n'
      '  int domain = add(1, 2);\n'
      '  printf("%d\\n", domain);\n'
      '  return 0;\n'
      '}\n',
  'demo.cpp':
      '#include <iostream>\n'
      '\n'
      'int main() {\n'
      '  int x = 1;\n'
      '  std::cout << x << std::endl;\n'
      '  return 0;\n'
      '}\n',
  'demo.dart':
      'int add(int a, int b) => a + b;\n'
      '\n'
      'void main() {\n'
      '  final mainMenu = add(1, 2);\n'
      '  print(mainMenu);\n'
      '}\n',
  // Nested blocks inside main, and code after it: only main's own braces
  // change, and everything after main's `}` is lexed normally again.
  'nested.c':
      'int main(void) {\n'
      '  if (1) {\n'
      '    for (;;) { break; }\n'
      '  }\n'
      '  return 0;\n'
      '}\n'
      '\n'
      'int after(void) {\n'
      '  return 1;\n'
      '}\n',
  'nested.dart':
      'void main() async {\n'
      '  if (true) {\n'
      '    print(\'\${1}\');\n'
      '  }\n'
      '}\n'
      '\n'
      'class After {}\n',
};

/// Offset of the `}` that closes the `{` at [open] in [source].
int _matchingBrace(String source, int open) {
  var depth = 0;
  for (var i = open; i < source.length; i++) {
    if (source[i] == '{') depth++;
    if (source[i] == '}' && --depth == 0) return i;
  }
  return -1;
}

/// The color of every character of [source] as painted, in order (spaces
/// and newlines included), so a character can be found by its offset.
List<Color?> _charColors(String source, String file, SyntaxScheme scheme) {
  final controller = MultiLanguageHighlighter.createController(
    text: source,
    filePath: file,
  );
  addTearDown(controller.dispose);
  final root = SpanBuilder(
    code: controller.code,
    theme: CodeThemeData(
      styles: MultiLanguageHighlighter.getThemeStyles(scheme),
    ),
    rootStyle: const TextStyle(color: _text),
  ).build();
  final colors = <Color?>[];
  void walk(InlineSpan span, TextStyle? inherited) {
    if (span is! TextSpan) return;
    final effective = inherited?.merge(span.style) ?? span.style;
    for (var i = 0; i < (span.text ?? '').length; i++) {
      colors.add(effective?.color);
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      walk(child, effective);
    }
  }

  walk(root, const TextStyle(color: _text));
  return colors;
}

void main() {
  for (final scheme in SyntaxScheme.values) {
    for (final MapEntry(key: file, value: source) in _sources.entries) {
      test(
        '${scheme.label}: `main()` stands out in $file, the rest is intact',
        () {
          final styles = MultiLanguageHighlighter.getThemeStyles(scheme);
          final colors = _charColors(source, file, scheme);
          expect(colors.length, source.length);

          // `main`, its `(` and its matching `)` are the entry-point color.
          final at = source.indexOf('main(');
          final close = source.indexOf(')', at);
          for (final i in [at, at + 3, at + 4, close]) {
            expect(colors[i], _entryColor, reason: '"${source[i]}" @ $i');
          }
          final painted = _painted(source, file, scheme);
          expect(_styleOf(painted, 'main')?.fontWeight, FontWeight.bold);

          // Between the parentheses, `void` stays a keyword.
          final inside = source.indexOf('void', at);
          if (inside >= 0 && inside < close) {
            expect(colors[inside], styles['keyword']!.color);
          }

          // Every other parenthesis keeps the ordinary bracket color.
          for (var i = 0; i < source.length; i++) {
            if ((source[i] == '(' || source[i] == ')') &&
                i != at + 4 &&
                i != close) {
              expect(
                colors[i],
                styles['punctuation']!.color,
                reason: '"${source[i]}" @ $i',
              );
            }
          }

          // The body after `main(...)` was lexed normally: a grammar patch
          // that fails to close shows up as lost colors on later lines.
          final lastReturn = source.lastIndexOf('return');
          if (lastReturn > at) {
            expect(colors[lastReturn], styles['keyword']!.color);
          }

          // main's `{` and its matching `}` are the entry-point color...
          final open = source.indexOf('{', close);
          final end = _matchingBrace(source, open);
          expect(colors[open], _entryColor, reason: 'main {');
          expect(colors[end], _entryColor, reason: 'main }');
          // ...every other brace keeps the ordinary curly-brace color.
          for (var i = 0; i < source.length; i++) {
            if ((source[i] == '{' || source[i] == '}') &&
                i != open &&
                i != end &&
                // `${...}` belongs to the string interpolation.
                !(i > 0 && source[i - 1] == r'$') &&
                !(source.substring(0, i).endsWith(r'${1'))) {
              expect(
                colors[i],
                styles['curlyBrace']!.color,
                reason: '"${source[i]}" @ $i',
              );
            }
          }
          // Inside main, keywords keep their color (nested blocks lexed).
          for (final word in ['if', 'for', 'break', 'return']) {
            final i = source.indexOf(RegExp('\\b$word\\b'), open);
            if (i > open && i < end) {
              expect(colors[i], styles['keyword']!.color, reason: word);
            }
          }

          // Only `main(`: `domain` / `mainMenu` / `add` are untouched.
          for (final other in ['domain', 'mainMenu', 'add']) {
            final i = source.indexOf(other);
            if (i >= 0) {
              expect(colors[i], isNot(_entryColor), reason: other);
            }
          }
        },
      );
    }
  }
}
