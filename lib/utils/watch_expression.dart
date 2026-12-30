/// Pure checks that keep an expression from assigning to the debugged program.
///
/// The C/C++ and Python helpers run expressions inside the debugged process,
/// and some engines execute assignments even without JIT. A watch expression is
/// therefore refused before it is sent whenever it contains an assignment,
/// increment/decrement, comment or malformed string.
library;

/// The expression syntax a debugger understands.
enum WatchLanguage { c, python, dart }

/// Returns null when [expression] may be safely evaluated in [language], or a
/// short English reason why it must not be sent to the debugger.
String? watchRefusal(String expression, WatchLanguage language) {
  return _WatchScanner(expression, language).scan();
}

const Map<WatchLanguage, List<String>> _forbiddenOperators =
    <WatchLanguage, List<String>>{
      WatchLanguage.c: <String>[
        '<<=',
        '>>=',
        '+=',
        '-=',
        '*=',
        '/=',
        '%=',
        '&=',
        '|=',
        '^=',
        '++',
        '--',
      ],
      WatchLanguage.python: <String>[
        '**=',
        '//=',
        '<<=',
        '>>=',
        '+=',
        '-=',
        '*=',
        '/=',
        '%=',
        '&=',
        '|=',
        '^=',
        '@=',
        ':=',
      ],
      WatchLanguage.dart: <String>[
        '>>>=',
        '<<=',
        '>>=',
        '~/=',
        '??=',
        '+=',
        '-=',
        '*=',
        '/=',
        '%=',
        '&=',
        '|=',
        '^=',
        '++',
        '--',
      ],
    };

/// Scans one expression, skipping quoted text and descending into Dart/Python
/// interpolations, and reports the first construct that may assign.
class _WatchScanner {
  _WatchScanner(this.source, this.language);

  final String source;
  final WatchLanguage language;
  int _pos = 0;

  String? scan() => _scanCode(stopAtClosingBrace: false);

  String? _scanCode({required bool stopAtClosingBrace}) {
    var braceDepth = 0;
    while (_pos < source.length) {
      final ch = source[_pos];

      if (stopAtClosingBrace && ch == '}' && braceDepth == 0) {
        _pos++;
        return null;
      }

      if (language == WatchLanguage.python) {
        if (ch == '#') {
          return 'Comments are not allowed in a watch expression.';
        }
      } else {
        if (ch == '/' && _peek(1) == '/') {
          return 'Comments are not allowed in a watch expression.';
        }
        if (ch == '/' && _peek(1) == '*') {
          return 'Comments are not allowed in a watch expression.';
        }
      }

      if (language == WatchLanguage.c && ch == 'R' && _peek(1) == '"') {
        return 'C++ raw strings are not allowed in a watch expression.';
      }

      if (ch == '"' || ch == "'") {
        if (language == WatchLanguage.c &&
            ch == "'" &&
            _isDigitSeparator(_pos)) {
          _pos++;
          continue;
        }
        final error = _scanString(
          quote: ch,
          raw: false,
          pythonF: false,
          dartInterpolation: language == WatchLanguage.dart,
        );
        if (error != null) return error;
        continue;
      }

      if (language == WatchLanguage.python) {
        final prefix = _pythonPrefixAt(_pos);
        if (prefix != null) {
          _pos += prefix.length;
          final lower = prefix.toLowerCase();
          final error = _scanString(
            quote: source[_pos],
            raw: lower.contains('r'),
            pythonF: lower.contains('f'),
            dartInterpolation: false,
          );
          if (error != null) return error;
          continue;
        }
      } else if (language == WatchLanguage.dart && _isDartRawPrefixAt(_pos)) {
        _pos++;
        final error = _scanString(
          quote: source[_pos],
          raw: true,
          pythonF: false,
          dartInterpolation: false,
        );
        if (error != null) return error;
        continue;
      }

      if (ch == '{') {
        braceDepth++;
        _pos++;
        continue;
      }
      if (ch == '}') {
        if (braceDepth > 0) braceDepth--;
        _pos++;
        continue;
      }

      final operator = _matchOperator();
      if (operator != null) {
        if (operator.error != null) return operator.error;
        _pos += operator.length;
        continue;
      }

      _pos++;
    }
    if (stopAtClosingBrace) return 'Unterminated interpolation.';
    return null;
  }

  ({int length, String? error})? _matchOperator() {
    final at = _pos;
    for (final operator in _forbiddenOperators[language]!) {
      if (!source.startsWith(operator, at)) continue;
      if (operator == '++' || operator == '--') {
        return (
          length: operator.length,
          error:
              'Increment and decrement are not allowed in a watch expression.',
        );
      }
      return (
        length: operator.length,
        error: 'Assignment is not allowed in a watch expression.',
      );
    }

    final comparisons = language == WatchLanguage.c
        ? const <String>['<=>', '==', '!=', '<=', '>=']
        : const <String>['==', '!=', '<=', '>=', '=>'];
    for (final comparison in comparisons) {
      if (source.startsWith(comparison, at)) {
        return (length: comparison.length, error: null);
      }
    }

    if (source[at] == '=') {
      return (
        length: 1,
        error: 'Assignment is not allowed in a watch expression.',
      );
    }
    return null;
  }

  String? _scanString({
    required String quote,
    required bool raw,
    required bool pythonF,
    required bool dartInterpolation,
  }) {
    final triple = source.startsWith('$quote$quote$quote', _pos);
    final closing = triple ? '$quote$quote$quote' : quote;
    _pos += triple ? 3 : 1;
    final hasEscapes = !raw;
    final dartInterpolates = dartInterpolation && !raw;

    while (_pos < source.length) {
      if (hasEscapes && source[_pos] == r'\') {
        _pos += 2;
        continue;
      }
      if (source.startsWith(closing, _pos)) {
        _pos += closing.length;
        return null;
      }
      if (pythonF) {
        final ch = source[_pos];
        if (ch == '{') {
          if (_peek(1) == '{') {
            _pos += 2;
            continue;
          }
          _pos++;
          final error = _scanCode(stopAtClosingBrace: true);
          if (error != null) return error;
          continue;
        }
        if (ch == '}') {
          if (_peek(1) == '}') {
            _pos += 2;
            continue;
          }
          _pos++;
          continue;
        }
      } else if (dartInterpolates) {
        if (source[_pos] == r'$' && _peek(1) == '{') {
          _pos += 2;
          final error = _scanCode(stopAtClosingBrace: true);
          if (error != null) return error;
          continue;
        }
      }
      _pos++;
    }
    return 'Unterminated string literal.';
  }

  String? _pythonPrefixAt(int at) {
    if (at > 0 && _isIdentifierChar(source[at - 1])) return null;
    final first = source[at].toLowerCase();
    if (!'rbfu'.contains(first)) return null;
    if (_isQuoteAt(at + 1)) return source.substring(at, at + 1);
    if (at + 2 < source.length && _isQuoteAt(at + 2)) {
      final pair = first + source[at + 1].toLowerCase();
      if (pair == 'br' || pair == 'rb' || pair == 'fr' || pair == 'rf') {
        return source.substring(at, at + 2);
      }
    }
    return null;
  }

  bool _isDartRawPrefixAt(int at) {
    if (source[at] != 'r' || at + 1 >= source.length) return false;
    if (!_isQuoteAt(at + 1)) return false;
    return at == 0 || !_isIdentifierChar(source[at - 1]);
  }

  bool _isDigitSeparator(int at) {
    if (at <= 0 || at + 1 >= source.length) return false;
    if (!_isHexDigit(source[at - 1]) || !_isHexDigit(source[at + 1])) {
      return false;
    }
    var start = at - 1;
    while (start > 0 &&
        (_isIdentifierChar(source[start - 1]) || source[start - 1] == "'")) {
      start--;
    }
    return '0123456789'.contains(source[start]);
  }

  bool _isQuoteAt(int at) =>
      at >= 0 && at < source.length && (source[at] == "'" || source[at] == '"');

  String? _peek(int offset) {
    final index = _pos + offset;
    return index < source.length ? source[index] : null;
  }

  static bool _isIdentifierChar(String ch) {
    final code = ch.codeUnitAt(0);
    return (code >= 0x30 && code <= 0x39) ||
        (code >= 0x41 && code <= 0x5A) ||
        (code >= 0x61 && code <= 0x7A) ||
        ch == '_';
  }

  static bool _isHexDigit(String ch) {
    final code = ch.codeUnitAt(0);
    return (code >= 0x30 && code <= 0x39) ||
        (code >= 0x41 && code <= 0x46) ||
        (code >= 0x61 && code <= 0x66);
  }
}
