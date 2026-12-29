/// Indentation by `{}` depth, for code the real formatter cannot handle.
///
/// Only the leading whitespace of a line is rewritten. Lines that start inside
/// a block comment, a multi-line string or a continued preprocessor directive
/// are left exactly as typed.
library;

/// Spaces per brace level.
const int kBraceIndentWidth = 2;

/// Re-indents [source] by brace depth. [dart] selects Dart string rules
/// (interpolation, raw and triple-quoted strings); otherwise C / C++.
String indentByBraces(String source, {required bool dart}) =>
    _BraceScanner(source, dart: dart).indented();

/// Whether `()`, `[]` and `{}` all pair up outside strings and comments.
///
/// `clang-format` accepts unbalanced code (exit 0) and mangles its
/// indentation, so C / C++ is checked before it is handed over.
bool bracketsBalanced(String source, {required bool dart}) {
  final scanner = _BraceScanner(source, dart: dart)..indented();
  return !scanner.mismatched && scanner.open.isEmpty;
}

/// An open string literal; [depth] counts the braces of a Dart `${...}`.
class _Literal {
  _Literal(this.end, {required this.escapes, required this.multiline});
  final String end;
  final bool escapes;
  final bool multiline;

  /// Open braces inside an interpolation; 0 while in the string text.
  int depth = 0;
}

class _BraceScanner {
  _BraceScanner(this.source, {required this.dart});

  final String source;
  final bool dart;

  /// Unclosed openers, in order.
  final List<String> open = [];
  bool mismatched = false;

  final List<_Literal> _literals = [];
  bool _blockComment = false;
  bool _directive = false;

  static final RegExp _wordChar = RegExp(r'[A-Za-z0-9_]');
  static final RegExp _digit = RegExp(r'[0-9]');
  static final RegExp _rawCpp = RegExp(r'R"([^ ()\\\n]{0,16})\(');

  String indented() => source.split('\n').map(_line).join('\n');

  String _line(String line) {
    final untouched = _blockComment || _literals.isNotEmpty || _directive;
    var text = line.trimLeft();

    // A preprocessor line stays in column 0 and its brackets do not count
    // (a macro body may hold only half of a pair).
    if (!dart &&
        (_directive ||
            (!_blockComment && _literals.isEmpty && text.startsWith('#')))) {
      final wasContinuation = _directive;
      _directive = line.trimRight().endsWith(r'\');
      return wasContinuation ? line : text;
    }

    var result = line;
    if (!untouched) {
      var depth = open.where((c) => c == '{').length;
      // Leading closers line up with the line that opened them.
      for (var i = 0; i < text.length && '})] \t'.contains(text[i]); i++) {
        if (text[i] == '}') depth--;
      }
      if (depth < 0) depth = 0;
      result = text.isEmpty || text == '\r'
          ? (line.endsWith('\r') ? '\r' : '')
          : '${' ' * (depth * kBraceIndentWidth)}$text';
    }
    _scan(line);
    return result;
  }

  void _scan(String line) {
    var i = 0;
    while (i < line.length) {
      if (_blockComment) {
        final end = line.indexOf('*/', i);
        if (end < 0) return;
        _blockComment = false;
        i = end + 2;
        continue;
      }
      final literal = _literals.isEmpty ? null : _literals.last;
      final char = line[i];
      if (literal != null && literal.depth == 0) {
        if (literal.escapes && char == r'\') {
          i += 2;
        } else if (line.startsWith(literal.end, i)) {
          _literals.removeLast();
          i += literal.end.length;
        } else if (dart && literal.escapes && line.startsWith(r'${', i)) {
          literal.depth = 1;
          i += 2;
        } else {
          i++;
        }
        continue;
      }
      if (line.startsWith('//', i)) break;
      if (line.startsWith('/*', i)) {
        _blockComment = true;
        i += 2;
        continue;
      }
      if (!dart) {
        final raw = _rawCpp.matchAsPrefix(line, i);
        if (raw != null) {
          _literals.add(
            _Literal(')${raw[1]}"', escapes: false, multiline: true),
          );
          i = raw.end;
          continue;
        }
      }
      if (char == '"' || (char == "'" && !_isDigitSeparator(line, i))) {
        i += _openString(line, i);
        continue;
      }
      if (literal != null) {
        // Inside `${ ... }`: only its own braces matter.
        if (char == '{') literal.depth++;
        if (char == '}') literal.depth--;
      } else {
        _bracket(char);
      }
      i++;
    }
    // A quote left open on a broken line ends with that line.
    while (_literals.isNotEmpty && !_literals.last.multiline) {
      _literals.removeLast();
    }
  }

  int _openString(String line, int i) {
    final quote = line[i];
    final triple = dart && line.startsWith(quote * 3, i);
    final raw =
        dart &&
        i > 0 &&
        line[i - 1] == 'r' &&
        (i < 2 || !_wordChar.hasMatch(line[i - 2]));
    final end = triple ? quote * 3 : quote;
    _literals.add(_Literal(end, escapes: !raw, multiline: triple));
    return end.length;
  }

  /// The `'` of a C++ number such as `1'000'000`.
  bool _isDigitSeparator(String line, int i) {
    if (dart) return false;
    var start = i;
    while (start > 0 &&
        (line[start - 1] == "'" || _wordChar.hasMatch(line[start - 1]))) {
      start--;
    }
    return start < i && _digit.hasMatch(line[start]);
  }

  void _bracket(String char) {
    const pairs = {')': '(', ']': '[', '}': '{'};
    if (pairs.containsValue(char)) {
      open.add(char);
      return;
    }
    final opener = pairs[char];
    if (opener == null) return;
    final at = open.lastIndexOf(opener);
    if (at < 0) {
      mismatched = true;
      return;
    }
    // A `}` also drops the unclosed `(` / `[` inside its block.
    if (at != open.length - 1) mismatched = true;
    open.removeRange(at, open.length);
  }
}
