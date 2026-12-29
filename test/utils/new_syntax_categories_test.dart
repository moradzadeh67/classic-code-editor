import 'package:classic_code_editor/models/syntax_scheme.dart';
import 'package:classic_code_editor/utils/multi_language_highlighter.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';
import 'package:flutter_code_editor/src/code_field/span_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Color _text = Color(0xFF000000);

/// The style of every character of [source] as painted, through the same
/// `SpanBuilder` + `CodeThemeData` path the editor uses.
List<TextStyle?> _charStyles(String source, String file, SyntaxScheme scheme) {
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
  final styles = <TextStyle?>[];
  void walk(InlineSpan span, TextStyle? inherited) {
    if (span is! TextSpan) return;
    final effective = inherited?.merge(span.style) ?? span.style;
    for (var i = 0; i < (span.text ?? '').length; i++) {
      styles.add(effective);
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      walk(child, effective);
    }
  }

  walk(root, const TextStyle(color: _text));
  return styles;
}

/// Expected colors per scheme: doc comment, annotation, preprocessor,
/// interpolation, ordinary comment.
const _expected = <SyntaxScheme, Map<String, Color>>{
  SyntaxScheme.standard: {
    'doc': Color(0xFF3F5FBF),
    'annotation': Color(0xFF9C6500),
    'preprocessor': Color(0xFF7B1FA2),
    'interpolation': Color(0xFF0277BD),
    'comment': Color(0xFF8F8F8F),
  },
  SyntaxScheme.colorful: {
    'doc': Color(0xFF3F5FBF),
    'annotation': Color(0xFF9C6500),
    'preprocessor': Color(0xFF4B3FE0),
    'interpolation': Color(0xFFB71C1C),
    'comment': Color(0xFF8F8F8F),
  },
  SyntaxScheme.earth: {
    'doc': Color(0xFF6B5B8A),
    'annotation': Color(0xFF006E78),
    'preprocessor': Color(0xFFB8860B),
    'interpolation': Color(0xFF0277BD),
    'comment': Color(0xFF8A7056),
  },
  SyntaxScheme.nordic: {
    'doc': Color(0xFF5F8AA8),
    'annotation': Color(0xFF9A7B2F),
    'preprocessor': Color(0xFF8A6BB8),
    'interpolation': Color(0xFFD1495B),
    'comment': Color(0xFF7C8B99),
  },
};

void main() {
  for (final scheme in SyntaxScheme.values) {
    final want = _expected[scheme]!;

    group(scheme.label, () {
      test('Dart: /// and /** */ are doc comments, // stays a comment', () {
        const source =
            '/// Adds two numbers.\n'
            '/** Block doc. */\n'
            '// plain comment\n'
            'int add(int a, int b) => a + b;\n';
        final s = _charStyles(source, 'demo.dart', scheme);
        expect(s[source.indexOf('Adds')]!.color, want['doc']);
        expect(s[source.indexOf('Adds')]!.fontStyle, FontStyle.italic);
        expect(s[source.indexOf('Block')]!.color, want['doc']);
        expect(s[source.indexOf('plain')]!.color, want['comment']);
        // The code after the comments is lexed normally.
        expect(
          s[source.indexOf('int')]!.color,
          isNot(want['doc']),
          reason: 'a doc comment must end at its line / */',
        );
      });

      test('C: /** */ is a doc comment, /* */ and /**/ stay comments', () {
        const source =
            '/** Returns the sum. */\n'
            '/* plain */\n'
            '/**/ int x = 1;\n'
            'int add(int a, int b) { return a + b; }\n';
        final s = _charStyles(source, 'demo.c', scheme);
        expect(s[source.indexOf('Returns')]!.color, want['doc']);
        expect(s[source.indexOf('plain')]!.color, want['comment']);
        expect(
          s[source.indexOf('int x')]!.color,
          isNot(want['doc']),
          reason: '/**/ is an empty comment, not an unclosed doc comment',
        );
      });

      test('annotation (Dart, Python) and preprocessor (C) are apart', () {
        const dartSource =
            'class A {\n  @override\n  String toString() => "";\n}\n';
        final dart = _charStyles(dartSource, 'demo.dart', scheme);
        expect(
          dart[dartSource.indexOf('@override') + 1]!.color,
          want['annotation'],
        );

        const pySource = '@staticmethod\ndef f():\n    pass\n';
        final py = _charStyles(pySource, 'demo.py', scheme);
        expect(py[pySource.indexOf('staticmethod')]!.color, want['annotation']);

        const cSource = '#include <stdio.h>\nint x;\n';
        final c = _charStyles(cSource, 'demo.c', scheme);
        expect(c[cSource.indexOf('include')]!.color, want['preprocessor']);
        expect(want['annotation'], isNot(want['preprocessor']));
      });

      test('Dart interpolation stands out from the string around it', () {
        const source = r"final s = 'Hi $name, ${a + 1} items';";
        final s = _charStyles(source, 'demo.dart', scheme);
        final string = MultiLanguageHighlighter.getThemeStyles(
          scheme,
        )['string']!.color;
        expect(s[source.indexOf('Hi')]!.color, string);
        expect(s[source.indexOf(r'$name') + 1]!.color, want['interpolation']);
        // The `$`, `${` and `}` take the operator color instead.
        final mark = MultiLanguageHighlighter.getThemeStyles(
          scheme,
        )['operator']!.color;
        for (final at in [
          source.indexOf(r'$name'),
          source.indexOf(r'${'),
          source.indexOf(r'${') + 1,
          source.indexOf('}'),
        ]) {
          expect(s[at]!.color, mark, reason: '"${source[at]}" @ $at');
        }
        expect(s[source.indexOf('a +')]!.color, want['interpolation']);
        expect(s[source.indexOf('items')]!.color, string);
      });
    });
  }
}
