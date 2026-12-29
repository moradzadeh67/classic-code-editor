import 'bracket_match.dart';
import '../models/lsp_models.dart';

/// Pure, framework-free helpers for narrowing language-server completion
/// candidates down to what the user has actually typed, and providing fallback
/// keyword/token completions when an LSP server is unavailable.
/// What the editor should do right after a keystroke: nothing, a debounced
/// completion request, or an immediate one (a trigger character was typed).
class CompletionDecision {
  const CompletionDecision({
    required this.shouldRequest,
    required this.immediate,
    this.triggerKind = 1,
    this.triggerCharacter,
  });

  /// No popup: do not request (and dismiss whatever is open).
  static const CompletionDecision none = CompletionDecision(
    shouldRequest: false,
    immediate: false,
  );

  /// Whether a completion request should be made at all.
  final bool shouldRequest;

  /// Whether it must go out now, without the typing debounce. Only true when
  /// the character just typed is a trigger character.
  final bool immediate;

  /// LSP `CompletionContext.triggerKind`: 1 = invoked (debounced prefix),
  /// 2 = trigger character.
  final int triggerKind;

  /// The trigger character, when [triggerKind] is 2.
  final String? triggerCharacter;
}

/// In-memory most-recently-used tracker for accepted completions.
/// Capped at 200 entries; session-only (not persisted).
class _CompletionMru {
  static final _counter = <String, int>{};

  /// Records [label] as accepted; increments its counter.
  static void record(String label) {
    _counter[label] = (_counter[label] ?? 0) + 1;
    if (_counter.length > 200) {
      // Drop the oldest (lowest counter) entry.
      final oldest = _counter.entries
          .reduce((a, b) => a.value <= b.value ? a : b)
          .key;
      _counter.remove(oldest);
    }
  }

  /// Returns the current counter value for [label], or 0.
  static int valueFor(String label) => _counter[label] ?? 0;
}

class CompletionFilter {
  const CompletionFilter._();

  /// How many identifier characters the word under the cursor needs before
  /// completions are worth offering when a language server is connected.
  /// Set to 1 so typing a single character immediately offers suggestions.
  static const int minimumPrefixLength = 1;

  /// The same minimum for the offline fallback list (no server attached),
  /// kept at the original TASK-011 value so an offline session does not pop
  /// the list on every keystroke.
  static const int offlineMinimumPrefixLength = 3;

  /// Characters that open member completion regardless of what the server
  /// advertised — `.` plus the pre-triggerCharacters `->` and `::` paths.
  static const Set<String> legacyTriggerCharacters = {'.', '>', ':'};

  /// Decides what happens after a keystroke that left the caret at [offset].
  ///
  /// - the inside of a string or character literal of [language] → nothing
  ///   (see [isInsideStringLiteral]);
  /// - whitespace, closing brackets, an empty `{}` / `()` or a bare caret →
  ///   nothing (see [isInsideEmptyPair]);
  /// - a trigger character (server list ∪ legacy set) with an LSP server
  ///   attached → request immediately, `triggerKind = 2`;
  /// - an identifier prefix of [minimumPrefixLength] (LSP) or
  ///   [offlineMinimumPrefixLength] (fallback list) → request on the debounce.
  static CompletionDecision decide({
    required String text,
    required int offset,
    required bool lspConnected,
    required Iterable<String> triggerCharacters,
    String language = 'dart',
  }) {
    if (isInsideStringLiteral(text, offset, language) ||
        isInsideEmptyPair(text, offset)) {
      return CompletionDecision.none;
    }

    final word = currentWord(text, offset);
    final previous = previousChar(text, offset);

    final opens = <String>{...legacyTriggerCharacters, ...triggerCharacters};
    if (lspConnected && previous != null && opens.contains(previous)) {
      return CompletionDecision(
        shouldRequest: true,
        immediate: true,
        triggerKind: 2,
        triggerCharacter: previous,
      );
    }

    final minimum = lspConnected
        ? minimumPrefixLength
        : offlineMinimumPrefixLength;
    if (word.length >= minimum) {
      return const CompletionDecision(shouldRequest: true, immediate: false);
    }
    return CompletionDecision.none;
  }

  /// Opening brackets that keep the popup closed until a character is typed.
  ///
  /// * `{` — an empty block body: `{}`, `{ }`, or an auto-indented `{` plus a
  ///   newline. Offering every keyword of the language there is pure noise.
  /// * `(` — an empty argument list: `()`, `( )`, or `foo(`. The caller wants
  ///   an argument, not a list of keywords.
  ///
  /// `[` is deliberately absent: indexing brackets are rarely empty for long
  /// and the same reasoning does not apply to them.
  static const Set<String> silentOpeners = {'{', '('};

  /// Whether the caret at [offset] sits inside an empty/whitespace-only
  /// bracket pair — `{}` or `()` — with no identifier typed yet.
  ///
  /// Only whitespace may separate the caret from the opening bracket, so
  /// `{pri` and `foo(ba` still complete normally: once the first character is
  /// typed the list is useful again. The closing bracket does not have to be
  /// present, so the rule also covers the moment right after `{` or `(` is
  /// typed, before any auto-paired `}` / `)` is inserted.
  static bool isInsideEmptyPair(String text, int offset) {
    if (offset < 0 || offset > text.length) return false;
    final word = currentWord(text, offset);
    if (word.isNotEmpty) return false;

    int before = offset - 1;
    while (before >= 0) {
      final ch = text[before];
      if (ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r') {
        before--;
      } else {
        break;
      }
    }
    if (before < 0) return false;

    return silentOpeners.contains(text[before]);
  }

  /// Whether completions should be offered based on [word] and [previousChar].
  static bool isTriggering(String word, {String? previousChar}) {
    if (previousChar == '.' || previousChar == '>' || previousChar == ':') {
      return true;
    }
    return word.length >= minimumPrefixLength;
  }

  /// Returns the character immediately preceding the word at [offset],
  /// e.g. `.` in `list.add` or `>` in `ptr->field`.
  static String? previousChar(String text, int offset) {
    if (offset <= 0 || offset > text.length) return null;
    final word = currentWord(text, offset);
    final wordStart = offset - word.length;
    if (wordStart > 0) {
      return text[wordStart - 1];
    }
    return null;
  }

  /// Returns the identifier fragment being typed immediately before [offset]
  /// in [text].
  static String currentWord(String text, int offset) {
    if (offset <= 0 || offset > text.length) return '';

    int start = offset;
    while (start > 0 && isIdentifierChar(text[start - 1])) {
      start--;
    }
    return text.substring(start, offset);
  }

  /// Whether [ch] may appear in an identifier (`a-z`, `A-Z`, `0-9`, `_`).
  static bool isIdentifierChar(String ch) {
    if (ch.isEmpty) return false;
    final code = ch.codeUnitAt(0);
    return (code >= 0x61 && code <= 0x7A) || // a-z
        (code >= 0x41 && code <= 0x5A) || // A-Z
        (code >= 0x30 && code <= 0x39) || // 0-9
        code == 0x5F; // _
  }

  /// Computes the match tier for [item] against [query].
  /// Lower tier = better match.
  /// Tier 1: exact case-sensitive prefix.
  /// Tier 2: case-insensitive prefix.
  /// Tier 3: word-start / camelCase match.
  /// Tier 4: subsequence match (or anything else).
  static int _matchTier(CompletionItem item, String query) {
    final filter = item.effectiveFilter;
    final lowerFilter = filter.toLowerCase();
    final lowerQuery = query.toLowerCase();

    // Tier 1: exact case-sensitive.
    if (filter.startsWith(query)) return 1;

    // Tier 2: case-insensitive prefix.
    if (lowerFilter.startsWith(lowerQuery)) return 2;

    // Tier 3: word-start or camelCase match (starts at a new word boundary).
    final words = filter.split(RegExp(r'[A-Z_\s]'));
    if (words.any((w) => w.toLowerCase().startsWith(lowerQuery))) return 3;

    // Tier 4: subsequence match.
    if (_isSubsequence(lowerFilter, lowerQuery)) return 4;

    // Fallback for anything else (should not occur with current filter).
    return 5;
  }

  static bool _isSubsequence(String text, String query) {
    int textIdx = 0;
    int queryIdx = 0;
    while (textIdx < text.length && queryIdx < query.length) {
      if (text[textIdx] == query[queryIdx]) {
        queryIdx++;
      }
      textIdx++;
    }
    return queryIdx == query.length;
  }

  /// Filters [items] to those whose match text starts with [query], ignoring
  /// case, and orders them most-relevant first.
  ///
  /// With [documentText] and the caret [offset] the order also follows the
  /// spot being typed in (statement start vs. expression) and the words the
  /// file already uses. Without them a statement start is assumed.
  static List<CompletionItem> filter(
    List<CompletionItem> items,
    String query, {
    String? documentText,
    int? offset,
  }) {
    if (query.isEmpty) return List<CompletionItem>.of(items);

    final q = query.toLowerCase();

    final matches = items
        .where((item) => item.effectiveFilter.toLowerCase().startsWith(q))
        // The word being typed is never a candidate: with "pri" in the buffer,
        // the document-token list would otherwise offer "pri" next to "print".
        // Snippets are exempt: typing `stless` must still offer the template
        // that expands to a StatelessWidget.
        .where(
          (item) =>
              item.effectiveFilter.toLowerCase() != q ||
              plainTypes.contains(item.effectiveFilter) ||
              item.kindInt == 15 ||
              item.kind == 'snippet',
        )
        .toList();

    // Where the word is being typed, and which words this file already uses.
    final statementStart = documentText == null || offset == null
        ? true
        : isStatementStart(documentText, offset);
    final usage = documentText == null
        ? const <String, int>{}
        : _wordCounts(documentText, offset, query.length);

    matches.sort((a, b) {
      final tierA = _matchTier(a, query);
      final tierB = _matchTier(b, query);
      if (tierA != tierB) return tierA.compareTo(tierB);

      // a2. What fits the spot: everyday statement keywords and types at the
      // start of a statement (clangd ranks `restrict` above `return`), and no
      // statement keywords in the middle of an expression.
      final fitA = _contextScore(a, statementStart);
      final fitB = _contextScore(b, statementStart);
      if (fitA != fitB) return fitB.compareTo(fitA);

      // a3. Words this file already uses (`total`, `printf`) before ones it
      // never mentions.
      final usedA = usage[_head(a)] ?? 0;
      final usedB = usage[_head(b)] ?? 0;
      if ((usedA > 0) != (usedB > 0)) return usedA > 0 ? -1 : 1;

      // b. Recently accepted first (higher MRU counter = better).
      final mruA = _CompletionMru.valueFor(a.displayLabel);
      final mruB = _CompletionMru.valueFor(b.displayLabel);
      if (mruA != mruB) return mruB.compareTo(mruA);

      // c. Server sortText (fall back to label), alphabetical.
      final sortA = a.sortText ?? a.displayLabel;
      final sortB = b.sortText ?? b.displayLabel;
      final sortCompare = sortA.compareTo(sortB);
      if (sortCompare != 0) return sortCompare;

      // d. Label alphabetical.
      return a.displayLabel.compareTo(b.displayLabel);
    });

    // Nothing but the word already typed: there is nothing to suggest.
    if (matches.every(
      (item) => item.effectiveFilter == query && plainTypes.contains(query),
    )) {
      return <CompletionItem>[];
    }
    return matches;
  }

  /// Keywords and built-in types that start statements far more often than
  /// any other word sharing their prefix.
  static const Set<String> commonStatementKeywords = {
    'break',
    'case',
    'char',
    'class',
    'const',
    'continue',
    'def',
    'do',
    'double',
    'elif',
    'else',
    'final',
    'float',
    'for',
    'if',
    'import',
    'int',
    'long',
    'return',
    'struct',
    'switch',
    'unsigned',
    'var',
    'void',
    'while',
  };

  /// Keywords that belong *inside* an expression, so they keep their place
  /// there instead of sinking with the statement keywords.
  static const Set<String> expressionKeywords = {
    'and',
    'await',
    'False',
    'false',
    'in',
    'is',
    'lambda',
    'new',
    'None',
    'not',
    'NULL',
    'null',
    'nullptr',
    'or',
    'sizeof',
    'this',
    'True',
    'true',
  };

  /// Library calls typed in almost every small program (C stdio/stdlib,
  /// Python and Dart built-ins).
  static const Set<String> commonCalls = {
    'free',
    'fgets',
    'getchar',
    'input',
    'len',
    'malloc',
    'memset',
    'print',
    'printf',
    'putchar',
    'puts',
    'range',
    'scanf',
    'strcmp',
    'strcpy',
    'strlen',
  };

  static bool _isKeywordLike(CompletionItem item) {
    final kind = item.kindInt;
    return kind == 14 ||
        kind == 15 ||
        item.kind == 'keyword' ||
        item.kind == 'snippet';
  }

  /// The leading identifier of an item's match text: `return expression;`
  /// without a filterText still counts as `return`.
  /// Leading bullets or spaces (clangd's `•` marker) are skipped.
  static String _head(CompletionItem item) =>
      _headPattern.firstMatch(item.effectiveFilter)?.group(1) ??
      item.effectiveFilter;

  static final RegExp _headPattern = RegExp(
    r'^[^A-Za-z_]*([A-Za-z_][A-Za-z0-9_]*)',
  );

  /// Headers in the order a small C/C++ program usually includes them.
  /// clangd lists `#include <st` alphabetically, so `stdio.h` sat below
  /// `standards.h`, `stab.h` and `stdalign.h`.
  static const List<String> commonHeaders = [
    'stdio',
    'iostream',
    'stdlib',
    'string',
    'math',
    'vector',
    'stdbool',
    'ctype',
    'time',
    'stdint',
    'limits',
    'algorithm',
    'map',
    'cmath',
    'cstdio',
    'cstdlib',
    'cstring',
    'assert',
    'errno',
    'unistd',
  ];

  /// A header-name completion (`stdio.h>`): clangd reports kind File (17) or
  /// Folder (19), and the inserted text ends with the closing `>` / `"`.
  static bool _isHeader(CompletionItem item) {
    final text = item.effectiveFilter.trimRight();
    return item.kindInt == 17 ||
        item.kindInt == 19 ||
        text.endsWith('.h>') ||
        text.endsWith('.h"');
  }

  /// Whether [item] completes a header name inside `#include <…>` / `"…"`.
  static bool isHeaderCompletion(CompletionItem item) => _isHeader(item);

  /// [text] without the closing `>` / `"` clangd appends to header names.
  static String withoutHeaderCloser(String text) {
    final trimmed = text.trimRight();
    if (trimmed.endsWith('>') || trimmed.endsWith('"')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return text;
  }

  /// A header item shown and inserted as `stdio.h`, not `stdio.h>`: the
  /// closer is added on accept, once (see [headerCloserFor]). Other items
  /// are returned unchanged.
  static CompletionItem headerWithoutCloser(CompletionItem item) {
    if (!_isHeader(item)) return item;
    String? strip(String? text) =>
        text == null ? null : withoutHeaderCloser(text);
    return CompletionItem(
      label: withoutHeaderCloser(item.label),
      kind: item.kind,
      kindInt: item.kindInt,
      detail: item.detail,
      insertText: strip(item.insertText),
      textEditNewText: strip(item.textEditNewText),
      filterText: strip(item.filterText),
      insertTextFormat: item.insertTextFormat,
      sortText: item.sortText,
      documentation: item.documentation,
      additionalTextEdits: item.additionalTextEdits,
      raw: item.raw,
    );
  }

  /// Start of the header name being typed before [offset]: like
  /// [currentWord], but also across `.`, `/`, `-` and `+` (`sys/ty`,
  /// `stdio.`).
  static int headerNameStart(String text, int offset) {
    var start = offset;
    while (start > 0) {
      final ch = text[start - 1];
      if (isIdentifierChar(ch) || './-+'.contains(ch)) {
        start--;
      } else {
        break;
      }
    }
    return start;
  }

  /// The closer (`>` or `"`) matching the opener just before a header name
  /// that starts at [nameStart], or `''` when there is no opener.
  static String headerCloserFor(String text, int nameStart) {
    final opener = nameStart > 0 ? text[nameStart - 1] : '';
    return switch (opener) {
      '<' => '>',
      '"' => '"',
      _ => '',
    };
  }

  /// How well [item] fits the spot: 2 = a word that usually goes exactly
  /// here, 1 = neutral, 0 = a statement keyword inside an expression.
  /// Common headers score above everything, most common first.
  static int _contextScore(CompletionItem item, bool statementStart) {
    final head = _head(item);
    // clangd and the Dart server report some types as classes, not keywords.
    if (statementStart && plainTypes.contains(item.effectiveFilter)) return 2;
    if (_isHeader(item)) {
      final rank = commonHeaders.indexOf(head);
      return rank < 0 ? 1 : 100 - rank;
    }
    if (_isKeywordLike(item)) {
      if (statementStart) {
        return commonStatementKeywords.contains(head) ? 2 : 1;
      }
      return expressionKeywords.contains(head) ? 1 : 0;
    }
    return commonCalls.contains(head) ? 2 : 1;
  }

  /// Whether the word ending at [offset] starts a statement: only whitespace
  /// before it on its line, or it follows `;`, `{`, `}` or a Python `:`.
  static bool isStatementStart(String text, int offset) {
    if (offset < 0 || offset > text.length) return true;
    final wordStart = offset - currentWord(text, offset).length;
    var i = wordStart - 1;
    while (i >= 0 && (text[i] == ' ' || text[i] == '\t')) {
      i--;
    }
    if (i < 0) return true;
    final ch = text[i];
    // `for (int i` declares a variable, like the start of a statement.
    if (ch == '(') return _forHeader.hasMatch(text.substring(0, i));
    return ch == '\n' || ch == ';' || ch == '{' || ch == '}' || ch == ':';
  }

  static final RegExp _forHeader = RegExp(r'(?<![A-Za-z0-9_])for[ \t]*$');

  /// Plain type names. One typed in full stays in the list, above its longer
  /// relatives (`int` before `int8_t`).
  static const Set<String> plainTypes = {
    'bool',
    'char',
    'double',
    'float',
    'int',
    'long',
    'short',
    'void',
  };

  /// How often each identifier occurs in [text], not counting the word being
  /// typed (the [wordLength] characters ending at [offset]).
  static Map<String, int> _wordCounts(
    String text,
    int? offset,
    int wordLength,
  ) {
    final counts = <String, int>{};
    final typedStart = offset == null ? -1 : offset - wordLength;
    for (final match in _identifier.allMatches(text)) {
      if (match.start == typedStart) continue;
      final word = match.group(0)!;
      counts[word] = (counts[word] ?? 0) + 1;
    }
    return counts;
  }

  static final RegExp _identifier = RegExp(r'[A-Za-z_][A-Za-z0-9_]*');

  /// Offset of the first character of the line holding [offset].
  static int lineStartOf(String text, int offset) =>
      offset <= 0 ? 0 : text.lastIndexOf('\n', offset - 1) + 1;

  /// The directive typed after `#` at the start of a line (`''` right after
  /// the `#`, `inc` in `#inc`), or `null` when the caret is not in one.
  static String? preprocessorPrefix(String text, int offset) {
    if (offset <= 0 || offset > text.length) return null;
    final lineStart = lineStartOf(text, offset);
    final match = RegExp(r'^[ \t]*#[ \t]*([A-Za-z_]*)$')
        .firstMatch(text.substring(lineStart, offset));
    return match?.group(1);
  }

  /// C/C++ preprocessor directives offered after `#`, most used first.
  static List<CompletionItem> preprocessorCompletions() {
    const directives = <(String, String, String)>[
      ('include <>', r'include <$1>', 'system header'),
      ('include ""', r'include "$1"', 'project header'),
      ('define', r'define $1', 'macro'),
      ('ifndef', r'ifndef $1', 'include guard / conditional'),
      ('ifdef', r'ifdef $1', 'conditional'),
      ('endif', 'endif', 'end conditional'),
      ('if', r'if $1', 'conditional'),
      ('else', 'else', 'conditional'),
      ('elif', r'elif $1', 'conditional'),
      ('pragma once', 'pragma once', 'include guard'),
      ('undef', r'undef $1', 'remove macro'),
      ('error', r'error $1', 'compile error'),
    ];
    var index = 0;
    return [
      for (final (label, body, detail) in directives)
        CompletionItem(
          label: label,
          kind: 'snippet',
          kindInt: 15,
          detail: detail,
          insertText: body,
          insertTextFormat: 2,
          filterText: label.split(' ').first,
          sortText: (index++).toString().padLeft(2, '0'),
        ),
    ];
  }

  /// Records [label] as recently accepted (increments MRU counter).
  static void recordCompletion(String label) => _CompletionMru.record(label);

  /// Returns the current counter value for [label], or 0.
  static int mruValueFor(String label) => _CompletionMru.valueFor(label);

  /// Generates fallback completion items from language keywords and tokens
  /// extracted from [documentText].
  static List<CompletionItem> generateFallbackCompletions(
    String documentText,
    String query,
    String language,
  ) {
    final items = <CompletionItem>[];
    final seenLabels = <String>{};

    // 1. Keywords for the target language
    final keywords = _getKeywordsForLanguage(language);
    for (final kw in keywords) {
      if (seenLabels.add(kw)) {
        items.add(
          CompletionItem(
            label: kw,
            kind: 'keyword',
            // A real LSP kind, so the popup shows K rather than "·": the
            // neutral badge is reserved for plain words from the document.
            kindInt: 14,
            filterText: kw,
            insertText: kw,
          ),
        );
      }
    }

    // 2. Document tokens (identifiers typed in the active document)
    final tokenRegExp = RegExp(r'\b[a-zA-Z_][a-zA-Z0-9_]*\b');
    for (final match in tokenRegExp.allMatches(documentText)) {
      final token = match.group(0)!;
      if (token.length >= 2 && seenLabels.add(token)) {
        items.add(
          CompletionItem(
            label: token,
            kind: 'variable',
            filterText: token,
            insertText: token,
          ),
        );
      }
    }

    return filter(items, query);
  }

  static List<String> _getKeywordsForLanguage(String language) {
    switch (language.toLowerCase()) {
      case 'python':
      case 'py':
        return const [
          'and',
          'as',
          'assert',
          'async',
          'await',
          'break',
          'class',
          'continue',
          'def',
          'del',
          'elif',
          'else',
          'except',
          'False',
          'finally',
          'for',
          'from',
          'global',
          'if',
          'import',
          'in',
          'is',
          'lambda',
          'None',
          'nonlocal',
          'not',
          'or',
          'pass',
          'raise',
          'return',
          'True',
          'try',
          'while',
          'with',
          'yield',
          'print',
          'range',
          'len',
          'str',
          'int',
          'float',
          'list',
          'dict',
          'set',
          'tuple',
          'input',
          'open',
          'type',
          'isinstance',
        ];
      case 'c':
        return const [
          'auto',
          'break',
          'case',
          'char',
          'const',
          'continue',
          'default',
          'do',
          'double',
          'else',
          'enum',
          'extern',
          'float',
          'for',
          'goto',
          'if',
          'inline',
          'int',
          'long',
          'register',
          'restrict',
          'return',
          'short',
          'signed',
          'sizeof',
          'static',
          'struct',
          'switch',
          'typedef',
          'union',
          'unsigned',
          'void',
          'volatile',
          'while',
          'printf',
          'scanf',
          'malloc',
          'free',
          'NULL',
          'main',
        ];
      case 'cpp':
      case 'c++':
        return const [
          'auto',
          'bool',
          'break',
          'case',
          'catch',
          'char',
          'class',
          'const',
          'constexpr',
          'continue',
          'default',
          'delete',
          'do',
          'double',
          'else',
          'enum',
          'explicit',
          'export',
          'extern',
          'false',
          'float',
          'for',
          'friend',
          'goto',
          'if',
          'inline',
          'int',
          'long',
          'mutable',
          'namespace',
          'new',
          'operator',
          'private',
          'protected',
          'public',
          'register',
          'return',
          'short',
          'signed',
          'sizeof',
          'static',
          'struct',
          'switch',
          'template',
          'this',
          'throw',
          'true',
          'try',
          'typedef',
          'typename',
          'union',
          'unsigned',
          'using',
          'virtual',
          'void',
          'volatile',
          'while',
          'std',
          'cout',
          'cin',
          'endl',
          'vector',
          'string',
          'map',
          'main',
        ];
      case 'armasm':
      case 'asm':
      case 'assembly':
        // AArch64 (Apple Silicon) instructions plus the handful of special
        // registers worth completing. Conditional branches (`b.eq`) and GAS
        // directives (`.global`) are deliberately absent: the query word never
        // contains a `.`, so those entries could never match a typed prefix.
        return const [
          'adc',
          'adcs',
          'add',
          'adds',
          'adr',
          'adrp',
          'and',
          'ands',
          'asr',
          'autiasp',
          'autibsp',
          'b',
          'bcax',
          'bic',
          'bl',
          'blr',
          'br',
          'brk',
          'bti',
          'cbz',
          'cbnz',
          'ccmp',
          'ccmn',
          'cinc',
          'cinv',
          'cls',
          'clz',
          'cmn',
          'cmp',
          'cneg',
          'csel',
          'csinc',
          'csinv',
          'csneg',
          'dmb',
          'dsb',
          'dup',
          'eon',
          'eor',
          'eor3',
          'ext',
          'fabs',
          'fadd',
          'fcmp',
          'fcvt',
          'fcvtzs',
          'fcvtzu',
          'fdiv',
          'fmov',
          'fmul',
          'fneg',
          'fp',
          'fsqrt',
          'fsub',
          'hint',
          'hlt',
          'ins',
          'isb',
          'ld1',
          'ld2',
          'ld3',
          'ld4',
          'ldar',
          'ldarb',
          'ldarh',
          'ldp',
          'ldr',
          'ldrb',
          'ldrh',
          'ldrsb',
          'ldrsh',
          'ldrsw',
          'ldur',
          'ldurb',
          'ldurh',
          'ldursw',
          'ldxr',
          'lsl',
          'lsr',
          'lr',
          'madd',
          'mov',
          'movi',
          'movk',
          'movn',
          'movz',
          'mrs',
          'msr',
          'msub',
          'mul',
          'mvn',
          'neg',
          'negs',
          'nop',
          'orn',
          'orr',
          'paciasp',
          'pacibsp',
          'pc',
          'rax1',
          'rbit',
          'ret',
          'retaa',
          'retab',
          'rev',
          'rev16',
          'rev32',
          'rev64',
          'ror',
          'sbc',
          'sbcs',
          'scvtf',
          'sdiv',
          'sev',
          'smaddl',
          'smov',
          'smull',
          'sp',
          'st1',
          'st2',
          'st3',
          'st4',
          'stlr',
          'stlrb',
          'stlrh',
          'stp',
          'str',
          'strb',
          'strh',
          'stur',
          'sturb',
          'sturh',
          'stxr',
          'sub',
          'subs',
          'svc',
          'sxtb',
          'sxth',
          'sxtw',
          'tbx',
          'tbl',
          'tbnz',
          'tbz',
          'trn1',
          'trn2',
          'tst',
          'ucvtf',
          'udiv',
          'umaddl',
          'umov',
          'umull',
          'uxtb',
          'uxth',
          'uxtw',
          'uzp1',
          'uzp2',
          'wfe',
          'wfi',
          'wsp',
          'wzr',
          'xar',
          'xzr',
          'yield',
          'zip1',
          'zip2',
        ];
      case 'dart':
      default:
        return const [
          'abstract',
          'as',
          'assert',
          'async',
          'await',
          'break',
          'case',
          'catch',
          'class',
          'const',
          'continue',
          'default',
          'deferred',
          'do',
          'dynamic',
          'else',
          'enum',
          'export',
          'extends',
          'extension',
          'external',
          'factory',
          'false',
          'final',
          'finally',
          'for',
          'get',
          'if',
          'implements',
          'import',
          'in',
          'interface',
          'is',
          'late',
          'library',
          'mixin',
          'new',
          'null',
          'operator',
          'part',
          'required',
          'return',
          'set',
          'show',
          'static',
          'super',
          'switch',
          'sync',
          'this',
          'throw',
          'true',
          'try',
          'typedef',
          'var',
          'void',
          'while',
          'with',
          'yield',
          'print',
          'main',
          'String',
          'int',
          'double',
          'bool',
          'List',
          'Map',
          'Set',
          'Future',
          'Stream',
        ];
    }
  }
}
