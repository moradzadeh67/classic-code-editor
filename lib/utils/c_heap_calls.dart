/// Detects C heap allocation calls and C++ allocation keywords.
library;

import 'c_source_strip.dart';

/// A heap function call or C++ allocation keyword found in source.
class HeapCall {
  /// Creates a heap call with the given [name] on the 1-based [line].
  const HeapCall(this.name, this.line);

  /// The called function or C++ keyword.
  final String name;

  /// The 1-based line where the call appears.
  final int line;
}

const Set<String> _heapFunctions = {'malloc', 'calloc', 'realloc', 'free'};

const Set<String> _declarationTokens = {
  'void',
  'char',
  'short',
  'int',
  'long',
  'float',
  'double',
  'signed',
  'unsigned',
  'bool',
  '_Bool',
  'wchar_t',
  'char8_t',
  'char16_t',
  'char32_t',
  'auto',
  'size_t',
  'ssize_t',
  'ptrdiff_t',
  'intptr_t',
  'uintptr_t',
  'intmax_t',
  'uintmax_t',
  'int8_t',
  'int16_t',
  'int32_t',
  'int64_t',
  'uint8_t',
  'uint16_t',
  'uint32_t',
  'uint64_t',
  'FILE',
  'time_t',
  'clock_t',
  'off_t',
  'pid_t',
  'wint_t',
  'va_list',
  'const',
  'volatile',
  'restrict',
  'static',
  'extern',
  'inline',
  'register',
  'typedef',
  'struct',
  'union',
  'enum',
  'class',
  'typename',
};

final RegExp _includeDirective = RegExp(r'^[ \t]*#[ \t]*include\b');

const int _newline = 0x0A;

/// Finds calls to `malloc`, `calloc`, `realloc` and `free` in [source].
///
/// When [cpp] is true, C++ `new` and `delete` keywords are also reported.
/// Calls inside comments and string or character literals are ignored, as are
/// `#include` lines and plain function declarations. The returned list is
/// ordered by line number.
List<HeapCall> findHeapCalls(String source, {required bool cpp}) {
  final masked = _blankIncludeLines(blankCommentsAndStrings(source));
  final calls = <HeapCall>[];
  final length = masked.length;
  var line = 1;
  var i = 0;

  while (i < length) {
    final cu = masked.codeUnitAt(i);
    if (cu == _newline) {
      line++;
      i++;
      continue;
    }
    if (!_isIdentifierChar(cu)) {
      i++;
      continue;
    }

    final start = i;
    i++;
    while (i < length && _isIdentifierChar(masked.codeUnitAt(i))) {
      i++;
    }
    final word = masked.substring(start, i);

    if (_heapFunctions.contains(word)) {
      if (!_isCall(masked, i)) continue;
      final previous = _previousToken(masked, start);
      if (previous.text == '.' || previous.text == '->') continue;
      if (previous.text == '*' || _declarationTokens.contains(previous.text)) {
        continue;
      }
      calls.add(HeapCall(word, line));
      continue;
    }

    if (!cpp || (word != 'new' && word != 'delete')) continue;

    final previous = _previousToken(masked, start);
    if (previous.text == '.' || previous.text == '->') continue;
    if (previous.text == 'operator') continue;
    if (word == 'delete' && previous.text == '=') continue;
    calls.add(HeapCall(word, line));
  }

  return calls;
}

String _blankIncludeLines(String source) {
  final lines = source.split('\n');
  for (var i = 0; i < lines.length; i++) {
    if (_includeDirective.hasMatch(lines[i])) {
      lines[i] = ' ' * lines[i].length;
    }
  }
  return lines.join('\n');
}

bool _isIdentifierChar(int cu) =>
    (cu >= 0x30 && cu <= 0x39) ||
    (cu >= 0x41 && cu <= 0x5A) ||
    (cu >= 0x61 && cu <= 0x7A) ||
    cu == 0x5F ||
    cu == 0x24 ||
    cu > 0x7F;

bool _isWhitespace(int cu) => cu == 0x20 || (cu >= 0x09 && cu <= 0x0D);

bool _isCall(String source, int afterName) {
  var i = afterName;
  while (i < source.length && _isWhitespace(source.codeUnitAt(i))) {
    i++;
  }
  return i < source.length && source.codeUnitAt(i) == 0x28;
}

_Token _previousToken(String source, int before) {
  var i = before - 1;
  while (i >= 0 && _isWhitespace(source.codeUnitAt(i))) {
    i--;
  }
  if (i < 0) return const _Token('');

  final cu = source.codeUnitAt(i);
  if (_isIdentifierChar(cu)) {
    final end = i + 1;
    while (i >= 0 && _isIdentifierChar(source.codeUnitAt(i))) {
      i--;
    }
    return _Token(source.substring(i + 1, end));
  }

  if (cu == 0x3E && i > 0 && source.codeUnitAt(i - 1) == 0x2D) {
    return const _Token('->');
  }
  return _Token(String.fromCharCode(cu));
}

class _Token {
  const _Token(this.text);

  final String text;
}
