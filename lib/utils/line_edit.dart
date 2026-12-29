/// Pure text-manipulation helpers for line operations (duplicate, move and
/// delete lines, and the J+H / J+K / J+L / J+F caret chords).
library;

/// Offset of the end of the line that holds [caret] (just before its `\n`, or
/// the end of the text on the last line). The text is never changed.
int lineEndOffset({required String text, required int caret}) {
  final offset = caret.clamp(0, text.length);
  final newline = text.indexOf('\n', offset);
  return newline == -1 ? text.length : newline;
}

/// Moves the caret to the code on the line below [caret].
///
/// A line with code gets the caret before its first non-blank character. A
/// blank line is given the indentation of the block it is in (the nearest code
/// above, one level deeper after an opener), and on the last line such a line
/// is added first.
({String text, int caret}) goToNextLine({
  required String text,
  required int caret,
}) {
  final end = lineEndOffset(text: text, caret: caret);
  final isLast = end == text.length;
  final start = isLast ? end : end + 1;
  if (!isLast) {
    final line = text.substring(start, lineEndOffset(text: text, caret: start));
    final code = line.trimLeft();
    if (code.isNotEmpty) {
      return (text: text, caret: start + line.length - code.length);
    }
  }

  var indent = '';
  for (final line in text.substring(0, end).split('\n').reversed) {
    final trimmed = line.trimRight();
    if (trimmed.isEmpty) continue;
    indent = line.substring(0, line.length - line.trimLeft().length);
    if (RegExp(r'[{(\[:]$').hasMatch(trimmed)) indent += '  ';
    break;
  }

  final newText = isLast
      ? '$text\n$indent'
      : text.replaceRange(
          start,
          lineEndOffset(text: text, caret: start),
          indent,
        );
  return (text: newText, caret: (isLast ? end + 1 : start) + indent.length);
}

/// Text and selection after a line operation.
class LineEditResult {
  final String text;
  final int selectionStart;
  final int selectionEnd;

  const LineEditResult({
    required this.text,
    required this.selectionStart,
    required this.selectionEnd,
  });
}

/// Duplicates the current line (or range of selected lines) below it.
LineEditResult duplicateLines({
  required String text,
  required int selectionStart,
  required int selectionEnd,
}) {
  if (text.isEmpty) {
    return LineEditResult(text: '\n', selectionStart: 1, selectionEnd: 1);
  }

  final (:start, :end) = _ordered(text, selectionStart, selectionEnd);
  final lines = text.split('\n');
  final (first: startLine, last: endLine) = _selectedLines(lines, start, end);

  final targetBlock = lines.sublist(startLine, endLine + 1).join('\n');
  final newLines = List<String>.from(lines);
  newLines.insertAll(endLine + 1, lines.sublist(startLine, endLine + 1));

  final newText = newLines.join('\n');
  final addedOffset = targetBlock.length + 1;

  return LineEditResult(
    text: newText,
    selectionStart: (start + addedOffset).clamp(0, newText.length),
    selectionEnd: (end + addedOffset).clamp(0, newText.length),
  );
}

/// Swaps the current line (or the selected lines) with the line above ([up])
/// or below. The selection moves with them; at the edge nothing changes.
LineEditResult moveLines({
  required String text,
  required int selectionStart,
  required int selectionEnd,
  required bool up,
}) {
  final (:start, :end) = _ordered(text, selectionStart, selectionEnd);
  final lines = text.split('\n');
  final (:first, :last) = _selectedLines(lines, start, end);
  if (up ? first == 0 : last == lines.length - 1) {
    return LineEditResult(text: text, selectionStart: start, selectionEnd: end);
  }

  // Moving the block is the same as moving its neighbour to the other side.
  final neighbour = lines.removeAt(up ? first - 1 : last + 1);
  lines.insert(up ? last : first, neighbour);
  final newText = lines.join('\n');
  final delta = up ? -(neighbour.length + 1) : neighbour.length + 1;
  return LineEditResult(
    text: newText,
    selectionStart: (start + delta).clamp(0, newText.length),
    selectionEnd: (end + delta).clamp(0, newText.length),
  );
}

/// Removes the current line (or the selected lines). The caret keeps its
/// column on the line that takes their place.
LineEditResult deleteLines({
  required String text,
  required int selectionStart,
  required int selectionEnd,
}) {
  final (:start, :end) = _ordered(text, selectionStart, selectionEnd);
  final lines = text.split('\n');
  final (:first, :last) = _selectedLines(lines, start, end);
  final column = start - _offsetOfLine(lines, first);
  lines.removeRange(first, last + 1);
  if (lines.isEmpty) {
    return const LineEditResult(text: '', selectionStart: 0, selectionEnd: 0);
  }
  final target = first.clamp(0, lines.length - 1);
  final caret =
      _offsetOfLine(lines, target) + column.clamp(0, lines[target].length);
  return LineEditResult(
    text: lines.join('\n'),
    selectionStart: caret,
    selectionEnd: caret,
  );
}

/// Offset of the first non-blank character of the line that holds [caret]
/// (the end of a blank line). The J+H chord.
int lineCodeStartOffset({required String text, required int caret}) {
  final offset = caret.clamp(0, text.length);
  final start = offset == 0 ? 0 : text.lastIndexOf('\n', offset - 1) + 1;
  final line = text.substring(start, lineEndOffset(text: text, caret: start));
  return start + line.length - line.trimLeft().length;
}

/// Moves the closing bracket at [caret] past the expression that follows it,
/// so `(|)a.b()` becomes `(|a.b())`. The J+F chord.
///
/// An expression is a name, number, string or bracket group with its members,
/// calls and indexes. When the closer is followed by a binary operator, the
/// operator and its right side are taken too: `(a|) + b` becomes `(a| + b)`.
/// A blank that leads to none of those is passed on its own, one per press,
/// and the caret goes with the closer so the next press still finds it:
/// `{|} a` becomes `{ |}a`. Otherwise the caret stays.
({String text, int caret}) moveCloserForward({
  required String text,
  required int caret,
}) {
  final unchanged = (text: text, caret: caret);
  if (caret < 0 || caret >= text.length || !')]}'.contains(text[caret])) {
    return unchanged;
  }
  var from = caret + 1;
  // A member right after the closer (`(a|).b`) continues the expression; any
  // other binary operator brings its right side along.
  final member = _startsWithMember(text, from);
  final operator = member ? null : _binaryOperator.matchAsPrefix(text, from);
  if (operator != null) from = operator.end;
  final end = _expressionEnd(text, from, member: member);
  final blank = caret + 1 < text.length && ' \t'.contains(text[caret + 1]);
  if (end == null) {
    if (!blank) return unchanged;
    return (
      text: text.replaceRange(
        caret,
        caret + 2,
        '${text[caret + 1]}${text[caret]}',
      ),
      caret: caret + 1,
    );
  }
  return (
    text: text.replaceRange(
      caret,
      end,
      '${text.substring(caret + 1, end)}${text[caret]}',
    ),
    caret: caret,
  );
}

/// A binary operator with the blanks around it. Assignments and comments
/// (`//`, `/*`) do not match as a whole, so they are never crossed.
final RegExp _binaryOperator = RegExp(
  r'[ \t]*(?:==|!=|<=|>=|&&|\|\||\?\?|\*\*|~/|<<|>>|[+\-*%<>&|^]|/(?![/*]))'
  r'(?!=)[ \t]*',
);

final RegExp _prefixOperator = RegExp(r'(?:await[ \t]+|[!\-~&*])*');
final RegExp _word = RegExp(r'[\p{L}\p{M}\p{N}_$\u200C]+', unicode: true);
final RegExp _memberAccess = RegExp(r'(?:\?\.|!\.|\.\.|\.|->|::)');

bool _startsWithMember(String text, int start) {
  final access = _memberAccess.matchAsPrefix(text, start);
  return access != null && _word.matchAsPrefix(text, access.end) != null;
}

/// End of the expression that starts at [start], or null when none does. With
/// [member] it starts at a `.name`, so only the chain is read.
int? _expressionEnd(String text, int start, {required bool member}) {
  if (member) return _suffixEnd(text, start);
  var i = _prefixOperator.matchAsPrefix(text, start)!.end;
  if (i >= text.length) return null;
  final word = _word.matchAsPrefix(text, i);
  if (word != null) {
    i = word.end;
    // A string prefix such as r'..' or f".." belongs to the string.
    if (word.end - word.start <= 2 && i < text.length && _isQuote(text[i])) {
      final end = _stringEnd(text, i);
      if (end == null) return null;
      i = end;
    }
  } else {
    final end = _isQuote(text[i]) ? _stringEnd(text, i) : _groupEnd(text, i);
    if (end == null) return null;
    i = end;
  }
  return _suffixEnd(text, i);
}

/// End of the members, calls and indexes that follow [start].
int _suffixEnd(String text, int start) {
  var i = start;
  while (i < text.length) {
    final access = _memberAccess.matchAsPrefix(text, i);
    final member = access == null
        ? null
        : _word.matchAsPrefix(text, access.end);
    if (member != null) {
      i = member.end;
    } else if (text[i] == '(' || text[i] == '[') {
      final end = _groupEnd(text, i);
      if (end == null) break;
      i = end;
    } else if (text[i] == '!' && !text.startsWith('!=', i)) {
      i++;
    } else {
      break;
    }
  }
  return i;
}

bool _isQuote(String char) => char == "'" || char == '"';

/// Offset just past the string that opens at [start], or null if unclosed.
int? _stringEnd(String text, int start) {
  final quote = text[start];
  final triple = quote * 3;
  final mark = text.startsWith(triple, start) ? triple : quote;
  for (var i = start + mark.length; i < text.length; i++) {
    if (text[i] == r'\') {
      i++;
    } else if (text.startsWith(mark, i)) {
      return i + mark.length;
    } else if (mark.length == 1 && text[i] == '\n') {
      return null;
    }
  }
  return null;
}

/// Offset just past the bracket group that opens at [start], or null when
/// there is no group there or it never closes. Brackets in strings are skipped.
int? _groupEnd(String text, int start) {
  const closers = {'(': ')', '[': ']', '{': '}'};
  if (!closers.containsKey(text[start])) return null;
  final expected = <String>[];
  for (var i = start; i < text.length; i++) {
    final char = text[i];
    if (_isQuote(char)) {
      final end = _stringEnd(text, i);
      if (end == null) return null;
      i = end - 1;
    } else if (closers.containsKey(char)) {
      expected.add(closers[char]!);
    } else if (')]}'.contains(char)) {
      if (expected.removeLast() != char) return null;
      if (expected.isEmpty) return i + 1;
    }
  }
  return null;
}

/// The selection clamped to [text], lower end first.
({int start, int end}) _ordered(String text, int from, int to) {
  final a = from.clamp(0, text.length);
  final b = to.clamp(0, text.length);
  return a <= b ? (start: a, end: b) : (start: b, end: a);
}

/// Offset at which line [index] of [lines] begins.
int _offsetOfLine(List<String> lines, int index) =>
    lines.take(index).fold(0, (sum, line) => sum + line.length + 1);

/// First and last line touched by [start]..[end]. A selection that ends at the
/// start of a line does not include that line.
({int first, int last}) _selectedLines(List<String> lines, int start, int end) {
  int lineAt(int offset) {
    var line = 0;
    while (line < lines.length - 1 &&
        _offsetOfLine(lines, line + 1) <= offset) {
      line++;
    }
    return line;
  }

  final first = lineAt(start);
  var last = lineAt(end);
  if (last > first && end == _offsetOfLine(lines, last)) last--;
  return (first: first, last: last);
}
