import 'c_source_strip.dart';

/// Memory section of a symbol as reported by the `nm` type letter.
enum ChipSection {
  /// Executable code (`T`, `t`, `W`).
  code,

  /// Read-only constant data (`R`, `r`).
  constant,

  /// Initialized writable data (`D`, `d`).
  initialized,

  /// Zero-initialized writable data (`B`, `b`).
  zero,

  /// Any other symbol type.
  other,
}

/// Maps an `nm` type letter to the chip memory section it belongs to.
ChipSection sectionOf(String nmType) {
  switch (nmType) {
    case 'T':
    case 't':
    case 'W':
      return ChipSection.code;
    case 'R':
    case 'r':
      return ChipSection.constant;
    case 'D':
    case 'd':
      return ChipSection.initialized;
    case 'B':
    case 'b':
      return ChipSection.zero;
    default:
      return ChipSection.other;
  }
}

/// Whether the file-scope variable [name] is never written and never escapes
/// in [source].
///
/// This is deliberately conservative: any construct that could write the
/// variable, take its address, or let it escape returns `false`. Comments and
/// literals are ignored through [blankCommentsAndStrings].
bool isNeverWritten(String source, String name) {
  if (!_isPlainIdentifier(name)) {
    return false;
  }

  final code = blankCommentsAndStrings(source);
  if (_containsAsm(code)) {
    return false;
  }

  final preprocessorSpans = _preprocessorSpans(code);
  for (final span in preprocessorSpans) {
    if (_containsIdentifierInRange(code, name, span.start, span.end)) {
      return false;
    }
  }

  final masked = _maskSpans(code, preprocessorSpans);
  final lexed = _lex(masked);
  if (!lexed.balanced) {
    return false;
  }
  final tokens = lexed.tokens;
  final match = lexed.match;
  final enclosingParen = _computeEnclosingParens(tokens);

  final declarations = <int, _DeclInfo>{};
  final otherDeclarationTokens = <int>{};

  void addDeclaration(_Declaration declaration) {
    for (final declarator in declaration.declarators) {
      final info = _DeclInfo(declarator, declaration);
      final existing = declarations[declarator.tokenIndex];
      if (existing == null) {
        declarations[declarator.tokenIndex] = info;
      } else {
        declarations[declarator.tokenIndex] = existing.merge(info);
      }
    }
    otherDeclarationTokens.addAll(declaration.otherTokens);
  }

  _collectUsingDeclarations(tokens, otherDeclarationTokens);

  for (var i = 0; i < tokens.length; i++) {
    if (!_isDeclarationStartCandidate(tokens, match, enclosingParen, i)) {
      continue;
    }
    final declaration = _parseDeclarationAt(tokens, match, i);
    if (declaration != null) {
      addDeclaration(declaration);
    }
  }

  for (final tokenIndex in otherDeclarationTokens) {
    if (tokens[tokenIndex].text == name) {
      return false;
    }
  }

  final matchingDeclarations = <int>[];
  for (final entry in declarations.entries) {
    if (tokens[entry.key].text == name) {
      matchingDeclarations.add(entry.key);
    }
  }
  if (matchingDeclarations.length != 1) {
    return false;
  }

  final declarationIndex = matchingDeclarations.single;
  final declaration = declarations[declarationIndex]!;
  final declarationToken = tokens[declarationIndex];
  if (declarationToken.brace != 0 ||
      declarationToken.paren != 0 ||
      declarationToken.bracket != 0) {
    return false;
  }
  if (declaration.isFunction || declaration.isTypedef) {
    return false;
  }
  if (declaration.isExtern || declaration.isVolatile) {
    return false;
  }
  if (declaration.pointerOrReference ||
      declaration.declarationHasPointerOrReference) {
    return false;
  }

  final isArray = declaration.dims > 0;
  for (var i = 0; i < tokens.length; i++) {
    final token = tokens[i];
    if (token.kind != _TokenKind.identifier || token.text != name) {
      continue;
    }
    if (i == declarationIndex) {
      continue;
    }
    final validUse = isArray
        ? _isValidArrayUse(tokens, match, enclosingParen, i, declaration.dims)
        : _isValidScalarUse(tokens, match, enclosingParen, i);
    if (!validUse) {
      return false;
    }
  }

  return true;
}

bool _isPlainIdentifier(String name) {
  if (name.isEmpty) {
    return false;
  }
  final first = name.codeUnitAt(0);
  final firstValid =
      (first >= 0x41 && first <= 0x5A) ||
      (first >= 0x61 && first <= 0x7A) ||
      first == 0x5F;
  if (!firstValid) {
    return false;
  }
  for (var i = 1; i < name.length; i++) {
    final cu = name.codeUnitAt(i);
    final valid =
        (cu >= 0x41 && cu <= 0x5A) ||
        (cu >= 0x61 && cu <= 0x7A) ||
        (cu >= 0x30 && cu <= 0x39) ||
        cu == 0x5F;
    if (!valid) {
      return false;
    }
  }
  return true;
}

bool _isIdentCharCode(int cu) =>
    (cu >= 0x41 && cu <= 0x5A) ||
    (cu >= 0x61 && cu <= 0x7A) ||
    (cu >= 0x30 && cu <= 0x39) ||
    cu == 0x5F ||
    cu == 0x24 ||
    cu > 0x7F;

bool _containsAsm(String code) {
  const words = <String>['asm', '__asm', '__asm__', '_asm'];
  for (final word in words) {
    var start = 0;
    while (true) {
      final index = code.indexOf(word, start);
      if (index < 0) {
        break;
      }
      final before = index == 0 ? -1 : code.codeUnitAt(index - 1);
      final afterIndex = index + word.length;
      final after = afterIndex >= code.length
          ? -1
          : code.codeUnitAt(afterIndex);
      if (!_isIdentCharCode(before) && !_isIdentCharCode(after)) {
        return true;
      }
      start = index + 1;
    }
  }
  return false;
}

bool _containsIdentifierInRange(String text, String name, int start, int end) {
  var pos = start;
  while (pos < end) {
    final index = text.indexOf(name, pos);
    if (index < 0 || index >= end) {
      break;
    }
    final afterIndex = index + name.length;
    final before = index == 0 ? -1 : text.codeUnitAt(index - 1);
    final after = afterIndex >= text.length ? -1 : text.codeUnitAt(afterIndex);
    if (!_isIdentCharCode(before) && !_isIdentCharCode(after)) {
      return true;
    }
    pos = index + 1;
  }
  return false;
}

class _Span {
  const _Span(this.start, this.end);

  final int start;
  final int end;
}

List<_Span> _preprocessorSpans(String code) {
  final spans = <_Span>[];
  final length = code.length;
  var pos = 0;
  var directiveStart = -1;
  var inDirective = false;

  while (pos <= length) {
    final lineEnd = code.indexOf('\n', pos);
    final contentEnd = lineEnd < 0 ? length : lineEnd;
    var startsDirective = false;
    if (!inDirective) {
      var j = pos;
      while (j < contentEnd) {
        final cu = code.codeUnitAt(j);
        if (cu == 0x20 ||
            cu == 0x09 ||
            cu == 0x0D ||
            cu == 0x0B ||
            cu == 0x0C) {
          j++;
        } else {
          break;
        }
      }
      startsDirective = j < contentEnd && code.codeUnitAt(j) == 0x23;
    }

    if (inDirective || startsDirective) {
      if (!inDirective) {
        directiveStart = pos;
        inDirective = true;
      }
      var k = contentEnd;
      if (k > pos && code.codeUnitAt(k - 1) == 0x0D) {
        k--;
      }
      final continues = k > pos && code.codeUnitAt(k - 1) == 0x5C;
      if (!continues) {
        final spanEnd = lineEnd < 0 ? length : lineEnd + 1;
        spans.add(_Span(directiveStart, spanEnd));
        directiveStart = -1;
        inDirective = false;
      }
    }

    if (lineEnd < 0) {
      break;
    }
    pos = lineEnd + 1;
  }

  if (inDirective && directiveStart >= 0) {
    spans.add(_Span(directiveStart, length));
  }
  return spans;
}

String _maskSpans(String code, List<_Span> spans) {
  if (spans.isEmpty) {
    return code;
  }
  final units = code.codeUnits.toList();
  for (final span in spans) {
    for (var i = span.start; i < span.end && i < units.length; i++) {
      final cu = units[i];
      if (cu != 0x0A && cu != 0x0D) {
        units[i] = 0x20;
      }
    }
  }
  return String.fromCharCodes(units);
}

enum _TokenKind { identifier, number, punctuation }

class _Token {
  const _Token(this.text, this.kind, this.brace, this.paren, this.bracket);

  final String text;
  final _TokenKind kind;
  final int brace;
  final int paren;
  final int bracket;
}

class _LexResult {
  const _LexResult(this.tokens, this.match, this.balanced);

  final List<_Token> tokens;
  final Map<int, int> match;
  final bool balanced;
}

const List<String> _multiCharOperators = <String>[
  '<<=',
  '>>=',
  '->*',
  '...',
  '::',
  '->',
  '++',
  '--',
  '+=',
  '-=',
  '*=',
  '/=',
  '%=',
  '&=',
  '|=',
  '^=',
  '==',
  '!=',
  '<=',
  '>=',
  '&&',
  '||',
  '<<',
  '>>',
  '.*',
  '##',
];

_LexResult _lex(String source) {
  final tokens = <_Token>[];
  final length = source.length;
  var i = 0;
  var brace = 0;
  var paren = 0;
  var bracket = 0;
  var balanced = true;

  while (i < length) {
    final cu = source.codeUnitAt(i);
    if (cu == 0x20 ||
        cu == 0x09 ||
        cu == 0x0A ||
        cu == 0x0D ||
        cu == 0x0B ||
        cu == 0x0C) {
      i++;
      continue;
    }

    if (cu == 0x5C) {
      if (i + 1 < length && source.codeUnitAt(i + 1) == 0x0A) {
        i += 2;
        continue;
      }
      if (i + 2 < length &&
          source.codeUnitAt(i + 1) == 0x0D &&
          source.codeUnitAt(i + 2) == 0x0A) {
        i += 3;
        continue;
      }
    }

    if (_isIdentStart(cu)) {
      final start = i;
      i++;
      while (i < length && _isIdentPart(source.codeUnitAt(i))) {
        i++;
      }
      tokens.add(
        _Token(
          source.substring(start, i),
          _TokenKind.identifier,
          brace,
          paren,
          bracket,
        ),
      );
      continue;
    }

    if (_isDigit(cu) ||
        (cu == 0x2E && i + 1 < length && _isDigit(source.codeUnitAt(i + 1)))) {
      final start = i;
      i++;
      while (i < length) {
        final next = source.codeUnitAt(i);
        if (_isIdentPart(next) || next == 0x2E || next == 0x27) {
          i++;
        } else {
          break;
        }
      }
      tokens.add(
        _Token(
          source.substring(start, i),
          _TokenKind.number,
          brace,
          paren,
          bracket,
        ),
      );
      continue;
    }

    var op = '';
    for (final candidate in _multiCharOperators) {
      if (source.startsWith(candidate, i)) {
        op = candidate;
        break;
      }
    }
    if (op.isEmpty) {
      op = String.fromCharCode(cu);
    }
    tokens.add(_Token(op, _TokenKind.punctuation, brace, paren, bracket));
    i += op.length;

    switch (op) {
      case '{':
        brace++;
      case '}':
        brace--;
        if (brace < 0) {
          balanced = false;
          brace = 0;
        }
      case '(':
        paren++;
      case ')':
        paren--;
        if (paren < 0) {
          balanced = false;
          paren = 0;
        }
      case '[':
        bracket++;
      case ']':
        bracket--;
        if (bracket < 0) {
          balanced = false;
          bracket = 0;
        }
    }
  }

  final match = <int, int>{};
  final braceStack = <int>[];
  final parenStack = <int>[];
  final bracketStack = <int>[];
  for (var index = 0; index < tokens.length; index++) {
    final text = tokens[index].text;
    if (text == '{') {
      braceStack.add(index);
    } else if (text == '}') {
      if (braceStack.isEmpty) {
        balanced = false;
      } else {
        final open = braceStack.removeLast();
        match[open] = index;
        match[index] = open;
      }
    } else if (text == '(') {
      parenStack.add(index);
    } else if (text == ')') {
      if (parenStack.isEmpty) {
        balanced = false;
      } else {
        final open = parenStack.removeLast();
        match[open] = index;
        match[index] = open;
      }
    } else if (text == '[') {
      bracketStack.add(index);
    } else if (text == ']') {
      if (bracketStack.isEmpty) {
        balanced = false;
      } else {
        final open = bracketStack.removeLast();
        match[open] = index;
        match[index] = open;
      }
    }
  }
  if (braceStack.isNotEmpty ||
      parenStack.isNotEmpty ||
      bracketStack.isNotEmpty) {
    balanced = false;
  }

  return _LexResult(tokens, match, balanced);
}

bool _isIdentStart(int cu) =>
    (cu >= 0x41 && cu <= 0x5A) ||
    (cu >= 0x61 && cu <= 0x7A) ||
    cu == 0x5F ||
    cu == 0x24 ||
    cu > 0x7F;

bool _isIdentPart(int cu) => _isIdentStart(cu) || _isDigit(cu);

bool _isDigit(int cu) => cu >= 0x30 && cu <= 0x39;

List<int?> _computeEnclosingParens(List<_Token> tokens) {
  final enclosing = List<int?>.filled(tokens.length, null);
  final stack = <int>[];
  for (var i = 0; i < tokens.length; i++) {
    enclosing[i] = stack.isEmpty ? null : stack.last;
    final text = tokens[i].text;
    if (text == '(') {
      stack.add(i);
    } else if (text == ')' && stack.isNotEmpty) {
      stack.removeLast();
    }
  }
  return enclosing;
}

class _Declarator {
  const _Declarator({
    required this.tokenIndex,
    required this.dims,
    required this.pointerOrReference,
    required this.isFunction,
  });

  final int tokenIndex;
  final int dims;
  final bool pointerOrReference;
  final bool isFunction;
}

class _Declaration {
  const _Declaration({
    required this.declarators,
    required this.otherTokens,
    required this.isExtern,
    required this.isVolatile,
    required this.isTypedef,
    required this.hasPointerOrReference,
  });

  final List<_Declarator> declarators;
  final List<int> otherTokens;
  final bool isExtern;
  final bool isVolatile;
  final bool isTypedef;
  final bool hasPointerOrReference;
}

class _DeclInfo {
  const _DeclInfo(this.declarator, this.declaration);

  final _Declarator declarator;
  final _Declaration declaration;

  int get dims => declarator.dims;
  bool get pointerOrReference => declarator.pointerOrReference;
  bool get isFunction => declarator.isFunction;
  bool get isExtern => declaration.isExtern;
  bool get isVolatile => declaration.isVolatile;
  bool get isTypedef => declaration.isTypedef;
  bool get declarationHasPointerOrReference =>
      declaration.hasPointerOrReference;

  _DeclInfo merge(_DeclInfo other) {
    final mergedDeclaration = _Declaration(
      declarators: const <_Declarator>[],
      otherTokens: const <int>[],
      isExtern: declaration.isExtern || other.declaration.isExtern,
      isVolatile: declaration.isVolatile || other.declaration.isVolatile,
      isTypedef: declaration.isTypedef || other.declaration.isTypedef,
      hasPointerOrReference:
          declaration.hasPointerOrReference ||
          other.declaration.hasPointerOrReference,
    );
    final mergedDeclarator = _Declarator(
      tokenIndex: declarator.tokenIndex,
      dims: declarator.dims > other.declarator.dims
          ? declarator.dims
          : other.declarator.dims,
      pointerOrReference:
          declarator.pointerOrReference || other.declarator.pointerOrReference,
      isFunction: declarator.isFunction || other.declarator.isFunction,
    );
    return _DeclInfo(mergedDeclarator, mergedDeclaration);
  }
}

class _DeclarationBuilder {
  final List<_Declarator> declarators = <_Declarator>[];
  final List<int> otherTokens = <int>[];
  bool isExtern = false;
  bool isVolatile = false;
  bool isTypedef = false;
  bool hasPointerOrReference = false;

  bool get hasAnything => declarators.isNotEmpty || otherTokens.isNotEmpty;

  _Declaration build() => _Declaration(
    declarators: List<_Declarator>.unmodifiable(declarators),
    otherTokens: List<int>.unmodifiable(otherTokens),
    isExtern: isExtern,
    isVolatile: isVolatile,
    isTypedef: isTypedef,
    hasPointerOrReference: hasPointerOrReference,
  );
}

const Set<String> _builtinTypeSpecifiers = <String>{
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
  'wchar_t',
  'char8_t',
  'char16_t',
  'char32_t',
  'auto',
  'decltype',
  'typeof',
  '__typeof__',
  '__typeof',
  '_Bool',
  '_Complex',
  '_Imaginary',
  '__int8',
  '__int16',
  '__int32',
  '__int64',
  '__int128',
  '__auto_type',
};

const Set<String> _typeQualifierKeywords = <String>{
  'const',
  'volatile',
  'restrict',
  '__restrict',
  '__restrict__',
  'mutable',
  '_Atomic',
};

const Set<String> _storageSpecifiers = <String>{
  'static',
  'extern',
  'register',
  'typedef',
  'thread_local',
  '_Thread_local',
  'inline',
  '__inline',
  '__inline__',
  '__forceinline',
  'virtual',
  'explicit',
  'friend',
  'constexpr',
  'consteval',
  'constinit',
  'typename',
  '__extension__',
};

const Set<String> _attributeSpecifierKeywords = <String>{
  '__attribute__',
  '__attribute',
  '__declspec',
  'alignas',
  '_Alignas',
};

const Set<String> _parenSpecifierKeywords = <String>{
  'decltype',
  'typeof',
  '__typeof__',
  '__typeof',
  '__attribute__',
  '__attribute',
  '__declspec',
  'alignas',
  '_Alignas',
};

const Set<String> _specifierKeywords = <String>{
  ..._builtinTypeSpecifiers,
  ..._typeQualifierKeywords,
  ..._storageSpecifiers,
  ..._attributeSpecifierKeywords,
};

const Set<String> _controlKeywords = <String>{
  'if',
  'for',
  'while',
  'switch',
  'catch',
};

const Set<String> _allKeywords = <String>{
  ..._specifierKeywords,
  ..._controlKeywords,
  'struct',
  'class',
  'union',
  'enum',
  'namespace',
  'using',
  'template',
  'public',
  'private',
  'protected',
  'return',
  'else',
  'do',
  'case',
  'default',
  'break',
  'continue',
  'goto',
  'sizeof',
  'alignof',
  '_Alignof',
  'typeid',
  'noexcept',
  'new',
  'delete',
  'throw',
  'try',
  'operator',
  'this',
  'true',
  'false',
  'nullptr',
  'static_assert',
  'static_cast',
  'dynamic_cast',
  'const_cast',
  'reinterpret_cast',
  'co_return',
  'co_yield',
  'co_await',
  'asm',
  '__asm',
  '__asm__',
  '_asm',
};

void _collectUsingDeclarations(List<_Token> tokens, Set<int> otherTokens) {
  for (var i = 0; i < tokens.length; i++) {
    if (tokens[i].text != 'using' || i + 1 >= tokens.length) {
      continue;
    }
    final next = tokens[i + 1];
    if (next.text == 'namespace') {
      continue;
    }
    if (next.kind != _TokenKind.identifier ||
        _allKeywords.contains(next.text)) {
      continue;
    }
    if (i + 2 < tokens.length && tokens[i + 2].text == '=') {
      otherTokens.add(i + 1);
      continue;
    }
    var lastIdentifier = i + 1;
    var j = i + 2;
    while (j < tokens.length && tokens[j].text != ';') {
      if (tokens[j].kind == _TokenKind.identifier &&
          !_allKeywords.contains(tokens[j].text)) {
        lastIdentifier = j;
      }
      j++;
    }
    otherTokens.add(lastIdentifier);
  }
}

bool _isDeclarationStartCandidate(
  List<_Token> tokens,
  Map<int, int> match,
  List<int?> enclosingParen,
  int index,
) {
  if (index == 0) {
    return true;
  }
  final previous = tokens[index - 1].text;
  final current = tokens[index];
  if (previous == '{' || previous == '}') {
    return true;
  }
  if (previous == ';') {
    if (current.paren > 0) {
      final open = enclosingParen[index];
      if (open != null && open > 0) {
        final beforeOpen = tokens[open - 1].text;
        if (_controlKeywords.contains(beforeOpen)) {
          return false;
        }
      }
    }
    if (current.bracket == 0) {
      return true;
    }
    return false;
  }
  if (previous == '(' && index >= 2) {
    if (_controlKeywords.contains(tokens[index - 2].text)) {
      return true;
    }
    if (tokens[index - 2].text == ']') {
      final openBracket = match[index - 2];
      if (openBracket != null) {
        if (openBracket == 0) {
          return true;
        }
        final beforeBracket = tokens[openBracket - 1];
        final identifierBefore =
            beforeBracket.kind == _TokenKind.identifier &&
            !_allKeywords.contains(beforeBracket.text);
        if (!identifierBefore &&
            beforeBracket.text != ')' &&
            beforeBracket.text != ']') {
          return true;
        }
      }
    }
  }
  if (previous == ':') {
    return !_isTernaryColon(tokens, match, index - 1);
  }
  return false;
}

bool _isTernaryColon(List<_Token> tokens, Map<int, int> match, int colon) {
  var pending = 0;
  for (var j = colon - 1; j >= 0; j--) {
    final text = tokens[j].text;
    if (text == ')' || text == ']' || text == '}') {
      final open = match[j];
      if (open != null) {
        j = open;
        continue;
      }
    }
    if (text == ';' || text == '{' || text == '}') {
      return false;
    }
    if (text == '?') {
      if (pending == 0) {
        return true;
      }
      pending--;
    } else if (text == ':') {
      pending++;
    }
  }
  return false;
}

_Declaration? _parseDeclarationAt(
  List<_Token> tokens,
  Map<int, int> match,
  int start, {
  int? limit,
}) {
  final end = limit ?? tokens.length;
  if (start < 0 || start >= end) {
    return null;
  }

  final startToken = tokens[start];
  final baseBrace = startToken.brace;
  final baseParen = startToken.paren;
  final baseBracket = startToken.bracket;
  final builder = _DeclarationBuilder();

  _Declaration? finish() {
    if (!builder.hasAnything) {
      return null;
    }
    return builder.build();
  }

  var i = start;
  var sawType = false;
  var sawExplicitType = false;

  while (i < end) {
    final token = tokens[i];
    final text = token.text;

    if (_specifierKeywords.contains(text)) {
      if (text == 'extern') {
        builder.isExtern = true;
      } else if (text == 'volatile') {
        builder.isVolatile = true;
      } else if (text == 'typedef') {
        builder.isTypedef = true;
      }
      if (_builtinTypeSpecifiers.contains(text)) {
        sawType = true;
        sawExplicitType = true;
      }
      if (_parenSpecifierKeywords.contains(text)) {
        if (i + 1 < end && tokens[i + 1].text == '(') {
          final close = match[i + 1];
          if (close == null || close >= end) {
            return null;
          }
          i = close + 1;
        } else {
          i++;
        }
      } else {
        i++;
      }
      continue;
    }

    if (text == 'struct' ||
        text == 'class' ||
        text == 'union' ||
        text == 'enum') {
      sawType = true;
      sawExplicitType = true;
      final tagKeyword = text;
      i++;
      if (i < end &&
          tokens[i].kind == _TokenKind.identifier &&
          !_allKeywords.contains(tokens[i].text)) {
        builder.otherTokens.add(i);
        i++;
      }
      if (i < end && tokens[i].text == ':') {
        i++;
        while (i < end && tokens[i].text != '{' && tokens[i].text != ';') {
          i++;
        }
      }
      if (i < end && tokens[i].text == '{') {
        final close = match[i];
        if (close == null || close >= end) {
          return null;
        }
        if (tagKeyword == 'enum') {
          _collectEnumeratorTokens(
            tokens,
            match,
            i,
            close,
            builder.otherTokens,
          );
        }
        i = close + 1;
      }
      continue;
    }

    if (_typeQualifierKeywords.contains(text)) {
      if (text == 'volatile') {
        builder.isVolatile = true;
      }
      i++;
      continue;
    }

    if (!sawType &&
        token.kind == _TokenKind.identifier &&
        !_allKeywords.contains(text)) {
      sawType = true;
      i = _skipTypeName(tokens, i, end);
      if (i < 0) {
        return null;
      }
      continue;
    }

    break;
  }

  if (!sawType) {
    return null;
  }
  if (i >= end) {
    return finish();
  }

  while (true) {
    var pointer = false;
    while (i < end) {
      final text = tokens[i].text;
      if (text == '*' || text == '&' || text == '&&') {
        pointer = true;
        builder.hasPointerOrReference = true;
        i++;
        continue;
      }
      if (text == 'const' ||
          text == 'volatile' ||
          text == 'restrict' ||
          text == '__restrict' ||
          text == '__restrict__' ||
          text == 'mutable' ||
          text == '_Atomic') {
        if (text == 'volatile') {
          builder.isVolatile = true;
        }
        i++;
        continue;
      }
      if (_attributeSpecifierKeywords.contains(text)) {
        if (i + 1 < end && tokens[i + 1].text == '(') {
          final close = match[i + 1];
          if (close == null || close >= end) {
            return finish();
          }
          i = close + 1;
        } else {
          i++;
        }
        continue;
      }
      break;
    }
    if (i >= end) {
      break;
    }

    late int nameIndex;
    var dims = 0;

    if (tokens[i].text == '(') {
      if (!sawExplicitType) {
        break;
      }
      final close = match[i];
      if (close == null || close >= end) {
        return finish();
      }
      final inner = _parseParenthesizedDeclarator(
        tokens,
        match,
        i + 1,
        close,
        builder,
      );
      if (inner == null) {
        return finish();
      }
      nameIndex = inner.nameIndex;
      pointer = pointer || inner.pointer;
      dims += inner.dims;
      i = close + 1;
    } else if (tokens[i].kind == _TokenKind.identifier &&
        !_allKeywords.contains(tokens[i].text)) {
      nameIndex = i;
      i++;
    } else {
      break;
    }

    var isFunction = false;
    var done = false;

    while (i < end) {
      final text = tokens[i].text;

      if (text == '[') {
        final close = match[i];
        if (close == null || close >= end) {
          return finish();
        }
        dims++;
        i = close + 1;
        continue;
      }

      if (text == '(') {
        isFunction = true;
        final close = match[i];
        if (close == null || close >= end) {
          return finish();
        }
        _parseParameterList(tokens, match, i + 1, close, builder);
        i = close + 1;
        continue;
      }

      if (text == '=') {
        i = _skipExpressionToDelimiter(
          tokens,
          match,
          i + 1,
          end,
          baseBrace,
          baseParen,
          baseBracket,
        );
        continue;
      }

      if (text == '{') {
        if (isFunction) {
          done = true;
          break;
        }
        final close = match[i];
        if (close == null || close >= end) {
          return finish();
        }
        i = close + 1;
        continue;
      }

      if (text == ':' && !isFunction) {
        i = _skipExpressionToDelimiter(
          tokens,
          match,
          i + 1,
          end,
          baseBrace,
          baseParen,
          baseBracket,
        );
        break;
      }

      if (isFunction &&
          (text == 'const' ||
              text == 'volatile' ||
              text == 'override' ||
              text == 'final' ||
              text == 'noexcept' ||
              text == '&' ||
              text == '&&' ||
              text == 'try')) {
        if (text == 'volatile') {
          builder.isVolatile = true;
        }
        if (text == '&' || text == '&&') {
          builder.hasPointerOrReference = true;
        }
        i++;
        if (i < end && tokens[i].text == '(') {
          final close = match[i];
          if (close != null && close < end) {
            i = close + 1;
          }
        }
        continue;
      }

      if (text == '->' && isFunction) {
        i++;
        while (i < end) {
          final token = tokens[i];
          if (token.text == '{') {
            break;
          }
          final atBase =
              token.brace == baseBrace &&
              token.paren == baseParen &&
              token.bracket == baseBracket;
          if (atBase && token.text == ';') {
            break;
          }
          if (token.text == '(' || token.text == '[' || token.text == '{') {
            final close = match[i];
            if (close != null && close < end) {
              i = close + 1;
              continue;
            }
          }
          i++;
        }
        if (i < end && tokens[i].text == '{') {
          done = true;
          break;
        }
        continue;
      }

      if (text == ':' && isFunction) {
        done = true;
        break;
      }

      if (_attributeSpecifierKeywords.contains(text)) {
        if (i + 1 < end && tokens[i + 1].text == '(') {
          final close = match[i + 1];
          if (close != null && close < end) {
            i = close + 1;
            continue;
          }
        }
        i++;
        continue;
      }

      break;
    }

    builder.declarators.add(
      _Declarator(
        tokenIndex: nameIndex,
        dims: dims,
        pointerOrReference: pointer,
        isFunction: isFunction,
      ),
    );

    if (done || i >= end) {
      break;
    }

    if (tokens[i].text == ',') {
      i++;
      if (i >= end) {
        break;
      }
      continue;
    }
    break;
  }

  return finish();
}

class _ParenthesizedDeclarator {
  const _ParenthesizedDeclarator(this.nameIndex, this.pointer, this.dims);

  final int nameIndex;
  final bool pointer;
  final int dims;
}

_ParenthesizedDeclarator? _parseParenthesizedDeclarator(
  List<_Token> tokens,
  Map<int, int> match,
  int start,
  int close,
  _DeclarationBuilder builder,
) {
  var i = start;
  var pointer = false;
  var dims = 0;
  int? nameIndex;

  while (i < close) {
    final text = tokens[i].text;
    if (text == '*' || text == '&' || text == '&&') {
      pointer = true;
      builder.hasPointerOrReference = true;
      i++;
      continue;
    }
    if (text == 'const' ||
        text == 'volatile' ||
        text == 'restrict' ||
        text == '__restrict' ||
        text == '__restrict__') {
      if (text == 'volatile') {
        builder.isVolatile = true;
      }
      i++;
      continue;
    }
    if (_attributeSpecifierKeywords.contains(text)) {
      if (i + 1 < close && tokens[i + 1].text == '(') {
        final innerClose = match[i + 1];
        if (innerClose == null || innerClose >= close) {
          return null;
        }
        i = innerClose + 1;
        continue;
      }
      i++;
      continue;
    }
    if (text == '(') {
      final innerClose = match[i];
      if (innerClose == null || innerClose >= close) {
        return null;
      }
      final inner = _parseParenthesizedDeclarator(
        tokens,
        match,
        i + 1,
        innerClose,
        builder,
      );
      if (inner == null || nameIndex != null) {
        return null;
      }
      nameIndex = inner.nameIndex;
      pointer = pointer || inner.pointer;
      dims += inner.dims;
      i = innerClose + 1;
      continue;
    }
    if (text == '[') {
      final innerClose = match[i];
      if (innerClose == null || innerClose >= close) {
        return null;
      }
      dims++;
      i = innerClose + 1;
      continue;
    }
    if (tokens[i].kind == _TokenKind.identifier &&
        !_allKeywords.contains(text)) {
      if (nameIndex != null) {
        return null;
      }
      nameIndex = i;
      i++;
      continue;
    }
    return null;
  }

  if (nameIndex == null) {
    return null;
  }
  return _ParenthesizedDeclarator(nameIndex, pointer, dims);
}

void _parseParameterList(
  List<_Token> tokens,
  Map<int, int> match,
  int start,
  int close,
  _DeclarationBuilder builder,
) {
  var segmentStart = start;
  var i = start;
  while (i < close) {
    final text = tokens[i].text;
    if (text == '(' || text == '[' || text == '{') {
      final nestedClose = match[i];
      if (nestedClose != null && nestedClose < close) {
        i = nestedClose + 1;
        continue;
      }
    }
    if (text == ',') {
      if (i > segmentStart) {
        final declaration = _parseDeclarationAt(
          tokens,
          match,
          segmentStart,
          limit: i,
        );
        if (declaration != null) {
          _mergeDeclaration(declaration, builder);
        }
      }
      segmentStart = i + 1;
    }
    i++;
  }
  if (segmentStart < close) {
    final declaration = _parseDeclarationAt(
      tokens,
      match,
      segmentStart,
      limit: close,
    );
    if (declaration != null) {
      _mergeDeclaration(declaration, builder);
    }
  }
}

void _mergeDeclaration(_Declaration declaration, _DeclarationBuilder builder) {
  builder.declarators.addAll(declaration.declarators);
  builder.otherTokens.addAll(declaration.otherTokens);
  builder.isExtern = builder.isExtern || declaration.isExtern;
  builder.isVolatile = builder.isVolatile || declaration.isVolatile;
  builder.isTypedef = builder.isTypedef || declaration.isTypedef;
  builder.hasPointerOrReference =
      builder.hasPointerOrReference || declaration.hasPointerOrReference;
}

int _skipTypeName(List<_Token> tokens, int start, int end) {
  var i = start + 1;
  while (i < end) {
    if (i + 1 < end &&
        tokens[i].text == '::' &&
        tokens[i + 1].kind == _TokenKind.identifier) {
      i += 2;
      continue;
    }
    if (tokens[i].text == '<') {
      final after = _skipAngles(tokens, i, end);
      if (after < 0) {
        return -1;
      }
      i = after;
      continue;
    }
    break;
  }
  return i;
}

int _skipAngles(List<_Token> tokens, int start, int end) {
  var depth = 0;
  var i = start;
  while (i < end) {
    final text = tokens[i].text;
    if (text == '<') {
      depth++;
    } else if (text == '>') {
      depth--;
    } else if (text == '>>') {
      depth -= 2;
    } else if (text == ';' || text == '{' || text == '}') {
      return -1;
    }
    i++;
    if (depth <= 0) {
      return i;
    }
  }
  return -1;
}

void _collectEnumeratorTokens(
  List<_Token> tokens,
  Map<int, int> match,
  int openBrace,
  int closeBrace,
  List<int> out,
) {
  var atSegmentStart = true;
  var i = openBrace + 1;
  while (i < closeBrace) {
    final token = tokens[i];
    if (token.text == '(' || token.text == '[' || token.text == '{') {
      final close = match[i];
      if (close != null && close < closeBrace) {
        i = close + 1;
        atSegmentStart = false;
        continue;
      }
    }
    if (token.text == ',') {
      atSegmentStart = true;
      i++;
      continue;
    }
    if (atSegmentStart) {
      if (token.kind == _TokenKind.identifier &&
          !_allKeywords.contains(token.text)) {
        out.add(i);
      }
      atSegmentStart = false;
    }
    i++;
  }
}

int _skipExpressionToDelimiter(
  List<_Token> tokens,
  Map<int, int> match,
  int start,
  int end,
  int baseBrace,
  int baseParen,
  int baseBracket,
) {
  var i = start;
  while (i < end) {
    final token = tokens[i];
    final atBase =
        token.brace == baseBrace &&
        token.paren == baseParen &&
        token.bracket == baseBracket;
    if (atBase &&
        (token.text == ',' ||
            token.text == ';' ||
            token.text == ')' ||
            token.text == '}')) {
      return i;
    }
    if (token.text == '(' || token.text == '[' || token.text == '{') {
      final close = match[i];
      if (close == null || close >= end) {
        return end;
      }
      i = close + 1;
      continue;
    }
    i++;
  }
  return end;
}

const Set<String> _assignmentOperators = <String>{
  '=',
  '+=',
  '-=',
  '*=',
  '/=',
  '%=',
  '&=',
  '|=',
  '^=',
  '<<=',
  '>>=',
};

bool _isValidScalarUse(
  List<_Token> tokens,
  Map<int, int> match,
  List<int?> enclosingParen,
  int occ,
) {
  var p = occ - 1;
  while (p >= 0 && tokens[p].text == '(') {
    p--;
  }
  if (p >= 0) {
    final previous = tokens[p].text;
    if (previous == '++' ||
        previous == '--' ||
        previous == '&' ||
        previous == '&&') {
      return false;
    }
  }

  var start = occ;
  var end = occ;
  while (start > 0 &&
      tokens[start - 1].text == '(' &&
      match[start - 1] == end + 1) {
    start--;
    end++;
  }
  if (end + 1 < tokens.length) {
    final next = tokens[end + 1].text;
    if (_assignmentOperators.contains(next) ||
        next == '++' ||
        next == '--' ||
        next == '.' ||
        next == '->' ||
        next == '->*' ||
        next == '[' ||
        next == '(') {
      return false;
    }
  }

  if (_isWholeArgument(tokens, match, enclosingParen, occ, occ)) {
    return false;
  }
  return true;
}

bool _isValidArrayUse(
  List<_Token> tokens,
  Map<int, int> match,
  List<int?> enclosingParen,
  int occ,
  int dims,
) {
  if (_isInsideSizeof(tokens, enclosingParen, occ)) {
    return true;
  }

  var p = occ - 1;
  while (p >= 0 && tokens[p].text == '(') {
    p--;
  }
  if (p >= 0) {
    final previous = tokens[p].text;
    if (previous == '++' ||
        previous == '--' ||
        previous == '&' ||
        previous == '&&') {
      return false;
    }
  }

  if (occ + 1 >= tokens.length || tokens[occ + 1].text != '[') {
    return false;
  }
  var i = occ + 1;
  var count = 0;
  while (i < tokens.length && tokens[i].text == '[') {
    final close = match[i];
    if (close == null || close >= tokens.length) {
      return false;
    }
    count++;
    i = close + 1;
  }
  if (count != dims) {
    return false;
  }
  final expressionEnd = i - 1;

  var start = occ;
  var end = expressionEnd;
  while (start > 0 &&
      tokens[start - 1].text == '(' &&
      match[start - 1] == end + 1) {
    start--;
    end++;
  }
  if (end + 1 < tokens.length) {
    final next = tokens[end + 1].text;
    if (_assignmentOperators.contains(next) ||
        next == '++' ||
        next == '--' ||
        next == '.') {
      return false;
    }
  }

  if (_isWholeArgument(tokens, match, enclosingParen, occ, expressionEnd)) {
    return false;
  }
  return true;
}

bool _isInsideSizeof(List<_Token> tokens, List<int?> enclosingParen, int occ) {
  if (occ > 0 && tokens[occ - 1].text == 'sizeof') {
    return true;
  }
  var open = enclosingParen[occ];
  while (open != null) {
    if (open > 0 && tokens[open - 1].text == 'sizeof') {
      return true;
    }
    open = enclosingParen[open];
  }
  return false;
}

bool _isWholeArgument(
  List<_Token> tokens,
  Map<int, int> match,
  List<int?> enclosingParen,
  int start,
  int end,
) {
  var s = start;
  var e = end;
  while (true) {
    if (s > 0 && tokens[s - 1].text == '(' && match[s - 1] == e + 1) {
      final open = s - 1;
      final close = e + 1;
      if (_isCallArgumentList(tokens, match, open)) {
        return true;
      }
      s = open;
      e = close;
      continue;
    }

    final open = enclosingParen[s];
    if (open == null) {
      return false;
    }
    final close = match[open];
    if (close == null || close <= e) {
      return false;
    }
    if (!_isCallArgumentList(tokens, match, open)) {
      return false;
    }
    final left = s - 1;
    final right = e + 1;
    final leftBoundary = left == open || tokens[left].text == ',';
    final rightBoundary = right == close || tokens[right].text == ',';
    return leftBoundary && rightBoundary;
  }
}

bool _isCallArgumentList(List<_Token> tokens, Map<int, int> match, int open) {
  if (open <= 0) {
    return false;
  }
  final previous = tokens[open - 1];
  if (previous.kind == _TokenKind.identifier) {
    return !_allKeywords.contains(previous.text);
  }
  if (previous.text == ')') {
    final previousOpen = match[open - 1];
    if (previousOpen != null &&
        _isTypeOnlyParen(tokens, previousOpen, open - 1)) {
      return false;
    }
    return true;
  }
  if (previous.text == ']') {
    return true;
  }
  if (previous.text == '>' || previous.text == '>>') {
    return _isTemplateCallClose(tokens, open - 1);
  }
  return false;
}

bool _isTemplateCallClose(List<_Token> tokens, int closeIndex) {
  var depth = 0;
  for (var j = closeIndex; j >= 0; j--) {
    final text = tokens[j].text;
    if (text == '>') {
      depth++;
    } else if (text == '>>') {
      depth += 2;
    } else if (text == '<') {
      depth--;
      if (depth <= 0) {
        if (j == 0) {
          return false;
        }
        final before = tokens[j - 1];
        if (before.kind != _TokenKind.identifier) {
          return false;
        }
        if (_castKeywords.contains(before.text)) {
          return false;
        }
        return true;
      }
    } else if (text == ';' || text == '{' || text == '}') {
      return false;
    }
  }
  return false;
}

const Set<String> _castKeywords = <String>{
  'static_cast',
  'dynamic_cast',
  'const_cast',
  'reinterpret_cast',
};

bool _isTypeOnlyParen(List<_Token> tokens, int open, int close) {
  if (close <= open + 1) {
    return false;
  }
  var sawTypeKeyword = false;
  for (var i = open + 1; i < close; i++) {
    final text = tokens[i].text;
    if (_builtinTypeSpecifiers.contains(text)) {
      sawTypeKeyword = true;
      continue;
    }
    if (_typeQualifierKeywords.contains(text) || text == '*') {
      continue;
    }
    return false;
  }
  return sawTypeKeyword;
}
