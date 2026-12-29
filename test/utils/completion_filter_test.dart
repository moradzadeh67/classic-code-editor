import 'package:classic_code_editor/models/lsp_models.dart';
import 'package:classic_code_editor/services/lsp_service.dart';
import 'package:classic_code_editor/utils/completion_filter.dart';
import 'package:classic_code_editor/utils/dart_snippets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CompletionFilter Tests', () {
    test(
      'isTriggering returns true for single character and trigger chars',
      () {
        expect(CompletionFilter.isTriggering('a'), isTrue);
        expect(CompletionFilter.isTriggering(''), isFalse);
        expect(CompletionFilter.isTriggering('', previousChar: '.'), isTrue);
        expect(CompletionFilter.isTriggering('', previousChar: '>'), isTrue);
        expect(CompletionFilter.isTriggering('', previousChar: ':'), isTrue);
      },
    );

    test('previousChar correctly extracts character before current word', () {
      expect(CompletionFilter.previousChar('stdout.write', 12), equals('.'));
      expect(CompletionFilter.previousChar('ptr->field', 10), equals('>'));
      expect(CompletionFilter.previousChar('std::string', 11), equals(':'));
      expect(CompletionFilter.previousChar('print', 5), isNull);
    });

    test('decide() — LSP on: trigger character opens immediately', () {
      // typing `Strin` then `.`: previous char is '.', triggerKind 2.
      final decision = CompletionFilter.decide(
        text: 'Strin.',
        offset: 6,
        lspConnected: true,
        triggerCharacters: const ['.', ','],
      );
      expect(decision.shouldRequest, isTrue);
      expect(decision.immediate, isTrue);
      expect(decision.triggerKind, equals(2));
      expect(decision.triggerCharacter, equals('.'));
    });

    test('decide() — LSP on: one identifier letter opens on the debounce', () {
      final decision = CompletionFilter.decide(
        text: 'a',
        offset: 1,
        lspConnected: true,
        triggerCharacters: const ['.'],
      );
      expect(decision.shouldRequest, isTrue);
      expect(decision.immediate, isFalse);
      expect(decision.triggerKind, equals(1));
    });

    test('decide() — LSP on: whitespace does not open the popup', () {
      // Caret right after the space (offset 4 in 'foo bar'), word is empty,
      // previous char is space → should not trigger.
      final decision = CompletionFilter.decide(
        text: 'foo bar',
        offset: 4,
        lspConnected: true,
        triggerCharacters: const ['.'],
      );
      expect(decision.shouldRequest, isFalse);
    });

    test('decide() — LSP on: closing bracket does not open the popup', () {
      for (final bracket in ['}', ')', ']']) {
        final decision = CompletionFilter.decide(
          text: 'foo$bracket',
          offset: 4,
          lspConnected: true,
          triggerCharacters: const ['.'],
        );
        expect(decision.shouldRequest, isFalse, reason: 'bracket $bracket');
      }
    });

    test('decide() — nothing is offered right after an opening brace', () {
      // `{}` just typed, `{ }` with the caret in the middle, and a brace
      // followed by a newline + indentation (the auto-indent shape).
      for (final (text, offset) in <(String, int)>[
        ('{}', 1),
        ('{ }', 2),
        ('{\n  ', 4),
        ('void f() {\n    ', 14),
      ]) {
        final decision = CompletionFilter.decide(
          text: text,
          offset: offset,
          lspConnected: true,
          triggerCharacters: const ['.'],
        );
        expect(
          decision.shouldRequest,
          isFalse,
          reason: 'text ${text.replaceAll('\n', r'\n')} @$offset',
        );
      }
    });

    test('decide() — a typed prefix inside a brace block still completes', () {
      // `$` and `{` must not suppress completion once letters are typed.
      for (final (text, offset) in <(String, int)>[
        ('{\n  pri', 7),
        (r'${pri', 5),
        ('void f() { prin', 15),
      ]) {
        final decision = CompletionFilter.decide(
          text: text,
          offset: offset,
          lspConnected: true,
          triggerCharacters: const ['.'],
        );
        expect(
          decision.shouldRequest,
          isTrue,
          reason: 'text ${text.replaceAll('\n', r'\n')} @$offset',
        );
      }
    });

    test('decide() — nothing is offered inside empty parentheses', () {
      // `()` just auto-paired, `( )` with the caret in the middle, a bare
      // `foo(`, and a call broken over two lines.
      for (final (text, offset) in <(String, int)>[
        ('()', 1),
        ('( )', 2),
        ('foo(', 4),
        ('print(', 6),
        ('foo(\n    ', 8),
      ]) {
        final decision = CompletionFilter.decide(
          text: text,
          offset: offset,
          lspConnected: true,
          triggerCharacters: const ['.'],
        );
        expect(
          decision.shouldRequest,
          isFalse,
          reason: 'text ${text.replaceAll('\n', r'\n')} @$offset',
        );
      }
    });

    test(
      'decide() — a typed prefix inside an argument list still completes',
      () {
        for (final (text, offset) in <(String, int)>[
          ('foo(ba', 6),
          ('print(pri', 9),
          ('foo(\n  ba', 8),
        ]) {
          final decision = CompletionFilter.decide(
            text: text,
            offset: offset,
            lspConnected: true,
            triggerCharacters: const ['.'],
          );
          expect(
            decision.shouldRequest,
            isTrue,
            reason: 'text ${text.replaceAll('\n', r'\n')} @$offset',
          );
        }
      },
    );

    test('isInsideEmptyPair only matches a caret with no word yet', () {
      expect(CompletionFilter.isInsideEmptyPair('{}', 1), isTrue);
      expect(CompletionFilter.isInsideEmptyPair('{\n    ', 6), isTrue);
      expect(CompletionFilter.isInsideEmptyPair('  {', 3), isTrue);
      expect(CompletionFilter.isInsideEmptyPair('()', 1), isTrue);
      expect(CompletionFilter.isInsideEmptyPair('(\n    ', 6), isTrue);
      expect(CompletionFilter.isInsideEmptyPair('  (', 3), isTrue);
      // A word is being typed: normal completion applies.
      expect(CompletionFilter.isInsideEmptyPair('{pri', 4), isFalse);
      expect(CompletionFilter.isInsideEmptyPair('foo(ba', 6), isFalse);
      // Not an opener at all — `[` is intentionally not suppressed.
      expect(CompletionFilter.isInsideEmptyPair('foo[', 4), isFalse);
      expect(CompletionFilter.isInsideEmptyPair('', 0), isFalse);
      // Out-of-range offsets are refused rather than throwing.
      expect(CompletionFilter.isInsideEmptyPair('{}', 99), isFalse);
      expect(CompletionFilter.isInsideEmptyPair('{}', -1), isFalse);
    });

    test('decide() — LSP off: single letter does NOT open (offline min 3)', () {
      final decision = CompletionFilter.decide(
        text: 'a',
        offset: 1,
        lspConnected: false,
        triggerCharacters: const ['.'],
      );
      expect(decision.shouldRequest, isFalse);
    });

    test('decide() — LSP off: two letters do NOT open', () {
      final decision = CompletionFilter.decide(
        text: 'ab',
        offset: 2,
        lspConnected: false,
        triggerCharacters: const ['.'],
      );
      expect(decision.shouldRequest, isFalse);
    });

    test('decide() — LSP off: three letters open on the debounce', () {
      final decision = CompletionFilter.decide(
        text: 'abc',
        offset: 3,
        lspConnected: false,
        triggerCharacters: const ['.'],
      );
      expect(decision.shouldRequest, isTrue);
      expect(decision.immediate, isFalse);
    });

    test('decide() — LSP off: trigger character does NOT open (offline fallback list)', () {
      final decision = CompletionFilter.decide(
        text: 'foo.',
        offset: 4,
        lspConnected: false,
        triggerCharacters: const ['.'],
      );
      expect(decision.shouldRequest, isFalse);
    });

    test('decide() — server-announced trigger characters are honoured', () {
      // clangd advertises `.,:>`; typing `>` must fire immediately.
      final decision = CompletionFilter.decide(
        text: 'ptr>',
        offset: 4,
        lspConnected: true,
        triggerCharacters: const ['.', ':', '>'],
      );
      expect(decision.shouldRequest, isTrue);
      expect(decision.immediate, isTrue);
      expect(decision.triggerCharacter, equals('>'));
    });

    test('parseTriggerCharacters defaults to ["."]', () {
      expect(LspService.parseTriggerCharacters(null), const ['.']);
      expect(LspService.parseTriggerCharacters(<String, dynamic>{}), const [
        '.',
      ]);
      expect(
        LspService.parseTriggerCharacters(<String, dynamic>{
          'capabilities': <String, dynamic>{},
        }),
        const ['.'],
      );
      expect(
        LspService.parseTriggerCharacters(<String, dynamic>{
          'capabilities': <String, dynamic>{
            'completionProvider': <String, dynamic>{},
          },
        }),
        const ['.'],
      );
    });

    test('parseTriggerCharacters reads the server-announced list', () {
      final result = LspService.parseTriggerCharacters(<String, dynamic>{
        'capabilities': <String, dynamic>{
          'completionProvider': <String, dynamic>{
            'triggerCharacters': ['.', ',', ':', '>'],
          },
        },
      });
      expect(result, const ['.', ',', ':', '>']);
    });

    test('parseTriggerCharacters ignores non-string entries', () {
      final result = LspService.parseTriggerCharacters(<String, dynamic>{
        'capabilities': <String, dynamic>{
          'completionProvider': <String, dynamic>{
            'triggerCharacters': ['.', 42, null, ':'],
          },
        },
      });
      expect(result, const ['.', ':']);
    });

    test('parseTriggerCharacters falls back when the list is empty', () {
      final result = LspService.parseTriggerCharacters(<String, dynamic>{
        'capabilities': <String, dynamic>{
          'completionProvider': <String, dynamic>{
            'triggerCharacters': <dynamic>[],
          },
        },
      });
      expect(result, const ['.']);
    });

    test('filter ranks and narrows items accurately', () {
      const items = [
        CompletionItem(
          label: 'print(...)',
          filterText: 'print',
          kind: 'method',
        ),
        CompletionItem(label: 'printf', kind: 'function'),
        CompletionItem(label: 'pragma', kind: 'keyword'),
      ];

      final filtered = CompletionFilter.filter(items, 'pri');
      expect(filtered.length, equals(2));
      expect(filtered.first.effectiveFilter, equals('print'));
    });

    test('the word being typed is never offered as a candidate', () {
      const items = [
        // The document-token list contains the word itself while typing.
        CompletionItem(label: 'pri', kind: 'variable', filterText: 'pri'),
        CompletionItem(label: 'print', kind: 'keyword'),
        CompletionItem(label: 'PRI', kind: 'keyword'),
      ];

      expect(CompletionFilter.filter(items, 'pri').map((i) => i.label), [
        'print',
      ]);
      // Case-insensitively too.
      expect(CompletionFilter.filter(items, 'PRI').map((i) => i.label), [
        'print',
      ]);
    });

    test('a server item keeps kindInt/detail through the merge pipeline', () {
      const serverItems = [
        CompletionItem(
          label: 'print',
          kind: 'method',
          kindInt: 3,
          detail: 'void print(Object? object)',
          documentation: 'Prints an object.',
        ),
      ];

      // Exactly what CodeEditorPanel does: merge snippets, then filter.
      final merged = mergeSnippets(serverItems, const []);
      final filtered = CompletionFilter.filter(merged, 'pri');

      expect(filtered, hasLength(1));
      expect(filtered.single.kindInt, 3);
      expect(filtered.single.detail, 'void print(Object? object)');
      expect(filtered.single.documentation, 'Prints an object.');
    });

    test('offline keywords carry the keyword kind, words stay unknown', () {
      final completions = CompletionFilter.generateFallbackCompletions(
        'pri',
        'pri',
        'dart',
      );
      final keyword = completions.firstWhere((item) => item.label == 'print');
      expect(keyword.kindInt, 14);
    });

    test('generateFallbackCompletions provides Python keywords & tokens', () {
      const doc = 'import sys\ndef process_data():\n    pass';
      final completions = CompletionFilter.generateFallbackCompletions(
        doc,
        'pr',
        'python',
      );

      final labels = completions.map((c) => c.label).toList();
      expect(labels, contains('print'));
      expect(labels, contains('process_data'));
    });

    test('generateFallbackCompletions provides C/C++ keywords & tokens', () {
      const doc = '#include <stdio.h>\nint calculate_total() { return 0; }';
      final completions = CompletionFilter.generateFallbackCompletions(
        doc,
        'calc',
        'cpp',
      );

      final labels = completions.map((c) => c.label).toList();
      expect(labels, contains('calculate_total'));
    });

    test('generateFallbackCompletions provides Dart keywords & tokens', () {
      const doc = 'void main() { final score = 100; }';
      final completions = CompletionFilter.generateFallbackCompletions(
        doc,
        'sc',
        'dart',
      );

      final labels = completions.map((c) => c.label).toList();
      expect(labels, contains('score'));
    });

    test('generateFallbackCompletions speaks AArch64 for .s buffers', () {
      const doc = '.global _main\n_main:\n    mov x0, #0';
      List<String> labelsFor(String query) =>
          CompletionFilter.generateFallbackCompletions(
            doc,
            query,
            'armasm',
          ).map((c) => c.label).toList();

      expect(labelsFor('mo'), containsAll(<String>['mov', 'movz', 'movk']));
      expect(labelsFor('ld'), containsAll(<String>['ldr', 'ldp', 'ldrb']));
      // Labels in the document are still offered.
      expect(labelsFor('_ma'), contains('_main'));
      // The old behaviour handed an assembly buffer the Dart keyword list.
      expect(labelsFor('ba'), isNot(contains('await')));
      expect(labelsFor('cl'), contains('cls'));
      expect(labelsFor('cl'), isNot(contains('class')));
    });

    test('ranking: exact case-sensitive first, then case-insensitive', () {
      final items = [
        CompletionItem(label: 'alpha', kind: 'method'),
        CompletionItem(label: 'Alpha', kind: 'method'),
        CompletionItem(label: 'alphabet', kind: 'function'),
      ];
      // "Alph" rather than "Alpha": the full word being typed is never offered
      // (see the exact-prefix test below), but the tier order is unchanged.
      final sorted = CompletionFilter.filter(items, 'Alph');
      expect(
        sorted.map((i) => i.label),
        equals(['Alpha', 'alpha', 'alphabet']),
      );

      // The exact word is dropped (case-insensitively), leaving the rest.
      expect(
        CompletionFilter.filter(items, 'Alpha').map((i) => i.label),
        equals(['alphabet']),
      );
    });

    test('MRU: accepted item moves up within same tier', () {
      final items = [
        CompletionItem(label: 'alpha', kind: 'variable'),
        CompletionItem(label: 'alpha_beta', kind: 'variable'),
      ];
      // First call: alphabetical.
      final first = CompletionFilter.filter(items, 'alp');
      expect(first.map((i) => i.label), equals(['alpha', 'alpha_beta']));

      // Record 'alpha_beta' as accepted.
      CompletionFilter.recordCompletion('alpha_beta');

      // Second call: 'alpha_beta' should now come first (same tier, higher MRU).
      final second = CompletionFilter.filter(items, 'alp');
      expect(second.map((i) => i.label), equals(['alpha_beta', 'alpha']));
    });

    test('MRU cap: oldest entry dropped after 200', () {
      // Fill with 201 distinct labels that all match the same prefix.
      final labels = List.generate(201, (i) => 'item$i');
      for (final label in labels) {
        CompletionFilter.recordCompletion(label);
      }
      // First label should have been dropped.
      expect(CompletionFilter.mruValueFor('item0'), equals(0));
      expect(CompletionFilter.mruValueFor('item1'), greaterThan(0));
    });
  });

  test(
    'common statement keywords rank before rare ones with the same prefix',
    () {
      final items = [
        CompletionItem(
          label: 'restrict',
          kind: 'keyword',
          kindInt: 14,
          sortText: '1',
        ),
        CompletionItem(
          label: 'return expression;',
          kind: 'snippet',
          kindInt: 15,
          insertTextFormat: 2,
          insertText: r'return ${1:expression};',
          sortText: '2',
        ),
        CompletionItem(
          label: 'realpath',
          kind: 'function',
          kindInt: 3,
          sortText: '0',
        ),
      ];
      final result = CompletionFilter.filter(items, 're');
      expect(result.first.label, 'return expression;');
    },
  );

  group('context ranking', () {
    test('a statement keyword sinks inside an expression', () {
      final items = [
        CompletionItem(label: 'return', kind: 'keyword', kindInt: 14),
        CompletionItem(label: 'result', kind: 'variable', kindInt: 6),
      ];
      const text = 'long x = re';
      final ranked = CompletionFilter.filter(
        items,
        're',
        documentText: text,
        offset: text.length,
      );
      expect(ranked.first.label, 'result');
    });

    test('words the file already uses come before unused ones', () {
      final items = [
        CompletionItem(label: 'towlower', kind: 'function', kindInt: 3),
        CompletionItem(label: 'total', kind: 'variable', kindInt: 6),
      ];
      const text = 'long total;\nx = to';
      final ranked = CompletionFilter.filter(
        items,
        'to',
        documentText: text,
        offset: text.length,
      );
      expect(ranked.first.label, 'total');
    });

    test('isStatementStart', () {
      expect(CompletionFilter.isStatementStart('  re', 4), isTrue);
      expect(CompletionFilter.isStatementStart('a; re', 5), isTrue);
      expect(CompletionFilter.isStatementStart('x = re', 6), isFalse);
      expect(CompletionFilter.isStatementStart('f(re', 4), isFalse);
    });
  });

  group('preprocessor directives', () {
    test('preprocessorPrefix only fires after a line-leading #', () {
      expect(CompletionFilter.preprocessorPrefix('#', 1), '');
      expect(CompletionFilter.preprocessorPrefix('int a;\n  #inc', 13), 'inc');
      expect(CompletionFilter.preprocessorPrefix('x # y', 5), isNull);
      expect(CompletionFilter.preprocessorPrefix('#include <', 10), isNull);
    });

    test('include is offered first', () {
      final items = CompletionFilter.preprocessorCompletions();
      expect(items.first.label, 'include <>');
      final ranked = CompletionFilter.filter(items, 'in');
      expect(ranked.first.label, 'include <>');
      expect(ranked[1].label, 'include ""');
    });
  });

  test('include <st: common headers first, stdio.h on top', () {
    final items = [
      for (final name in [
        'standards.h>',
        'stab.h>',
        'stdalign.h>',
        'stdbool.h>',
        'stdio.h>',
        'stdlib.h>',
      ])
        CompletionItem(
          label: name,
          kind: 'file',
          kindInt: 17,
          filterText: name,
        ),
    ];
    const text = '#include <st';
    final ranked = CompletionFilter.filter(
      items,
      'st',
      documentText: text,
      offset: text.length,
    );
    expect(ranked.map((i) => i.label).take(3).toList(), [
      'stdio.h>',
      'stdlib.h>',
      'stdbool.h>',
    ]);
  });

  test('plain int leads its longer relatives inside a for header', () {
    const text = 'for (int';
    final result = CompletionFilter.filter(
      [
        CompletionItem(label: 'int8_t', kind: 'class', kindInt: 7),
        CompletionItem(label: 'int', kind: 'keyword', kindInt: 14),
      ],
      'int',
      documentText: text,
      offset: text.length,
    );
    expect(result.map((item) => item.label), ['int', 'int8_t']);
    expect(
      CompletionFilter.filter([
        CompletionItem(label: 'int', kind: 'keyword'),
      ], 'int'),
      isEmpty,
    );
  });

  test('nothing is suggested between quotes', () {
    bool inside(String text, String language) => !CompletionFilter.decide(
      text: text,
      offset: text.length,
      lspConnected: true,
      triggerCharacters: const <String>{},
      language: language,
    ).shouldRequest;

    expect(inside('printf("he', 'c'), isTrue);
    expect(inside("char c = 'a", 'c'), isTrue);
    expect(inside('x = "a.b', 'python'), isTrue);
    expect(inside(r'print("${na', 'dart'), isFalse);
    expect(inside(r'print("${na} te', 'dart'), isTrue);
    expect(inside('f"{na', 'python'), isFalse);
    expect(inside('f"{{na', 'python'), isTrue);
    expect(inside('#include "my', 'c'), isFalse);
    expect(inside('puts("a"); pu', 'c'), isFalse);
    expect(inside("// don't sto", 'c'), isFalse);
  });
}
