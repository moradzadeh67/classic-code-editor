import 'package:classic_code_editor/utils/dart_snippets.dart';
import 'package:classic_code_editor/utils/snippet_expander.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('snippetCompletions', () {
    test('matches snippets by typed prefix (case-insensitive)', () {
      final items = snippetCompletions(prefix: 'st', language: 'dart');
      expect(items.map((i) => i.label), equals(['stless', 'stful']));

      final upper = snippetCompletions(prefix: 'ST', language: 'dart');
      expect(upper.map((i) => i.label), equals(['stless', 'stful']));
    });

    test('empty prefix returns every snippet', () {
      final items = snippetCompletions(prefix: '', language: 'dart');
      expect(items.length, equals(dartSnippets.length));
    });

    test('snippets are marked as snippet format', () {
      final items = snippetCompletions(prefix: 'for', language: 'dart');
      expect(items.map((i) => i.label), equals(['fori', 'forin']));
      for (final item in items) {
        expect(item.kind, equals('snippet'));
        expect(item.insertTextFormat, equals(2));
        expect(item.detail, isNotNull);
      }
    });

    test('Dart-only snippets never leak into other languages', () {
      expect(snippetCompletions(prefix: 'stl', language: 'python'), isEmpty);
      expect(snippetCompletions(prefix: 'for', language: 'cpp'), isEmpty);
      expect(
        snippetCompletions(prefix: '', language: 'c').map((i) => i.label),
        equals(['main']),
      );
      expect(
        snippetCompletions(prefix: 'main', language: 'plaintext'),
        isEmpty,
      );
    });

    test('every runnable language offers a main template', () {
      for (final language in ['dart', 'c', 'cpp', 'python', 'armasm']) {
        final items = snippetCompletions(prefix: 'main', language: language);
        expect(items.map((i) => i.label), equals(['main']), reason: language);
        expect(items.single.kind, equals('snippet'), reason: language);
        expect(items.single.insertTextFormat, equals(2), reason: language);
      }
    });

    test('no snippets after member access (.)', () {
      expect(
        snippetCompletions(prefix: 'stl', language: 'dart', previousChar: '.'),
        isEmpty,
      );
      expect(
        snippetCompletions(prefix: 'for', language: 'dart', previousChar: '.'),
        isEmpty,
      );
      // A different previous character keeps them available.
      expect(
        snippetCompletions(prefix: 'stl', language: 'dart', previousChar: ' '),
        isNotEmpty,
      );
    });
  });

  group('snippet bodies expand correctly', () {
    test(
      'stless expands to a StatelessWidget with caret on the class name',
      () {
        final snippet = dartSnippets.firstWhere((s) => s.prefix == 'stless');
        final result = SnippetExpander.expand(snippet.body, indent: '  ');

        expect(result.$1, contains('class MyWidget extends StatelessWidget {'));
        expect(result.$1, contains('const MyWidget({super.key});'));
        expect(result.$1, contains('Widget build(BuildContext context) {'));
        expect(result.$1, contains('return Container();'));
        // The current line's indent is applied to continuation lines only.
        final lines = result.$1.split('\n');
        expect(lines.first.startsWith('  '), isFalse);
        expect(lines[1].startsWith('    const'), isTrue);
        // Caret sits right after `class `.
        expect(result.$2, equals('class '.length));
      },
    );

    String mainOf(String language) =>
        snippetsForLanguage(language)
            .firstWhere((s) => s.prefix == 'main')
            .body;

    test('Dart main takes the command-line args', () {
      final (text, caret) = SnippetExpander.expand(mainOf('dart'));
      expect(text, equals('void main(List<String> args) {\n  \n}'));
      expect(caret, equals('void main(List<String> args) {\n  '.length));
    });

    test('C and C++ main include their I/O header and return 0', () {
      final (c, cCaret) = SnippetExpander.expand(mainOf('c'));
      expect(
        c,
        equals(
          '#include <stdio.h>\n\n'
          'int main(int argc, char *argv[]) {\n  \n  return 0;\n}',
        ),
      );
      expect(c.substring(0, cCaret), endsWith('{\n  '));

      final (cpp, _) = SnippetExpander.expand(mainOf('cpp'));
      expect(cpp, startsWith('#include <iostream>\n\nint main('));
      expect(cpp, contains('return 0;'));
    });

    test('Python main has the __main__ guard', () {
      final (text, caret) = SnippetExpander.expand(mainOf('python'));
      expect(
        text,
        equals(
          'def main():\n    \n\n\n'
          'if __name__ == "__main__":\n    main()',
        ),
      );
      expect(caret, equals('def main():\n    '.length));
    });

    test('ARM64 main exports _main and returns 0', () {
      final (text, caret) = SnippetExpander.expand(mainOf('armasm'));
      expect(text, contains('.globl _main'));
      expect(text, contains('\n_main:\n'));
      expect(text, contains('mov     w0, #0'));
      expect(text, endsWith('ret'));
      expect(text.substring(0, caret), endsWith('mov     x29, sp\n    '));
    });

    test('fori expands with caret on the first tab stop (length)', () {
      final snippet = dartSnippets.firstWhere((s) => s.prefix == 'fori');
      final result = SnippetExpander.expand(snippet.body);

      expect(result.$1, equals('for (var i = 0; i < length; i++) {\n  \n}'));
      expect(result.$2, equals('for (var i = 0; i < '.length));
    });
  });

  group('mergeSnippets', () {
    test('appends snippets without duplicates', () {
      final base = snippetCompletions(prefix: 'stl', language: 'dart');
      final merged = mergeSnippets(base, base);
      expect(merged.length, equals(base.length));

      final extra = snippetCompletions(prefix: 'for', language: 'dart');
      final both = mergeSnippets(base, extra);
      expect(both.length, equals(base.length + extra.length));
    });
  });
}
