/// Lexical masking helpers for C and C++ source text.
library;

/// Replaces C/C++ comments, string literals, character literals and raw
/// string literals with spaces while preserving the source length and every
/// newline.
///
/// The whole construct (delimiters, prefixes and contents) is blanked, so
/// identifiers and punctuation inside comments and literals cannot be confused
/// with code. A backslash-newline continuation keeps a `//` comment alive on
/// the following line, and a quote surrounded by digits (for example `1'000`)
/// is treated as a C++ digit separator rather than a character literal.
String blankCommentsAndStrings(String source) {
  final units = source.codeUnits.toList();
  final length = units.length;
  var i = 0;

  while (i < length) {
    final cu = units[i];

    if (cu == _slash) {
      if (i + 1 < length) {
        final next = units[i + 1];
        if (next == _slash) {
          final end = _lineCommentEnd(source, i + 2, length);
          _blank(units, i, end);
          i = end;
          continue;
        }
        if (next == _star) {
          final end = _blockCommentEnd(source, i + 2, length);
          _blank(units, i, end);
          i = end;
          continue;
        }
      }
      i++;
      continue;
    }

    final rawEnd = _rawStringEnd(source, i, length);
    if (rawEnd >= 0) {
      _blank(units, i, rawEnd);
      i = rawEnd;
      continue;
    }

    if (cu == _doubleQuote) {
      final end = _quotedEnd(source, i, _doubleQuote, length);
      _blank(units, i, end);
      i = end;
      continue;
    }

    if (cu == _singleQuote) {
      if (_isDigitSeparator(source, i, length)) {
        i++;
        continue;
      }
      final end = _quotedEnd(source, i, _singleQuote, length);
      _blank(units, i, end);
      i = end;
      continue;
    }

    final prefixEnd = _prefixedLiteralEnd(source, i, length);
    if (prefixEnd >= 0) {
      _blank(units, i, prefixEnd);
      i = prefixEnd;
      continue;
    }

    i++;
  }

  return String.fromCharCodes(units);
}

const int _slash = 0x2F;
const int _star = 0x2A;
const int _doubleQuote = 0x22;
const int _singleQuote = 0x27;
const int _backslash = 0x5C;
const int _newline = 0x0A;
const int _carriageReturn = 0x0D;
const int _space = 0x20;

bool _isDigitCode(int cu) => cu >= 0x30 && cu <= 0x39;

bool _isHexDigitCode(int cu) =>
    _isDigitCode(cu) ||
    (cu >= 0x41 && cu <= 0x46) ||
    (cu >= 0x61 && cu <= 0x66);

bool _isBinaryDigitCode(int cu) => cu == 0x30 || cu == 0x31;

bool _isIdentifierChar(int cu) =>
    _isDigitCode(cu) ||
    (cu >= 0x41 && cu <= 0x5A) ||
    (cu >= 0x61 && cu <= 0x7A) ||
    cu == 0x5F ||
    cu == 0x24 ||
    cu > 0x7F;

void _blank(List<int> units, int start, int end) {
  for (var i = start; i < end; i++) {
    final cu = units[i];
    if (cu != _newline && cu != _carriageReturn) {
      units[i] = _space;
    }
  }
}

int _skipLineContinuation(String source, int index, int length) {
  if (index + 1 < length && source.codeUnitAt(index + 1) == _newline) {
    return index + 2;
  }
  if (index + 2 < length &&
      source.codeUnitAt(index + 1) == _carriageReturn &&
      source.codeUnitAt(index + 2) == _newline) {
    return index + 3;
  }
  return index;
}

int _lineCommentEnd(String source, int start, int length) {
  var i = start;
  while (i < length) {
    final cu = source.codeUnitAt(i);
    if (cu == _backslash) {
      final afterContinuation = _skipLineContinuation(source, i, length);
      if (afterContinuation != i) {
        i = afterContinuation;
        continue;
      }
      i++;
      continue;
    }
    if (cu == _newline) {
      return i;
    }
    i++;
  }
  return length;
}

int _blockCommentEnd(String source, int start, int length) {
  var i = start;
  while (i + 1 < length) {
    if (source.codeUnitAt(i) == _star && source.codeUnitAt(i + 1) == _slash) {
      return i + 2;
    }
    i++;
  }
  return length;
}

int _quotedEnd(String source, int quoteIndex, int quote, int length) {
  var i = quoteIndex + 1;
  while (i < length) {
    final cu = source.codeUnitAt(i);
    if (cu == _backslash) {
      if (i + 1 < length) {
        final next = source.codeUnitAt(i + 1);
        if (next == _newline) {
          i += 2;
          continue;
        }
        if (next == _carriageReturn) {
          if (i + 2 < length && source.codeUnitAt(i + 2) == _newline) {
            i += 3;
          } else {
            i += 2;
          }
          continue;
        }
        i += 2;
        continue;
      }
      return length;
    }
    if (cu == quote) {
      return i + 1;
    }
    if (cu == _newline || cu == _carriageReturn) {
      return i;
    }
    i++;
  }
  return length;
}

int _rawStringEnd(String source, int start, int length) {
  if (start > 0 && _isIdentifierChar(source.codeUnitAt(start - 1))) {
    return -1;
  }

  var prefixLength = 0;
  if (source.startsWith('u8R"', start)) {
    prefixLength = 4;
  } else if (source.startsWith('uR"', start) ||
      source.startsWith('UR"', start) ||
      source.startsWith('LR"', start)) {
    prefixLength = 3;
  } else if (source.startsWith('R"', start)) {
    prefixLength = 2;
  }
  if (prefixLength == 0) {
    return -1;
  }

  final delimiterStart = start + prefixLength;
  var p = delimiterStart;
  while (p < length) {
    final cu = source.codeUnitAt(p);
    if (cu == 0x28) {
      break;
    }
    if (p - delimiterStart >= 16) {
      return -1;
    }
    if (cu <= _space ||
        cu == 0x7F ||
        cu == _backslash ||
        cu == 0x29 ||
        cu == _doubleQuote) {
      return -1;
    }
    p++;
  }
  if (p >= length) {
    return -1;
  }

  final delimiter = source.substring(delimiterStart, p);
  final closeSequence = ')$delimiter"';
  final closeStart = source.indexOf(closeSequence, p + 1);
  if (closeStart < 0) {
    return length;
  }
  return closeStart + closeSequence.length;
}

int _prefixedLiteralEnd(String source, int start, int length) {
  if (start > 0 && _isIdentifierChar(source.codeUnitAt(start - 1))) {
    return -1;
  }

  if (source.startsWith('u8"', start)) {
    return _quotedEnd(source, start + 2, _doubleQuote, length);
  }
  if (source.startsWith('u8\'', start)) {
    return _quotedEnd(source, start + 2, _singleQuote, length);
  }
  if (source.startsWith('u"', start)) {
    return _quotedEnd(source, start + 1, _doubleQuote, length);
  }
  if (source.startsWith('U"', start)) {
    return _quotedEnd(source, start + 1, _doubleQuote, length);
  }
  if (source.startsWith('L"', start)) {
    return _quotedEnd(source, start + 1, _doubleQuote, length);
  }
  if (source.startsWith('u\'', start)) {
    return _quotedEnd(source, start + 1, _singleQuote, length);
  }
  if (source.startsWith('U\'', start)) {
    return _quotedEnd(source, start + 1, _singleQuote, length);
  }
  if (source.startsWith('L\'', start)) {
    return _quotedEnd(source, start + 1, _singleQuote, length);
  }
  return -1;
}

bool _isDigitSeparator(String source, int quoteIndex, int length) {
  if (quoteIndex <= 0 || quoteIndex + 1 >= length) {
    return false;
  }

  var start = quoteIndex;
  while (start > 0) {
    final cu = source.codeUnitAt(start - 1);
    if (_isHexDigitCode(cu) ||
        cu == 0x78 ||
        cu == 0x58 ||
        cu == 0x62 ||
        cu == 0x42 ||
        cu == _singleQuote ||
        cu == 0x2E) {
      start--;
    } else {
      break;
    }
  }
  if (start >= quoteIndex) {
    return false;
  }
  final first = source.codeUnitAt(start);
  if (!_isDigitCode(first) && first != 0x2E) {
    return false;
  }

  var base = 10;
  if (quoteIndex - start >= 2 && first == 0x30) {
    final second = source.codeUnitAt(start + 1);
    if (second == 0x78 || second == 0x58) {
      base = 16;
    } else if (second == 0x62 || second == 0x42) {
      base = 2;
    }
  }

  bool isValidDigit(int cu) {
    switch (base) {
      case 16:
        return _isHexDigitCode(cu);
      case 2:
        return _isBinaryDigitCode(cu);
      default:
        return _isDigitCode(cu);
    }
  }

  return isValidDigit(source.codeUnitAt(quoteIndex - 1)) &&
      isValidDigit(source.codeUnitAt(quoteIndex + 1));
}
