/// Finds the bracket pair to highlight for a caret position.
///
/// Pure text scanning: brackets inside strings and comments are not brackets,
/// except inside a Dart `${...}` interpolation.
library;

/// The three bracket families, each with its own highlight color.
enum BracketKind { round, curly, square }

/// A matched pair: the offsets of its opening and closing characters.
class BracketPair {
  const BracketPair(this.open, this.close, this.kind);

  final int open;
  final int close;
  final BracketKind kind;
}

const Map<String, (String, BracketKind)> _closers = {
  ')': ('(', BracketKind.round),
  '}': ('{', BracketKind.curly),
  ']': ('[', BracketKind.square),
};

/// The pair to light up with the caret at [caret], or null.
///
/// A bracket touching the caret (before it first, then after it) wins.
/// Otherwise it is the last bracket the caret's line leaves open.
/// [language] is the highlight language: `dart`, `c`, `cpp`, `python` or
/// `armasm`.
BracketPair? findBracketPair({
  required String text,
  required int caret,
  required String language,
}) {
  if (caret < 0 || caret > text.length) return null;
  final pairs = _Scanner(text, language).scan();

  for (final offset in [caret - 1, caret]) {
    for (final pair in pairs) {
      if (pair.open == offset || pair.close == offset) return pair;
    }
  }

  final lineStart = caret == 0 ? 0 : text.lastIndexOf('\n', caret - 1) + 1;
  final newline = text.indexOf('\n', caret);
  final lineEnd = newline == -1 ? text.length : newline;
  BracketPair? open;
  for (final pair in pairs) {
    if (pair.open >= lineStart &&
        pair.open < lineEnd &&
        pair.close >= lineEnd &&
        (open == null || pair.open > open.open)) {
      open = pair;
    }
  }
  return open;
}

/// How deep every matched bracket of [text] is nested, keyed by its offset: 0
/// for an outermost pair. The three kinds share one count. Unmatched brackets
/// are left out, so typing an opener does not recolor the pairs after it.
Map<int, int> bracketDepths(String text, String language) {
  final pairs = _Scanner(text, language).scan()
    ..sort((a, b) => a.open.compareTo(b.open));
  final depths = <int, int>{};
  final enclosing = <int>[];
  for (final pair in pairs) {
    while (enclosing.isNotEmpty && enclosing.last < pair.open) {
      enclosing.removeLast();
    }
    depths[pair.open] = depths[pair.close] = enclosing.length;
    enclosing.add(pair.close);
  }
  return depths;
}

/// One pass over the text collecting every matched pair.
class _Scanner {
  _Scanner(this.text, this.language);

  final String text;
  final String language;

  final List<BracketPair> _pairs = [];
  final List<(String, int)> _stack = [];

  bool get _isPython => language == 'python';
  bool get _isCFamily => language == 'c' || language == 'cpp';

  static final RegExp _digit = RegExp(r'\d');
  static final RegExp _alphanumeric = RegExp(r'[0-9A-Za-z]');
  static final RegExp _identifier = RegExp(r'[0-9A-Za-z_]');

  List<BracketPair> scan() {
    _code(0, interpolation: false);
    return _pairs;
  }

  bool _at(int index, RegExp pattern) =>
      index >= 0 && index < text.length && pattern.hasMatch(text[index]);

  /// Scans code from [i]. Inside an [interpolation] it returns after the `}`
  /// that closes it.
  int _code(int i, {required bool interpolation}) {
    final depth = _stack.length;
    while (i < text.length) {
      final char = text[i];
      if (_isPython ? char == '#' : text.startsWith('//', i)) {
        final newline = text.indexOf('\n', i);
        i = newline == -1 ? text.length : newline;
        continue;
      }
      if (!_isPython && text.startsWith('/*', i)) {
        final end = text.indexOf('*/', i + 2);
        i = end == -1 ? text.length : end + 2;
        continue;
      }
      // `1'000'000` is a C++ digit separator, not a character literal.
      final separator =
          char == "'" &&
          _isCFamily &&
          _at(i - 1, _digit) &&
          _at(i + 1, _alphanumeric);
      if ((char == '"' || char == "'" && language != 'armasm') && !separator) {
        i = _string(i);
        continue;
      }
      if (char == '(' || char == '{' || char == '[') {
        _stack.add((char, i));
      } else if (_closers[char] case (final opener, final kind)) {
        if (interpolation && char == '}' && _stack.length == depth) {
          return i + 1;
        }
        if (_stack.isNotEmpty && _stack.last.$1 == opener) {
          _pairs.add(BracketPair(_stack.removeLast().$2, i, kind));
        }
      }
      i++;
    }
    return i;
  }

  /// Skips the string literal whose opening quote is at [start] and returns the
  /// offset after it.
  int _string(int start) {
    final quote = text[start];

    // C++ `R"delim( ... )delim"`.
    if (language == 'cpp' &&
        quote == '"' &&
        start > 0 &&
        text[start - 1] == 'R') {
      final open = text.indexOf('(', start);
      if (open != -1) {
        final closing = ')${text.substring(start + 1, open)}"';
        final end = text.indexOf(closing, open + 1);
        return end == -1 ? text.length : end + closing.length;
      }
    }

    final dart = language == 'dart';
    final raw =
        dart &&
        start > 0 &&
        text[start - 1] == 'r' &&
        !_at(start - 2, _identifier);
    final triple = (dart || _isPython) && text.startsWith(quote * 3, start);
    final end = triple ? quote * 3 : quote;

    var i = start + end.length;
    while (i < text.length) {
      if (text.startsWith(end, i)) return i + end.length;
      // An unterminated string ends with its line.
      if (!triple && text[i] == '\n') return i;
      if (!raw && text[i] == r'\') {
        i += 2;
      } else if (dart && !raw && text.startsWith(r'${', i)) {
        i = _code(i + 2, interpolation: true);
      } else {
        i++;
      }
    }
    return text.length;
  }
}
