import 'package:classic_code_editor/models/syntax_scheme.dart';
import 'package:classic_code_editor/utils/multi_language_highlighter.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';
import 'package:flutter_code_editor/src/code_field/span_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Color _defaultText = Color(0xFF000000);

/// `(character, color, bold)` of every non-blank character the editor paints,
/// through the same `SpanBuilder` + `CodeThemeData` path `CodeEditorPanel`
/// uses.
List<({String char, Color? color, bool bold})> _paintedChars(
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
    rootStyle: const TextStyle(color: _defaultText),
  ).build();

  final out = <({String char, Color? color, bool bold})>[];
  void walk(InlineSpan span, TextStyle? inherited) {
    if (span is! TextSpan) return;
    final effective = span.style ?? inherited;
    for (final rune in (span.text ?? '').runes) {
      final char = String.fromCharCode(rune);
      if (char.trim().isEmpty) continue;
      out.add((
        char: char,
        color: effective?.color,
        bold: (effective?.fontWeight ?? FontWeight.normal) == FontWeight.bold,
      ));
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      walk(child, effective);
    }
  }

  walk(root, const TextStyle(color: _defaultText));
  return out;
}

void main() {
  // `class User  {}`: the opening brace used to be left in the default text
  // color (and not bold) because the grammar's class mode ends on `{` and keeps
  // that character for itself, while the closing `}` got the brace color.
  final cases = <String, String>{'Dart': 'demo.dart', 'C++': 'demo.cpp'};

  for (final entry in cases.entries) {
    for (final scheme in SyntaxScheme.values) {
      test('${entry.key} / ${scheme.id}: { and } of a class match', () {
        final source = entry.key == 'Dart'
            ? 'class User  {}\nclass A {\n  int x;\n}\n'
            : 'class User  {};\nclass A {\n  int x;\n};\n';
        final chars = _paintedChars(source, entry.value, scheme);
        final open = chars.where((c) => c.char == '{').toList();
        final close = chars.where((c) => c.char == '}').toList();

        expect(open, hasLength(2));
        expect(close, hasLength(2));
        for (final brace in [...open, ...close]) {
          expect(brace.color, open.first.color, reason: 'same color');
          expect(brace.bold, isTrue, reason: 'bold like every other brace');
          expect(brace.color, isNot(_defaultText));
        }
      });
    }
  }

  test('C++: the { and } of a function match too', () {
    final chars = _paintedChars(
      'int main() {\n  return 0;\n}\n',
      'demo.cpp',
      SyntaxScheme.colorful,
    );
    final open = chars.firstWhere((c) => c.char == '{');
    final close = chars.firstWhere((c) => c.char == '}');
    expect(open.color, close.color);
    expect(open.bold, close.bold);
    expect(chars.where((c) => c.char == '{'), hasLength(1));
  });
}
